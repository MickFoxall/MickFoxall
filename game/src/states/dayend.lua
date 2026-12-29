-- End of day summary. Friday is pay day: invoices are collected (the "harvest").
-- The game autosaves here.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local game = require("src.game.game")
local audio = require("src.audio.audio")

local S = {}
local sum
local t = 0
local coins = {}

local QUIPS_GOOD = {
  "Accurate, on time, every time. Stampede-tastic!",
  "Not a single query left grazing. Herd work pays off!",
  "Faster than a stampede, smoother than a barm cake.",
}
local QUIPS_MEH = {
  "A few strays today. Tomorrow we round them up!",
  "Even the best herds have off days. Shades on, chin up.",
}

-- Close the day. game.endDay does all the sums and saves; this screen only shows the
-- summary table it returns.
function S:enter()
  t = 0
  sum = game.endDay(game.G)
  sum.quip = util.pick(sum.perfect and QUIPS_GOOD or QUIPS_MEH)
  coins = {}
  if sum.payday then
    for i = 1, 40 do
      coins[i] = { x = love.math.random() * 320, y = -love.math.random() * 240, v = 60 + love.math.random() * 80 }
    end
    audio.play("fanfare")
  else
    audio.play("good")
  end
  audio.stopMusic()
end

-- Let the coins fall, then A goes to the next morning (or the victory screen, once).
function S:update(dt)
  t = t + dt
  for _, c in ipairs(coins) do
    c.y = c.y + c.v * dt
    if c.y > 250 then c.y = -10; c.x = love.math.random() * 320 end
  end
  if t > 0.8 and (input.pressed.a or input.pressed.start) then
    audio.play("select")
    state.switch(sum.champion and "victory" or "daystart")
  end
end

-- Draw one "label ... value" line.
local function row(label, value, y, col)
  gfx.text(label, 50, y, "body", P.muted)
  gfx.text(value, 270, y, "bold", col or P.text, "right")
end

-- Draw the summary. Lines only appear when they apply, so y moves down as they are
-- added.
function S:draw()
  local lg = love.graphics
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  for _, c in ipairs(coins) do atlas.draw("coin", math.floor(c.x), math.floor(c.y)) end

  ui.panel(36, 14, 248, 196)
  if sum.payday then
    gfx.glowText("PAY DAY!", 160, 20, "hero", P.gold, P.coral, "center")
    gfx.text("Every employee paid. The herd thunders on!", 160, 48, "small", P.pink, "center")
  else
    gfx.glowText("DAY DONE", 160, 20, "hero", P.white, P.magenta, "center")
    gfx.text(sum.info.weekday .. " " .. sum.info.date .. " " .. sum.info.month, 160, 48, "small", P.pink, "center")
  end

  local y = 66
  row("Tasks completed", tostring(sum.done), y, P.good); y = y + 11
  row("Deadlines missed", tostring(sum.missed), y, sum.missed > 0 and P.bad or P.text); y = y + 11
  row("Calls, emails & app queries answered", tostring(sum.calls), y); y = y + 11
  row("Fees added to invoice", util.money(sum.fees), y, P.gold); y = y + 11
  row("Stampede Rating", (sum.rep >= 0 and "+" or "") .. tostring(sum.rep), y, sum.rep >= 0 and P.teal or P.bad); y = y + 11
  if sum.staffLines and #sum.staffLines > 0 then
    local done = 0
    for _, l in ipairs(sum.staffLines) do done = done + (tonumber(l:match(": (%d+) done")) or 0) end
    row("Your team's work (" .. done .. " tasks)", "+" .. util.money(sum.staffFees or 0), y, P.teal); y = y + 11
  end
  if sum.payday then
    if (sum.costs or 0) > 0 then
      row("Wages & rent", "-" .. util.money(sum.costs), y, P.coral); y = y + 11
    end
    if sum.overdraft then
      row("Overdraft! The bank manager frowns", "-1 rating", y, P.bad); y = y + 11
    end
    row("Invoices + weekly retainers", util.money(sum.paid + (sum.retainer or 0)), y, P.gold); y = y + 11
  end
  if (sum.over or 0) > 0 then
    row("Overstretched! Too many clients", string.format("-%d rating", math.min(4, 2 * sum.over)), y, P.bad); y = y + 11
  end
  if sum.lead then
    row("Word of mouth: new lead!", "Leads " .. tostring(sum.leads), y, P.lilac); y = y + 11
  end
  if sum.rank then
    local mv = sum.moved or 0
    local txt = string.format("#%d of %d", sum.rank, sum.total or 0)
    if mv > 0 then txt = txt .. string.format("  (up %d)", mv)
    elseif mv < 0 then txt = txt .. string.format("  (down %d)", -mv) end
    row("League table", txt, y, mv > 0 and P.good or (mv < 0 and P.coral or P.hotPink)); y = y + 11
  end
  if y < 172 then gfx.text(sum.quip, 160, y + 6, "bold", P.white, "center", 220) end
  gfx.text(sum.saved and "Autosaved" or "Could not save (see log)", 160, 196, "tiny", sum.saved and P.teal or P.bad, "center")
  if t > 0.8 and math.floor(t * 2) % 2 == 0 then
    gfx.text("Press A for the next day", 160, 220, "bold", P.white, "center", nil, "glow")
  end
end

return S
