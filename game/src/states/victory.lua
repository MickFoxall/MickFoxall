-- You reached #1 in the League Table: the game is complete!
-- Shows a celebration and your stats, then carries on into free play.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")
local game = require("src.game.game")
local mode = require("src.game.mode")
local CB = require("src.game.clientbook")
local B = require("src.game.business")
local R = require("src.game.reviews")

local S = {}
local t = 0
local N = 60
local px, py, pv, pk = {}, {}, {}, {}
local stats = {}

-- Seconds as "6h 23m".
local function hoursText(sec)
  local h = math.floor(sec / 3600)
  local m = math.floor((sec % 3600) / 60)
  return string.format("%dh %02dm", h, m)
end

-- Gather the final statistics and start the falling icons.
function S:enter()
  t = 0
  for i = 1, N do
    px[i] = love.math.random() * 320
    py[i] = -love.math.random() * 240
    pv[i] = 40 + love.math.random() * 70
    pk[i] = (i % 3 == 0) and "shades" or ((i % 3 == 1) and "coin" or "star")
  end
  local G = game.G
  local m = mode.get(G)
  stats = {
    { "Game length", m.name },
    { "Game days to the top", tostring(G.wonDay or G.day) },
    { "Time played", hoursText(G.playTime or 0) },
    { "Clients", tostring(#CB.active(G)) },
    { "Team", tostring(#(G.staff or {}) + 1) .. " (with you)" },
    { "Office", B.office(G).name },
    { "Review rating", string.format("%.1f stars", R.rating(G)) },
    { "Money in the bank", util.money(G.money or 0) },
  }
  audio.play("fanfare")
end

-- A carries on to the next morning. The game does not end.
function S:update(dt)
  t = t + dt
  for i = 1, N do
    py[i] = py[i] + pv[i] * dt
    if py[i] > 250 then py[i] = -10; px[i] = love.math.random() * 320 end
  end
  if t > 1.5 and (input.pressed.a or input.pressed.start) then
    audio.play("select")
    state.switch("daystart")
  end
end

-- Draw the celebration and statistics.
function S:draw()
  love.graphics.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  for i = 1, N do atlas.draw(pk[i], math.floor(px[i]), math.floor(py[i])) end
  ui.panel(30, 10, 260, 206)
  gfx.glowText("NUMBER ONE!", 160, 16, "hero", P.gold, P.coral, "center")
  gfx.text("Buffalo Payroll is the ultimate payroll bureau.", 160, 44, "bold", P.white, "center")
  gfx.text("Top of the league. Faster than a stampede.", 160, 55, "small", P.pink, "center", nil, nil, -0.22)
  local y = 72
  for _, r in ipairs(stats) do
    gfx.text(r[1], 48, y, "body", P.muted)
    gfx.text(r[2], 272, y, "bold", P.text, "right")
    y = y + 12
  end
  gfx.text("The herd thunders on: keep playing to stay on top!", 160, 172, "small", P.lilac, "center", 220)
  ui.icon("shades", 152, 192)
  if t > 1.5 and math.floor(t * 2) % 2 == 0 then
    gfx.text("Press A to carry on", 160, 222, "bold", P.white, "center", nil, "glow")
  end
end

return S
