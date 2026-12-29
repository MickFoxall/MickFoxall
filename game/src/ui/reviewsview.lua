-- Hoofprint Reviews screen. Three tabs (L/R): your bureau, local bureaus, clients.
--   L/R tab, Up/Down scroll, B close.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local audio = require("src.audio.audio")
local clients = require("src.data.clients")
local R = require("src.game.reviews")
local CB = require("src.game.clientbook")
local league = require("src.game.league")

local V = {}

local G
local tab = 1
local top = 1
local TABS = { "Your bureau", "Local bureaus", "Clients" }
local bureaus = {}      -- { name, area, stars, you }
local clientRows = {}   -- ids

-- List the made-up bureaus within 40 places of you, best rated first.
local function buildBureaus()
  bureaus = {}
  local list, you = league.table(G)
  -- the made-up bureaus closest to you in the league, plus you
  local lo, hi = math.max(1, you - 40), math.min(#list, you + 40)
  for i = lo, hi do
    local r = list[i]
    if r.you then
      bureaus[#bureaus + 1] = { name = r.name .. " (you)", area = "Manchester", stars = R.rating(G), you = true }
    elseif r.fake then
      bureaus[#bureaus + 1] = { name = r.name, area = r.area, stars = R.bureauStars(r.name) }
    end
  end
  table.sort(bureaus, function(a, b)
    if a.stars == b.stars then return a.name < b.name end
    return a.stars > b.stars
  end)
end

-- List enquiries first, then your clients.
local function buildClients()
  clientRows = {}
  for _, id in ipairs(CB.enquiries(G)) do clientRows[#clientRows + 1] = id end
  for _, id in ipairs(CB.active(G)) do clientRows[#clientRows + 1] = id end
end

-- Open the screen for game state g.
function V.open(g)
  G = g
  tab, top = 1, 1
  buildBureaus()
  buildClients()
end

-- Where to start scrolling: the bureaus tab opens near your own row.
local function topForTab(t)
  if t == 2 then
    for i, b in ipairs(bureaus) do
      if b.you then return math.max(1, math.min(i - 6, #bureaus - 12)) end
    end
  end
  return 1
end

-- Number of rows on the current tab.
local function rowCount()
  if tab == 1 then return #(G.reviews or {}) elseif tab == 2 then return #bureaus end
  return #clientRows
end
local PER = { 6, 13, 6 }

-- One frame. Returns true when the screen should close.
function V.update(dt)
  if input.pressed.r then tab = tab % 3 + 1; top = topForTab(tab); audio.play("move") end
  if input.pressed.l then tab = (tab + 1) % 3 + 1; top = topForTab(tab); audio.play("move") end
  local maxTop = math.max(1, rowCount() - PER[tab] + 1)
  if input.rep.down and top < maxTop then top = top + 1 end
  if input.rep.up and top > 1 then top = top - 1 end
  if input.pressed.b or input.pressed.a or input.pressed.start then audio.play("back"); return true end
  return false
end

-- Draw the tabs and the rows of the chosen one.
function V.draw()
  if not G then return end
  local lg = love.graphics
  ui.dim(0.65)
  ui.panel(10, 8, 300, 224)
  gfx.glowText(R.SITE:upper(), 20, 12, "head", P.white, P.hotPink)
  -- tabs
  local tx = 20
  for i, name in ipairs(TABS) do
    local w = gfx.textWidth("smallb", name) + 12
    if i == tab then ui.pill(tx, 30, w, 11, 0.95) end
    gfx.text(name, tx + 6, 31, "smallb", i == tab and P.ink or P.muted)
    tx = tx + w + 4
  end
  gfx.text("L/R tabs", 300, 32, "tiny", P.faint, "right")

  if tab == 1 then
    local rating = R.rating(G)
    gfx.text(string.format("%.1f", rating), 20, 46, "title", P.gold)
    ui.stars(62, 52, rating)
    gfx.text(string.format("Buffalo Payroll  ·  %d reviews", R.count(G)), 106, 50, "small", P.muted)
    local y = 70
    for i = top, math.min(#G.reviews, top + PER[1] - 1) do
      local rv = G.reviews[i]
      ui.stars(20, y + 1, rv.stars)
      gfx.text(rv.who, 64, y, "smallb", P.text)
      gfx.text("\"" .. rv.text .. "\"", 20, y + 10, "small", rv.stars >= 4 and P.pink or (rv.stars <= 2 and P.coral or P.muted), "left", 280)
      y = y + 21
    end
  elseif tab == 2 then
    gfx.text("Independent payroll bureaus near you, by rating", 20, 46, "tiny", P.muted)
    local y = 56
    for i = top, math.min(#bureaus, top + PER[2] - 1) do
      local b = bureaus[i]
      if b.you then
        lg.setColor(P.magenta[1], P.magenta[2], P.magenta[3], 0.35)
        lg.rectangle("fill", 16, y - 1, 288, 11)
        lg.setColor(1, 1, 1, 1)
      end
      gfx.text(tostring(i), 30, y, "smallb", P.muted, "right")
      gfx.text(b.name, 36, y - 1, b.you and "bold" or "body", b.you and P.white or P.text)
      gfx.text(b.area, 200, y, "tiny", P.muted)
      ui.stars(244, y + 1, b.stars)
      gfx.text(string.format("%.1f", b.stars), 300, y, "tiny", P.gold, "right")
      y = y + 11
    end
  else
    gfx.text("What other bureaus say about clients. Usually right... not always!", 20, 46, "tiny", P.muted)
    local y = 58
    for i = top, math.min(#clientRows, top + PER[3] - 1) do
      local id = clientRows[i]
      local e, c = G.book[id], clients[id]
      if not e.stars then R.rateClient(e) end
      gfx.text(c.name, 20, y, "smallb", P.text)
      gfx.text(e.status == "enquiry" and "ENQUIRY" or "YOUR CLIENT", 200, y + 1, "tiny", e.status == "enquiry" and P.lilac or P.teal)
      ui.stars(244, y + 1, e.stars)
      gfx.text(string.format("%.1f", e.stars), 300, y, "tiny", P.gold, "right")
      if e.quotes then gfx.text("\"" .. e.quotes[1] .. "\"  \"" .. e.quotes[2] .. "\"", 20, y + 10, "tiny", P.pink, "left", 280) end
      y = y + 22
    end
    if #clientRows == 0 then gfx.text("No clients or enquiries to look up.", 160, 110, "body", P.muted, "center") end
  end
  gfx.text("Just for fun: all reviews here are made up by the game.", 160, 206, "tiny", P.faint, "center")
  gfx.text("L/R tab  ·  Up/Down scroll  ·  B close", 160, 219, "tiny", P.muted, "center")
end

return V
