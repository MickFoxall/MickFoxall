-- Builds the town from townmap.lua into sprite batches + a collision grid.

local atlas = require("src.art.atlas")
local T = require("src.data.townmap")
local clients = require("src.data.clients")
local P = require("src.data.palette")
local util = require("src.core.util")

local map = {}

local W, H, TS = T.W, T.H, 16
map.W, map.H, map.TS = W, H, TS
map.pw, map.ph = W * TS, H * TS

local terrain = {}   -- [i] = code
local tile = {}      -- [i] = atlas name for the ground layer
local solid = {}     -- [i] = true
map.doors = {}       -- [i] = { building }
map.lights = {}      -- { x, y, r, col, kind }
map.signs = {}       -- { x, y, icon, col, building }
map.windows = {}     -- { x, y, name } for night lighting
map.pickups = {}
map.waterCells = {}
map.buildingsById = {}

local groundBatch, propBatch, overBatch, waterBatch, litBatch
local waterFrame = 0
local waterTimer = 0

-- Position of tile x, y in the flat lists used here (x and y count from 0, Lua lists
-- from 1).
local function idx(x, y) return y * W + x + 1 end
map.idx = idx

-- Is this tile on the map?
local function inb(x, y) return x >= 0 and y >= 0 and x < W and y < H end

-- Does this tile block movement? Everything off the map does.
function map.solidAt(tx, ty)
  if not inb(tx, ty) then return true end
  return solid[idx(tx, ty)] == true
end

-- The terrain letter of a tile (listed in townmap.lua).
function map.terrainAt(tx, ty)
  if not inb(tx, ty) then return nil end
  return terrain[idx(tx, ty)]
end

-- is a pixel rectangle free of solid tiles?
function map.rectFree(x, y, w, h)
  local x0, y0 = math.floor(x / TS), math.floor(y / TS)
  local x1, y1 = math.floor((x + w - 0.01) / TS), math.floor((y + h - 0.01) / TS)
  for ty = y0, y1 do
    for tx = x0, x1 do
      if map.solidAt(tx, ty) then return false end
    end
  end
  return true
end

-- Set the picture for a tile and, optionally, whether it is solid.
local function setTile(x, y, name, isSolid)
  if not inb(x, y) then return end
  local i = idx(x, y)
  tile[i] = name
  if isSolid ~= nil then solid[i] = isSolid end
end

------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------
-- Paint the rectangles from townmap.lua in order, later ones over earlier ones, then
-- choose a picture for every tile.
local function buildTerrain()
  for _, op in ipairs(T.ops) do
    local code, x, y, w, h = op[1], op[2], op[3], op[4], op[5]
    for yy = y, y + h - 1 do
      for xx = x, x + w - 1 do
        if inb(xx, yy) then terrain[idx(xx, yy)] = code end
      end
    end
  end
  local r = util.rng(2024)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local i = idx(x, y)
      local c = terrain[i]
      local name, sol = "grass1", false
      if c == "g" then
        local v = r:next()
        name = (v < 0.6) and "grass1" or (v < 0.85 and "grass2" or "grass3")
      elseif c == "f" then name = "flowers"
      elseif c == "p" then name = ((x + y) % 3 == 0) and "pave2" or "pave1"
      elseif c == "K" then name = "paveKerb"
      elseif c == "k" then name = "paveKerbTop"
      elseif c == "c" then name = "plaza"
      elseif c == "r" then name = (r:next() < 0.5) and "road1" or "road2"
      elseif c == "t" then name = "rail"
      elseif c == "w" then
        local up = terrain[idx(x, y - 1)] or "g"
        local dn = terrain[idx(x, y + 1)] or "g"
        local kind = "water"
        if up ~= "w" and up ~= "b" then kind = "waterTop" elseif dn ~= "w" and dn ~= "b" then kind = "waterBot" end
        name = kind .. "0"
        sol = true
        map.waterCells[#map.waterCells + 1] = { x = x, y = y, kind = kind }
      elseif c == "b" then
        local l = terrain[idx(x - 1, y)]
        local rr = (x + 1 < W) and terrain[idx(x + 1, y)] or nil
        if l ~= "b" then name = "bridgeL" elseif rr ~= "b" then name = "bridgeR" else name = "bridge" end
      elseif c == "h" then name = "hedge"; sol = true
      elseif c == "x" then name = "hoarding"; sol = true
      end
      tile[i] = name
      solid[i] = sol
    end
  end
end

-- Remember a light, for sky.lua to draw when it gets dark.
local function addLight(px, py, r, col, kind)
  map.lights[#map.lights + 1] = { x = px, y = py, r = r, col = col, kind = kind }
end

-- Place each building tile by tile, note its door, light some windows and add its sign.
local function buildBuildings()
  local r = util.rng(77)
  for _, b in ipairs(T.buildings) do
    map.buildingsById[b.id] = b
    local x0, y0, w, h = b.x, b.y, b.w, b.h
    for y = y0, y0 + h - 1 do
      for x = x0, x0 + w - 1 do
        local row = y - y0
        local col = x - x0
        local name
        if b.kind == "mill" then
          if row == 0 then name = "millTop"
          else name = (col % 2 == 1) and "millWindow" or "millBrick" end
          if b.chimney and x == b.chimney then
            name = (row == 0) and "chimneyTop" or ((row == 1) and "chimney" or name)
          end
        else
          if row == 0 then name = "roofTop"
          elseif row == 1 then name = "roofEave"
          else
            name = (col % 2 == 1) and "window" or "brick"
            if row == h - 1 then
              local isDoor = (b.door == x)
              if b.doors then for _, dx in ipairs(b.doors) do if dx == x then isDoor = true end end end
              if isDoor then
                local key = (b.kind == "hq") and "hq" or (b.kind == "houses" and "house" or b.client)
                name = "door_" .. key
                map.doors[idx(x, y)] = b
              end
            end
          end
        end
        setTile(x, y, name, true)
        if name == "window" or name == "millWindow" then
          local lit = r:next() < 0.55
          if lit then
            map.windows[#map.windows + 1] = { x = x * TS, y = y * TS, name = (name == "window") and "windowLit" or "millWindowLit" }
            addLight(x * TS + 8, y * TS + 8, 14, P.gold, "window")
          end
        end
      end
    end
    -- signs
    if b.kind == "shop" then
      local c = clients[b.client]
      local col = util.hex(c.neon)
      map.signs[#map.signs + 1] = { x = b.door * TS - 2, y = (y0 + h - 2) * TS + 2, icon = c.sign, col = col, board = "signBoard", building = b }
      addLight(b.door * TS + 8, (y0 + h - 2) * TS + 8, 22, col, "sign")
    elseif b.kind == "hq" then
      local cxp = (b.x + b.w / 2) * TS
      map.signs[#map.signs + 1] = { x = cxp - 15, y = (y0 + 2) * TS + 2, icon = "signShades", col = P.white, board = "signBoardWide", building = b, hq = true }
      addLight(cxp, (y0 + 2) * TS + 8, 30, P.hotPink, "sign")
    end
  end
end

-- Place trees, lamps, benches and so on. Trees and lamps are split in two so Bella can
-- walk behind the top half.
local function buildProps()
  for _, pr in ipairs(T.props) do
    local kind, x, y = pr[1], pr[2], pr[3]
    if kind == "tree" then
      propBatch:add(atlas.q("treeTrunk"), x * TS, y * TS)
      overBatch:add(atlas.q("treeTop"), x * TS, (y - 1) * TS)
      solid[idx(x, y)] = true
    elseif kind == "lamp" then
      propBatch:add(atlas.q("lampBase"), x * TS, y * TS)
      overBatch:add(atlas.q("lampTop"), x * TS, (y - 1) * TS)
      solid[idx(x, y)] = true
      addLight(x * TS + 8, (y - 1) * TS + 5, 26, P.gold, "lamp")
    else
      propBatch:add(atlas.q(kind), x * TS, y * TS)
      solid[idx(x, y)] = true
    end
  end
end

-- Build the town once at loading. The tiles go into "sprite batches", which draw
-- hundreds of tiles in one go, important on a small handheld.
function map.build()
  terrain, tile, solid = {}, {}, {}
  map.doors, map.lights, map.signs, map.windows, map.waterCells = {}, {}, {}, {}, {}
  buildTerrain()
  buildBuildings()

  local img = atlas.image
  groundBatch = love.graphics.newSpriteBatch(img, W * H + 16, "static")
  propBatch = love.graphics.newSpriteBatch(img, 128, "static")
  overBatch = love.graphics.newSpriteBatch(img, 128, "static")
  waterBatch = love.graphics.newSpriteBatch(img, #map.waterCells + 8, "dynamic")
  litBatch = love.graphics.newSpriteBatch(img, #map.windows + 8, "static")

  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local name = tile[idx(x, y)]
      if name and not name:match("^water") then
        local q = atlas.q(name)
        if q then groundBatch:add(q, x * TS, y * TS) end
      end
    end
  end
  for _, wc in ipairs(map.waterCells) do
    wc.id = waterBatch:add(atlas.q(wc.kind .. "0"), wc.x * TS, wc.y * TS)
  end
  for _, wdw in ipairs(map.windows) do
    litBatch:add(atlas.q(wdw.name), wdw.x, wdw.y)
  end
  buildProps()
end

-- Animate the water by swapping between two pictures.
function map.update(dt)
  waterTimer = waterTimer + dt
  if waterTimer > 0.6 then
    waterTimer = waterTimer - 0.6
    waterFrame = 1 - waterFrame
    for _, wc in ipairs(map.waterCells) do
      waterBatch:set(wc.id, atlas.q(wc.kind .. waterFrame), wc.x * TS, wc.y * TS)
    end
  end
end

local lg = love.graphics

-- below entities
function map.drawGround(night)
  lg.setColor(1, 1, 1, 1)
  lg.draw(waterBatch)
  lg.draw(groundBatch)
  if night > 0.01 then
    lg.setColor(1, 1, 1, math.min(1, night * 1.3))
    lg.draw(litBatch)
    lg.setColor(1, 1, 1, 1)
  end
  lg.draw(propBatch)
end

-- Draw the neon shop signs. The HQ sign flickers now and then.
function map.drawSigns(time)
  for _, s in ipairs(map.signs) do
    atlas.draw(s.board, s.x, s.y)
    local bw = atlas.size(s.board)
    local iw, ih = atlas.size(s.icon)
    local c = s.col
    local flick = 1
    if s.hq and math.sin(time * 13) > 0.97 then flick = 0.5 end
    lg.setColor(c[1], c[2], c[3], flick)
    atlas.draw(s.icon, s.x + math.floor((bw - iw) / 2), s.y + math.floor((12 - ih) / 2))
  end
  lg.setColor(1, 1, 1, 1)
end

-- Draw treetops and lamp heads, above the characters.
function map.drawOverhead()
  lg.setColor(1, 1, 1, 1)
  lg.draw(overBatch)
end

-- door / sign lookup for interaction
function map.doorAt(tx, ty)
  if not inb(tx, ty) then return nil end
  return map.doors[idx(tx, ty)]
end

-- Breadth-first path between tiles; returns list of {x,y} tiles (excluding start)
function map.path(sx, sy, tx, ty, maxNodes)
  if map.solidAt(tx, ty) then return nil end
  if sx == tx and sy == ty then return {} end
  local prev = {}
  local q = { idx(sx, sy) }
  prev[idx(sx, sy)] = 0
  local head = 1
  local target = idx(tx, ty)
  local limit = maxNodes or 2000
  local found = false
  while head <= #q and head <= limit do
    local cur = q[head]; head = head + 1
    if cur == target then found = true; break end
    local cx = (cur - 1) % W
    local cy = math.floor((cur - 1) / W)
    for d = 1, 4 do
      local nx, ny = cx, cy
      if d == 1 then nx = cx + 1 elseif d == 2 then nx = cx - 1 elseif d == 3 then ny = cy + 1 else ny = cy - 1 end
      if inb(nx, ny) and not solid[idx(nx, ny)] then
        local ni = idx(nx, ny)
        if prev[ni] == nil then
          prev[ni] = cur
          q[#q + 1] = ni
        end
      end
    end
  end
  if not found then return nil end
  local out = {}
  local cur = target
  while cur ~= 0 and cur ~= idx(sx, sy) do
    table.insert(out, 1, { (cur - 1) % W, math.floor((cur - 1) / W) })
    cur = prev[cur]
  end
  return out
end

return map
