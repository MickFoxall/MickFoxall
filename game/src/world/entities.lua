-- Player (Bella), townsfolk with schedules, the tram, and sunglasses pickups.

local map = require("src.world.map")
local atlas = require("src.art.atlas")
local input = require("src.core.input")
local T = require("src.data.townmap")
local people = require("src.data.people")
local audio = require("src.audio.audio")

local E = {}
local TS = 16
local lg = love.graphics
local floor = math.floor

------------------------------------------------------------------------
-- Player
------------------------------------------------------------------------
local player = { x = 0, y = 0, dir = "down", anim = 0, moving = false, frozen = false, bump = 0 }
E.player = player

local BOX_W, BOX_H = 10, 6

-- Put Bella on a tile, facing dir.
function E.placePlayer(tx, ty, dir)
  player.x = tx * TS + 8
  player.y = ty * TS + 14
  player.dir = dir or "down"
  player.anim = 0
end

-- Could Bella stand here? Only a small box at her feet counts, so her head can overlap
-- walls behind her.
local function playerBoxFree(x, y)
  if not map.rectFree(x - BOX_W / 2, y - BOX_H, BOX_W, BOX_H) then return false end
  -- npcs are solid to the player (unless already overlapping, so we can't get stuck)
  for i = 1, #E.npcs do
    local n = E.npcs[i]
    if math.abs(n.x - x) < 10 and math.abs(n.y - y) < 7 then
      local already = math.abs(n.x - player.x) < 10 and math.abs(n.y - player.y) < 7
      if not already then return false end
    end
  end
  return true
end

-- Move Bella with the D-pad (hold B to run). Sideways and up/down are tested
-- separately, so she slides along walls instead of sticking.
function E.updatePlayer(dt)
  local dx, dy = input.axis()
  player.moving = false
  if player.frozen then return end
  if dx ~= 0 or dy ~= 0 then
    local speed = input.down.b and 108 or 68
    if dx ~= 0 and dy ~= 0 then
      dx, dy = dx * 0.7071, dy * 0.7071
    end
    -- facing: prefer the most recent axis
    if math.abs(dx) > math.abs(dy) then
      player.dir = dx < 0 and "left" or "right"
    elseif dy ~= 0 then
      player.dir = dy < 0 and "up" or "down"
    end
    local nx = player.x + dx * speed * dt
    if playerBoxFree(nx, player.y) then player.x = nx end
    local ny = player.y + dy * speed * dt
    if playerBoxFree(player.x, ny) then player.y = ny end
    player.x = math.max(6, math.min(map.pw - 6, player.x))
    player.y = math.max(8, math.min(map.ph - 2, player.y))
    player.moving = true
    player.anim = player.anim + dt * (input.down.b and 11 or 7)
  else
    player.anim = 0
  end
end

-- tile directly in front of the player
function E.frontTile()
  local tx = floor(player.x / TS)
  local ty = floor((player.y - 1) / TS)
  if player.dir == "up" then ty = ty - 1
  elseif player.dir == "down" then ty = ty + 1
  elseif player.dir == "left" then tx = tx - 1
  else tx = tx + 1 end
  return tx, ty
end

-- Sprite name for a pose, such as "bison_side_1". Walking cycles stand, step, stand,
-- other step.
local function frameName(prefix, dir, moving, anim)
  local d = (dir == "left" or dir == "right") and "side" or dir
  local f = 0
  if moving then
    local step = floor(anim) % 4
    if step == 1 then f = 1 elseif step == 3 then f = 2 end
  end
  return prefix .. "_" .. d .. "_" .. f
end

-- A soft shadow under a character's feet.
local function drawShadow(x, y)
  lg.setColor(0.03, 0.02, 0.1, 0.35)
  lg.ellipse("fill", x, y - 1, 6, 2)
  lg.setColor(1, 1, 1, 1)
end

-- Draw a character standing at x, y (their feet). Facing left is the right-facing
-- sprite mirrored.
local function drawCharacter(prefix, x, y, dir, moving, anim)
  drawShadow(x, y)
  local name = frameName(prefix, dir, moving, anim)
  local bob = (moving and floor(anim) % 2 == 1) and 1 or 0
  atlas.draw(name, floor(x - 8), floor(y - 16 + bob - 1), dir == "left")
end

------------------------------------------------------------------------
-- NPCs
------------------------------------------------------------------------
E.npcs = {}

-- Put every townsperson where their schedule says they should be at this time.
function E.initNPCs(minute)
  E.npcs = {}
  for _, p in ipairs(people) do
    local anchor = E.anchorFor(p, minute)
    local a = T.anchors[anchor] or { 20, 20 }
    E.npcs[#E.npcs + 1] = {
      def = p, id = p.id,
      x = a[1] * TS + 8, y = a[2] * TS + 14,
      dir = "down", anim = 0, moving = false,
      anchor = anchor, path = nil, pathI = 1,
      wait = love.math.random() * 3, talking = false,
      home = { a[1], a[2] },
    }
  end
end

-- The place a person should be at this minute: the last schedule entry already reached.
function E.anchorFor(p, minute)
  local cur = p.schedule[1][2]
  for _, s in ipairs(p.schedule) do
    if minute >= s[1] then cur = s[2] end
  end
  return cur
end

-- The tile a townsperson is standing on.
local function npcTile(n) return floor(n.x / TS), floor((n.y - 1) / TS) end

-- Plan a walking route to a tile.
local function setPath(n, tx, ty)
  local sx, sy = npcTile(n)
  local path = map.path(sx, sy, tx, ty)
  n.path, n.pathI = path, 1
end

-- One frame for the townspeople: face Bella when talking, walk to the next place on
-- their schedule, or potter about near it.
function E.updateNPCs(dt, minute)
  for i = 1, #E.npcs do
    local n = E.npcs[i]
    n.moving = false
    if n.talking then
      -- face the player
      local dx, dy = player.x - n.x, player.y - n.y
      if math.abs(dx) > math.abs(dy) then n.dir = dx < 0 and "left" or "right"
      else n.dir = dy < 0 and "up" or "down" end
    else
      local want = E.anchorFor(n.def, minute)
      if want ~= n.anchor then
        n.anchor = want
        local a = T.anchors[want]
        if a then
          n.home = { a[1], a[2] }
          setPath(n, a[1], a[2])
        end
      end
      if n.path and n.path[n.pathI] then
        local tgt = n.path[n.pathI]
        local gx, gy = tgt[1] * TS + 8, tgt[2] * TS + 14
        local dx, dy = gx - n.x, gy - n.y
        local dist = math.sqrt(dx * dx + dy * dy)
        -- wait if the player is in the way
        local blocked = math.abs(player.x - gx) < 11 and math.abs(player.y - gy) < 9
        if dist < 1 then
          n.x, n.y = gx, gy
          n.pathI = n.pathI + 1
        elseif not blocked then
          local sp = 38 * dt
          n.x = n.x + dx / dist * math.min(sp, dist)
          n.y = n.y + dy / dist * math.min(sp, dist)
          if math.abs(dx) > math.abs(dy) then n.dir = dx < 0 and "left" or "right"
          else n.dir = dy < 0 and "up" or "down" end
          n.moving = true
          n.anim = n.anim + dt * 6
        end
        if not n.path[n.pathI] then n.path = nil end
      else
        -- idle: occasionally wander a step around home
        n.wait = n.wait - dt
        if n.wait <= 0 then
          n.wait = 2.5 + love.math.random() * 4
          local hx, hy = n.home[1], n.home[2]
          local tx, ty = npcTile(n)
          local r = love.math.random(1, 5)
          local nx, ny = hx, hy
          if r == 1 then nx = hx + 1 elseif r == 2 then nx = hx - 1 elseif r == 3 then ny = hy + 1 elseif r == 4 then ny = hy - 1 end
          if not (nx == tx and ny == ty) and not map.solidAt(nx, ny) then
            setPath(n, nx, ny)
          else
            local dirs = { "down", "left", "right", "up" }
            n.dir = dirs[love.math.random(1, 4)]
          end
        end
      end
    end
  end
end

-- nearest NPC in front of the player
function E.npcInFront()
  local fx, fy = player.x, player.y - 5
  if player.dir == "up" then fy = fy - 12 elseif player.dir == "down" then fy = fy + 12
  elseif player.dir == "left" then fx = fx - 12 else fx = fx + 12 end
  local best, bd = nil, 14
  for i = 1, #E.npcs do
    local n = E.npcs[i]
    local dx, dy = n.x - fx, (n.y - 5) - fy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < bd then best, bd = n, d end
  end
  return best
end

------------------------------------------------------------------------
-- Tram
------------------------------------------------------------------------
local tram = { x = -200, dir = 1, wait = 4, running = false, dinged = false }
E.tram = tram
local TRAM_Y = 16 * TS
local TRAM_SPEED = 72

-- Run the tram. It appears every 8 to 18 seconds; onHit is called if it touches Bella.
function E.updateTram(dt, camX, onHit)
  if not tram.running then
    tram.wait = tram.wait - dt
    if tram.wait <= 0 then
      tram.running = true
      tram.dinged = false
      tram.dir = (love.math.random() < 0.5) and 1 or -1
      tram.x = (tram.dir == 1) and -60 or (map.pw + 12)
    end
    return
  end
  tram.x = tram.x + tram.dir * TRAM_SPEED * dt
  -- ding as it comes into view
  if not tram.dinged and tram.x + 48 > camX - 10 and tram.x < camX + 330 then
    tram.dinged = true
    audio.play("ding")
  end
  if (tram.dir == 1 and tram.x > map.pw + 20) or (tram.dir == -1 and tram.x < -70) then
    tram.running = false
    tram.wait = 8 + love.math.random() * 10
  end
  -- hit test with the player
  local px, py = player.x, player.y
  if px > tram.x - 2 and px < tram.x + 50 and py > TRAM_Y + 4 and py < TRAM_Y + 22 then
    if onHit then onHit() end
  end
end

------------------------------------------------------------------------
-- Pickups
------------------------------------------------------------------------
E.pickups = {}

-- Put out the sunglasses that have not been collected yet.
function E.initPickups(collected)
  E.pickups = {}
  for _, pk in ipairs(T.pickups) do
    if not collected[pk.id] then
      E.pickups[#E.pickups + 1] = { id = pk.id, x = pk.x * TS + 8, y = pk.y * TS + 12 }
    end
  end
end

-- Has Bella walked over any sunglasses? onPick is called for each pair.
function E.checkPickups(onPick)
  for i = #E.pickups, 1, -1 do
    local pk = E.pickups[i]
    if math.abs(pk.x - player.x) < 10 and math.abs(pk.y - player.y) < 10 then
      table.remove(E.pickups, i)
      if onPick then onPick(pk) end
    end
  end
end

------------------------------------------------------------------------
-- Drawing (y-sorted)
------------------------------------------------------------------------
local drawList = {}
-- Sort order: further up the screen first.
local function byY(a, b) return a.y < b.y end

-- Draw pickups, people and the tram. Characters are drawn from top to bottom, so nearer
-- ones overlap those behind.
function E.draw(time, camX, camY)
  local n = 0
  -- pickups (always below characters)
  for i = 1, #E.pickups do
    local pk = E.pickups[i]
    local bob = floor(math.sin(time * 3 + i) * 1.5)
    lg.setColor(0.03, 0.02, 0.1, 0.35)
    lg.ellipse("fill", pk.x, pk.y + 2, 5, 1.5)
    lg.setColor(1, 1, 1, 1)
    atlas.draw("shades", pk.x - 5, pk.y - 8 + bob)
    if math.sin(time * 5 + i * 2) > 0.3 then
      atlas.draw((floor(time * 6) % 2 == 0) and "sparkle1" or "sparkle2", pk.x + 2, pk.y - 13 + bob)
    end
  end
  -- collect visible characters
  for i = 1, #E.npcs do
    local c = E.npcs[i]
    if c.x > camX - 20 and c.x < camX + 340 and c.y > camY - 10 and c.y < camY + 260 then
      n = n + 1
      drawList[n] = c
    end
  end
  n = n + 1
  drawList[n] = player
  for i = n + 1, #drawList do drawList[i] = nil end
  table.sort(drawList, byY)

  local tramDrawn = false
  for i = 1, n do
    local c = drawList[i]
    if not tramDrawn and tram.running and c.y > TRAM_Y + 15 then
      atlas.draw("tram", floor(tram.x), TRAM_Y, tram.dir == -1)
      tramDrawn = true
    end
    if c == player then
      drawCharacter("bison", player.x, player.y, player.dir, player.moving, player.anim)
    else
      drawCharacter(c.id, c.x, c.y, c.dir, c.moving, c.anim)
    end
  end
  if not tramDrawn and tram.running then
    atlas.draw("tram", floor(tram.x), TRAM_Y, tram.dir == -1)
  end
end

return E
