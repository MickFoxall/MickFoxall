-- Team & Office: hire staff, give them clients, grow the office.
--
-- Capacity comes from people. Bella (you) can carry BELLA_CAP workload;
-- each staff member carries more as their skill grows. Clients have a
-- handler: "bella" (their work lands in YOUR inbox and you play it) or a
-- staff id (staff do the routine work automatically; you get a daily
-- report and the odd escalation). That keeps your own day manageable however
-- big the bureau gets.
--
-- The office decides how many staff seats you have and gives PRESTIGE:
-- better bids, nicer reviews, a little rating every week and league points.
--
-- Works on the save table G only (no requires of other game modules).

local util = require("src.core.util")
local log = require("src.core.log")
local mode = require("src.game.mode")

local B = {}

B.BELLA_CAP = 16

B.OFFICES = {
  { name = "Market Street back room", short = "Back room", seats = 1, prestige = 0, cost = 0, rent = 0,
    desc = "A desk, a kettle and a lot of ambition." },
  { name = "Mill Floor Office", short = "Mill Floor", seats = 3, prestige = 1, cost = 8000, rent = 150,
    desc = "Exposed brick, big windows, a proper meeting table." },
  { name = "Canal-side Loft", short = "Canal Loft", seats = 6, prestige = 2, cost = 45000, rent = 450,
    desc = "Views of the barges. Clients love a view." },
  { name = "Northern Quarter Studio", short = "NQ Studio", seats = 10, prestige = 3, cost = 180000, rent = 1200,
    desc = "Neon sign, bean bags, a coffee machine with opinions." },
  { name = "Stampede Tower Penthouse", short = "Penthouse", seats = 16, prestige = 5, cost = 650000, rent = 3500,
    desc = "Glass, chrome and a rooftop terrace. The herd has arrived." },
}

-- skill: 1 junior, 2 experienced, 3 senior
B.SKILL = {
  { name = "Junior", cap = 8, wage = 150 },
  { name = "Experienced", cap = 11, wage = 260 },
  { name = "Senior", cap = 14, wage = 400 },
}

local FIRST = { "Priya", "Tom", "Aisha", "Callum", "Zara", "Owen", "Nadia", "Jake", "Leah", "Femi",
  "Hollie", "Ravi", "Sian", "Danny", "Mei", "Kieran", "Amara", "Liam", "Bex", "Yusuf",
  "Erin", "Kofi", "Lucy", "Sanjay", "Gemma", "Theo", "Ruby", "Marcus", "Ellie", "Hamza" }
local LAST = { "Shaw", "Patel", "Okafor", "Hughes", "Begum", "Walsh", "Kowalski", "Taylor", "Ahmed",
  "Byrne", "Nguyen", "Price", "Clarke", "Murphy", "Lee", "Hussain", "Evans", "Doyle", "Khan", "Booth" }
local PERKS = {
  "Can spot a wrong tax code from across the canal.",
  "Brings homemade parkin on Fridays.",
  "Has never once missed a cut-off. Allegedly.",
  "Talks to spreadsheets. They talk back.",
  "Calm on the phone, even with Big Dave.",
  "Knows every keyboard shortcut ever made.",
  "Ex-hospitality: unflappable under pressure.",
  "Colour-codes everything. Even lunch.",
  "Former bank teller with an eagle eye.",
  "Great with nervous new starters.",
}

------------------------------------------------------------------------
-- setup
------------------------------------------------------------------------
-- Add any missing team and office fields to the save, and return clients of departed
-- staff to Bella. Safe to call repeatedly.
function B.init(G)
  G.office = G.office or 1
  G.staff = G.staff or {}
  G.nextStaffId = G.nextStaffId or 1
  G.candidates = G.candidates or {}
  if #G.candidates == 0 then B.refreshCandidates(G) end
  for _, e in pairs(G.book or {}) do
    if e.status == "active" and not e.handler then e.handler = "bella" end
  end
  -- drop assignments to staff who no longer exist
  local ok = { bella = true }
  for _, s in ipairs(G.staff) do ok[s.id] = true end
  for _, e in pairs(G.book or {}) do
    if e.handler and not ok[e.handler] then e.handler = "bella" end
  end
end

-- office prices and rents scaled for the game length (cached per mode)
local scaled = {}
-- The office list for this game's length, with costs rounded to £500 and rents to £10.
function B.offices(G)
  local k = mode.key(G)
  local list = scaled[k]
  if not list then
    local m = mode.get(G)
    list = {}
    for i, o in ipairs(B.OFFICES) do
      local c = {}
      for kk, v in pairs(o) do c[kk] = v end
      c.cost = math.floor(o.cost * m.officeCost / 500 + 0.5) * 500
      c.rent = math.floor(o.rent * m.rent / 10 + 0.5) * 10
      list[i] = c
    end
    scaled[k] = list
  end
  return list
end

-- Weeks of work a staff member needs before promotion from this skill level.
function B.promoWeeks(G, skill)
  return math.max(1, math.ceil((skill == 1 and 12 or 24) * mode.get(G).promo))
end

-- The current office row (name, seats, prestige, cost, rent).
function B.office(G) local l = B.offices(G); return l[G.office or 1] or l[1] end
-- Prestige points of the current office, 0 to 5.
function B.prestige(G) return B.office(G).prestige end
-- How many staff the current office can hold.
function B.seats(G) return B.office(G).seats end

-- Find a staff member by id, or nil.
function B.staffById(G, id)
  for _, s in ipairs(G.staff or {}) do if s.id == id then return s end end
  return nil
end

-- How much workload this handler ("bella" or a staff id) can carry.
function B.capOf(G, handler)
  if handler == "bella" then return B.BELLA_CAP end
  local s = B.staffById(G, handler)
  return s and B.SKILL[s.skill].cap or 0
end

-- Display name for a handler.
function B.nameOf(G, handler)
  if handler == "bella" then return "Bella (you)" end
  local s = B.staffById(G, handler)
  return s and s.name or "?"
end

-- Workload this handler carries now: SUM(demand + size) over their active clients.
function B.loadOf(G, handler)
  local n = 0
  for _, e in pairs(G.book or {}) do
    if e.status == "active" and (e.handler or "bella") == handler then n = n + e.demand + (e.size or 1) end
  end
  return n
end

-- Ids of the active clients this handler looks after, in a stable order.
function B.clientsOf(G, handler)
  local ids = {}
  for id, e in pairs(G.book or {}) do
    if e.status == "active" and (e.handler or "bella") == handler then ids[#ids + 1] = id end
  end
  table.sort(ids)
  return ids
end

-- everyone who can hold clients: "bella" first, then staff ids
function B.team(G)
  local t = { "bella" }
  for _, s in ipairs(G.staff or {}) do t[#t + 1] = s.id end
  return t
end

-- Workload the whole bureau can carry.
function B.totalCap(G)
  local n = B.BELLA_CAP
  for _, s in ipairs(G.staff or {}) do n = n + B.SKILL[s.skill].cap end
  return n
end

-- workload over each person's own capacity, summed
function B.overload(G)
  local over = 0
  for _, h in ipairs(B.team(G)) do over = over + math.max(0, B.loadOf(G, h) - B.capOf(G, h)) end
  return over
end

-- the team member with the most free room (prefers staff, so Bella stays light)
function B.bestHandler(G, need)
  local best, room = "bella", B.capOf(G, "bella") - B.loadOf(G, "bella") - (need or 0)
  for _, s in ipairs(G.staff or {}) do
    local r = B.capOf(G, s.id) - B.loadOf(G, s.id) - (need or 0)
    if r >= 0 and (r > room - 2 or room < 0) then best, room = s.id, r end
  end
  return best
end

-- Total weekly wage bill.
function B.wages(G)
  local n = 0
  for _, s in ipairs(G.staff or {}) do n = n + s.wage end
  return n
end

-- Wages plus rent, taken every Friday.
function B.weeklyCosts(G) return B.wages(G) + B.office(G).rent end

------------------------------------------------------------------------
-- hiring
------------------------------------------------------------------------
-- Invent one job applicant.
local function makeCandidate(G)
  local r = love.math.random
  local skill = 1
  local roll = r()
  -- better candidates apply to grander offices
  local p = B.prestige(G)
  if roll < 0.15 + p * 0.06 then skill = 3 elseif roll < 0.5 + p * 0.05 then skill = 2 end
  local base = B.SKILL[skill].wage
  return {
    name = FIRST[r(1, #FIRST)] .. " " .. LAST[r(1, #LAST)],
    skill = skill,
    wage = base + r(-2, 3) * 10,
    perk = PERKS[r(1, #PERKS)],
  }
end

-- Replace the applicants with three new ones.
function B.refreshCandidates(G)
  G.candidates = {}
  for i = 1, 3 do G.candidates[i] = makeCandidate(G) end
end

-- Can you hire now? Returns true, or false and the reason to show.
function B.canHire(G)
  if (G.money or 0) < 0 then return false, "Clear the overdraft before hiring." end
  if #G.staff >= B.seats(G) then return false, "No free desks. Upgrade the office for more seats." end
  return true
end

-- Hire applicant number index. Returns success and a message.
function B.hire(G, index)
  local c = G.candidates and G.candidates[index]
  if not c then return false, "That candidate has gone." end
  local ok, why = B.canHire(G)
  if not ok then return false, why end
  local s = { id = "s" .. G.nextStaffId, name = c.name, skill = c.skill, wage = c.wage,
    perk = c.perk, weeks = 0, hired = G.day }
  G.nextStaffId = G.nextStaffId + 1
  G.staff[#G.staff + 1] = s
  table.remove(G.candidates, index)
  log.info("Hired %s (%s)", s.name, B.SKILL[s.skill].name)
  return true, s.name .. " joins the herd! Give them some clients in the Client Book."
end

-- Remove a staff member. Their clients go back to Bella.
function B.letGo(G, id)
  for i, s in ipairs(G.staff) do
    if s.id == id then
      table.remove(G.staff, i)
      for _, e in pairs(G.book or {}) do
        if e.handler == id then e.handler = "bella" end
      end
      return true, s.name .. " has left. Their clients are back with you."
    end
  end
  return false, ""
end

------------------------------------------------------------------------
-- office
------------------------------------------------------------------------
-- The next office up, or nil at the top.
function B.nextOffice(G)
  return B.offices(G)[(G.office or 1) + 1]
end

-- Pay for and move to the next office. Returns success and a message.
function B.upgrade(G)
  local nxt = B.nextOffice(G)
  if not nxt then return false, "You're already at the top. Literally." end
  if (G.money or 0) < nxt.cost then
    return false, string.format("You need %s for the move.", util.money(nxt.cost))
  end
  G.money = G.money - nxt.cost
  G.office = G.office + 1
  log.info("Office upgraded to %s", nxt.name)
  return true, "Welcome to the " .. nxt.name .. "! More desks, more prestige."
end

------------------------------------------------------------------------
-- daily: staff do their clients' routine work
------------------------------------------------------------------------
-- feeFor(id) gives a typical task fee for that client.
-- Returns report lines, fees earned, list of { client, staffName } escalations.
function B.staffDay(G, feeFor)
  local lines, fees, escalations = {}, 0, {}
  local r = love.math.random
  for _, s in ipairs(G.staff or {}) do
    local load, cap = B.loadOf(G, s.id), B.capOf(G, s.id)
    local stretch = math.max(0, load - cap) * 0.05
    local done, slipped = 0, 0
    for _, id in ipairs(B.clientsOf(G, s.id)) do
      local e = G.book[id]
      -- about one task per client per day, more for demanding ones
      -- bigger clients mean more routine work (and more fees)
      local jobs = 1 + ((r() < ((e.demand + (e.size or 1)) / 10)) and 1 or 0)
      for _ = 1, jobs do
        local p = util.clamp(0.72 + 0.08 * s.skill - 0.05 * e.demand - stretch, 0.35, 0.97)
        if r() < p then
          done = done + 1
          fees = fees + feeFor(id)
          e.mood = util.clamp(e.mood + 3, 0, 100)
        else
          slipped = slipped + 1
          e.mood = util.clamp(e.mood - 6, 0, 100)
        end
      end
      -- tricky clients sometimes need the boss
      if e.demand >= 4 and r() < 0.12 and #escalations < 1 then
        escalations[#escalations + 1] = { client = id, staff = s.name }
      end
    end
    if done + slipped > 0 then
      lines[#lines + 1] = string.format("%s: %d done%s", s.name, done, slipped > 0 and string.format(", %d slipped", slipped) or "")
    end
  end
  return lines, fees, escalations
end

-- weekly: staff gain experience; new candidates apply
function B.weekly(G, news)
  for _, s in ipairs(G.staff or {}) do
    s.weeks = (s.weeks or 0) + 1
    if s.skill < 3 and s.weeks >= B.promoWeeks(G, s.skill) then
      s.skill = s.skill + 1
      s.weeks = 0
      s.wage = s.wage + 80
      if news then news(string.format("%s is now %s! (+capacity, +£80/wk wage)", s.name, B.SKILL[s.skill].name), "gold") end
    end
  end
  B.refreshCandidates(G)
end

return B
