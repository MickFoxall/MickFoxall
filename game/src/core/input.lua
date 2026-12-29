-- THE single input module. Everything in the game asks this module about
--   up down left right a b x y l r start select
-- Sources: gamepad (first), keyboard (PC), touch overlay (Android).
-- To change controls, edit the tables below and nothing else.

local input = {}

input.BUTTONS = { "up", "down", "left", "right", "a", "b", "x", "y", "l", "r", "start", "select" }

-- Keyboard (PC). Arrows/WASD move; Z=A, X=B, C=X, V=Y, Q/E shoulders, Enter=Start, Tab=Select
local KEYS = {
  up = { "up", "w" },
  down = { "down", "s" },
  left = { "left", "a" },
  right = { "right", "d" },
  a = { "z", "j", "space" },
  b = { "x", "k", "lshift", "backspace" },
  x = { "c", "u" },
  y = { "v", "i" },
  l = { "q", "pageup" },
  r = { "e", "pagedown" },
  start = { "return", "escape", "p" }, -- Android "back" arrives as escape
  select = { "tab", "f1" },
}

-- SDL gamepad names
local PAD = {
  up = "dpup", down = "dpdown", left = "dpleft", right = "dpright",
  a = "a", b = "b", x = "x", y = "y",
  l = "leftshoulder", r = "rightshoulder",
  start = "start", select = "back",
}
local PAD_SWAPPED = {
  up = "dpup", down = "dpdown", left = "dpleft", right = "dpright",
  a = "b", b = "a", x = "y", y = "x",
  l = "leftshoulder", r = "rightshoulder",
  start = "start", select = "back",
}

-- Fallback for joysticks SDL doesn't recognise as gamepads (common XInput order)
local RAW_BUTTON = { a = 1, b = 2, x = 3, y = 4, l = 5, r = 6, select = 7, start = 8 }

local REPEAT_DELAY, REPEAT_RATE = 0.36, 0.085
local STICK_DEAD = 0.5

input.down = {}
input.pressed = {}
input.released = {}
input.rep = {}           -- pressed, plus auto-repeat while held (menus)
input.rawPressed = {}    -- pressed even when input is blocked (debug toggle)
input.blocked = false
input.swapAB = false
input.lastSource = "keyboard"
input.joysticks = {}
input.touch = nil        -- touch overlay module (set in main)
input.virtual = {}       -- buttons held by the automated test script

local prev, held = {}, {}
for _, b in ipairs(input.BUTTONS) do
  input.down[b], input.pressed[b], input.released[b], input.rep[b], input.rawPressed[b] = false, false, false, false, false
  prev[b], held[b] = false, 0
end

local unpack = unpack or table.unpack

-- Per-device safety state. Android tablets can report "joysticks" that are
-- really sensors, styluses or keyboard covers, with axes stuck at full tilt.
-- A stick axis is only trusted once it has been seen resting near the centre,
-- and a device only counts as "in use" once it has done something real.
local jinfo = setmetatable({}, { __mode = "k" })
local CENTRE = 0.25
local IGNORE_NAMES = { "accelerometer", "sensor", "gyro", "touchpad", "stylus", "pen" }

-- The safety record for a controller, created the first time it is seen. Devices with
-- names like "accelerometer" are ignored.
local function infoFor(j)
  local r = jinfo[j]
  if not r then
    local name = ""
    pcall(function() name = string.lower(j:getName() or "") end)
    local ignore = false
    for _, w in ipairs(IGNORE_NAMES) do
      if string.find(name, w, 1, true) then ignore = true end
    end
    r = { centred = {}, used = false, ignore = ignore }
    jinfo[j] = r
  end
  return r
end

-- returns the axis value only if this axis has ever rested at the centre
local function safeAxis(r, key, v)
  if v == nil or v ~= v then return 0 end
  if v > -CENTRE and v < CENTRE then r.centred[key] = true end
  if r.centred[key] then return v end
  return 0
end

-- Rebuild the list of controllers worth listening to.
function input.refreshJoysticks()
  input.joysticks = {}
  local ok, list = pcall(love.joystick.getJoysticks)
  if not ok or not list then return end
  for _, j in ipairs(list) do
    local r = infoFor(j)
    if not r.ignore then input.joysticks[#input.joysticks + 1] = j end
  end
end

-- a controller is connected (it may not have been touched yet)
function input.hasGamepad()
  return #input.joysticks > 0
end

-- a controller has actually been used (pressed a button / moved a stick)
function input.padInUse()
  for i = 1, #input.joysticks do
    local r = jinfo[input.joysticks[i]]
    if r and r.used then return true end
  end
  return false
end

-- called from love.gamepadpressed / love.joystickpressed
function input.markUsed(j)
  if j then infoFor(j).used = true end
end

-- One-line summary of every controller, for the log and debug overlay.
function input.describeJoysticks()
  local parts = {}
  local ok, list = pcall(love.joystick.getJoysticks)
  if not ok or not list then return "none" end
  for _, j in ipairs(list) do
    local r = infoFor(j)
    local okN, name = pcall(j.getName, j)
    local gp = false
    pcall(function() gp = j:isGamepad() end)
    local ax = {}
    pcall(function()
      for a = 1, math.min(j:getAxisCount(), 4) do ax[#ax + 1] = string.format("%.1f", j:getAxis(a)) end
    end)
    parts[#parts + 1] = string.format("%s [%s%s] axes %s", okN and tostring(name) or "?",
      gp and "gamepad" or "raw", r.ignore and ", ignored" or (r.used and ", in use" or ""),
      #ax > 0 and table.concat(ax, " ") or "-")
  end
  if #parts == 0 then return "none" end
  return table.concat(parts, "; ")
end

-- Is any keyboard key for button b held down?
local function keyDown(b)
  local list = KEYS[b]
  return list and love.keyboard.isDown(unpack(list)) or false
end

-- Is button b held on any controller? The D-pad, left stick and raw joystick hats and
-- axes all count as directions.
local function padDown(b)
  local map = input.swapAB and PAD_SWAPPED or PAD
  for i = 1, #input.joysticks do
    local j = input.joysticks[i]
    if j:isConnected() then
      local r = infoFor(j)
      if j:isGamepad() then
        if j:isGamepadDown(map[b]) then r.used = true; return true end
        if b == "left" or b == "right" then
          local v = safeAxis(r, "gx", j:getGamepadAxis("leftx"))
          if b == "left" and v < -STICK_DEAD then r.used = true; return true end
          if b == "right" and v > STICK_DEAD then r.used = true; return true end
        elseif b == "up" or b == "down" then
          local v = safeAxis(r, "gy", j:getGamepadAxis("lefty"))
          if b == "up" and v < -STICK_DEAD then r.used = true; return true end
          if b == "down" and v > STICK_DEAD then r.used = true; return true end
        end
      else
        -- raw joystick fallback: hat 1 and buttons 1..8
        if b == "up" or b == "down" or b == "left" or b == "right" then
          if j:getHatCount() > 0 then
            local h = j:getHat(1)
            if h == "c" then r.centred.hat = true end
            if r.centred.hat then
              if b == "up" and (h == "u" or h == "lu" or h == "ru") then return true end
              if b == "down" and (h == "d" or h == "ld" or h == "rd") then return true end
              if b == "left" and (h == "l" or h == "lu" or h == "ld") then return true end
              if b == "right" and (h == "r" or h == "ru" or h == "rd") then return true end
            end
          end
          if j:getAxisCount() >= 2 then
            local ax = safeAxis(r, 1, j:getAxis(1))
            local ay = safeAxis(r, 2, j:getAxis(2))
            if b == "left" and ax < -STICK_DEAD then return true end
            if b == "right" and ax > STICK_DEAD then return true end
            if b == "up" and ay < -STICK_DEAD then return true end
            if b == "down" and ay > STICK_DEAD then return true end
          end
        else
          local idx = RAW_BUTTON[b]
          if input.swapAB then
            if b == "a" then idx = 2 elseif b == "b" then idx = 1
            elseif b == "x" then idx = 4 elseif b == "y" then idx = 3 end
          end
          if idx and idx <= j:getButtonCount() and j:isDown(idx) then return true end
        end
      end
    end
  end
  return false
end

-- Once per frame: combine keyboard, controller, touch and test-script input into the
-- tables the game reads: down (held now), pressed (went down this frame), released, and
-- rep (pressed plus auto-repeat, for menus).
function input.update(dt)
  for i = 1, #input.BUTTONS do
    local b = input.BUTTONS[i]
    local k = keyDown(b)
    local p = (not k) and padDown(b) or false
    local t = (not k and not p) and input.touch and input.touch.isDown(b) or false
    local d = k or p or t or (input.virtual[b] == true)

    if d and not prev[b] then
      if k then input.lastSource = "keyboard"
      elseif p then input.lastSource = "gamepad"
      else input.lastSource = "touch" end
    end

    local pr = d and not prev[b]
    input.down[b] = d
    input.rawPressed[b] = pr
    input.pressed[b] = pr
    input.released[b] = (not d) and prev[b]

    local r = pr
    if d then
      local h0 = held[b]
      local h1 = h0 + dt
      held[b] = h1
      if h1 > REPEAT_DELAY then
        local n0 = math.floor((h0 - REPEAT_DELAY) / REPEAT_RATE)
        local n1 = math.floor((h1 - REPEAT_DELAY) / REPEAT_RATE)
        if h0 <= REPEAT_DELAY or n1 > n0 then r = true end
      end
    else
      held[b] = 0
    end
    input.rep[b] = r
    prev[b] = d
  end

  if input.blocked then
    for i = 1, #input.BUTTONS do
      local b = input.BUTTONS[i]
      input.pressed[b] = false
      input.rep[b] = false
      input.released[b] = false
    end
  end
end

-- Movement vector (-1..1) from the D-pad
function input.axis()
  local x, y = 0, 0
  if input.down.left then x = x - 1 end
  if input.down.right then x = x + 1 end
  if input.down.up then y = y - 1 end
  if input.down.down then y = y + 1 end
  return x, y
end

-- Swallow current presses (e.g. after a state change)
function input.consume()
  for i = 1, #input.BUTTONS do
    local b = input.BUTTONS[i]
    input.pressed[b] = false
    input.rep[b] = false
  end
end

return input
