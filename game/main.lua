-- Buffalo Payroll: Stampede Season
-- "Refreshingly simple payroll, faster than a stampede."
--
-- Entry point. Errors inside the game are caught, logged to log.txt in the save
-- folder, shown on screen, and the game keeps running wherever possible.

local log = require("src.core.log")
local util = require("src.core.util")

local gfx, input, state, save, debugOverlay, touch, audio

local errorWindow = {}   -- timestamps of recent errors (for recovery)

local function recordError(where, err)
  local msg = tostring(where) .. ": " .. tostring(err)
  log.error(msg)
  local now = love.timer.getTime()
  errorWindow[#errorWindow + 1] = now
  while errorWindow[1] and now - errorWindow[1] > 3 do table.remove(errorWindow, 1) end
  -- repeated errors: bail to the safe error screen rather than spamming
  if #errorWindow >= 6 and state and state.name ~= "error" then
    errorWindow = {}
    pcall(state.switch, "error", { message = msg }, true)
  end
end

local function traceback(err)
  return debug.traceback(tostring(err), 2)
end

local function safe(where, fn, ...)
  local ok, err = xpcall(fn, traceback, ...)
  if not ok then recordError(where, err) end
  return ok
end

function love.load(args)
  log.init()
  gfx = require("src.core.gfx")
  input = require("src.core.input")
  state = require("src.core.state")
  save = require("src.core.save")
  debugOverlay = require("src.core.debug")
  touch = require("src.ui.touch")
  audio = require("src.audio.audio")

  local major, minor, rev = love.getVersion()
  log.info("LOVE %d.%d.%d on %s", major, minor, rev, love.system.getOS())

  -- small screens (handhelds): go fullscreen
  pcall(function()
    local dw, dh = love.window.getDesktopDimensions()
    log.info("Desktop %dx%d", dw, dh)
    if love.system.getOS() ~= "Android" and dw <= 800 and dh <= 600 then
      love.window.setMode(dw, dh, { fullscreen = true, resizable = false, vsync = 1 })
    end
  end)

  save.loadSettings()
  input.swapAB = save.settings.swapAB
  input.touch = touch
  input.refreshJoysticks()
  log.info("Joysticks: %s", input.describeJoysticks())

  gfx.init()
  touch.layout()
  debugOverlay.init()
  audio.applyVolume()

  state.register("loading", require("src.states.loading"))
  state.register("title", require("src.states.title"))
  state.register("daystart", require("src.states.daystart"))
  state.register("town", require("src.states.town"))
  state.register("battle", require("src.states.battle"))
  state.register("minigame", require("src.states.minigame"))
  state.register("dayend", require("src.states.dayend"))
  state.register("victory", require("src.states.victory"))
  state.register("error", require("src.states.errorstate"))

  -- automated test hook (only when BP_AUTOTEST is set; never on devices)
  local auto = os.getenv and os.getenv("BP_AUTOTEST")
  if auto and auto ~= "" then
    local ok, at = pcall(require, "tools.autotest")
    if ok then at.start(auto) else log.warn("autotest unavailable: %s", tostring(at)) end
  end

  state.switch("loading", {}, true)
end

function love.update(dt)
  if dt > 1 / 20 then dt = 1 / 20 end -- avoid huge steps after a hitch
  safe("input", function()
    touch.update(dt)
    input.update(dt)
  end)
  if input.rawPressed.select then debugOverlay.toggle(state.name) end
  safe("update:" .. tostring(state.name), state.update, dt)
  -- real play time (shown on the victory screen)
  local G = require("src.game.game").G
  local sn = state.name
  if G and sn ~= "title" and sn ~= "loading" and sn ~= "error" then G.playTime = (G.playTime or 0) + dt end
  safe("audio", audio.update, dt)
  debugOverlay.update(dt, state.name)
end

function love.draw()
  gfx.beginFrame()
  local ok = safe("draw:" .. tostring(state.name), state.draw)
  if not ok then
    gfx.clearText()
    love.graphics.reset()
    love.graphics.setCanvas(gfx.canvas)
  end
  gfx.endCanvas()
  safe("text", gfx.flushText)
  state.drawFade()
  safe("touch", touch.draw)
  safe("debug", debugOverlay.draw)
end

function love.resize(w, h)
  gfx.resize(w, h)
  touch.layout()
end

function love.joystickadded(j)
  input.refreshJoysticks()
  log.info("Joystick connected: %s", input.describeJoysticks())
end

function love.gamepadpressed(j) input.markUsed(j) end
function love.joystickpressed(j) input.markUsed(j) end

function love.joystickremoved(j)
  input.refreshJoysticks()
  log.info("Joystick removed: %s", input.describeJoysticks())
end

function love.keypressed(key)
  if key == "f2" then
    touch.forced = not touch.forced
  end
end

-- Save when the app goes to the background (Android may close it without warning)
function love.focus(f)
  if not f then
    local town = state and state.get and state.get("town")
    if town and state.name == "town" and town.autosave then
      safe("focus-save", town.autosave, town)
    end
  end
end

function love.quit()
  local town = state and state.get and state.get("town")
  if town and state.name == "town" and town.autosave then
    safe("quit-save", town.autosave, town)
  end
  log.info("Quit")
  return false
end

------------------------------------------------------------------------
-- Last-resort error screen (if something fails outside the safe wrappers)
------------------------------------------------------------------------
function love.errorhandler(msg)
  msg = tostring(msg)
  local trace = debug.traceback("Error: " .. msg, 3):gsub("\n[^\n]+$", "")
  pcall(function() log.error("FATAL " .. trace) end)

  if not love.window or not love.graphics or not love.event then return end
  if not love.graphics.isCreated() or not love.window.isOpen() then
    local ok = pcall(love.window.setMode, 640, 480)
    if not ok then return end
  end
  pcall(love.graphics.reset)
  pcall(love.graphics.setCanvas)
  pcall(love.graphics.origin)
  if love.audio then pcall(love.audio.stop) end
  local font = love.graphics.newFont(14)
  local text = "Buffalo Payroll hit a snag and has to stop.\n\n" .. trace ..
      "\n\nThis was saved to log.txt in the save folder.\nPress Start, Escape or tap to quit."
  text = text:gsub("\t", "  ")

  return function()
    love.event.pump()
    for e, a in love.event.poll() do
      if e == "quit" then return 1 end
      if e == "keypressed" and (a == "escape" or a == "return") then return 1 end
      if e == "gamepadpressed" or e == "touchpressed" or e == "mousepressed" then return 1 end
    end
    love.graphics.origin()
    love.graphics.clear(0.06, 0.05, 0.13)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(font)
    love.graphics.printf(text, 20, 20, love.graphics.getWidth() - 40)
    love.graphics.present()
    if love.timer then love.timer.sleep(0.1) end
  end
end
