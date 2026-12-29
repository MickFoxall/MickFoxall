-- Game length, chosen at New Game. "Complete" = reach #1 in the League Table.
-- One game day takes about 5-6 minutes, so roughly 11 game days per hour.
--
--   quick   ~1 hour a day for a week     (~7 h,  ~75 game days)
--   medium  ~1 hour a day for a month    (~30 h, ~330 game days)
--   long    ~1 hour a day for two months (~60 h, ~650 game days)
--
-- Each mode tunes the pace of growth (office costs, promotions, how fast
-- clients arrive) and how the league score is scaled, so #1 lands near the
-- target. Saves from before modes existed play as "long".

local M = {}

M.ORDER = { "quick", "medium", "long" }

M.MODES = {
  quick = {
    name = "Quick", days = 75,
    blurb = "About a week of an hour a day. Fast growth, cheap offices.",
    officeCost = 0.25, rent = 0.45, promo = 0.25, leadsPer = 1, extraEnquiries = 1, maxEnquiries = 4,
    scoreK = 9500,
  },
  medium = {
    name = "Medium", days = 330,
    blurb = "About a month of an hour a day. A steady climb.",
    officeCost = 0.5, rent = 0.7, promo = 0.6, leadsPer = 2, extraEnquiries = 0, maxEnquiries = 3,
    scoreK = 30000,
  },
  long = {
    name = "Long", days = 650,
    blurb = "About two months of an hour a day. The full stampede.",
    officeCost = 1.0, rent = 1.0, promo = 1.0, leadsPer = 3, extraEnquiries = 0, maxEnquiries = 3,
    scoreK = 46000,
  },
}

-- The settings row for this game's length.
function M.get(G)
  return M.MODES[(G and G.mode) or "long"] or M.MODES.long
end

-- The name of this game's length ("quick", "medium" or "long").
function M.key(G)
  local k = G and G.mode
  if M.MODES[k] then return k end
  return "long"
end

return M
