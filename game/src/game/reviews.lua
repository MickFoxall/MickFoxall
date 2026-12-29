-- Hoofprint Reviews: a review site for bureaus AND clients.
--
-- Clients' star ratings hint at what they're like to work with: high-rated
-- clients are usually easier, but ratings are only what people say, so
-- nothing is guaranteed. Your bureau's rating comes from your own clients'
-- reviews (their mood, plus a nudge from office prestige) and feeds your
-- bids and the league.
--
-- Only made-up bureaus get star ratings here. Real firms in the league have
-- points only: the game doesn't invent reviews about real businesses.

local util = require("src.core.util")

local R = {}

R.SITE = "Hoofprint Reviews"
local KEEP = 30           -- reviews kept in the save
local WINDOW = 20         -- the rating is the average of the latest reviews

local BUREAU_TEXT = {
  [5] = { "Accurate, on time, every time. Faster than a stampede!", "Sorted our tax code gremlin in minutes.",
          "Payslips so tidy I framed one.", "Answer the phone on the first ring. Unheard of!" },
  [4] = { "Really good. The odd slow reply, but always sorted.", "Friendly team, sensible advice. Would recommend.",
          "Solid service. Love the sunglasses." },
  [3] = { "Fine. Did the job. Not much sparkle.", "Okay, but we had to chase this month.",
          "Decent, if a bit stretched lately." },
  [2] = { "Missed a deadline and we had to chase twice.", "Slow to answer. Not impressed.",
          "They seem far too busy for us." },
  [1] = { "Payroll late. Staff fuming. Shades won't fix this.", "Never again. Took our payroll elsewhere.",
          "Rude awakening. And a rude goodbye." },
}

local CLIENT_TEXT = {
  high = { "Organised, polite and pays on time.", "Timesheets in early. A dream to work with.",
           "Lovely team, clear instructions.", "Pays early and says thank you!" },
  mid  = { "Mostly fine, the odd last-minute change.", "Pays okay, needs a bit of chasing.",
           "Busy, but fair." },
  low  = { "Constant changes at 4:59pm.", "Disputes every invoice.", "Rings at all hours. All of them.",
           "Expect a LOT of 'quick ones'." },
}

------------------------------------------------------------------------
-- your bureau
------------------------------------------------------------------------
-- Give a new game four starter reviews.
function R.init(G)
  if G.reviews then return end
  G.reviews = {
    { stars = 5, text = "Best barm cakes AND best payroll on the street.", who = "Cobble & Crumb", day = 1 },
    { stars = 4, text = "Kept our garage payroll purring.", who = "Torque Town", day = 1 },
    { stars = 4, text = "Patient with our glitter-covered timesheets.", who = "Little Herd", day = 1 },
    { stars = 4, text = "Fast, fun and always on time.", who = "Velvet Tram", day = 1 },
  }
end

-- Add a review to the top of the list. Text is picked at random for the star level if
-- none is given.
function R.add(G, stars, who, text)
  stars = util.clamp(math.floor(stars + 0.5), 1, 5)
  text = text or util.pick(BUREAU_TEXT[stars])
  G.reviewTotal = (G.reviewTotal or 0) + 1
  table.insert(G.reviews, 1, { stars = stars, text = text, who = who or "A client", day = G.day })
  while #G.reviews > KEEP do table.remove(G.reviews) end
end

-- average of the latest reviews, softened with a 4.0 starting point
function R.rating(G)
  local sum, n = 4.0 * 2, 2
  for i = 1, math.min(WINDOW, #(G.reviews or {})) do
    sum = sum + G.reviews[i].stars
    n = n + 1
  end
  return sum / n
end

-- Number of reviews shown on screen: the four starters plus all those since.
function R.count(G) return 4 + (G.reviewTotal or 0) end

-- Stars a client would give: 20 points of mood per star, and sometimes one extra for a
-- prestigious office.
local function starsFromMood(mood, prestige)
  local s = 1
  if mood >= 80 then s = 5 elseif mood >= 60 then s = 4 elseif mood >= 40 then s = 3 elseif mood >= 20 then s = 2 end
  -- a grander office makes a good impression
  if s < 5 and love.math.random() < prestige * 0.06 then s = s + 1 end
  return s
end

-- weekly: some clients leave a review based on how they feel
function R.weekly(G, activeIds, clients, prestige, news)
  local wrote = 0
  for _, id in ipairs(activeIds) do
    local e = G.book[id]
    if love.math.random() < 0.45 then
      R.add(G, starsFromMood(e.mood, prestige), clients[id].short)
      wrote = wrote + 1
    end
  end
  if wrote > 0 and news then
    news(string.format("%d new review%s on %s. Rating now %.1f stars.", wrote, wrote == 1 and "" or "s", R.SITE, R.rating(G)), "pink")
  end
end

------------------------------------------------------------------------
-- clients
------------------------------------------------------------------------
-- Called when a client first enquires: a public rating that leans on how
-- they really are (demand/pay) but with plenty of noise.
function R.rateClient(e)
  local q = 5.3 - 0.55 * e.demand + 0.12 * e.pay + (love.math.random() - 0.5) * 1.4
  e.stars = util.clamp(math.floor(q * 10 + 0.5) / 10, 1.4, 5.0)
  e.reviewCount = love.math.random(4, 90)
  local bucket = (e.stars >= 4) and "high" or ((e.stars >= 3) and "mid" or "low")
  local list = CLIENT_TEXT[bucket]
  local a = love.math.random(1, #list)
  local b = (a % #list) + 1
  e.quotes = { list[a], list[b] }
end

------------------------------------------------------------------------
-- made-up bureaus: a stable star rating from the name
------------------------------------------------------------------------
-- A fixed star rating for a made-up bureau, worked out from its name.
function R.bureauStars(name)
  local h = 0
  for i = 1, #name do h = (h * 33 + name:byte(i)) % 100003 end
  return 3.1 + (h % 19) / 10      -- 3.1 .. 4.9
end

return R
