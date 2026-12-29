-- Loading screen: generates art and audio in small steps so nothing freezes.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local log = require("src.core.log")
local P = require("src.data.palette")

local S = {}

local steps
local stepI = 1
local job = nil
local label = ""
local t = 0
local failed = {}

-- Everything to prepare, in order. A step is either { once = fn }, run in one go, or {
-- start = fn, finish = fn }, a long job done in slices.
local function stepList()
  local list = {
    { label = "Painting the town", once = function() require("src.art.atlas").build() end },
    { label = "Polishing the logo", once = function() require("src.art.logo").build() end },
    { label = "Laying the cobbles", once = function()
      require("src.world.map").build()
      require("src.world.sky").init()
    end },
  }
  for _, j in ipairs(require("src.audio.audio").jobs()) do list[#list + 1] = j end
  return list
end

-- Start from the first step.
function S:enter()
  steps = stepList()
  stepI, job, t = 1, nil, 0
  label = steps[1].label
end

-- Do some loading work for about "budget" seconds, so the screen keeps moving. A failed
-- step is logged and skipped, so the game can still start.
local function runStep(budget)
  local s = steps[stepI]
  if not s then return true end
  label = s.label
  if s.once then
    local t0 = love.timer.getTime()
    local ok, err = pcall(s.once)
    if not ok then
      log.error("loading '" .. s.label .. "': " .. tostring(err))
      failed[#failed + 1] = s.label
    else
      log.info("%s (%.0f ms)", s.label, (love.timer.getTime() - t0) * 1000)
    end
    stepI = stepI + 1
    return false
  end
  -- chunked job
  if not job then
    local ok, j = pcall(s.start)
    if not ok then
      log.error("loading '" .. s.label .. "': " .. tostring(j))
      stepI = stepI + 1
      return false
    end
    job = j
    job.t0 = love.timer.getTime()
  end
  local t0 = love.timer.getTime()
  while love.timer.getTime() - t0 < budget do
    local ok, done = pcall(job.step, job, 4000)
    if not ok then
      log.error("loading '" .. s.label .. "': " .. tostring(done))
      job = nil
      stepI = stepI + 1
      return false
    end
    if done then
      local fok, ferr = pcall(s.finish, job)
      if not fok then log.error("finish '" .. s.label .. "': " .. tostring(ferr)) end
      log.info("%s (%.0f ms)", s.label, (love.timer.getTime() - job.t0) * 1000)
      job = nil
      stepI = stepI + 1
      return false
    end
  end
  return false
end

-- One slice of work per frame, then on to the title screen.
function S:update(dt)
  t = t + dt
  if stepI > #steps then
    state.switch("title")
    return
  end
  runStep(0.012)
end

-- How far along we are, from 0 to 1.
function S:progress()
  local n = #steps
  local done = stepI - 1
  local frac = 0
  if job and job.progress then frac = job:progress() end
  return math.min(1, (done + frac) / n)
end

-- Draw the progress bar and drifting dots.
function S:draw()
  local lg = love.graphics
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  -- powder dots
  for i = 1, 24 do
    local x = (i * 53 + t * 12 * (i % 3 + 1)) % 330 - 5
    local y = (i * 37 - t * 20 * ((i % 4) + 1)) % 250 - 5
    local c = (i % 3 == 0) and P.magenta or ((i % 3 == 1) and P.coral or P.lilac)
    lg.setColor(c[1], c[2], c[3], 0.6)
    lg.rectangle("fill", math.floor(x), math.floor(y), 2, 2)
  end
  local p = self:progress()
  local bx, by, bw, bh = 70, 140, 180, 6
  lg.setColor(P.navy[1], P.navy[2], P.navy[3], 1)
  lg.rectangle("fill", bx - 2, by - 2, bw + 4, bh + 4)
  lg.setColor(P.violet[1], P.violet[2], P.violet[3], 1)
  lg.rectangle("line", bx - 2, by - 2, bw + 4, bh + 4)
  lg.setColor(P.magenta[1], P.magenta[2], P.magenta[3], 1)
  lg.rectangle("fill", bx, by, math.floor(bw * p), bh)
  lg.setColor(1, 1, 1, 1)
  gfx.glowText("BUFFALO PAYROLL", 160, 92, "title", P.white, P.magenta, "center")
  gfx.text(label .. "...", 160, 154, "small", P.muted, "center")
  gfx.text("Rounding up the herd", 160, 114, "body", P.pink, "center")
end

return S
