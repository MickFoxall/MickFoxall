-- Rendering core:
--  * everything game-side draws into a 320x240 canvas (nearest filtering)
--  * the canvas is scaled by a whole number where possible and letterboxed
--  * text is queued in game coordinates and drawn afterwards at full screen
--    resolution with the brand fonts, so it stays sharp

local log = require("src.core.log")

local gfx = {}

gfx.W, gfx.H = 320, 240
gfx.scale = 1
gfx.ox, gfx.oy = 0, 0
gfx.sw, gfx.sh = 640, 480
gfx.canvas = nil

local lg = love.graphics
local floor = math.floor

local FONT_FILES = {
  clash = "assets/fonts/clash-display-600.ttf",
  sat = "assets/fonts/satoshi-500.ttf",
  satb = "assets/fonts/satoshi-700.ttf",
}

-- size is in game pixels (multiplied by the screen scale)
local STYLES = {
  hero  = { file = "clash", size = 22 },
  title = { file = "clash", size = 15 },
  head  = { file = "clash", size = 10.5 },
  body  = { file = "sat", size = 8 },
  bold  = { file = "satb", size = 8 },
  small = { file = "sat", size = 6.5 },
  smallb = { file = "satb", size = 6.5 },
  tiny  = { file = "satb", size = 5.5 },
}
gfx.STYLES = STYLES

local fontCache = {}   -- "file:px" -> Font
local fonts = {}       -- style -> Font

-- Load a font at a pixel size, or reuse it from the cache. Falls back to LÖVE's
-- built-in font if the file cannot be read.
local function getFont(file, px)
  px = math.max(6, floor(px + 0.5))
  local key = file .. ":" .. px
  local f = fontCache[key]
  if f then return f end
  local ok, res = pcall(lg.newFont, FONT_FILES[file], px)
  if not ok then
    log.error("font load failed (" .. tostring(FONT_FILES[file]) .. "): " .. tostring(res))
    ok, res = pcall(lg.newFont, px)
  end
  f = res
  pcall(f.setFilter, f, "linear", "linear")
  fontCache[key] = f
  return f
end

-- The Font object for a style name such as "body" or "title", at the current screen
-- scale.
function gfx.font(style)
  return fonts[style] or fonts.body
end

-- A font for drawing *inside* the low-res canvas (pixel look)
function gfx.pixelFont(file, px)
  local f = getFont(file, px)
  return f
end

gfx.sideReserve = 0 -- pixels kept free on each side (touch controls)

-- Work out how much to enlarge the 320x240 picture for a window of w x h, and where to
-- centre it. Whole-number scales keep the pixels square. Then load the fonts to match.
function gfx.resize(w, h)
  gfx.sw, gfx.sh = w, h
  local availW = w - 2 * gfx.sideReserve
  local s = math.min(availW / gfx.W, h / gfx.H)
  if s >= 1 then
    local si = floor(s)
    -- with touch columns, prefer whole numbers unless that wastes lots of height
    if gfx.sideReserve == 0 or si * gfx.H >= 0.8 * h then s = si end
  end
  if s <= 0 then s = 1 end
  gfx.scale = s
  gfx.ox = floor((w - gfx.W * s) / 2)
  gfx.oy = floor((h - gfx.H * s) / 2)
  -- (re)build the hi-res fonts for this scale; cache keeps old sizes
  for name, st in pairs(STYLES) do
    fonts[name] = getFont(st.file, st.size * s)
  end
end

-- One-off setup: "nearest" filtering (crisp pixels, no blur) and the 320x240 canvas.
function gfx.init()
  lg.setDefaultFilter("nearest", "nearest")
  lg.setLineStyle("rough")
  gfx.canvas = lg.newCanvas(gfx.W, gfx.H)
  gfx.canvas:setFilter("nearest", "nearest")
  local w, h = lg.getDimensions()
  gfx.resize(w, h)
end

-- Screen <-> game coordinates
function gfx.toGame(sx, sy)
  return (sx - gfx.ox) / gfx.scale, (sy - gfx.oy) / gfx.scale
end

------------------------------------------------------------------------
-- Text queue (pooled entries, no per-frame table allocation)
------------------------------------------------------------------------
local queue = {}
local qn = 0
local WHITE = { 1, 1, 1, 1 }
local DEFAULT_GLOW = { 0.78, 0.22, 0.79 }

-- opts fields are copied, so callers may reuse an opts table
-- align: "left" | "center" | "right"; w: wrap width (game px)
-- fx: nil | "shadow" | "glow" | "outline"; kx: shear (italic)
function gfx.text(str, x, y, style, color, align, w, fx, kx, alpha)
  if str == nil or str == "" then return end
  qn = qn + 1
  local e = queue[qn]
  if not e then e = {}; queue[qn] = e end
  e.str = str
  e.x, e.y = x, y
  e.style = style or "body"
  local c = color or WHITE
  e.r, e.g, e.b, e.a = c[1], c[2], c[3], (c[4] or 1) * (alpha or 1)
  e.align = align or "left"
  e.w = w
  e.fx = fx
  e.kx = kx or 0
  e.glow = nil
end

-- Neon glow text: colour + glow colour
function gfx.glowText(str, x, y, style, color, glowColor, align, w, alpha)
  gfx.text(str, x, y, style, color, align, w, "glow", 0, alpha)
  queue[qn].glow = glowColor
end

-- Width of a string in game pixels.
function gfx.textWidth(style, str)
  return gfx.font(style):getWidth(str) / gfx.scale
end

-- Height of one line in game pixels.
function gfx.lineHeight(style)
  return gfx.font(style):getHeight() / gfx.scale
end

-- Draw one queued text entry once, in the given colour (flushText calls it several
-- times for effects).
local function printOne(e, font, sx, sy, r, g, b, a)
  lg.setColor(r, g, b, a)
  if e.w then
    lg.printf(e.str, sx, sy, e.w * gfx.scale, e.align, 0, 1, 1, 0, 0, e.kx, 0)
  else
    lg.print(e.str, sx, sy, 0, 1, 1, 0, 0, e.kx, 0)
  end
end

-- Draw all the queued text at full screen resolution, then empty the queue. Shadow,
-- outline and glow effects are extra copies drawn slightly offset behind the main text.
function gfx.flushText()
  local s = gfx.scale
  for i = 1, qn do
    local e = queue[i]
    local font = fonts[e.style] or fonts.body
    lg.setFont(font)
    local sx = gfx.ox + e.x * s
    local sy = gfx.oy + e.y * s
    if not e.w then
      if e.align == "center" then
        sx = sx - font:getWidth(e.str) / 2
      elseif e.align == "right" then
        sx = sx - font:getWidth(e.str)
      end
    else
      -- wrapped text: x is the centre (or right edge) of the box for those alignments
      if e.align == "center" then
        sx = sx - e.w * s / 2
      elseif e.align == "right" then
        sx = sx - e.w * s
      end
    end
    sx, sy = floor(sx + 0.5), floor(sy + 0.5)
    local a = e.a
    if e.fx == "shadow" then
      local d = math.max(1, floor(s * 0.75))
      printOne(e, font, sx, sy + d, 0.03, 0.02, 0.1, a * 0.85)
    elseif e.fx == "outline" then
      local d = math.max(1, floor(s * 0.5))
      printOne(e, font, sx - d, sy, 0.03, 0.02, 0.1, a)
      printOne(e, font, sx + d, sy, 0.03, 0.02, 0.1, a)
      printOne(e, font, sx, sy - d, 0.03, 0.02, 0.1, a)
      printOne(e, font, sx, sy + d, 0.03, 0.02, 0.1, a)
    elseif e.fx == "glow" then
      local gc = e.glow or DEFAULT_GLOW
      local d = math.max(1, floor(s * 0.6))
      local ga = a * 0.28
      printOne(e, font, sx - d, sy, gc[1], gc[2], gc[3], ga)
      printOne(e, font, sx + d, sy, gc[1], gc[2], gc[3], ga)
      printOne(e, font, sx, sy - d, gc[1], gc[2], gc[3], ga)
      printOne(e, font, sx, sy + d, gc[1], gc[2], gc[3], ga)
      printOne(e, font, sx, sy + d * 2, 0.03, 0.02, 0.1, a * 0.7)
    end
    printOne(e, font, sx, sy, e.r, e.g, e.b, a)
  end
  qn = 0
  lg.setColor(1, 1, 1, 1)
end

-- Throw away queued text without drawing it (used after a draw error).
function gfx.clearText()
  qn = 0
end

------------------------------------------------------------------------
-- Frame
------------------------------------------------------------------------
-- Layers: gfx.layer() puts everything drawn so far (pixels AND queued text)
-- on screen, then continues on a transparent overlay canvas. Use it before
-- drawing dialogs/menus over a scene so the scene's text stays underneath.
local layered = false

-- Start a frame: point all drawing at the 320x240 canvas and clear it.
function gfx.beginFrame()
  layered = false
  lg.setCanvas(gfx.canvas)
  lg.origin()
  lg.setBlendMode("alpha")
  lg.clear(0.059, 0.047, 0.133, 1)
  lg.setColor(1, 1, 1, 1)
end

-- Copy a finished canvas to the real screen, scaled and centred.
local function blit(c, premultiplied)
  lg.setCanvas()
  lg.origin()
  lg.setColor(1, 1, 1, 1)
  if premultiplied then lg.setBlendMode("alpha", "premultiplied") else lg.setBlendMode("alpha") end
  lg.draw(c, gfx.ox, gfx.oy, 0, gfx.scale, gfx.scale)
  lg.setBlendMode("alpha")
end

-- Finish the current layer and start another above it (explained in the note above).
function gfx.layer()
  if not gfx.canvas2 then
    gfx.canvas2 = lg.newCanvas(gfx.W, gfx.H)
    gfx.canvas2:setFilter("nearest", "nearest")
  end
  if not layered then
    lg.setCanvas()
    lg.origin()
    lg.clear(0.027, 0.024, 0.102, 1)
    blit(gfx.canvas, false)
  else
    blit(gfx.canvas2, true)
  end
  gfx.flushText()
  layered = true
  lg.setCanvas(gfx.canvas2)
  lg.origin()
  lg.clear(0, 0, 0, 0)
  lg.setBlendMode("alpha")
  lg.setColor(1, 1, 1, 1)
end

-- End of the frame: put the last canvas on the real screen.
function gfx.endCanvas()
  if layered then
    blit(gfx.canvas2, true)
    return
  end
  lg.setCanvas()
  lg.origin()
  lg.setBlendMode("alpha")
  lg.clear(0.027, 0.024, 0.102, 1) -- letterbox
  blit(gfx.canvas, false)
end

-- Draw something in screen space aligned to game coordinates
function gfx.screenRect(mode, x, y, w, h)
  local s = gfx.scale
  lg.rectangle(mode, gfx.ox + x * s, gfx.oy + y * s, w * s, h * s)
end

return gfx
