-- Client Book: good clients, bad clients, and the decisions in between.
--
-- Every client has:
--   pay    1-5  weekly retainer (paid Fridays) and a multiplier on task fees
--   demand 1-5  how many tasks, calls and dramas they bring (and workload)
--   mood   0-100 how happy they are with you (low mood: they may walk)
-- Your bureau has a CAPACITY. Each client uses demand + size workload. Going over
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
local B = require("src.game.business")
local R = require("src.game.reviews")
local F = require("src.data.firms")
local mode = require("src.game.mode")

local CB = {}

CB.BASE_CAPACITY = 16     -- no longer used: capacity now comes from the team (business.lua)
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

-- Keep v between a and b.
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

------------------------------------------------------------------------
-- setup / save
------------------------------------------------------------------------
-- Create or repair the client data in the save. Called for new games, on load and every
-- morning, so older saves pick up new fields.
function CB.init(G)
  G.book = G.book or {}
  for id, s in pairs(TOWN_START) do
    if not G.book[id] then
      G.book[id] = { status = "active", pay = s.pay, demand = s.demand, mood = 65, weeks = 0, known = true, joined = 1 }
    end
  end
  G.news = G.news or {}
  for _, e in pairs(G.book) do
    if e.status == "enquiry" and not e.stars then R.rateClient(e) end
  end
  B.init(G)
  R.init(G)
  G.leadsUsed = G.leadsUsed or 0
  CB.registerGenerated(G)
  -- remove anything for clients that no longer exist in the data
  for id in pairs(G.book) do
    if not clients[id] then G.book[id] = nil end
  end
end

-- The book row for a client id, or nil.
function CB.entry(G, id) return G.book and G.book[id] end

-- Is this client currently on your books?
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

-- Ids of your current clients.
function CB.active(G)
  local ids = {}
  for id, e in pairs(G.book or {}) do if e.status == "active" then ids[#ids + 1] = id end end
  return sortIds(ids)
end

-- Ids of businesses waiting for your bid.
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
-- A vague impression of an enquiry's demand, shown before they sign.
function CB.hint(e)
  return HINTS[clamp(e.impression or 3, 1, 5)] .. "?"
end

-- Workload one client uses: demand plus size.
function CB.workload(e) return e.demand + (e.size or 1) end
-- Retainer this client pays each Friday.
function CB.weeklyFee(e) return e.pay * CB.RETAINER * (e.size or 1) end
CB.SIZES = { "Small", "Medium", "Large", "Enterprise" }

-- Total workload of all active clients.
function CB.load(G)
  local n = 0
  for _, e in pairs(G.book or {}) do if e.status == "active" then n = n + CB.workload(e) end end
  return n
end

-- Total workload the team can carry.
function CB.capacity(G) return B.totalCap(G) end

-- workload above each person's own capacity
function CB.over(G) return B.overload(G) end

-- A typical fee for one job for this client, to the nearest £5. Used for work done by
-- staff.
function CB.typicalFee(G, id)
  return math.floor(55 * CB.feeMult(G, id) / 5 + 0.5) * 5
end

-- Fee multiplier: better payers and bigger clients pay more per task.
function CB.feeMult(G, id)
  local e = G.book and G.book[id]
  if not e then return 1 end
  return (0.6 + 0.2 * e.pay) * (1 + 0.35 * ((e.size or 1) - 1))
end

-- Weekly retainers added up over all active clients.
function CB.retainer(G)
  local n = 0
  for _, e in pairs(G.book or {}) do if e.status == "active" then n = n + CB.weeklyFee(e) end end
  return n
end

-- weekly income estimate, used by the league score
function CB.weeklyValue(G) return CB.retainer(G) end

------------------------------------------------------------------------
-- task / call helpers
------------------------------------------------------------------------
-- pick an active client, weighted by demand (demanding clients send more work)
function CB.pickClient(G, avoid, onlyBella)
  local ids = onlyBella and B.clientsOf(G, "bella") or CB.active(G)
  if #ids == 0 then return nil end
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

-- tasks in YOUR inbox come only from clients you handle personally, so your
-- own day stays manageable however big the bureau grows (2-5 tasks)
function CB.taskCount(G)
  local ids = B.clientsOf(G, "bella")
  if #ids == 0 then return 0 end
  local d = 0
  for _, id in ipairs(ids) do d = d + G.book[id].demand end
  local n = clamp(1 + math.floor(d / 3), 2, 5)
  if G.day <= 5 then n = math.min(n, 3) end   -- a gentle first week
  return n
end

-- Change a client's mood by n, keeping it between 0 and 100.
local function addMood(G, id, n)
  local e = G.book and G.book[id]
  if e then e.mood = clamp(e.mood + n, 0, 100) end
end

-- A task was finished: the client is happier.
function CB.onTaskDone(G, id) addMood(G, id, 6) end
-- A deadline was missed: demanding clients mind more.
function CB.onTaskMissed(G, id)
  local e = G.book and G.book[id]
  if e then addMood(G, id, -(10 + e.demand * 2)) end
end
-- A call was answered, well (good = true) or badly.
function CB.onCall(G, id, good) addMood(G, id, good and 3 or -4) end
-- A call was ignored: demanding clients mind more.
function CB.onCallMissed(G, id)
  local e = G.book and G.book[id]
  if e then addMood(G, id, -(2 + e.demand)) end
end

------------------------------------------------------------------------
-- news
------------------------------------------------------------------------
-- Add a line to the CLIENT NEWS panel on the morning screen. col is a palette name.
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

-- Made-up clients generated as the bureau grows, so there are always new
-- (and bigger) businesses to win. They're kept in the save (G.genClients).
local GEN = {
  places = { "Pennine", "Irwell", "Mersey", "Northern", "Red Rose", "Cottonopolis", "Moorside", "Brightside",
    "Ribble", "Bridgewater", "Kingfisher", "Copperworks", "Lark Hill", "Heron", "Saddleback", "Millstone",
    "Ancoats Yard", "Canal Street", "Weaver", "Spinning Jenny", "Cobblestone", "Rosebud", "Thunder Moor", "Hallé Lane" },
  kinds = {
    { "Café", "Barber", "Florist", "Bakery", "Dog Groomers", "Corner Shop", "Tattoo Studio", "Bike Repairs", "Chippy", "Yoga Studio" },
    { "Restaurants", "Builders", "Dental Practice", "Garden Centre", "Gyms", "Print Works", "Car Sales", "Nurseries" },
    { "Hotels", "Logistics", "Manufacturing", "Care Group", "College", "Housing", "Brewery", "Cinemas" },
    { "Retail Group", "Airport Services", "Supermarkets", "Energy", "Leisure Parks", "Engineering Group" },
  },
  first = { "Sue", "Gaz", "Ade", "Precious", "Wilf", "Imran", "Jo", "Carmel", "Dev", "Lorraine", "Stu", "Bernie",
    "Ama", "Pete", "Siobhan", "Rashid", "Val", "Tony", "Nell", "Kwame" },
  last = { "Oldroyd", "Ashworth", "Butterworth", "Mensah", "Platt", "Haworth", "Qureshi", "Grimshaw", "Duckworth",
    "Okoro", "Whittaker", "Entwistle", "Chen", "Pilling", "Fairclough", "Ramsbottom" },
  staff = { "Kim", "Lee", "Sam", "Jess", "Raj", "Tia", "Ola", "Max", "Bea", "Nico", "Ash", "Fern" },
  pitch = {
    "We've outgrown our spreadsheet. Can you take it off our hands?",
    "Our last bureau went quiet on us. Fancy a go?",
    "Growing fast and need payroll that keeps up.",
    "We want accurate, on time, every time. Heard that's your thing?",
  },
  quirk = {
    [1] = { "Sends everything early, with a smiley face.", "Barely needs a thing. Bliss." },
    [2] = { "Organised, give or take.", "Pretty easy-going." },
    [3] = { "A normal amount of 'just checking...'.", "Fine, once you know their ways." },
    [4] = { "Changes their mind every Thursday.", "Wants updates. Constantly." },
    [5] = { "Treats 'urgent' as a lifestyle.", "Emails at 2am, then rings to check you got it." },
  },
}

-- Make a generated business available to every screen that looks up clients[id].
local function registerGen(id, def)
  if not clients[id] then clients[id] = def end
end

-- Register all the generated businesses held in this save (after loading).
function CB.registerGenerated(G)
  for id, def in pairs(G.genClients or {}) do registerGen(id, def) end
end

-- biggest client size your bureau attracts right now
function CB.maxSize(G)
  local off = G.office or 1
  local rank = (G.league and G.league.rank) or 250
  local m = 1
  if off >= 2 or rank <= 120 then m = 2 end
  if off >= 3 or rank <= 40 then m = 3 end
  if off >= 4 then m = 4 end
  return m
end

-- Invent a new business, sized to what the bureau can attract, and store it in the
-- save.
local function generateProspect(G)
  local r = love.math.random
  G.genClients = G.genClients or {}
  G.nextGenId = (G.nextGenId or 0) + 1
  local id = "g" .. G.nextGenId
  local maxS = CB.maxSize(G)
  -- mostly near the top of what you can attract
  local size = clamp(maxS - math.floor((r() ^ 2) * maxS), 1, 4)
  local kinds = GEN.kinds[size]
  local kind = kinds[r(1, #kinds)]
  local place = GEN.places[r(1, #GEN.places)]
  local demand = r(1, 5)
  -- the best payers are often demanding... but not always
  local pay = clamp(math.floor(demand * 0.6 + r(-1, 2) + 0.5), 1, 5)
  local staff = {}
  for i = 1, 3 do staff[i] = GEN.staff[r(1, #GEN.staff)] end
  local def = {
    name = place .. " " .. kind, short = place .. " " .. kind, kind = kind,
    owner = GEN.first[r(1, #GEN.first)] .. " " .. GEN.last[r(1, #GEN.last)],
    staff = staff, remote = true, neon = "#8f7de8",
    pitch = GEN.pitch[r(1, #GEN.pitch)], quirk = GEN.quirk[demand][r(1, 2)],
    basePay = pay, baseDemand = demand, baseSize = size,
  }
  def.blurb = def.quirk
  if #def.short > 18 then def.short = place end
  G.genClients[id] = def
  registerGen(id, def)
  return { id = id, pay = pay, demand = demand, size = size }
end

-- Create one new enquiry, from either the hand-written prospects or a generated
-- business. Does nothing if the maximum number is already open. reason is optional text
-- for the news line.
function CB.newEnquiry(G, reason)
  -- don't flood the inbox: a few open enquiries at a time
  if #CB.enquiries(G) >= mode.get(G).maxEnquiries then return nil end
  local pool, total = {}, 0
  local maxS = CB.maxSize(G)
  for _, p in ipairs(prospects) do
    local e = G.book[p.id]
    local free = (e == nil) or (e.status == "declined" and G.day - (e.since or 0) > 15)
      or (e.status == "gone" and G.day - (e.since or 0) > 40)
    if free and (p.size or 1) <= maxS + 1 then
      local w = prospectWeight(G, p)
      pool[#pool + 1] = { p = p, w = w }
      total = total + w
    end
  end
  local pick
  -- the named characters come first; generated businesses fill in as you grow
  local useGen = (#pool == 0) or (love.math.random() < math.min(0.85, 0.15 + (maxS - 1) * 0.25))
  if useGen then
    pick = generateProspect(G)
  else
    local r = love.math.random() * total
    pick = pool[#pool].p
    for _, it in ipairs(pool) do
      r = r - it.w
      if r <= 0 then pick = it.p; break end
    end
  end
  -- first impressions can be wrong by one step either way
  local imp = clamp(pick.demand + love.math.random(-1, 1), 1, 5)
  local old = G.book[pick.id]
  G.book[pick.id] = {
    status = "enquiry", pay = pick.pay, demand = pick.demand, size = pick.size or 1, mood = 60,
    weeks = 0, known = false, impression = imp, expires = G.day + CB.ENQUIRY_DAYS,
    timesBefore = old and ((old.timesBefore or 0) + 1) or 0,
  }
  R.rateClient(G.book[pick.id])
  local c = clients[pick.id]
  news(G, string.format("New enquiry%s: %s (%s, %s). Check your Client Book!", reason and (" " .. reason) or "",
    c.name, CB.SIZES[pick.size or 1], c.kind), "lilac")
  return pick.id
end

-- Turn an enquiry into a client and give it to whoever has the most room.
function CB.accept(G, id)
  local e = G.book[id]
  if not e or e.status ~= "enquiry" then return false end
  e.status, e.joined, e.weeks, e.mood = "active", G.day, 0, 65
  e.handler = B.bestHandler(G, CB.workload(e))
  return true
end

------------------------------------------------------------------------
-- bidding for new clients
------------------------------------------------------------------------
CB.BIDS = {
  { label = "Budget bid", adj = -1, base = 0.88, pull = 0.5 },
  { label = "Fair bid", adj = 0, base = 0.60, pull = 1.0 },
  { label = "Premium bid", adj = 1, base = 0.30, pull = 1.3 },
}

-- how strong your bureau looks: reviews, office prestige and league rank
function CB.standing(G)
  local rank = (G.league and G.league.rank) or 250
  local s = (R.rating(G) - 3.5) * 0.3 + B.prestige(G) * 0.05
  if rank <= 20 then s = s + 0.22
  elseif rank <= 50 then s = s + 0.15
  elseif rank <= 100 then s = s + 0.08
  elseif rank > 200 then s = s - 0.10
  elseif rank > 150 then s = s - 0.05 end
  return s
end

-- chance to win a client with bid i (1 budget, 2 fair, 3 premium)
function CB.bidChance(G, id, i)
  local e = G.book[id]
  local bid = CB.BIDS[i]
  if not e or not bid then return 0 end
  -- popular, well-paying clients have other bureaus queuing up
  local want = ((e.stars or 3.5) - 3.5) * 0.15 + (e.pay - 3) * 0.07
  return clamp(bid.base + CB.standing(G) - want * bid.pull, 0.05, 0.97)
end

-- The pay level this client would have if bid i won.
function CB.bidPay(G, id, i)
  local e = G.book[id]
  return clamp(e.pay + CB.BIDS[i].adj, 1, 5)
end

-- A made-up rival to name when you lose a bid.
local function rivalName()
  local a = F.fakeFirst or { "Ledger" }
  local b = F.fakeSecond or { "Payroll" }
  return a[love.math.random(1, #a)] .. " " .. b[love.math.random(1, #b)]
end

-- returns won, message
function CB.bid(G, id, i)
  local e = G.book[id]
  if not e or e.status ~= "enquiry" then return false, "" end
  local c = clients[id]
  if love.math.random() < CB.bidChance(G, id, i) then
    e.pay = CB.bidPay(G, id, i)
    CB.accept(G, id)
    return true, string.format("You won %s at %s/week!", c.short, util.money(CB.weeklyFee(e)))
  end
  e.status, e.since = "declined", G.day
  return false, string.format("%s went with %s instead. Next time!", c.short, rivalName())
end

-- Turn an enquiry down. The business may come back later.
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
    if e.mood >= 70 then R.add(G, 4, clients[id].short, "Sad to go, but they were great to us.") end
    return "We parted as friends. They even said they'd recommend us.", 0
  end
  R.add(G, e.mood < 20 and 1 or 2, clients[id].short)
  return "They weren't thrilled, and left a review... (-3 rating)", -3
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
-- features are introduced a little at a time, as the business grows
local TIPS = {
  [1] = "Tip: do today's tasks, answer calls with X, then clock off at HQ.",
  [3] = "Tip: a new client enquired! Bid for them in the Client Book (Start menu).",
  [6] = "Tip: Hoofprint Reviews (Start menu) shows what clients say about you, and about them.",
  [8] = "Tip: hire your first team member in Office & Team. They look after clients for you.",
  [12] = "Tip: give a client to a team member in the Client Book (Assign to...).",
  [16] = "Tip: save up to move to the Mill Floor Office: more desks and more prestige.",
}

-- Morning routine: tips, expired enquiries, word-of-mouth leads and, on Mondays, the
-- weekly update.
function CB.startDay(G, info)
  G.news = {}
  if TIPS[G.day] then news(G, TIPS[G.day], "teal") end
  -- enquiries expire
  for id, e in pairs(G.book) do
    if e.status == "enquiry" and G.day > (e.expires or 0) then
      e.status, e.since = "declined", G.day
      news(G, clients[id].short .. " went with another bureau (enquiry expired).", "muted")
    end
  end
  -- word of mouth: every few referrals (perfect days) turn into a real enquiry.
  -- How many is set by the game length: 1 quick, 2 medium, 3 long
  local per = mode.get(G).leadsPer
  if (G.leads or 0) - (G.leadsUsed or 0) >= per then
    G.leadsUsed = (G.leadsUsed or 0) + per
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

-- forget generated businesses you parted with long ago (keeps saves small)
local function pruneGenerated(G)
  for id in pairs(G.genClients or {}) do
    local e = G.book[id]
    if (not e) or ((e.status == "declined" or e.status == "gone") and G.day - (e.since or 0) > 60) then
      G.genClients[id] = nil
      G.book[id] = nil
      clients[id] = nil
    end
  end
end

-- The Monday batch job: client changes and departures, then staff promotions, new
-- applicants and reviews, then new enquiries.
function CB.weekly(G)
  pruneGenerated(G)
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
      R.add(G, 1, c.short)
      news(G, c.short .. " has left in a huff and left a 1-star review. (-5 rating)", "bad")
    end
  end
  -- staff grow, new candidates apply, clients write reviews
  B.weekly(G, function(t, c) news(G, t, c) end)
  R.weekly(G, CB.active(G), clients, B.prestige(G), function(t, c) news(G, t, c) end)
  -- a grand office is good for your reputation
  local p = B.prestige(G)
  if p > 0 then G.rep = math.min(100, (G.rep or 0) + p) end
  -- fresh enquiries every week, more if you have room
  CB.newEnquiry(G)
  if G.day > 20 and CB.load(G) < CB.capacity(G) - 3 then CB.newEnquiry(G) end
  for _ = 1, mode.get(G).extraEnquiries do CB.newEnquiry(G) end
end

-- end of each day: overstretch costs rating and mood
function CB.endDay(G)
  -- only the clients of whoever is overloaded feel it
  local over = 0
  for _, h in ipairs(B.team(G)) do
    local o = math.max(0, B.loadOf(G, h) - B.capOf(G, h))
    if o > 0 then
      over = over + o
      -- capped, so an overloaded team hurts but never spirals out of control
      for _, id in ipairs(B.clientsOf(G, h)) do addMood(G, id, -math.min(6, 2 * o)) end
    end
  end
  return over
end

return CB
