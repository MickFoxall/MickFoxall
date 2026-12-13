-- Morning briefing: date, weather, and today's inbox of tasks (by channel).

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local cal = require("src.game.calendar")
local game = require("src.game.game")
local util = require("src.core.util")
local clients = require("src.data.clients")
local audio = require("src.audio.audio")

local S = {}
local t = 0
local info
local lines = {}

local CHANNEL_ICON = { phone = "bubble", email = "payslip", app = "gremlinMini" }
local CHANNEL_NAME = { phone = "Phone", email = "Email", app = "App" }
local CHANNEL_COL = { phone = P.teal, email = P.lilac, app = P.coral }

local FORECAST = {
  rain = "Forecast: proper Manchester rain. Brolly at the ready.",
  drizzle = "Forecast: drizzle. Classic.",
  clear = "Forecast: sunshine! Shades on (as always).",
}

function S:enter()
  t = 0
  local G = game.G
  info = cal.info(G.day)
  lines = {}
  for _, task in ipairs(G.tasks) do
    lines[#lines + 1] = {
      task = task,
      head = string.format("%s  ·  %s  ·  by %s", task.title, clients[task.client].short, util.clockString(task.deadline)),
    }
  end
  audio.playMusic("town")
end

function S:update(dt)
  t = t + dt
  if t > 0.4 and (input.pressed.a or input.pressed.start) then
    audio.play("go")
    game.G.started = true
    state.switch("town")
  end
end

function S:draw()
  local lg = love.graphics
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  local G = game.G
  -- header
  ui.panel(10, 8, 300, 46)
  gfx.glowText(info.weekday:upper(), 20, 12, "title", P.white, P.magenta)
  gfx.text(string.format("%d %s  ·  Tax week %d  ·  %s", info.date, info.month, info.taxWeek, info.season), 20, 31, "body", P.pink)
  gfx.text(FORECAST[G.weather] or "", 20, 42, "small", P.muted)
  local wicon = (G.weather == "clear") and "sun" or ((G.weather == "rain") and "rainCloud" or "cloud")
  ui.icon(wicon, 290, 16)
  if info.event then
    gfx.text(info.event, 300, 31, "smallb", P.teal, "right")
  end
  if info.payday then
    gfx.glowText("PAY DAY!", 300, 40, "bold", P.gold, P.coral, "right")
  end

  -- inbox
  ui.panel(10, 62, 300, 146)
  gfx.text("TODAY'S INBOX", 20, 66, "smallb", P.lilac)
  gfx.text(string.format("Stampede Rating %d   ·   %s banked   ·   %s to invoice", G.rep, util.money(G.money), util.money(G.invoice)), 300, 66, "tiny", P.muted, "right")
  local y = 80
  for i, l in ipairs(lines) do
    local task = l.task
    local c = CHANNEL_COL[task.channel] or P.violet
    ui.setc(c)
    lg.rectangle("fill", 18, y, 3, 28)
    lg.setColor(1, 1, 1, 1)
    gfx.text(CHANNEL_NAME[task.channel] or "", 26, y, "tiny", c)
    gfx.text(l.head, 26, y + 6, "bold", P.text)
    gfx.text(task.brief, 26, y + 15, "small", P.muted, "left", 278)
    y = y + 32
    if i >= 4 then break end
  end
  if #lines == 0 then gfx.text("Nothing yet... suspicious.", 160, 120, "body", P.muted, "center") end

  -- prompt
  if math.floor(t * 2) % 2 == 0 or t < 0.4 then
    gfx.text("Press A to stampede into work", 160, 216, "bold", P.white, "center", nil, "glow")
  end
end

return S
