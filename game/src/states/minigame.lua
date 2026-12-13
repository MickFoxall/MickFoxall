-- Hosts any mini-game module: how-to card, 3-2-1 countdown, timer, result.
-- A mini-game module provides: title, howto, duration, goal, start(params),
-- update(dt, timeLeft), draw(timeLeft), score()

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local log = require("src.core.log")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local audio = require("src.audio.audio")

local S = {}
local GAMES = {
  payslip_sort = "src.minigames.payslip_sort",
}

local mg, params
local phase = "howto"
local t = 0
local timeLeft = 0
local lastCount = 4
local success = false

function S:enter(p)
  params = p
  local path = GAMES[p.game] or GAMES.payslip_sort
  mg = require(path)
  mg.start(p)
  phase = "howto"
  t = 0
  timeLeft = mg.duration
  lastCount = 4
  audio.playMusic("battle")
end

function S:update(dt)
  t = t + dt
  if phase == "howto" then
    if t > 0.4 and input.pressed.a then
      phase = "count"
      t = 0
    end
  elseif phase == "count" then
    local c = 3 - math.floor(t)
    if c ~= lastCount and c >= 1 then
      lastCount = c
      audio.play("tick")
    end
    if t >= 3 then
      phase = "play"
      t = 0
      audio.play("go")
    end
  elseif phase == "play" then
    timeLeft = timeLeft - dt
    mg.update(dt, timeLeft)
    if mg.score() >= mg.goal then
      success = true
      phase = "result"
      t = 0
      audio.play("fanfare")
    elseif timeLeft <= 0 then
      timeLeft = 0
      success = false
      phase = "result"
      t = 0
      audio.play("bad")
    end
  elseif phase == "result" then
    if t > 0.8 and (input.pressed.a or input.pressed.start) then
      phase = "leaving"
      log.info("minigame %s: score %d/%d", tostring(params.game), mg.score(), mg.goal)
      state.switch("town", { from = "minigame", success = success, taskId = params.taskId })
    end
  end
end

function S:draw()
  mg.draw(timeLeft)
  local lg = love.graphics
  -- timer bar (top)
  local frac = timeLeft / mg.duration
  ui.bar(10, 8, 300, 5, frac, frac < 0.3 and P.coral or P.teal)
  gfx.text(string.format("%.1fs", math.max(0, timeLeft)), 310, 15, "smallb", frac < 0.3 and P.coral or P.white, "right")

  if phase ~= "play" then gfx.layer() end
  if phase == "howto" then
    ui.dim(0.7)
    ui.panel(30, 50, 260, 120)
    gfx.glowText(mg.title, 160, 58, "title", P.white, P.magenta, "center")
    gfx.text(mg.howto, 160, 84, "body", P.text, "center", 230)
    gfx.text(string.format("Goal: %d in %d seconds", mg.goal, mg.duration), 160, 136, "bold", P.gold, "center")
    if math.floor(t * 2) % 2 == 0 then gfx.text("Press A to start", 160, 152, "bold", P.pink, "center") end
  elseif phase == "count" then
    ui.dim(0.4)
    local c = 3 - math.floor(t)
    local label = (c >= 1) and tostring(c) or "STAMPEDE!"
    gfx.glowText(label, 160, 100, "hero", P.white, P.magenta, "center")
  elseif phase == "result" or phase == "leaving" then
    ui.dim(0.6)
    ui.panel(50, 70, 220, 90)
    if success then
      gfx.glowText("SORTED!", 160, 80, "hero", P.gold, P.coral, "center")
      gfx.text("Accurate, on time, every time.", 160, 112, "body", P.text, "center")
    else
      gfx.glowText("TIME'S UP!", 160, 80, "hero", P.coral, P.magenta, "center")
      gfx.text("So close! Try again before the deadline.", 160, 112, "body", P.text, "center")
    end
    gfx.text(string.format("Score %d / %d", mg.score(), mg.goal), 160, 128, "bold", P.pink, "center")
    if t > 0.8 then gfx.text("Press A", 160, 144, "small", P.muted, "center") end
  end
end

return S
