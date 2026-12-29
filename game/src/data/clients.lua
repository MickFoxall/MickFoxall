-- The four town clients (the "herd"). All fictional.
--   short, kind       names used where space is tight, and the type of business
--   owner, ownerId    the owner's name, and their id in people.lua
--   sign, neon        shop sign sprite (pixelart.lua) and its colour
--   staff             names used in tasks and on the payslip trays (at least 3)
--   stats             shown on the My Herd screen, for flavour only
--   ability           battle bonus, worked out in src/states/battle.lua
-- clientbook.lua adds the remote clients to this same table when the game runs.

local C = {}

C.order = { "cobble", "torque", "littleherd", "velvet" }

C.cobble = {
  name = "Cobble & Crumb Café", short = "Cobble & Crumb", kind = "Café",
  owner = "Marnie Crumb", ownerId = "marnie",
  sign = "signCup", neon = "#2cc4b5",
  staff = { "Aisha", "Dev", "Gaz" },
  stats = { acc = 6, spd = 4, charm = 8, pat = 5 },
  ability = { id = "biscuit", name = "Biscuit Break", desc = "Sometimes restores composure in query battles." },
  blurb = "Best barm cakes this side of the canal.",
}

C.torque = {
  name = "Torque Town Garage", short = "Torque Town", kind = "Garage",
  owner = "Kev Sprocket", ownerId = "kev",
  sign = "signGear", neon = "#f5c04a",
  staff = { "Bryn", "Shaz", "Tomasz" },
  stats = { acc = 5, spd = 7, charm = 4, pat = 6 },
  ability = { id = "quickfix", name = "Quick Fix", desc = "Extra damage against Data queries." },
  blurb = "MOTs, tyres and a radio stuck on 80s hits.",
}

C.littleherd = {
  name = "Little Herd Nursery", short = "Little Herd", kind = "Nursery",
  owner = "Wendy Wobble", ownerId = "wendy",
  sign = "signBlocks", neon = "#e28bf0",
  staff = { "Priya", "Lou", "Femi" },
  stats = { acc = 7, spd = 3, charm = 7, pat = 9 },
  ability = { id = "storytime", name = "Story Time", desc = "Extra damage against Panic queries." },
  blurb = "Finger paint, naps and a LOT of glitter.",
}

C.velvet = {
  name = "The Velvet Tram", short = "Velvet Tram", kind = "Bar",
  owner = "Rosa Neon", ownerId = "rosa",
  sign = "signCocktail", neon = "#c637c9",
  staff = { "Jules", "Mo", "Kat" },
  stats = { acc = 4, spd = 8, charm = 9, pat = 3 },
  ability = { id = "happyhour", name = "Happy Hour", desc = "Shades power-ups hit even harder." },
  blurb = "Neon, mocktails and karaoke on Thursdays.",
}

return C
