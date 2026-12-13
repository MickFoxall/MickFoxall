-- The town of "Millbrook Quays" (fictional, Manchester-flavoured): canal, mills,
-- a tram line through the high street, client shops and a park.
-- Coordinates are in 16x16 tiles. Map is 48 x 34 tiles.

local M = {}

M.W, M.H = 48, 34

-- terrain codes: g grass, f flowers, p pavement, K pavement+kerb (road below),
-- k pavement+kerb (road above), c plaza, r road, t tram rail, w water, b bridge,
-- h hedge (solid), x hoarding (solid)
M.ops = {
  { "g", 0, 0, 48, 34 },
  { "p", 0, 5, 48, 1 },      -- towpath
  { "w", 0, 6, 48, 2 },      -- canal
  { "b", 13, 6, 3, 2 },      -- bridge
  { "p", 0, 8, 48, 1 },      -- canal-side pavement
  { "c", 10, 9, 9, 5 },      -- plaza
  { "K", 0, 14, 48, 1 },     -- high street pavement (north)
  { "r", 0, 15, 48, 3 },     -- road
  { "t", 0, 16, 48, 1 },     -- tram line
  { "k", 0, 18, 48, 1 },     -- high street pavement (south)
  { "p", 12, 19, 2, 5 },     -- alley
  { "p", 27, 19, 3, 5 },     -- alley 2
  { "p", 0, 24, 48, 1 },     -- south pavement
  { "p", 20, 25, 2, 8 },     -- park path (vertical)
  { "p", 3, 29, 42, 1 },     -- park path (horizontal)
  { "w", 30, 26, 6, 3 },     -- pond
  { "f", 4, 26, 4, 2 },
  { "f", 24, 26, 3, 2 },
  { "f", 40, 31, 4, 1 },
  { "f", 30, 10, 3, 1 },
  { "h", 0, 33, 48, 1 },     -- hedge border
  { "x", 39, 19, 8, 5 },     -- construction hoarding (future district!)
}

-- buildings: kind mill | shop | hq | houses
M.buildings = {
  { id = "mill1", kind = "mill", x = 1, y = 0, w = 12, h = 5, chimney = 3 },
  { id = "mill2", kind = "mill", x = 17, y = 0, w = 12, h = 5, chimney = 26 },
  { id = "mill3", kind = "mill", x = 32, y = 0, w = 15, h = 5, chimney = 35 },
  { id = "cobble", kind = "shop", client = "cobble", x = 3, y = 9, w = 7, h = 5, door = 6 },
  { id = "hq", kind = "hq", x = 19, y = 9, w = 10, h = 5, door = 23 },
  { id = "velvet", kind = "shop", client = "velvet", x = 34, y = 9, w = 8, h = 5, door = 37 },
  { id = "torque", kind = "shop", client = "torque", x = 4, y = 19, w = 8, h = 5, door = 7 },
  { id = "terrace", kind = "houses", x = 14, y = 19, w = 13, h = 5, doors = { 15, 18, 21, 24 } },
  { id = "littleherd", kind = "shop", client = "littleherd", x = 30, y = 19, w = 8, h = 5, door = 33 },
}

-- props: tree (2 tall), lamp (2 tall), bench, postbox, bin
M.props = {
  { "tree", 3, 26 }, { "tree", 8, 31 }, { "tree", 14, 26 }, { "tree", 26, 31 },
  { "tree", 38, 31 }, { "tree", 44, 26 }, { "tree", 17, 31 }, { "tree", 10, 26 },
  { "tree", 30, 11 }, { "tree", 32, 13 }, { "tree", 1, 21 }, { "tree", 45, 13 },
  { "lamp", 2, 14 }, { "lamp", 12, 14 }, { "lamp", 17, 14 }, { "lamp", 30, 14 }, { "lamp", 44, 14 },
  { "lamp", 10, 24 }, { "lamp", 26, 24 }, { "lamp", 36, 24 },
  { "lamp", 9, 5 }, { "lamp", 30, 5 },
  { "bench", 18, 28 }, { "bench", 23, 28 }, { "bench", 29, 30 },
  { "postbox", 11, 18 }, { "bin", 35, 18 }, { "bin", 5, 8 },
}

-- named standing spots for character schedules
M.anchors = {
  cobble_front = { 7, 14 },
  velvet_front = { 38, 14 },
  torque_front = { 8, 24 },
  littleherd_front = { 34, 24 },
  park_bench = { 18, 29 },
  park_bench2 = { 23, 29 },
  park_pond = { 33, 29 },
  park_path = { 21, 27 },
  bridge = { 14, 7 },
  plaza = { 14, 11 },
  towpath_w = { 6, 5 },
  towpath_e = { 40, 5 },
  hq_door = { 23, 14 },
}

-- collectable sunglasses
M.pickups = {
  { id = "shades_towpath", x = 44, y = 5 },
  { id = "shades_pond", x = 36, y = 29 },
  { id = "shades_alley", x = 12, y = 22 },
}

M.signs = {
  "Millbrook Quays Canal. No swimming. Ducks only.",
  "COMING SOON: The Docklands District. New clients, new chaos!",
}

return M
