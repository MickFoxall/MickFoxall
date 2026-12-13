-- Client Book: good clients, bad clients, and the decisions in between.
--
-- Every client has:
--   pay    1-5  weekly retainer (paid Fridays) and a multiplier on task fees
--   demand 1-5  how many tasks, calls and dramas they bring (and workload)
--   mood   0-100 how happy they are with you (low mood: they may walk)
-- Your bureau has a CAPACITY. Each client uses demand+1 workload. Going over
-- capacity costs rating and client mood every day, so to grow you sometimes
-- have to say goodbye to someone, even a client you used to love.
-- Every Monday clients can change: growth spurts, new finance bosses,
-- cash crunches, or a lovely calm-down. New enquiries arrive too; their real
-- demand only shows once they've been with you for a week.
--
-- This module only works on the save table G (no game.lua require).

local util = require("src.core.util")
local log = require("src.core.log")
local clients = require("src.data.clients")
local prospects = require("src.data.prospects")

local CB = {}

CB.BASE_CAPACITY = 16
CB.RETAINER = 30          -- £ per pay level per week
CB.ENQUIRY_DAYS = 5

local TOWN_START = {
  cobble = { pay = 2, demand = 2 },
  torque = { pay = 3, demand = 3 },
  littleherd = { pay = 2, demand = 1 },
  velvet = { pay = 4, demand = 4 },
}

-- Register remote clients in the shared clients table so every screen that
-- looks up clients[id] (inbox, battle, minigame...) just works.
for _, p in ipairs(prospects) do
  if not clients[p.id] then
    clients[p.id] = {
      name = p.name, short = p.short, kind = p.kind, owner = p.owner,
      staff = p.staff, remote = true, blurb = p.quirk, pitch = p.pitch, quirk = p.quirk,
      basePay = p.pay, baseDemand = p.demand, neon = "#8f7de8",
    }
  end
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

------------------------------------------------------------------------
-- setup / save
------------------------------------------------------------------------
function CB.init(G)
  G.book = G.book or {}
  for id, s in pairs(TOWN_START) do
    if not G.book[id] then
      G.book[id] = { status = "active", pay = s.pay, demand = s.demand, mood = 65, weeks = 0, known = true, joined = 1 }
    end
  end
  G.capacity = G.capacity or CB.BASE_CAPACITY
  G.news = G.news or {}
  G.leadsUsed = G.leadsUsed or 0
  -- remove anything for clients that no longer exist in the data
  for id in pairs(G.book) do
    if not clients[id] then G.book[id] = nil end
  end
end

function CB.entry(G, id) return G.book and G.book[id] end

function CB.isActive(G, id)
  local e = G.book and G.book[id]
  return e ~= nil and e.status == "active"
end

-- stable order: town clients first, then the rest by name
local function sortIds(ids)
  local rank = {}
  for i, id in ipairs(clients.order) do rank[id] = i end
  table.sort(ids, function(a, b)
    local ra, rb = rank[a] or 99, rank[b] or 99
    if ra ~= rb then return ra < rb end
    return clients[a].name < clients[b].name
  end)
  return ids
end

function CB.active(G)
  local ids = {}
  for id, e in pairs(G.book or {}) do if e.status == "active" then ids[#ids + 1] = id end end
  return sortIds(ids)
end

function CB.enquiries(G)
  local ids = {}
  for id, e in pairs(G.book or {}) do if e.status == "enquiry" then ids[#ids + 1] = id end end
  return sortIds(ids)
end

------------------------------------------------------------------------
-- traits and numbers
------------------------------------------------------------------------
-- returns label, palette key, one-line description
function CB.trait(e)
  local p, d = e.pay, e.demand
  if p >= 4 and d <= 2 then return "Golden Goose", "gold", "Pays brilliantly and barely bothers you. Treasure them." end
  if d >= 5 and p <= 2 then return "Nightmare", "bad", "Pays peanuts, wants the moon. Think hard." end
  if d >= 5 then return "Diva", "coral", "Big money, bigger demands." end
  if d >= 4 and p >= 4 then return "High Maintenance", "lilac", "Great fees, lots of chasing." end
  if p <= 2 and d >= 3 then return "Penny Pincher", "coral", "Low fees for a lot of work." end
  if d <= 2 then return "Dream Client", "good", "Easy-going and organised. Lovely." end
  return "Steady", "teal", "Solid, fair and reliable." end

local HINTS = { "Seems easy-going", "Seems low fuss", "Seems normal", "Seems needy", "Seems full-on" }
function CB.hint(e)
  return HINTS[clamp(e.impression or 3, 1, 5)] .. "?"
end

function CB.workload(e) return e.demand + 1 end

function CB.load(G)
  local n = 0
  for _, e in pairs(G.book or {}) do if e.status == "active" then n = n + e.demand + 1 end end
  return n
end

function CB.capacity(G) return G.capacity or CB.BASE_CAPACITY end

function CB.over(G) return math.max(0, CB.load(G) - CB.capacity(G)) end

function CB.feeMult(G, id)
  local e = G.book and G.book[id]
  if not e then return 1 end
  return 0.6 + 0.2 * e.pay
end

function CB.retainer(G)
  local n = 0
  for _, e in pairs(G.book or {}) do if e.status == "active" then n = n + e.pay * CB.RETAINER end end
  return n
end

-- weekly income estimate, used by the league score
function CB.weeklyValue(G) return CB.retainer(G) end

------------------------------------------------------------------------
-- task / call helpers
------------------------------------------------------------------------
-- pick an active client, weighted by demand (demanding clients send more work)
function CB.pickClient(G, avoid)
  local ids = CB.active(G)
  local total = 0
  for _, id in ipairs(ids) do
    if id ~= avoid then total = total + G.book[id].demand + 1 end
  end
  if total <= 0 then return ids[1] end
  local r = love.math.random() * total
  for _, id in ipairs(ids) do
    if id ~= avoid then
      r = r - (G.book[id].demand + 1)
      if r <= 0 then return id end
    end
  end
  return ids[#ids]
end

function CB.taskCount(G)
  local ids = CB.active(G)
  if #ids == 0 then return 0 end
  local d = 0
  for _, id in ipairs(ids) do d = d + G.book[id].demand end
  return clamp(2 + math.floor(d / 4), 2, 6)
end

local function addMood(G, id, n)
  local e = G.book and G.book[id]
  if e then e.mood = clamp(e.mood + n, 0, 100) end
end

function CB.onTaskDone(G, id) addMood(G, id, 6) end
function CB.onTaskMissed(G, id)
  local e = G.book and G.book[id]
  if e then addMood(G, id, -(10 + e.demand * 2)) end
end
function CB.onCall(G, id, good) addMood(G, id, good and 3 or -4) end
function CB.onCallMissed(G, id)
  local e = G.book and G.book[id]
  if e then addMood(G, id, -(2 + e.demand)) end
end

------------------------------------------------------------------------
-- news
------------------------------------------------------------------------
local function news(G, text, col)
  G.news = G.news or {}
  G.news[#G.news + 1] = { text = text, col = col or "text" }
  log.info("News: %s", text)
end

------------------------------------------------------------------------
-- enquiries
------------------------------------------------------------------------
-- bigger clients notice you as you climb the league
local function prospectWeight(G, p)
  local rank = (G.league and G.league.rank) or 250
  local w = 3
  if p.pay >= 4 then w = 1 + math.max(0, (260 - rank) / 40) end
  return w
end

function CB.newEnquiry(G, reason)
  local pool, total = {}, 0
  for _, p in ipairs(prospects) do
    local e = G.book[p.id]
    local free = (e == nil) or (e.status == "declined" and G.day - (e.since or 0) > 15)
      or (e.status == "gone" and G.day - (e.since or 0) > 40)
    if free then
      local w = prospectWeight(G, p)
      pool[#pool + 1] = { p = p, w = w }
      total = total + w
    end
  end
  if #pool == 0 then return nil end
  local r = love.math.random() * total
  local pick = pool[#pool].p
  for _, it in ipairs(pool) do
    r = r - it.w
    if r <= 0 then pick = it.p; break end
  end
  -- first impressions can be wrong by one step either way
  local imp = clamp(pick.demand + love.math.random(-1, 1), 1, 5)
  local old = G.book[pick.id]
  G.book[pick.id] = {
    status = "enquiry", pay = pick.pay, demand = pick.demand, mood = 60,
    weeks = 0, known = false, impression = imp, expires = G.day + CB.ENQUIRY_DAYS,
    timesBefore = old and ((old.timesBefore or 0) + 1) or 0,
  }
  local c = clients[pick.id]
  news(G, string.format("New enquiry%s: %s (%s). Check your Client Book!", reason and (" " .. reason) or "", c.name, c.kind), "lilac")
  return pick.id
end

function CB.accept(G, id)
  local e = G.book[id]
  if not e or e.status ~= "enquiry" then return false end
  e.status, e.joined, e.weeks, e.mood = "active", G.day, 0, 65
  return true
end

function CB.decline(G, id)
  local e = G.book[id]
  if not e then return end
  e.status, e.since = "declined", G.day
end

-- Say goodbye. Returns a line for the dialog and the rating change.
function CB.ditch(G, id)
  local e = G.book[id]
  if not e or e.status ~= "active" then return "", 0 end
  e.status, e.since = "gone", G.day
  -- their open work goes with them
  local keep = {}
  for _, t in ipairs(G.tasks or {}) do
    if t.client ~= id or t.done or t.missed then keep[#keep + 1] = t end
  end
  G.tasks = keep
  -- and they leave the herd (no more battle help)
  for i = #G.herd, 1, -1 do if G.herd[i] == id then table.remove(G.herd, i) end end
  if e.mood >= 40 then
    return "We parted as friends. They even said they'd recommend us.", 0
  end
  return "They weren't thrilled. Word gets around... (-3 rating)", -3
end

-- Ask for higher fees. Returns outcome text and whether they left.
function CB.raiseFees(G, id)
  local e = G.book[id]
  if not e or e.status ~= "active" then return "", false end
  local week = math.floor((G.day - 1) / 5)
  if e.raisedWeek == week then return "You already asked this week. Give them a breather!", false end
  if e.pay >= 5 then return "They already pay top whack. Any more would be cheeky.", false end
  e.raisedWeek = week
  local chance = 0.35 + e.mood / 200          -- happy clients say yes more
  if love.math.random() < chance then
    e.pay = e.pay + 1
    e.mood = clamp(e.mood - 15, 0, 100)
    return "They grumbled, but agreed. Fees up!", false
  end
  e.mood = clamp(e.mood - 25, 0, 100)
  if e.mood < 30 and love.math.random() < 0.4 then
    e.status, e.since = "gone", G.day
    for i = #G.herd, 1, -1 do if G.herd[i] == id then table.remove(G.herd, i) end end
    return "That did it. They've taken their payroll elsewhere!", true
  end
  return "They said no, and they're not happy you asked.", false
end

------------------------------------------------------------------------
-- daily / weekly
------------------------------------------------------------------------
-- start of each day (after G.day has moved on)
function CB.startDay(G, info)
  G.news = {}
  -- enquiries expire
  for id, e in pairs(G.book) do
    if e.status == "enquiry" and G.day > (e.expires or 0) then
      e.status, e.since = "declined", G.day
      news(G, clients[id].short .. " went with another bureau (enquiry expired).", "muted")
    end
  end
  -- word of mouth turns into real enquiries
  while (G.leads or 0) > (G.leadsUsed or 0) do
    G.leadsUsed = (G.leadsUsed or 0) + 1
    CB.newEnquiry(G, "(word of mouth)")
  end
  if info.dow == 0 and G.day > 1 then CB.weekly(G) end
  -- an empty client list gets a lifeline
  if #CB.active(G) < 2 and #CB.enquiries(G) == 0 then CB.newEnquiry(G) end
  -- day 3 always brings the first enquiry, so the system shows up early
  if G.day == 3 and #CB.enquiries(G) == 0 then CB.newEnquiry(G) end
end

local EVENTS = {
  { p = 0.07, f = function(G, e, c)
      e.pay = clamp(e.pay + 1, 1, 5); e.demand = clamp(e.demand + 1, 1, 5)
      return c.short .. " opened a new site! Pays more, needs more.", "gold" end },
  { p = 0.06, f = function(G, e, c)
      e.demand = clamp(e.demand + 2, 1, 5); e.mood = clamp(e.mood - 10, 0, 100)
      return c.short .. " hired a new finance boss. They want EVERYTHING by 9am.", "coral" end },
  { p = 0.06, f = function(G, e, c)
      e.demand = clamp(e.demand - 1, 1, 5)
      return c.short .. " went on a team retreat and came back chilled.", "good" end },
  { p = 0.04, f = function(G, e, c)
      e.pay = clamp(e.pay - 1, 1, 5); e.demand = clamp(e.demand + 1, 1, 5)
      return c.short .. " is tight on cash and wants discounts. Hmm.", "coral" end },
}

function CB.weekly(G)
  for _, id in ipairs(CB.active(G)) do
    local e, c = G.book[id], clients[id]
    e.weeks = (e.weeks or 0) + 1
    if not e.known and e.weeks >= 1 then
      e.known = true
      local label = CB.trait(e)
      news(G, string.format("A week with %s: turns out they're a %s.", c.short, label), "lilac")
    end
    -- life happens
    local r = love.math.random()
    local fired = false
    for _, ev in ipairs(EVENTS) do
      if r < ev.p then
        local text, col = ev.f(G, e, c)
        news(G, text, col)
        fired = true
        break
      end
      r = r - ev.p
    end
    if not fired and love.math.random() < 0.12 then
      e.demand = clamp(e.demand + (love.math.random() < 0.5 and -1 or 1), 1, 5)
    end
    -- demanding clients are never quite satisfied
    if e.demand >= 4 then e.mood = clamp(e.mood - 3, 0, 100) end
    -- moods drift back towards "fine"
    if e.mood < 60 then e.mood = math.min(60, e.mood + 4) elseif e.mood > 70 then e.mood = e.mood - 2 end
    -- unhappy clients may walk
    if e.mood < 20 and love.math.random() < 0.5 then
      e.status, e.since = "gone", G.day
      for i = #G.herd, 1, -1 do if G.herd[i] == id then table.remove(G.herd, i) end end
      G.rep = math.max(0, (G.rep or 0) - 5)
      news(G, c.short .. " has left in a huff. (-5 rating)", "bad")
    end
  end
  -- fresh enquiries every week, more if you have room
  CB.newEnquiry(G)
  if CB.load(G) < CB.capacity(G) - 3 then CB.newEnquiry(G) end
end

-- end of each day: overstretch costs rating and mood
function CB.endDay(G)
  local over = CB.over(G)
  if over > 0 then
    for _, id in ipairs(CB.active(G)) do addMood(G, id, -2 * over) end
  end
  return over
end

return CB
