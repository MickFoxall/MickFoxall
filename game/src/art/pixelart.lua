-- Hand-made ASCII pixel art. Each character is a palette code (see palette.chars)
-- or a per-sprite remap code. "." is transparent. All original artwork.

local A = {}

------------------------------------------------------------------------
-- Bella the Bison (player), 16x16. Rows 14-15 are legs (swapped per frame).
------------------------------------------------------------------------
A.bisonDown = {
  "..h..........h..",
  ".hh...kkkk...hh.",
  ".hh.kkMMMMkk.hh.",
  "..hkMMmMMMMMkh..",
  "..kbMMMMMMMMbk..",
  ".kbppppppppppbk.",
  ".kbpllwppllwpbk.",
  ".kbplllbblllpbk.",
  ".kbbpppbbpppbbk.",
  "..kbbSSSSSSbbk..",
  "..kMbSnSSnSbMk..",
  ".kMMMbbSSbbMMMk.",
  ".kMbMbMMMMbMbMk.",
  "..kbbbbmbbbbbk..",
  "..kbbk....kbbk..",
  "..kkkk....kkkk..",
}
A.bisonDownLegsA = { "..kkkk....kbbk..", "..........kkkk.." }
A.bisonDownLegsB = { "..kbbk....kkkk..", "..kkkk.........." }

A.bisonUp = {
  "..h..........h..",
  ".hh...kkkk...hh.",
  ".hh.kkMMMMkk.hh.",
  "..hkMMMMMmMMkh..",
  "..kbMMMMMMMMbk..",
  ".kbMMMMMMMMMMbk.",
  ".kbppMMMMMMppbk.",
  ".kbbMMMMMMMMbbk.",
  ".kbbbMMMMMMbbbk.",
  "..kbbbbbbbbbbk..",
  "..kbbmbbbbbbbk..",
  ".kbbbbbbbbbbbbk.",
  ".kbbbbbccbbbbbk.",
  "..kbbbbkkbbbbk..",
  "..kbbk....kbbk..",
  "..kkkk....kkkk..",
}
A.bisonUpLegsA = A.bisonDownLegsA
A.bisonUpLegsB = A.bisonDownLegsB

-- facing right (left = mirrored)
A.bisonSide = {
  "...........h....",
  "..........hh....",
  "......kkkkhkk...",
  ".....kMMMMMMMk..",
  "....kMMMMMMbbbk.",
  "...kMMMMMMppppp.",
  "..kMMMmMMMbpllpk",
  ".kMMMMMMMMbbllbk",
  ".kbbbbbMMMbbbSSk",
  "kkbbbbbbMMbbSSnk",
  ".kbbmbbbbMbbkSSk",
  ".kbbbbbbbbMMMkk.",
  "..kbbbbcbbbMMk..",
  "..kbbbbbbbbbk...",
  "..kbbk...kbbk...",
  "..kkkk...kkkk...",
}
A.bisonSideLegsA = { ".kbbk.....kbbk..", ".kkkk.....kkkk.." }
A.bisonSideLegsB = { "...kbbk.kbbk....", "...kkkk.kkkk...." }

------------------------------------------------------------------------
-- Townsfolk template, 16x16. Remap: H hair, F skin, G skin shade,
-- U top, V top shade, W trousers/skirt, O shoes
------------------------------------------------------------------------
A.npcDown = {
  "................",
  ".....kkkkkk.....",
  "....kHHHHHHk....",
  "...kHHHHHHHHk...",
  "...kHHFFFFHHk...",
  "...kFFkFFkFFk...",
  "...kFFFFFFFFk...",
  "....kFFGGFFk....",
  "....kVUUUUVk....",
  "...kUUUUUUUUk...",
  "..kFUUUUUUUUFk..",
  "..kFVUUUUUUVFk..",
  "...kWWWWWWWWk...",
  "...kWWWkkWWWk...",
  "...kWWk..kWWk...",
  "...kOOk..kOOk...",
}
A.npcDownLegsA = { "...kWWk..kOOk...", "...kOOk........." }
A.npcDownLegsB = { "...kOOk..kWWk...", ".........kOOk..." }

A.npcUp = {
  "................",
  ".....kkkkkk.....",
  "....kHHHHHHk....",
  "...kHHHHHHHHk...",
  "...kHHHHHHHHk...",
  "...kHHHHHHHHk...",
  "...kFHHHHHHFk...",
  "....kFFFFFFk....",
  "....kVUUUUVk....",
  "...kUUUUUUUUk...",
  "..kFUUUUUUUUFk..",
  "..kFVUUUUUUVFk..",
  "...kWWWWWWWWk...",
  "...kWWWkkWWWk...",
  "...kWWk..kWWk...",
  "...kOOk..kOOk...",
}
A.npcUpLegsA = A.npcDownLegsA
A.npcUpLegsB = A.npcDownLegsB

A.npcSide = {
  "................",
  "....kkkkkk......",
  "...kHHHHHHk.....",
  "..kHHHHHHHHk....",
  "..kHHHHHFFFk....",
  "..kHHHHFFkFk....",
  "..kHHHFFFFFFk...",
  "...kHFFFGFFk....",
  "....kVUUUVk.....",
  "...kUUUUUUk.....",
  "...kUUFUUVk.....",
  "...kUUFUUUk.....",
  "...kWWWWWWk.....",
  "...kWWWWWWk.....",
  "....kWWWk.......",
  "....kOOOOk......",
}
A.npcSideLegsA = { "...kWk.kWk......", "..kOOk.kOOk....." }
A.npcSideLegsB = A.npcSideLegsA

------------------------------------------------------------------------
-- Icons
------------------------------------------------------------------------
A.heart = {
  ".mm.mm.",
  "mmmmmmm",
  "mmmmmmm",
  ".mmmmm.",
  "..mmm..",
  "...m...",
}
A.heartEmpty = {
  ".DD.DD.",
  "DDDDDDD",
  "DDDDDDD",
  ".DDDDD.",
  "..DDD..",
  "...D...",
}
A.star = {
  "...g...",
  "...g...",
  "ggggggg",
  ".ggggg.",
  "..ggg..",
  ".gg.gg.",
  ".g...g.",
}
A.coin = {
  "..ggg..",
  ".gyyyg.",
  "gyggggg",
  "gyggggg",
  "ggggggg",
  ".ggggg.",
  "..ggg..",
}
A.shades = {
  "ppppp.ppppp",
  "pllwpppllwp",
  "plllp.plllp",
  ".ppp...ppp.",
}
A.sun = {
  "....g....",
  ".g.ggg.g.",
  "..ggggg..",
  "ggggggggg",
  "..ggggg..",
  ".g.ggg.g.",
  "....g....",
}
A.cloud = {
  "..eee....",
  ".eeeeeee.",
  "eeeeeeeee",
  "deeeeeeed",
  ".ddddddd.",
}
A.rainCloud = {
  "..ddd....",
  ".ddddddd.",
  "ddddddddd",
  "DdddddddD",
  ".DDDDDDD.",
  "t..t..t..",
  ".t..t..t.",
}
A.payslip = {
  "eeeeeee",
  "edddeee",
  "eeeeeee",
  "eddddde",
  "eeeeeee",
  "eddddde",
  "eeeemme",
  "eeeeeee",
}
A.bubble = {
  ".eeeee.",
  "eeeeeee",
  "ededede",
  "eeeeeee",
  ".eee...",
  ".e.....",
}
A.gremlinMini = {
  "t.....t",
  "tt.t.tt",
  "ttttttt",
  "twkttwk",
  "ttttttt",
  "tkkkkkt",
  ".ttttt.",
}
A.arrow = {
  "..LLL..",
  "..LLL..",
  "..LLL..",
  "LLLLLLL",
  ".LLLLL.",
  "..LLL..",
  "...L...",
}
A.sparkle1 = {
  "..w..",
  "..w..",
  "wwwww",
  "..w..",
  "..w..",
}
A.sparkle2 = {
  ".....",
  "..w..",
  ".www.",
  "..w..",
  ".....",
}
A.tick = {
  "......g",
  ".....gg",
  "g...gg.",
  "gg.gg..",
  ".ggg...",
  "..g....",
}

------------------------------------------------------------------------
-- Neon shop signs (X = neon colour, Y = second colour)
------------------------------------------------------------------------
A.signCup = {
  "...X.X......",
  "....X.X.....",
  "............",
  ".XXXXXXXX...",
  ".XXXXXXXXXX.",
  ".XXXXXXXX.X.",
  "..XXXXXXXX..",
  "...XXXXXX...",
}
A.signGear = {
  "....XX....",
  ".X.XXXX.X.",
  "..XXXXXX..",
  "XXXX..XXXX",
  "XXXX..XXXX",
  "..XXXXXX..",
  ".X.XXXX.X.",
  "....XX....",
}
A.signBlocks = {
  "...XXXX...",
  "...X..X...",
  "...XXXX...",
  "XXXX.XXXX.",
  "X..X.X..X.",
  "XXXX.XXXX.",
}
A.signCocktail = {
  "XXXXXXXXX",
  ".XXXXXXX.",
  "..XXXXX..",
  "...XXX...",
  "....X....",
  "....X....",
  "..XXXXX..",
}
A.signShades = {
  "XXXXXXXXXXXXXXXX",
  "XYYYYYXXXXYYYYYX",
  "XYYYYYX..XYYYYYX",
  ".XYYYX....XYYYX.",
  "..XXX......XXX..",
}

return A
