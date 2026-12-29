-- League Table: where Buffalo Payroll ranks against a few hundred other firms.
-- Rival scores are invented (deterministic per firm, they grow a little each
-- day). The table is rebuilt only when the day or your score changes, so it
-- costs nothing per frame.

local util = require("src.core.util")
local log = require("src.core.log")
local F = require("src.data.firms")
local CB = require("src.game.clientbook")
local B = require("src.game.business")
local R = require("src.game.reviews")
local mode = require("src.game.mode")

local L = {}

L.YOU = "Buffalo Payroll"
L.NOTE = "Just for fun: rival scores are made up by the game."

-- tier: 3 = giants, 2 = national/regional, 1 = local
local rivals = nil

-- Daily growth by tier: local, national, giant. It compounds, so by day 1,000
-- locals are about 2.7 times bigger, nationals 2 times and giants 1.65 times.
local GROWTH = { 0.001, 0.0007, 0.0005 }

-- Turn a name into a number, so each firm always gets the same "random" traits.
local function hashName(s)
  local h = 7
  for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483646 end
  return h + 1
end

-- Add one rival. Its growth and wobble come from its name, so they never change between
-- games.
local function addRival(list, name, area, base, tier, fake)
  local r = util.rng(hashName(name))
  list[#list + 1] = {
    name = name, area = area, tier = tier, fake = fake or false,
    base = math.max(50, tonumber(base) or 500),
    growth = GROWTH[tier] * (0.6 + r:next() * 0.8),
    phase = r:next() * 6.28,
    wobble = 0.015 + r:next() * 0.03,
  }
end

-- Build the full rival list once: the firms listed in firms.lua, then 260 generated
-- local bureaus.
local function buildRivals()
  rivals = {}
  local seen = {}
  local function add(e, tier)
    if type(e) == "table" and type(e[1]) == "string" and not seen[e[1]] then
      seen[e[1]] = true
      addRival(rivals, e[1], e[2] or "", e[3], tier)
    end
  end
  for _, e in ipairs(F.giants or {}) do add(e, 3) end
  for _, e in ipairs(F.national or {}) do add(e, 2) end
  for _, e in ipairs(F.locals or {}) do add(e, 1) end
  -- made-up local bureaus, the same every game
  local r = util.rng(20260406)
  local combos = {}
  for _, a in ipairs(F.fakeFirst or {}) do
    for _, b in ipairs(F.fakeSecond or {}) do combos[#combos + 1] = a .. " " .. b end
  end
  for i = #combos, 2, -1 do
    local j = r:int(1, i)
    combos[i], combos[j] = combos[j], combos[i]
  end
  local towns = F.fakeTowns or { "Lancashire" }
  for i = 1, math.min(F.fakeCount or 0, #combos) do
    local name = combos[i]
    if not seen[name] then
      seen[name] = true
      -- most small bureaus are small: skew strengths low
      local s = r:next()
      addRival(rivals, name, towns[r:int(1, #towns)], 150 + math.floor(s * s * 2300), 1, true)
    end
  end
  log.info("League: %d rival firms", #rivals)
end

-- A rival's score on a given day: compound growth plus a gentle up-and-down wave.
function L.rivalScore(f, day)
  local d = math.max(0, (day or 1) - 1)
  local v = f.base * (1 + f.growth) ^ d * (1 + f.wobble * math.sin(d * 0.9 + f.phase))
  return math.floor(v)
end

-- Your score. Everything you do in the game feeds it, so it climbs much
-- faster than the rivals' slow growth. Future modules (expansion, apps, AI,
-- marketing) will add to it, which is how you reach the giants.
function L.playerScore(G)
  local t = G.totals or {}
  -- mostly "how big and well-run is the bureau now", plus a slow
  -- lifetime-experience trickle
  local s = (G.rep or 50) * 4
      + (G.book and (CB.weeklyValue(G) * 3 + #CB.active(G) * 80) or 0)
      + #(G.herd or {}) * 30
      + (G.staff and (#G.staff * 120 + B.prestige(G) * 1200) or 0)
      + (G.reviews and (R.rating(G) - 3) * 400 or 0)
      + (t.done or 0) * 2
      + (t.fees or 0) * 0.004
      + (t.battles or 0) * 3
      + (G.leads or 0) * 10
      + math.max(0, (G.day or 1) - 1) * 3
  -- a curve: small bureaus score low, so the climb is long and steady.
  -- scoreK (see mode.lua) sets how long: a bigger number means a slower climb
  s = math.max(s * s / mode.get(G).scoreK, s * 0.15)
  return math.max(0, math.floor(s))
end

local cache = { day = -1, score = -1, list = nil, you = 1 }
-- Sort order: highest points first, then name (ORDER BY pts DESC, name).
local function byScore(a, b)
  if a.pts == b.pts then return a.name < b.name end
  return a.pts > b.pts
end

-- returns the sorted list (rows: name, area, tier, pts, you) and your index
function L.table(G)
  if not rivals then buildRivals() end
  local day, score = G.day or 1, L.playerScore(G)
  if cache.list and cache.day == day and cache.score == score then return cache.list, cache.you end
  local list = cache.list or {}
  for i = 1, #rivals do
    local f = rivals[i]
    local row = list[i] or {}
    row.name, row.area, row.tier, row.you, row.fake = f.name, f.area, f.tier, false, f.fake
    row.pts = L.rivalScore(f, day)
    list[i] = row
  end
  local yi = #rivals + 1
  local me = list[yi] or {}
  me.name, me.area, me.tier, me.you, me.pts, me.fake = L.YOU, "Manchester", 0, true, score, false
  list[yi] = me
  for i = #list, yi + 1, -1 do list[i] = nil end
  table.sort(list, byScore)
  local you = 1
  for i = 1, #list do if list[i].you then you = i end end
  cache.day, cache.score, cache.list, cache.you = day, score, list, you
  return list, you
end

-- Your position and the number of firms in the table.
function L.rank(G)
  local list, you = L.table(G)
  return you, #list
end

-- call at the end of each day: remembers yesterday's rank for the arrows
function L.recordDay(G)
  G.league = G.league or {}
  local rank, total = L.rank(G)
  local prev = G.league.rank
  G.league.prev = prev
  G.league.rank = rank
  G.league.best = math.min(G.league.best or rank, rank)
  return rank, total, prev and (prev - rank) or 0
end

return L
