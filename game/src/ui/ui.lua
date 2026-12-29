-- Neon UI drawing helpers (inside the 320x240 canvas)

local P = require("src.data.palette")
local atlas = require("src.art.atlas")

local ui = {}
local lg = love.graphics

-- Set the drawing colour from a palette entry, with optional transparency.
local function setc(c, a)
  lg.setColor(c[1], c[2], c[3], (c[4] or 1) * (a or 1))
end
ui.setc = setc

-- Panel: navy fill, violet border, soft magenta outer glow
function ui.panel(x, y, w, h, alpha, glow)
  alpha = alpha or 1
  x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
  local g = glow or P.magenta
  setc(g, 0.12 * alpha)
  lg.rectangle("fill", x - 2, y - 1, w + 4, h + 2)
  lg.rectangle("fill", x - 1, y - 2, w + 2, h + 4)
  setc(g, 0.35 * alpha)
  lg.rectangle("fill", x - 1, y, w + 2, h)
  lg.rectangle("fill", x, y - 1, w, h + 2)
  setc(P.navy, 0.94 * alpha)
  lg.rectangle("fill", x + 1, y + 1, w - 2, h - 2)
  setc(P.violet, alpha)
  lg.rectangle("fill", x + 1, y, w - 2, 1)
  lg.rectangle("fill", x + 1, y + h - 1, w - 2, 1)
  lg.rectangle("fill", x, y + 1, 1, h - 2)
  lg.rectangle("fill", x + w - 1, y + 1, 1, h - 2)
  lg.setColor(1, 1, 1, 1)
end

-- Lilac -> violet gradient pill (selected menu item)
function ui.pill(x, y, w, h, alpha)
  alpha = alpha or 1
  x, y = math.floor(x), math.floor(y)
  lg.setColor(1, 1, 1, alpha)
  local q = atlas.q("gradient")
  if q then lg.draw(atlas.image, q, x + 1, y, 0, (w - 2) / 32, h) end
  lg.setColor(1, 1, 1, 1)
  lg.rectangle("fill", x, y + 1, 1, h - 2)
  lg.setColor(P.violet[1], P.violet[2], P.violet[3], alpha)
  lg.rectangle("fill", x + w - 1, y + 1, 1, h - 2)
  lg.setColor(1, 1, 1, 1)
end

-- Horizontal bar (hp, timers)
function ui.bar(x, y, w, h, t, col, back)
  t = math.max(0, math.min(1, t))
  setc(P.ink)
  lg.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
  setc(back or P.bg2)
  lg.rectangle("fill", x, y, w, h)
  setc(col or P.teal)
  lg.rectangle("fill", x, y, math.floor(w * t + 0.5), h)
  lg.setColor(1, 1, 1, 0.25)
  lg.rectangle("fill", x, y, math.floor(w * t + 0.5), 1)
  lg.setColor(1, 1, 1, 1)
end

-- Little round button glyph (e.g. "A") drawn in-canvas; label via gfx text
function ui.buttonGlyph(x, y, col)
  setc(col or P.magenta)
  lg.circle("fill", x, y, 5)
  setc(P.ink)
  lg.circle("line", x, y, 5)
  lg.setColor(1, 1, 1, 1)
end

-- Draw a sprite from the atlas at whole-pixel coordinates.
function ui.icon(name, x, y, a, flip)
  lg.setColor(1, 1, 1, a or 1)
  atlas.draw(name, math.floor(x), math.floor(y), flip)
  lg.setColor(1, 1, 1, 1)
end

-- five little stars for a 0-5 rating (a star shows once you're within a quarter of it)
function ui.stars(x, y, rating)
  for i = 1, 5 do
    lg.setColor(1, 1, 1, (rating >= i - 0.25) and 1 or 0.22)
    atlas.draw("star", math.floor(x + (i - 1) * 8), math.floor(y))
  end
  lg.setColor(1, 1, 1, 1)
end

-- Darken the whole picture, before drawing a window over it.
function ui.dim(a)
  lg.setColor(P.ink[1], P.ink[2], P.ink[3], a or 0.6)
  lg.rectangle("fill", 0, 0, 320, 240)
  lg.setColor(1, 1, 1, 1)
end

return ui
