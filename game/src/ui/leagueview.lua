-- League Table screen (opened from the pause menu).
--   Up/Down scroll, L/R page, X jump to you, B (or A) close.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")
local league = require("src.game.league")

local V = {}

local ROWS = 11
local ROW_H = 13
local TOP_Y = 52
local NAME_X, NAME_W = 56, 150
local TIER_COL = { [0] = P.hotPink, [1] = P.teal, [2] = P.lilac, [3] = P.gold }
local TIER_NAME = { [1] = "Local", [2] = "National", [3] = "Giant" }

local list, you, top = nil, 1, 1
local short = {}        -- name -> name trimmed to fit the column (built once)
local numCache = {}     -- number -> "12,345"
local header = ""
local goalText = ""

-- 12345 to "12,345", remembering the result because this runs for every row every
-- frame.
local function commas(n)
  local s = numCache[n]
  if s then return s end
  s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  if s:sub(1, 1) == "," then s = s:sub(2) end
  numCache[n] = s
  return s
end

-- Shorten a name with "..." if it is too wide for its column (also remembered).
local function fit(name, style)
  local key = style .. name
  local s = short[key]
  if s then return s end
  s = name
  if gfx.textWidth(style, s) > NAME_W then
    while #s > 1 and gfx.textWidth(style, s .. "...") > NAME_W do s = s:sub(1, -2) end
    s = s .. "..."
  end
  short[key] = s
  return s
end

-- Keep the scroll position inside the list.
local function clampTop()
  local maxTop = math.max(1, #list - ROWS + 1)
  if top < 1 then top = 1 end
  if top > maxTop then top = maxTop end
end

-- Scroll so your own row is in the middle.
local function centreOnYou()
  top = you - math.floor(ROWS / 2)
  clampTop()
end

-- Fetch the table and prepare the headings.
function V.open(G)
  list, you = league.table(G)
  local m = require("src.game.mode").get(G)
  goalText = G.wonDay and string.format("You reached #1 on day %d (%s game). Stay on top!", G.wonDay, m.name)
    or string.format("Goal: reach #1 to become the ultimate bureau  ·  %s game", m.name)
  short = {}   -- fonts may have changed size since last time
  centreOnYou()
  local best = G.league and G.league.best
  header = string.format("You are #%d of %d%s", you, #list,
    best and best < you and string.format("   ·   best #%d", best) or "")
end

-- returns true when the screen should close
function V.update(dt)
  if not list then return true end
  if input.rep.down then top = top + 1; clampTop() end
  if input.rep.up then top = top - 1; clampTop() end
  if input.rep.r then top = top + ROWS; clampTop(); audio.play("move") end
  if input.rep.l then top = top - ROWS; clampTop(); audio.play("move") end
  if input.pressed.x then centreOnYou(); audio.play("select") end
  if input.pressed.b or input.pressed.a or input.pressed.start then
    audio.play("back")
    return true
  end
  return false
end

-- Draw the visible rows, scroll bar and colour key.
function V.draw()
  if not list then return end
  local lg = love.graphics
  ui.dim(0.6)
  ui.panel(12, 10, 296, 220)
  gfx.glowText("LEAGUE TABLE", 22, 14, "head", P.white, P.magenta)
  gfx.text(goalText, 22, 30, "tiny", P.muted)
  gfx.text(header, 298, 17, "smallb", P.hotPink, "right")

  -- column headings
  gfx.text("#", 46, 41, "tiny", P.faint, "right")
  gfx.text("FIRM", NAME_X, 41, "tiny", P.faint)
  gfx.text("AREA", 214, 41, "tiny", P.faint)
  gfx.text("POINTS", 298, 41, "tiny", P.faint, "right")

  for r = 0, ROWS - 1 do
    local i = top + r
    local row = list[i]
    if not row then break end
    local y = TOP_Y + r * ROW_H
    local col = TIER_COL[row.tier] or P.text
    if row.you then
      lg.setColor(P.magenta[1], P.magenta[2], P.magenta[3], 0.35)
      lg.rectangle("fill", 16, y - 1, 288, ROW_H - 1)
      lg.setColor(1, 1, 1, 1)
      atlas.draw("shades", 17, y + 2)
    else
      lg.setColor(col[1], col[2], col[3], 0.9)
      lg.rectangle("fill", 20, y + 4, 3, 3)
      lg.setColor(1, 1, 1, 1)
    end
    local style = row.you and "bold" or "body"
    gfx.text(tostring(i), 46, y, "smallb", row.you and P.white or P.muted, "right")
    gfx.text(fit(row.you and (row.name .. " (you)") or row.name, style), NAME_X, y - 1, style, row.you and P.white or P.text)
    gfx.text(row.area or "", 214, y + 1, "small", P.muted)
    gfx.text(commas(row.pts), 298, y, "smallb", row.you and P.white or col, "right")
  end

  -- scroll bar
  local trackH = ROWS * ROW_H
  local h = math.max(6, math.floor(trackH * ROWS / #list))
  local y = TOP_Y + math.floor((trackH - h) * (top - 1) / math.max(1, #list - ROWS))
  lg.setColor(P.border[1], P.border[2], P.border[3], 1)
  lg.rectangle("fill", 302, TOP_Y, 2, trackH)
  lg.setColor(P.lilac[1], P.lilac[2], P.lilac[3], 1)
  lg.rectangle("fill", 302, y, 2, h)
  lg.setColor(1, 1, 1, 1)

  -- key
  local kx = 22
  for t = 3, 1, -1 do
    local c = TIER_COL[t]
    lg.setColor(c[1], c[2], c[3], 1)
    lg.rectangle("fill", kx, 202, 3, 3)
    lg.setColor(1, 1, 1, 1)
    gfx.text(TIER_NAME[t], kx + 6, 199, "tiny", P.muted)
    kx = kx + 46
  end
  gfx.text(league.NOTE, 298, 199, "tiny", P.faint, "right")
  gfx.text("Up/Down scroll  ·  L/R page  ·  X find you  ·  B close", 160, 214, "tiny", P.muted, "center")
end

return V
