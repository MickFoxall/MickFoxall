-- Title screen: pixel emblem, tagline, festival powder, menu.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local save = require("src.core.save")
local input = require("src.core.input")
local log = require("src.core.log")
local P = require("src.data.palette")
local atlas = require("src.art.atlas")
local logo = require("src.art.logo")
local Menu = require("src.ui.menu")
local audio = require("src.audio.audio")
local game = require("src.game.game")

local S = {}

local VERSION = "v0.6 (how to play)"
local t = 0
local menu
local confirming = false

-- powder particles (flat arrays, no per-frame allocation)
local N = 70
local px, py, pvx, pvy, pc, ps = {}, {}, {}, {}, {}, {}
local COLS = { P.magenta, P.coral, P.lilac, P.pink, P.violet }

-- Give speck of powder number i a new position, speed, colour and size.
local function resetParticle(i, anywhere)
  px[i] = love.math.random() * 320
  py[i] = anywhere and love.math.random() * 240 or 245
  pvx[i] = (love.math.random() - 0.5) * 10
  pvy[i] = -6 - love.math.random() * 18
  pc[i] = COLS[love.math.random(1, #COLS)]
  ps[i] = love.math.random() < 0.25 and 2 or 1
end

local mode = require("src.game.mode")
local buildMenu

-- Delete the old save and start a new game of the chosen length.
local function startNew(modeKey)
  save.delete()
  game.new(modeKey)
  log.info("New game (%s)", tostring(modeKey))
  state.switch("daystart")
end

-- choose the game length
local choosingMode = false
-- Show the Quick / Medium / Long menu.
local function modeMenu()
  confirming = true
  choosingMode = true
  local items = {}
  for _, k in ipairs(mode.ORDER) do
    local m = mode.MODES[k]
    items[#items + 1] = { label = m.name, key = k, action = function() startNew(k) end }
  end
  items[#items + 1] = { label = "Back", action = function() confirming = false; choosingMode = false; buildMenu() end }
  menu = Menu.new(items, { x = 105, y = 158, w = 110, rowH = 12,
    onCancel = function() confirming = false; choosingMode = false; buildMenu() end })
  menu.sel = 2
end

-- Load the save and go to town, or to the morning screen if the day had not started.
local function continueGame()
  local G = save.read()
  if not G then
    log.warn("Continue pressed but no save found")
    modeMenu()
    return
  end
  game.load(G)
  if G.started then state.switch("town") else state.switch("daystart") end
end


-- Ask before replacing an existing save. Starts on "No".
local function confirmMenu()
  confirming = true
  menu = Menu.new({
    { label = "Yes, fresh start", action = function() modeMenu() end },
    { label = "No, keep my bureau", action = function() confirming = false; buildMenu() end },
  }, { x = 90, y = 168, w = 140, onCancel = function() confirming = false; buildMenu() end })
  menu.sel = 2
end

-- Show the main title menu. "Continue" only appears if there is a save.
buildMenu = function()
  local has = save.exists()
  local items = {}
  if has then
    items[#items + 1] = { label = "Continue", action = continueGame }
  end
  items[#items + 1] = { label = "New Game", action = function()
    if has then confirmMenu() else modeMenu() end
  end }
  items[#items + 1] = { label = "Sound", value = function() return save.settings.mute and "Off" or "On" end,
    action = function() audio.toggleMute() end, onLeftRight = function() audio.toggleMute() end }
  items[#items + 1] = { label = "Swap A/B", value = function() return save.settings.swapAB and "On" or "Off" end,
    action = function()
      save.settings.swapAB = not save.settings.swapAB
      input.swapAB = save.settings.swapAB
      save.writeSettings()
    end }
  items[#items + 1] = { label = "Quit", action = function() love.event.quit() end }
  menu = Menu.new(items, { x = 105, y = 162, w = 110, rowH = 12 })
end

-- Reset the screen and start the title music.
function S:enter()
  t = 0
  confirming = false
  choosingMode = false
  for i = 1, N do resetParticle(i, true) end
  buildMenu()
  audio.playMusic("title")
end

-- Drift the powder upwards and run the menu.
function S:update(dt)
  t = t + dt
  for i = 1, N do
    px[i] = px[i] + (pvx[i] + math.sin(t + i) * 4) * dt
    py[i] = py[i] + pvy[i] * dt
    if py[i] < -4 then resetParticle(i, false) end
  end
  menu:update(dt)
end

-- Draw the powder, logo, tagline and menu.
function S:draw()
  local lg = love.graphics
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  -- powder clouds (additive glows)
  local q = atlas.q("glow")
  if q then
    lg.setBlendMode("add")
    local clouds = 6
    for i = 1, clouds do
      local c = COLS[(i % #COLS) + 1]
      local x = 160 + math.sin(t * 0.15 + i * 1.7) * 150
      local y = 120 + math.cos(t * 0.12 + i * 2.3) * 100
      lg.setColor(c[1], c[2], c[3], 0.16)
      lg.draw(atlas.image, q, x, y, 0, 4, 4, 16, 16)
    end
    lg.setBlendMode("alpha")
  end
  for i = 1, N do
    local c = pc[i]
    lg.setColor(c[1], c[2], c[3], 0.85)
    lg.rectangle("fill", math.floor(px[i]), math.floor(py[i]), ps[i], ps[i])
  end
  lg.setColor(1, 1, 1, 1)
  -- emblem
  if logo.image then
    local bob = math.floor(math.sin(t * 1.6) * 1.5)
    lg.draw(logo.image, math.floor((320 - logo.w) / 2), 4 + bob)
  end
  -- tagline (sharp text)
  gfx.text("Refreshingly simple payroll,", 160, 124, "head", P.white, "center", nil, "shadow")
  gfx.text("faster than a stampede.", 162, 137, "head", P.tagPink, "center", nil, "shadow", -0.22)

  menu:draw()

  gfx.text(VERSION, 316, 230, "tiny", P.faint, "right")
  gfx.text("Fonts: Clash Display & Satoshi by Indian Type Foundry · Payroll flavour only, not advice", 4, 230, "tiny", P.faint)
  if choosingMode then
    local it = menu.items[menu.sel]
    local m = it and it.key and mode.MODES[it.key]
    gfx.text(m and m.blurb or "Choose how long your stampede lasts.", 160, 148, "tiny", P.pink, "center")
  elseif confirming then
    gfx.text("Start over? Your saved bureau will be replaced.", 160, 154, "small", P.pink, "center")
  end
end

return S
