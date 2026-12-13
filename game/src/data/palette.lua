-- The whole game palette, built out from the buffalopayroll.co.uk colours.
-- Every colour in the game should come from here.

local hex = require("src.core.util").hex

local P = {
  -- brand
  bg        = hex("#0f0c22"), -- deep indigo background
  bg2       = hex("#161230"),
  navy      = hex("#1b1640"), -- panels
  navy2     = hex("#251f48"),
  border    = hex("#362f5c"),
  magenta   = hex("#c637c9"),
  magentaHi = hex("#d838c9"),
  coral     = hex("#d6405a"),
  lilac     = hex("#e28bf0"),
  violet    = hex("#8f7de8"),
  teal      = hex("#2cc4b5"),
  tealDark  = hex("#1d8f86"),
  white     = hex("#ffffff"),
  text      = hex("#eae7f7"),
  muted     = hex("#a8a2c6"),
  faint     = hex("#6e6894"),
  pink      = hex("#f0b3e6"),
  tagPink   = hex("#f0b7ef"), -- tagline italic colour on the website
  hotPink   = hex("#f05cc8"), -- sunglasses frames
  gold      = hex("#f5c04a"),
  ink       = hex("#07061a"), -- outlines / letterbox
  good      = hex("#4fd18b"),
  bad       = hex("#ff5d73"),
}

-- Single-character codes used by the ASCII pixel art (src/art/pixelart.lua)
P.chars = {
  ["k"] = "#0a0818", -- outline
  ["b"] = "#4a2c4f", -- bison fur
  ["B"] = "#3a2140", -- bison fur shadow
  ["M"] = "#6e3d66", -- bison mane (lighter)
  ["m"] = "#c637c9", -- magenta powder
  ["c"] = "#d6405a", -- coral powder
  ["h"] = "#efe3cf", -- horn
  ["p"] = "#f05cc8", -- sunglasses frame (hot pink)
  ["l"] = "#2a1747", -- lens
  ["w"] = "#ffffff", -- white glint
  ["S"] = "#8a5a74", -- snout
  ["n"] = "#1a0f22", -- nostril
  ["g"] = "#f5c04a", -- gold
  ["t"] = "#2cc4b5", -- teal
  ["v"] = "#8f7de8", -- violet
  ["L"] = "#e28bf0", -- lilac
  ["P"] = "#f0b3e6", -- pale pink
  ["y"] = "#ffe08a", -- light yellow
  ["r"] = "#ff5d73", -- red
  ["e"] = "#eae7f7", -- off white
  ["d"] = "#6e6894", -- dim grey-violet
  ["D"] = "#362f5c", -- dark border
}

return P
