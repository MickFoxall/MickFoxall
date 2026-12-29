-- Hosts any mini-game module: how-to screen, 3-2-1 countdown, timer, result.
-- A mini-game module provides: title, duration, goal, start(params),
-- update(dt, timeLeft), draw(timeLeft), score(). Its how-to page is in src/data/guides.lua

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local log = require("src.core.log")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local audio = require("src.audio.audio")
local guide = require("src.ui.guide")

local S = {}
local GAMES = {
  payslip_sort = "src.minigames.payslip_sort",
}

local mg, params, gameId
local phase = "count"
local t = 0
local timeLeft = 0
local lastCount = 4
local success = false

-- p.game is the mini-game's key in GAMES above; p.taskId and p.client come from the
-- town.
function S:enter(p)
  params = p
  gameId = GAMES[p.game] and p.game or "payslip_sort"
  mg = require(GAMES[gameId])
  mg.start(p)
  phase = "count"
  t = 0
  timeLeft = mg.duration
  lastCount = 4
  guide.reset()
  guide.open(gameId) -- the countdown waits until this is closed
  audio.playMusic("battle")
end

-- One frame. phase goes "count" (3-2-1), "play", "result", then "leaving" (back to
-- town).
function S:update(dt)
  if guide.isOpen() then guide.update(dt); return end
  if input.pressed.start and (phase == "count" or phase == "play") then
    audio.play("select")
    guide.open(gameId, { paused = true })
    return
  end
  t = t + dt
  if phase == "count" then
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

-- The mini-game draws itself, then the timer, countdown and result go on top.
function S:draw()
  mg.draw(timeLeft)
  local lg = love.graphics
  -- timer bar (top)
  local frac = timeLeft / mg.duration
  ui.bar(10, 8, 300, 5, frac, frac < 0.3 and P.coral or P.teal)
  gfx.text(string.format("%.1fs", math.max(0, timeLeft)), 310, 15, "smallb", frac < 0.3 and P.coral or P.white, "right")

  if guide.isOpen() then guide.draw(); return end
  if phase ~= "play" then gfx.layer() end
  if phase == "count" then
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
