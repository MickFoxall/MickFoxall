-- Builds ONE texture atlas (512x512) at startup with every tile and sprite,
-- all drawn in code. Exposes quads by name and a small draw helper.

local painter = require("src.art.painter")
local A = require("src.art.pixelart")
local creatures = require("src.art.creatures")
local people = require("src.data.people")
local clients = require("src.data.clients")
local log = require("src.core.log")

local atlas = {}
atlas.quads = {}
atlas.sizes = {}
atlas.image = nil

local SIZE = 512
local lg = love.graphics

-- shelf packer state
local cx, cy, shelfH = 0, 0, 0
local p -- painter

-- Reserve a w x h space in the texture, run fn to paint it, and remember it by name.
-- Spaces are filled left to right in rows, like books on shelves.
local function add(name, w, h, fn)
  if cx + w + 1 > SIZE then
    cx = 0
    cy = cy + shelfH + 1
    shelfH = 0
  end
  if cy + h > SIZE then
    log.error("atlas full, cannot add " .. name)
    return
  end
  p:setOrigin(cx, cy, w, h)
  fn(p, w, h)
  atlas.quads[name] = lg.newQuad(cx, cy, w, h, SIZE, SIZE)
  atlas.sizes[name] = { w, h }
  cx = cx + w + 1
  if h > shelfH then shelfH = h end
end

-- Width and height of a piece of ASCII art.
local function asciiSize(rows)
  local w = 0
  for i = 1, #rows do if #rows[i] > w then w = #rows[i] end end
  return w, #rows
end

-- Add a sprite from ASCII art. remap swaps letters for other colours.
local function addAscii(name, rows, remap)
  local w, h = asciiSize(rows)
  add(name, w, h, function(pp) pp:ascii(0, 0, rows, false, remap) end)
end

------------------------------------------------------------------------
-- Terrain tiles (16x16, opaque)
------------------------------------------------------------------------
-- Grass with random flecks. The variant changes the pattern.
local function grass(pp, variant)
  pp:rect(0, 0, 16, 16, "#2f5a4a")
  pp.rng = require("src.core.util").rng(101 + variant * 7)
  pp:speckle(0, 0, 16, 16, "#3a6a56", 0.18)
  pp:speckle(0, 0, 16, 16, "#26493c", 0.12)
  for _ = 1, 3 do
    local x, y = pp.rng:int(1, 14), pp.rng:int(2, 14)
    pp:px(x, y, "#4f8a70"); pp:px(x, y - 1, "#4f8a70")
  end
end

-- Paving slabs.
local function pave(pp, variant)
  pp:rect(0, 0, 16, 16, "#4d4768")
  for i = 0, 15 do
    pp:px(i, 0, "#3b3654"); pp:px(0, i, "#3b3654")
    pp:px(i, 8, "#3b3654")
    if i < 8 then
      pp:px((variant % 2 == 0) and 8 or 4, i, "#3b3654")
    else
      pp:px((variant % 2 == 0) and 4 or 12, i, "#3b3654")
    end
  end
  for i = 1, 6 do pp:px(i, 1, "#5c5679"); pp:px(i, 9, "#5c5679") end
  pp.rng = require("src.core.util").rng(55 + variant)
  pp:speckle(0, 0, 16, 16, "#433e5e", 0.08)
end

-- Cobbled road.
local function cobbles(pp, seed)
  pp:rect(0, 0, 16, 16, "#262238")
  local r = require("src.core.util").rng(seed)
  local cols = { "#3d3858", "#45405f", "#4a4566", "#403b5c" }
  for row = 0, 3 do
    local y = row * 4
    local off = (row % 2) * 2
    for x = -off, 15, 4 do
      local c = cols[r:int(1, #cols)]
      pp:rect(x, y, 3, 3, c)
      pp:px(x, y, "#57527a")
    end
  end
end

-- Canal water with neon reflections. There are two frames.
local function water(pp, frame)
  pp:rect(0, 0, 16, 16, "#1f3a6a")
  for y = 1, 15, 4 do
    local off = (frame * 3 + y) % 16
    for i = 0, 3 do pp:px((off + i) % 16, y, "#2f5a9a") end
    pp:px((off + 9) % 16, y + 2, "#4f7ac0")
  end
  pp:px((frame * 5 + 3) % 16, 6, "#c637c9")
  pp:px((frame * 7 + 11) % 16, 12, "#e28bf0")
end

-- Brick wall in the given colours.
local function brick(pp, base, dark, light, mortar)
  pp:rect(0, 0, 16, 16, mortar)
  local r = require("src.core.util").rng(77)
  for row = 0, 3 do
    local y = row * 4
    local off = (row % 2) * 4
    for x = -off, 15, 8 do
      local c = (r:next() < 0.3) and dark or base
      pp:rect(x, y, 7, 3, c)
      pp:hline(x, x + 6, y, light)
    end
  end
end

-- Brick for shops and houses.
local function redBrick(pp) brick(pp, "#8a3b3b", "#7a3236", "#a85049", "#4a2a3a") end
-- Darker brick for the mills.
local function millBrick(pp) brick(pp, "#6e2c30", "#5e2630", "#86403e", "#3a2033") end

-- A wall tile with a window, lit or dark, in the shop or mill style.
local function window(pp, lit, millStyle)
  if millStyle then millBrick(pp) else redBrick(pp) end
  local x0, y0, w, h = 4, 2, 8, 11
  if millStyle then x0, y0, w, h = 4, 1, 8, 14 end
  pp:rect(x0 - 1, y0 - 1, w + 2, h + 2, "#2a2540")
  local glass = lit and "#ffd27a" or "#22204a"
  pp:rect(x0, y0, w, h, glass)
  if millStyle then
    pp:px(x0, y0, "#2a2540"); pp:px(x0 + w - 1, y0, "#2a2540")
  end
  local bar = lit and "#e8a84a" or "#2a2540"
  pp:vline(x0 + w / 2, y0, y0 + h - 1, bar)
  pp:hline(x0, x0 + w - 1, y0 + math.floor(h / 2), bar)
  if not lit then
    pp:px(x0 + 1, y0 + 1, "#4a4a8a"); pp:px(x0 + 2, y0 + 1, "#4a4a8a"); pp:px(x0 + 1, y0 + 2, "#4a4a8a")
  else
    pp:px(x0 + 1, y0 + 1, "#fff2c0")
  end
  pp:hline(x0 - 1, x0 + w, y0 + h + 1, "#bfb6d6")
end

-- A wall tile with a door. neon is the colour of the strip above it.
local function door(pp, neon)
  redBrick(pp)
  pp:rect(3, 2, 10, 14, "#1a1730")
  pp:rect(4, 3, 8, 13, "#3a2a48")
  pp:rect(5, 4, 6, 4, "#ffd27a")
  pp:vline(8, 4, 7, "#e8a84a")
  pp:rect(4, 2, 8, 1, neon)
  pp:px(10, 11, "#f5c04a")
  pp:rect(2, 15, 12, 1, "#6a6488")
end

-- Roof tiles. part is "top", "eave" or nil.
local function roof(pp, part)
  pp:rect(0, 0, 16, 16, "#2c2a44")
  for y = 2, 15, 4 do
    pp:hline(0, 15, y, "#3c3a5c")
    local off = ((y / 2) % 2 == 0) and 0 or 4
    for x = off, 15, 8 do pp:px(x, y + 1, "#1e1c33"); pp:px(x, y + 2, "#1e1c33") end
  end
  if part == "top" then
    pp:rect(0, 0, 16, 2, "#4a4868")
    pp:hline(0, 15, 2, "#1e1c33")
  elseif part == "eave" then
    pp:rect(0, 13, 16, 3, "#16142a")
    pp:hline(0, 15, 12, "#4a4868")
  end
end

-- Top edge of a mill.
local function millTop(pp)
  millBrick(pp)
  pp:rect(0, 0, 16, 5, "#3a2033")
  pp:hline(0, 15, 0, "#5a3a4a")
  pp:hline(0, 15, 5, "#1a0f1a")
end

-- A mill chimney (top = true for the very top piece).
local function chimney(pp, top)
  millBrick(pp)
  pp:rect(0, 0, 16, 16, "#3a2033")
  pp:rect(5, 0, 6, 16, "#8a3b3b")
  pp:vline(5, 0, 15, "#a85049")
  pp:vline(10, 0, 15, "#5e2630")
  for y = 1, 15, 3 do pp:hline(5, 10, y, "#6e2c30") end
  if top then
    pp:rect(4, 0, 8, 3, "#1a0f1a")
    pp:hline(4, 11, 3, "#c637c9")
  end
end

-- The hedge around the town.
local function hedge(pp)
  pp:rect(0, 0, 16, 16, "#2f5a4a")
  pp:rect(0, 3, 16, 13, "#1f4a3a")
  for x = 1, 15, 4 do pp:ellipse(x + 1, 4, 3, 3, "#1f4a3a") end
  pp.rng = require("src.core.util").rng(9)
  pp:speckle(0, 2, 16, 12, "#2f6a52", 0.2)
  pp:speckle(0, 6, 16, 10, "#173a2e", 0.15)
  pp:hline(0, 15, 15, "#122a22")
end

-- Striped boards around the building site.
local function hoarding(pp)
  pp:rect(0, 0, 16, 16, "#1b1640")
  for i = -16, 16, 6 do
    for t = 0, 2 do pp:line(i + t, 15, i + t + 15, 0, 0.5, "#c637c9") end
  end
  pp:rect(0, 0, 16, 2, "#362f5c")
  pp:rect(0, 14, 16, 2, "#362f5c")
  pp:vline(0, 0, 15, "#0a0818")
end

------------------------------------------------------------------------
-- Props (transparent background)
------------------------------------------------------------------------
-- A soft shadow under an object.
local function shadow(pp, cx, cy, rx, ry)
  pp:ellipse(cx, cy, rx, ry, { 0.04, 0.03, 0.1, 0.45 })
end

-- Bottom half of a tree.
local function treeTrunk(pp)
  shadow(pp, 8, 14, 7, 2.2)
  pp:rect(6, 0, 4, 14, "#5a3a3a")
  pp:vline(6, 0, 13, "#7a5050")
  pp:vline(9, 0, 13, "#3a2428")
  pp:px(5, 13, "#5a3a3a"); pp:px(10, 13, "#5a3a3a")
  -- canopy lower lobes
  pp:ellipse(8, 0, 8, 5, "#2c6a50")
  pp:ellipse(8, -1, 7, 4, "#3f8a66")
end

-- Top half of a tree.
local function treeTop(pp)
  pp:ellipse(8, 9, 8, 7.5, "#2c6a50")
  pp:ellipse(7, 7, 6.5, 6, "#3f8a66")
  pp:ellipse(5, 5, 3, 2.5, "#5aa67e")
  pp.rng = require("src.core.util").rng(31)
  pp:speckle(1, 2, 14, 14, "#f0b3e6", 0.05, true)
  pp:speckle(1, 2, 14, 14, "#245840", 0.12, true)
  pp:outline("#0f2a20")
end

-- Bottom half of a street lamp.
local function lampBase(pp)
  shadow(pp, 8, 15, 4, 1.4)
  pp:rect(7, 0, 2, 15, "#1a1730")
  pp:px(7, 0, "#4a4566")
  pp:rect(6, 13, 4, 2, "#1a1730")
end

-- Top half of a street lamp.
local function lampTop(pp)
  pp:rect(7, 6, 2, 10, "#1a1730")
  pp:rect(5, 3, 6, 4, "#1a1730")
  pp:rect(6, 4, 4, 2, "#ffe08a")
  pp:hline(4, 11, 2, "#1a1730")
  pp:px(7, 1, "#1a1730"); pp:px(8, 1, "#1a1730")
end

-- A park bench.
local function bench(pp)
  shadow(pp, 8, 13, 8, 2)
  pp:rect(1, 6, 14, 2, "#6b4a3a")
  pp:rect(1, 9, 14, 2, "#7a5444")
  pp:hline(1, 14, 6, "#8a6454")
  pp:rect(2, 11, 1, 3, "#1a1730"); pp:rect(13, 11, 1, 3, "#1a1730")
  pp:rect(2, 4, 1, 3, "#1a1730"); pp:rect(13, 4, 1, 3, "#1a1730")
end

-- A red postbox.
local function postbox(pp)
  shadow(pp, 8, 15, 5, 1.5)
  pp:rect(4, 3, 8, 12, "#d6405a")
  pp:ellipse(8, 3, 4, 2.5, "#d6405a")
  pp:hline(4, 11, 3, "#b03048")
  pp:rect(5, 6, 6, 1, "#1a0f1a")
  pp:vline(4, 3, 14, "#e86a7e")
  pp:rect(4, 14, 8, 1, "#1a0f1a")
  pp:outline("#0a0818")
end

-- A litter bin.
local function bin(pp)
  shadow(pp, 8, 15, 4, 1.4)
  pp:rect(5, 6, 6, 9, "#3b3654")
  pp:rect(4, 5, 8, 2, "#4d4768")
  pp:vline(6, 7, 14, "#4d4768")
  pp:outline("#0a0818")
end

-- Dark backing board for a neon sign.
local function signBoard(pp, w, h)
  pp:rect(0, 0, w, h, "#0a0818")
  pp:rect(1, 1, w - 2, h - 2, "#1b1640")
end

------------------------------------------------------------------------
-- Characters
------------------------------------------------------------------------
-- Copy a character's rows with the bottom two (the legs) replaced, for walking.
local function withLegs(base, legs)
  local rows = {}
  for i = 1, #base do rows[i] = base[i] end
  local n = #base
  rows[n - 1] = legs[1]
  rows[n] = legs[2]
  return rows
end

-- Add the nine pictures of a character: three directions, each with one standing and
-- two walking poses.
local function addCharacter(prefix, down, up, side, dA, dB, uA, uB, sA, sB, remap)
  addAscii(prefix .. "_down_0", down, remap)
  addAscii(prefix .. "_down_1", withLegs(down, dA), remap)
  addAscii(prefix .. "_down_2", withLegs(down, dB), remap)
  addAscii(prefix .. "_up_0", up, remap)
  addAscii(prefix .. "_up_1", withLegs(up, uA), remap)
  addAscii(prefix .. "_up_2", withLegs(up, uB), remap)
  addAscii(prefix .. "_side_0", side, remap)
  addAscii(prefix .. "_side_1", withLegs(side, sA), remap)
  addAscii(prefix .. "_side_2", withLegs(side, sB), remap)
end

------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------
-- Paint everything into one 512x512 texture. One texture is much faster to draw from
-- than many small ones.
function atlas.build()
  local id = love.image.newImageData(SIZE, SIZE)
  p = painter.new(id, 4242)
  cx, cy, shelfH = 0, 0, 0

  -- terrain
  for v = 1, 3 do add("grass" .. v, 16, 16, function(pp) grass(pp, v) end) end
  add("flowers", 16, 16, function(pp)
    grass(pp, 9)
    local cols = { "m", "c", "P", "w", "L" }
    local r = require("src.core.util").rng(3)
    for _ = 1, 6 do
      local x, y = r:int(1, 14), r:int(1, 14)
      local c = cols[r:int(1, #cols)]
      pp:px(x, y, c); pp:px(x - 1, y, c); pp:px(x + 1, y, c); pp:px(x, y - 1, c); pp:px(x, y + 1, c)
      pp:px(x, y, "g")
    end
  end)
  add("pave1", 16, 16, function(pp) pave(pp, 0) end)
  add("pave2", 16, 16, function(pp) pave(pp, 1) end)
  add("paveKerb", 16, 16, function(pp)
    pave(pp, 0)
    pp:rect(0, 13, 16, 2, "#6a6488")
    pp:hline(0, 15, 15, "#1e1b30")
  end)
  add("paveKerbTop", 16, 16, function(pp)
    pave(pp, 1)
    pp:hline(0, 15, 0, "#1e1b30")
    pp:rect(0, 1, 16, 2, "#6a6488")
  end)
  add("plaza", 16, 16, function(pp)
    pp:rect(0, 0, 16, 16, "#433d63")
    for y = 0, 15, 4 do for x = (y % 8 == 0) and 0 or 4, 15, 8 do pp:rect(x, y, 4, 4, "#4d4770") end end
    pp:px(0, 0, "#5c5679")
  end)
  add("road1", 16, 16, function(pp) cobbles(pp, 11) end)
  add("road2", 16, 16, function(pp) cobbles(pp, 23) end)
  add("rail", 16, 16, function(pp)
    cobbles(pp, 37)
    pp:hline(0, 15, 4, "#a8a6c8"); pp:hline(0, 15, 5, "#1a1730")
    pp:hline(0, 15, 11, "#a8a6c8"); pp:hline(0, 15, 12, "#1a1730")
  end)
  for f = 0, 1 do
    add("water" .. f, 16, 16, function(pp) water(pp, f) end)
    add("waterTop" .. f, 16, 16, function(pp)
      water(pp, f)
      pp:rect(0, 0, 16, 3, "#6a6488"); pp:hline(0, 15, 3, "#141228")
    end)
    add("waterBot" .. f, 16, 16, function(pp)
      water(pp, f)
      pp:hline(0, 15, 12, "#141228"); pp:rect(0, 13, 16, 3, "#6a6488")
    end)
  end
  add("bridge", 16, 16, function(pp)
    pp:rect(0, 0, 16, 16, "#5a5478")
    for y = 0, 15, 5 do pp:hline(0, 15, y, "#4a4466") end
  end)
  add("bridgeL", 16, 16, function(pp)
    pp:rect(0, 0, 16, 16, "#5a5478")
    for y = 0, 15, 5 do pp:hline(0, 15, y, "#4a4466") end
    pp:rect(0, 0, 4, 16, "#8a3b3b"); pp:vline(0, 0, 15, "#a85049"); pp:vline(3, 0, 15, "#5e2630")
  end)
  add("bridgeR", 16, 16, function(pp)
    pp:rect(0, 0, 16, 16, "#5a5478")
    for y = 0, 15, 5 do pp:hline(0, 15, y, "#4a4466") end
    pp:rect(12, 0, 4, 16, "#8a3b3b"); pp:vline(15, 0, 15, "#5e2630"); pp:vline(12, 0, 15, "#a85049")
  end)
  add("brick", 16, 16, redBrick)
  add("millBrick", 16, 16, millBrick)
  add("window", 16, 16, function(pp) window(pp, false, false) end)
  add("windowLit", 16, 16, function(pp) window(pp, true, false) end)
  add("millWindow", 16, 16, function(pp) window(pp, false, true) end)
  add("millWindowLit", 16, 16, function(pp) window(pp, true, true) end)
  add("roofTop", 16, 16, function(pp) roof(pp, "top") end)
  add("roofEave", 16, 16, function(pp) roof(pp, "eave") end)
  add("roof", 16, 16, function(pp) roof(pp, nil) end)
  add("millTop", 16, 16, millTop)
  add("chimney", 16, 16, function(pp) chimney(pp, false) end)
  add("chimneyTop", 16, 16, function(pp) chimney(pp, true) end)
  add("hedge", 16, 16, hedge)
  add("hoarding", 16, 16, hoarding)

  -- doors in each client's neon colour, plus HQ and houses
  local doorCols = { hq = "#f05cc8", house = "#8f7de8" }
  for _, k in ipairs(clients.order) do doorCols[k] = clients[k].neon end
  for k, c in pairs(doorCols) do
    add("door_" .. k, 16, 16, function(pp) door(pp, c) end)
  end

  -- props
  add("treeTrunk", 16, 16, treeTrunk)
  add("treeTop", 16, 16, treeTop)
  add("lampBase", 16, 16, lampBase)
  add("lampTop", 16, 16, lampTop)
  add("bench", 16, 16, bench)
  add("postbox", 16, 16, postbox)
  add("bin", 16, 16, bin)
  add("signBoard", 20, 12, function(pp, w, h) signBoard(pp, w, h) end)
  add("signBoardWide", 30, 12, function(pp, w, h) signBoard(pp, w, h) end)

  -- neon sign icons, white so they can be tinted
  addAscii("signCup", A.signCup, { X = "#ffffff" })
  addAscii("signGear", A.signGear, { X = "#ffffff" })
  addAscii("signBlocks", A.signBlocks, { X = "#ffffff" })
  addAscii("signCocktail", A.signCocktail, { X = "#ffffff" })
  addAscii("signShades", A.signShades, { X = "#f05cc8", Y = "#2a1747" })

  -- tram (48x16, facing right)
  add("tram", 48, 16, function(pp)
    pp:rect(1, 2, 46, 12, "#2cc4b5")
    pp:rect(1, 2, 46, 2, "#d8d4ea")
    pp:rect(1, 10, 46, 2, "#c637c9")
    pp:rect(1, 12, 46, 2, "#1d8f86")
    for x = 4, 38, 7 do pp:rect(x, 5, 5, 4, "#22204a"); pp:px(x, 5, "#5a5aa0") end
    pp:rect(43, 4, 4, 6, "#22204a")
    pp:px(46, 11, "#ffe08a"); pp:px(46, 12, "#ffe08a")
    pp:rect(20, 0, 8, 2, "#1a1730")
    pp:outline("#0a0818")
  end)

  -- characters
  addCharacter("bison", A.bisonDown, A.bisonUp, A.bisonSide,
    A.bisonDownLegsA, A.bisonDownLegsB, A.bisonUpLegsA, A.bisonUpLegsB, A.bisonSideLegsA, A.bisonSideLegsB)
  for _, person in ipairs(people) do
    addCharacter(person.id, A.npcDown, A.npcUp, A.npcSide,
      A.npcDownLegsA, A.npcDownLegsB, A.npcUpLegsA, A.npcUpLegsB, A.npcSideLegsA, A.npcSideLegsB, person.look)
  end

  -- icons
  for _, n in ipairs({ "heart", "heartEmpty", "star", "coin", "shades", "sun", "cloud", "rainCloud",
    "payslip", "bubble", "gremlinMini", "arrow", "sparkle1", "sparkle2", "tick" }) do
    addAscii(n, A[n])
  end

  -- particles & fx
  add("drop", 1, 4, function(pp)
    pp:px(0, 0, { 0.62, 0.71, 1, 0.25 }); pp:px(0, 1, { 0.62, 0.71, 1, 0.5 })
    pp:px(0, 2, { 0.75, 0.82, 1, 0.75 }); pp:px(0, 3, { 0.85, 0.9, 1, 0.9 })
  end)
  add("splash", 3, 2, function(pp)
    pp:px(0, 0, { 0.8, 0.85, 1, 0.6 }); pp:px(2, 0, { 0.8, 0.85, 1, 0.6 }); pp:px(1, 1, { 0.8, 0.85, 1, 0.5 })
  end)
  add("pixel", 2, 2, function(pp) pp:rect(0, 0, 2, 2, "#ffffff") end)
  add("glow", 32, 32, function(pp)
    for y = 0, 31 do
      for x = 0, 31 do
        local dx, dy = (x + 0.5 - 16) / 16, (y + 0.5 - 16) / 16
        local d = math.sqrt(dx * dx + dy * dy)
        local a = math.max(0, 1 - d)
        a = a * a
        if a > 0.01 then pp:px(x, y, { 1, 1, 1, a }) end
      end
    end
  end)
  add("gradient", 32, 1, function(pp)
    -- lilac -> violet
    for x = 0, 31 do
      local t = x / 31
      pp:px(x, 0, { (226 + (143 - 226) * t) / 255, (139 + (125 - 139) * t) / 255, (240 + (232 - 240) * t) / 255, 1 })
    end
  end)

  -- big battle sprites
  add("gremlin", 40, 40, function(pp) creatures.gremlin(pp) end)
  add("bisonBack", 48, 40, function(pp) creatures.bisonBack(pp) end)

  atlas.imageData = id
  atlas.image = lg.newImage(id)
  atlas.image:setFilter("nearest", "nearest")
  log.info("atlas built, used up to y=%d of %d", cy + shelfH, SIZE)
end

-- Draw a named sprite. flip mirrors horizontally around the sprite's own width.
local defaultQuad
function atlas.draw(name, x, y, flip, sx, sy, r)
  local q = atlas.quads[name]
  if not q then
    q = atlas.quads.pixel
    if not q then return end
  end
  sx, sy = sx or 1, sy or 1
  if flip then
    local w = atlas.sizes[name] and atlas.sizes[name][1] or 0
    lg.draw(atlas.image, q, x + w * sx, y, r or 0, -sx, sy)
  else
    lg.draw(atlas.image, q, x, y, r or 0, sx, sy)
  end
end

-- The Quad (rectangle within the texture) for a sprite name.
function atlas.q(name) return atlas.quads[name] end
-- Width and height of a sprite.
function atlas.size(name)
  local s = atlas.sizes[name]
  if s then return s[1], s[2] end
  return 0, 0
end

return atlas
