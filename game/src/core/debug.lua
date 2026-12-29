-- Debug overlay (toggle with Select): FPS, memory, renderer, input, last error.
-- Also draws a red error banner for a few seconds after any error.

local log = require("src.core.log")
local gfx = require("src.core.gfx")
local input = require("src.core.input")
local util = require("src.core.util")

local debug = {}
debug.visible = false

local lines = {}
local timer = 0
local renderer = "?"
local font = nil

-- Note the graphics renderer (shown on the overlay, handy for handheld problems).
function debug.init()
  local ok, name, version, vendor, device = pcall(love.graphics.getRendererInfo)
  if ok then renderer = tostring(name) .. " " .. tostring(version) .. " / " .. tostring(device) end
  log.info("Renderer: %s", renderer)
end

-- Rebuild the eight text lines of the overlay.
local function refresh(stateName)
  local stats = love.graphics.getStats()
  local w, h = love.graphics.getDimensions()
  lines[1] = string.format("FPS %d   frame %.1f ms", love.timer.getFPS(), love.timer.getAverageDelta() * 1000)
  lines[2] = string.format("Lua mem %.1f MB   textures %.1f MB", collectgarbage("count") / 1024, (stats.texturememory or 0) / 1048576)
  lines[3] = string.format("draws %d   images %d   canvases %d", stats.drawcalls or 0, stats.images or 0, stats.canvases or 0)
  lines[4] = string.format("state %s   screen %dx%d   scale x%s", tostring(stateName), w, h, tostring(gfx.scale))
  lines[5] = "input " .. input.lastSource .. "   pads: " .. input.describeJoysticks()
  lines[6] = "GPU " .. renderer
  lines[7] = "OS " .. love.system.getOS() .. "   save: " .. love.filesystem.getSaveDirectory()
  local e = log.lastError
  lines[8] = e and ("Last error: " .. e) or "Last error: none"
end

local pendingState = nil
-- Ask for fresh numbers twice a second, so the overlay itself costs very little.
function debug.update(dt, stateName)
  if not debug.visible then return end
  timer = timer - dt
  if timer <= 0 then
    timer = 0.5
    pendingState = stateName -- refreshed in draw, after the frame's draw calls
  end
end

-- Show or hide the overlay.
function debug.toggle(stateName)
  debug.visible = not debug.visible
  timer = 0
  if debug.visible then refresh(stateName) end
end

-- Draw the overlay (if on), and the red banner (always) for 6 seconds after an error.
-- Works in real screen pixels, not the 320x240 canvas.
function debug.draw()
  local lg = love.graphics
  local sw, sh = lg.getDimensions()
  font = gfx.font("small")
  lg.setFont(font)
  local lh = font:getHeight()
  if debug.visible and pendingState then
    refresh(pendingState)
    pendingState = nil
  end
  if debug.visible then
    local pad = 6
    local w = math.min(sw - 8, 720)
    local textW = w - pad * 2
    -- error line may wrap
    local _, wrapped = font:getWrap(lines[8] or "", textW)
    local n = 7 + #wrapped
    local recent = log.recent()
    local showRecent = math.min(4, #recent)
    local h = (n + showRecent + 1) * lh + pad * 2
    lg.setColor(0.03, 0.02, 0.1, 0.85)
    lg.rectangle("fill", 4, 4, w, h)
    lg.setColor(0.78, 0.22, 0.79, 1)
    lg.rectangle("line", 4, 4, w, h)
    local y = 4 + pad
    for i = 1, 7 do
      lg.setColor(i == 1 and 0.17 or 0.92, i == 1 and 0.77 or 0.9, i == 1 and 0.71 or 0.97, 1)
      lg.print(lines[i] or "", 4 + pad, y)
      y = y + lh
    end
    lg.setColor(log.lastError and 1 or 0.6, log.lastError and 0.45 or 0.6, log.lastError and 0.5 or 0.7, 1)
    for _, l in ipairs(wrapped) do lg.print(l, 4 + pad, y); y = y + lh end
    lg.setColor(0.65, 0.63, 0.78, 1)
    lg.print("Recent log:", 4 + pad, y); y = y + lh
    for i = #recent - showRecent + 1, #recent do
      local l = recent[i]
      if #l > 110 then l = util.usub(l, 100) .. "..." end
      lg.print(l, 4 + pad, y)
      y = y + lh
    end
  end
  -- error banner (always, for 6 seconds)
  if log.lastError and love.timer.getTime() - log.lastErrorTime < 6 then
    local msg = "Oops! A glitch in the herd (logged). Press Select for details."
    local bw = font:getWidth(msg) + 16
    local bx = math.floor((sw - bw) / 2)
    local by = sh - lh - 14
    lg.setColor(0.6, 0.1, 0.2, 0.92)
    lg.rectangle("fill", bx, by, bw, lh + 8)
    lg.setColor(1, 1, 1, 1)
    lg.print(msg, bx + 8, by + 4)
  end
  lg.setColor(1, 1, 1, 1)
end

return debug
