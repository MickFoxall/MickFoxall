-- Buffalo Payroll: Stampede Season
-- "Refreshingly simple payroll, faster than a stampede."
--
-- Entry point. Errors inside the game are caught, logged to log.txt in the save
-- folder, shown on screen, and the game keeps running wherever possible.
--
-- New to the code? Read START-HERE.md first, then docs/HOW-IT-WORKS.md.

local log = require("src.core.log")
local util = require("src.core.util")

local gfx, input, state, save, debugOverlay, touch, audio

local errorWindow = {}   -- timestamps of recent errors (for recovery)

-- Log an error and remember when it happened. Six errors within 3 seconds means
-- something is failing every frame, so switch to the safe error screen instead of
-- repeating it.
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

-- Error handler for xpcall: turns an error into a message plus the list of calls that
-- led to it.
local function traceback(err)
  return debug.traceback(tostring(err), 2)
end

-- Run fn(...) like a TRY/CATCH: an error is logged and false is returned, instead of
-- the game closing. Every per-frame step below goes through this.
local function safe(where, fn, ...)
  local ok, err = xpcall(fn, traceback, ...)
  if not ok then recordError(where, err) end
  return ok
end

-- Runs once at startup: load the core modules, set up the screen, controls and
-- settings, register every screen by name, then show the loading screen.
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

-- Runs every frame. dt is the seconds since the last frame (about 0.016 at 60 FPS), so
-- movement and timers multiply by dt to run at the same speed on any device.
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

-- Runs every frame after love.update. The order matters: the scene goes on the small
-- 320x240 canvas, the canvas is scaled up, then sharp text, the fade, touch buttons and
-- debug overlay go on top.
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

-- The window or device orientation changed: recalculate the scale and the touch
-- buttons.
function love.resize(w, h)
  gfx.resize(w, h)
  touch.layout()
end

-- A controller was plugged in or switched on.
function love.joystickadded(j)
  input.refreshJoysticks()
  log.info("Joystick connected: %s", input.describeJoysticks())
end

-- Any real button press proves the controller is genuine (see "Per-device safety state"
-- in input.lua).
function love.gamepadpressed(j) input.markUsed(j) end
-- The same, for controllers that SDL does not recognise as gamepads.
function love.joystickpressed(j) input.markUsed(j) end

-- A controller was unplugged or switched off.
function love.joystickremoved(j)
  input.refreshJoysticks()
  log.info("Joystick removed: %s", input.describeJoysticks())
end

-- Developer shortcut: F2 shows the touch buttons on a PC, with the mouse as the finger.
-- All other keys are read in input.lua.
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

-- The window is closing: save if the player is in town. Returning false lets the game
-- close.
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
-- LÖVE calls this when an error escapes the wrappers above. It returns a function that
-- LÖVE then runs repeatedly in place of the game, to draw the message and wait for a
-- key.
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
