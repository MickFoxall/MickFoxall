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

function input.refreshJoysticks()
  input.joysticks = {}
  local ok, list = pcall(love.joystick.getJoysticks)
  if not ok or not list then return end
  for _, j in ipairs(list) do
    input.joysticks[#input.joysticks + 1] = j
  end
end

function input.hasGamepad()
  return #input.joysticks > 0
end

function input.describeJoysticks()
  local parts = {}
  for _, j in ipairs(input.joysticks) do
    local ok, name = pcall(j.getName, j)
    local gp = false
    pcall(function() gp = j:isGamepad() end)
    parts[#parts + 1] = (ok and name or "?") .. (gp and " [gamepad]" or " [raw]")
  end
  if #parts == 0 then return "none" end
  return table.concat(parts, ", ")
end

local function keyDown(b)
  local list = KEYS[b]
  return list and love.keyboard.isDown(unpack(list)) or false
end

local function padDown(b)
  local map = input.swapAB and PAD_SWAPPED or PAD
  for i = 1, #input.joysticks do
    local j = input.joysticks[i]
    if j:isConnected() then
      if j:isGamepad() then
        if j:isGamepadDown(map[b]) then return true end
        if b == "left" and j:getGamepadAxis("leftx") < -STICK_DEAD then return true end
        if b == "right" and j:getGamepadAxis("leftx") > STICK_DEAD then return true end
        if b == "up" and j:getGamepadAxis("lefty") < -STICK_DEAD then return true end
        if b == "down" and j:getGamepadAxis("lefty") > STICK_DEAD then return true end
      else
        -- raw joystick fallback: hat 1 and buttons 1..8
        if b == "up" or b == "down" or b == "left" or b == "right" then
          if j:getHatCount() > 0 then
            local h = j:getHat(1)
            if b == "up" and (h == "u" or h == "lu" or h == "ru") then return true end
            if b == "down" and (h == "d" or h == "ld" or h == "rd") then return true end
            if b == "left" and (h == "l" or h == "lu" or h == "ld") then return true end
            if b == "right" and (h == "r" or h == "ru" or h == "rd") then return true end
          end
          if j:getAxisCount() >= 2 then
            local ax, ay = j:getAxis(1), j:getAxis(2)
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
