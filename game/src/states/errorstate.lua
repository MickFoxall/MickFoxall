-- Safe screen shown when the same error keeps repeating.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local log = require("src.core.log")
local P = require("src.data.palette")
local ui = require("src.ui.ui")

local S = {}
local msg = ""
local t = 0

-- p.message is the error to show.
function S:enter(p)
  msg = tostring(p.message or log.lastError or "Unknown error")
  if #msg > 600 then msg = require("src.core.util").usub(msg, 500) end
  t = 0
end

-- After a second, A returns to the title screen.
function S:update(dt)
  t = t + dt
  if t > 1 and input.pressed.a then
    state.switch("title")
  end
end

-- Draw the message in plain words, with the technical detail below it.
function S:draw()
  love.graphics.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  ui.panel(10, 10, 300, 220, 1, P.coral)
  gfx.text("Something went wrong", 160, 16, "title", P.coral, "center")
  gfx.text("The herd hit a snag. Your last save is safe. This error is in log.txt (Select shows details).", 160, 36, "small", P.text, "center", 280)
  gfx.text(msg, 18, 60, "tiny", P.muted, "left", 284)
  gfx.text("Press A to return to the title screen", 160, 216, "bold", P.white, "center")
end

return S
