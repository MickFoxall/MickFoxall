-- State manager with a short fade between states.
-- A state is a table with optional: enter(params), leave(), update(dt), draw()

local log = require("src.core.log")
local input = require("src.core.input")

local state = {}

local states = {}
state.current = nil
state.name = nil

local fade = 0       -- 0..1 black overlay
local fadeDir = 0    -- 1 = fading out, -1 = fading in
local pending = nil
local FADE_TIME = 0.2

-- Give a screen a name, so other code can switch to it.
function state.register(name, mod)
  states[name] = mod
end

-- Look up a registered screen by name.
function state.get(name)
  return states[name]
end

-- The actual change of screen: leave() the old one, then enter(params) the new one.
-- Button presses are swallowed so one press cannot act on both screens.
local function doSwitch(name, params)
  local nextState = states[name]
  if not nextState then
    log.error("unknown state: " .. tostring(name))
    return
  end
  if state.current and state.current.leave then
    local ok, err = pcall(state.current.leave, state.current)
    if not ok then log.error("leave(" .. tostring(state.name) .. "): " .. tostring(err)) end
  end
  state.current = nextState
  state.name = name
  log.info("state -> %s", name)
  if nextState.enter then
    nextState:enter(params or {})
  end
  input.consume()
end

-- Go to another screen with a fade. params is a table passed to its enter(). Set
-- instant to true to skip the fade.
function state.switch(name, params, instant)
  if instant or not state.current then
    doSwitch(name, params)
    fade, fadeDir, pending = 0, 0, nil
    return
  end
  if pending then return end -- already switching
  pending = { name = name, params = params }
  fadeDir = 1
end

-- Is a change of screen in progress?
function state.isFading()
  return fadeDir ~= 0
end

-- Move the fade along (switching screens at full black), then update the current
-- screen. Buttons are blocked during the fade.
function state.update(dt)
  if fadeDir == 1 then
    fade = fade + dt / FADE_TIME
    if fade >= 1 then
      fade = 1
      local p = pending
      pending = nil
      fadeDir = -1
      doSwitch(p.name, p.params)
    end
  elseif fadeDir == -1 then
    fade = fade - dt / FADE_TIME
    if fade <= 0 then fade, fadeDir = 0, 0 end
  end
  input.blocked = (fadeDir ~= 0)
  if state.current and state.current.update then
    state.current:update(dt)
  end
end

-- Draw the current screen.
function state.draw()
  if state.current and state.current.draw then
    state.current:draw()
  end
end

-- Draw the dark fade over the whole window.
function state.drawFade()
  if fade > 0 then
    love.graphics.setColor(0.027, 0.024, 0.102, fade)
    love.graphics.rectangle("fill", 0, 0, love.graphics.getDimensions())
    love.graphics.setColor(1, 1, 1, 1)
  end
end

return state
