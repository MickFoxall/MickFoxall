-- Mini-game: SORT THE PAYSLIPS. A payslip lands in the middle; push it
-- LEFT, UP or RIGHT into the right employee's tray before time runs out.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local audio = require("src.audio.audio")
local clients = require("src.data.clients")

local M = {}
M.title = "SORT THE PAYSLIPS"
M.duration = 25
M.goal = 10

local lg = love.graphics
local g = {}

local TRAY_POS = {
  left = { 46, 130 },
  up = { 160, 58 },
  right = { 274, 130 },
}
local DIRS = { "left", "up", "right" }
local COLS = { P.teal, P.coral, P.lilac }

-- Put the next payslip on the desk. From 5 points on, some are smudged and may have the
-- wrong colour, so the player has to read the name.
local function newSlip()
  local i = love.math.random(1, 3)
  g.slip = {
    owner = i,
    num = string.format("No. %04d", love.math.random(1, 9999)),
    amount = util.money(love.math.random(900, 2600)) .. "." .. string.format("%02d", love.math.random(0, 99)),
    smudged = g.score >= 5 and love.math.random() < 0.6,
    stripeCol = nil,
    x = 160, y = 250, tx = 160, ty = 128,
    flying = nil, flyT = 0,
    shake = 0,
  }
  -- once smudged, the stripe colour may lie: read the name!
  if g.slip.smudged then
    g.slip.stripeCol = COLS[love.math.random(1, 3)]
  else
    g.slip.stripeCol = COLS[i]
  end
end

-- Reset the game. params.client decides whose staff names are on the trays.
function M.start(params)
  local c = clients[params.client] or clients.cobble
  g = {
    names = { c.staff[1], c.staff[2], c.staff[3] },
    score = 0,
    misses = 0,
    t = 0,
    penalty = 0,
    pops = {},
  }
  newSlip()
end

-- Payslips sorted so far (the host screen compares this with M.goal).
function M.score() return g.score end

-- One frame: float the pop-up texts, slide the payslip, then check for a direction
-- press.
function M.update(dt, timeLeft)
  g.t = g.t + dt
  local s = g.slip
  -- pops (+1 floaters)
  for i = #g.pops, 1, -1 do
    local p = g.pops[i]
    p.t = p.t - dt
    p.y = p.y - 20 * dt
    if p.t <= 0 then table.remove(g.pops, i) end
  end
  if s.flying then
    s.flyT = s.flyT + dt * 6
    local tp = TRAY_POS[s.flying]
    s.x = util.lerp(s.x, tp[1], math.min(1, s.flyT))
    s.y = util.lerp(s.y, tp[2], math.min(1, s.flyT))
    if s.flyT >= 1 then newSlip() end
    return
  end
  -- slide in
  s.y = util.approach(s.y, s.ty, dt * 600)
  s.shake = math.max(0, s.shake - dt)
  if g.penalty > 0 then g.penalty = g.penalty - dt; return end
  if s.y > s.ty + 2 then return end
  for di, d in ipairs(DIRS) do
    if input.pressed[d] then
      if di == s.owner then
        g.score = g.score + 1
        s.flying, s.flyT = d, 0
        audio.play("paper")
        audio.play("coin", 1 + g.score * 0.03)
        g.pops[#g.pops + 1] = { x = TRAY_POS[d][1], y = TRAY_POS[d][2] - 20, t = 0.6, text = "+1" }
      else
        g.misses = g.misses + 1
        g.penalty = 0.35
        s.shake = 0.35
        audio.play("bad")
        g.pops[#g.pops + 1] = { x = 160, y = 100, t = 0.6, text = "Wrong tray!" }
      end
      break
    end
  end
end

-- Draw tray number i at the position for direction d.
local function drawTray(i, d)
  local p = TRAY_POS[d]
  local x, y = p[1] - 34, p[2] - 18
  ui.panel(x, y, 68, 36, 1, COLS[i])
  ui.setc(COLS[i])
  lg.rectangle("fill", x + 4, y + 4, 60, 3)
  lg.setColor(1, 1, 1, 1)
  gfx.text(g.names[i], p[1], y + 9, "bold", P.text, "center")
  local arrow = (d == "left") and "LEFT" or ((d == "up") and "UP" or "RIGHT")
  gfx.text(arrow, p[1], y + 22, "tiny", COLS[i], "center")
end

-- Draw the desk, trays, payslip and score. The host screen adds the timer bar.
function M.draw(timeLeft)
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  -- desk
  ui.setc(P.navy2)
  lg.rectangle("fill", 0, 170, 320, 70)
  ui.setc(P.border)
  lg.rectangle("fill", 0, 170, 320, 2)
  lg.setColor(1, 1, 1, 1)
  for i, d in ipairs(DIRS) do drawTray(i, d) end

  -- the payslip
  local s = g.slip
  local sx = math.floor(s.x + (s.shake > 0 and math.sin(g.t * 70) * 3 or 0))
  local sy = math.floor(s.y)
  local w, h = 74, 44
  local x0, y0 = sx - w / 2, sy - h / 2
  lg.setColor(0, 0, 0, 0.35)
  lg.rectangle("fill", x0 + 3, y0 + 3, w, h)
  lg.setColor(0.97, 0.95, 1, 1)
  lg.rectangle("fill", x0, y0, w, h)
  local sc = s.stripeCol
  lg.setColor(sc[1], sc[2], sc[3], s.smudged and 0.55 or 1)
  lg.rectangle("fill", x0, y0, w, 8)
  if s.smudged then
    lg.setColor(0.5, 0.45, 0.6, 0.5)
    lg.rectangle("fill", x0 + 10, y0 + 2, 30, 5)
  end
  lg.setColor(0.8, 0.78, 0.88, 1)
  for i = 0, 2 do lg.rectangle("fill", x0 + 6, y0 + 28 + i * 4, 40 - i * 8, 1) end
  lg.setColor(1, 1, 1, 1)
  if not s.flying then
    gfx.text("PAYSLIP", sx - w / 2 + 4, y0 + 1, "tiny", P.ink)
    gfx.text(g.names[s.owner], sx, y0 + 10, "head", P.ink, "center")
    gfx.text(s.num, x0 + 6, y0 + 23, "tiny", P.faint)
    gfx.text(s.amount, x0 + w - 4, y0 + 34, "tiny", P.ink, "right")
  end

  for _, p in ipairs(g.pops) do
    gfx.text(p.text, p.x, p.y, "bold", p.text == "+1" and P.good or P.bad, "center", nil, "outline", 0, math.min(1, p.t * 3))
  end

  -- score
  gfx.text(string.format("Sorted %d / %d", g.score, M.goal), 12, 196, "head", P.white)
  if g.misses > 0 then gfx.text(string.format("Oops: %d", g.misses), 12, 210, "small", P.coral) end
end

return M
