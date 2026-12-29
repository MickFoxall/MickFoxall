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
local CB = require("src.game.clientbook")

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

-- Prepare the date and the inbox lines once, so drawing is cheap.
function S:enter()
  t = 0
  local G = game.G
  info = cal.info(G.day)
  lines = {}
  for _, task in ipairs(G.tasks) do
    lines[#lines + 1] = {
      task = task,
      head = string.format("%s  ·  %s  ·  by %s%s", task.title, clients[task.client].short, util.clockString(task.deadline),
        clients[task.client].remote and "  (HQ)" or ""),
    }
  end
  audio.playMusic("town")
end

-- A or Start begins the working day.
function S:update(dt)
  t = t + dt
  if t > 0.4 and (input.pressed.a or input.pressed.start) then
    audio.play("go")
    game.G.started = true
    state.switch("town")
  end
end

-- Draw the date, weather, today's tasks and the client news (as much as fits).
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

  -- inbox (compact: full details are in the in-game inbox)
  local n = math.max(1, #lines)
  local ih = 18 + n * 13
  ui.panel(10, 60, 300, ih)
  gfx.text("TODAY'S INBOX", 20, 63, "smallb", P.lilac)
  gfx.text(string.format("Rating %d  ·  %s banked  ·  %s to invoice", G.rep, util.money(G.money), util.money(G.invoice)), 300, 63, "tiny", P.muted, "right")
  local y = 76
  for _, l in ipairs(lines) do
    local task = l.task
    local c = CHANNEL_COL[task.channel] or P.violet
    ui.setc(c)
    lg.rectangle("fill", 18, y + 1, 3, 10)
    lg.setColor(1, 1, 1, 1)
    gfx.text(CHANNEL_NAME[task.channel] or "", 26, y + 1, "tiny", c)
    gfx.text(l.head, 56, y, "bold", P.text)
    y = y + 13
  end
  if #lines == 0 then gfx.text("No work today... check the Client Book for enquiries!", 160, 77, "body", P.muted, "center") end

  -- client news
  local ny = 60 + ih + 6
  local nh = 208 - ny
  if nh > 24 then
    ui.panel(10, ny, 300, nh, 1, P.violet)
    gfx.text("CLIENT NEWS", 20, ny + 3, "smallb", P.gold)
    local load, cap = CB.load(G), CB.capacity(G)
    gfx.text(string.format("Workload %d/%d  ·  %d enquir%s", load, cap, #CB.enquiries(G), #CB.enquiries(G) == 1 and "y" or "ies"),
      300, ny + 3, "tiny", CB.over(G) > 0 and P.bad or P.muted, "right")
    local yy = ny + 15
    local news = G.news or {}
    if #news == 0 then
      gfx.text("All quiet on the client front.", 20, yy, "small", P.muted)
    end
    for _, it in ipairs(news) do
      if yy > ny + nh - 10 then break end
      gfx.text(it.text, 20, yy, "small", P[it.col] or P.text, "left", 280)
      yy = yy + ((gfx.textWidth("small", it.text) > 280) and 18 or 10)
    end
  end

  -- prompt
  if math.floor(t * 2) % 2 == 0 or t < 0.4 then
    gfx.text("Press A to stampede into work", 160, 216, "bold", P.white, "center", nil, "glow")
  end
end

return S
