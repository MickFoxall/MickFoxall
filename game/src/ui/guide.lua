-- "How to play" screen: goal, instructions and controls for one kind of level.
--   guide.open("battle", { onClose = fn })            before a level starts
--   guide.open("battle", { paused = true })           level paused with Start
--   guide.open("town", { paused = true, browse = true })  pause menu, L/R flicks pages
-- While guide.isOpen(), the owner calls guide.update(dt) and skips its own update.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local audio = require("src.audio.audio")
local pages = require("src.data.guides")

local guide = {}
local lg = love.graphics

local page = nil       -- id of the page on show, nil when closed
local opts = {}
local t = 0

-- Position of the current page in the flick-through order.
local function pageIndex()
  for i, id in ipairs(pages.order) do if id == page then return i end end
  return 1
end

-- Show page id from guides.lua. The options are listed at the top of this file.
function guide.open(id, o)
  page = pages[id] and id or "town"
  opts = o or {}
  t = 0
end

-- Is a how-to screen showing?
function guide.isOpen() return page ~= nil end

-- forget the screen without running onClose (used when a level is entered)
function guide.reset() page, opts = nil, {} end

-- One frame: flick pages (when browsing) or close.
function guide.update(dt)
  if not page then return end
  t = t + dt
  if opts.browse then
    local dir = ((input.pressed.r or input.pressed.right) and 1) or ((input.pressed.l or input.pressed.left) and -1)
    if dir then
      page = pages.order[(pageIndex() - 1 + dir) % #pages.order + 1]
      audio.play("move")
      return
    end
  end
  -- short delay so a button mashed through the last dialog doesn't skip the screen
  if t < (opts.paused and 0.15 or 0.4) then return end
  if input.pressed.a or input.pressed.start or (opts.paused and input.pressed.b) then
    audio.play(opts.paused and "back" or "go")
    local fn = opts.onClose
    guide.reset()
    input.consume()
    if fn then fn() end
  end
end

-- a little button cap with its name on
local function cap(label, x, y, w)
  ui.setc(P.violet)
  lg.rectangle("fill", x + 1, y, w - 2, 11)
  lg.rectangle("fill", x, y + 1, w, 9)
  ui.setc(P.navy2)
  lg.rectangle("fill", x + 1, y + 1, w - 2, 8)
  lg.setColor(1, 1, 1, 1)
  gfx.text(label, x + w / 2, y + 0.5, "smallb", P.white, "center")
end

-- Draw the current page. Steps are measured as they are drawn, so longer text pushes
-- the controls down.
function guide.draw()
  if not page then return end
  local pg = pages[page]
  gfx.layer()
  ui.dim(0.75)
  ui.panel(8, 6, 304, 228)
  gfx.glowText(pg.title, 160, 10, "title", P.white, P.magenta, "center")
  if opts.browse then
    gfx.text("< L", 18, 14, "smallb", P.pink)
    gfx.text("R >", 302, 14, "smallb", P.pink, "right")
  end
  gfx.text(pg.goal, 160, 31, "bold", P.gold, "center", 284)

  gfx.text("HOW TO PLAY", 20, 57, "smallb", P.lilac)
  local y = 68
  for i, s in ipairs(pg.steps) do
    gfx.text(i .. ".", 20, y, "bold", P.teal)
    gfx.text(s, 32, y, "body", P.text, "left", 268)
    local _, wrapped = gfx.font("body"):getWrap(s, 268 * gfx.scale)
    y = y + #wrapped * gfx.lineHeight("body") + 3
  end

  y = math.max(y + 4, 146)
  gfx.text("CONTROLS", 20, y, "smallb", P.lilac)
  y = y + 12
  for i, c in ipairs(pg.controls) do
    local x = 20 + ((i - 1) % 2) * 144
    local yy = y + math.floor((i - 1) / 2) * 15
    cap(c[1], x, yy, 34)
    gfx.text(c[2], x + 40, yy, "body", P.text)
  end

  if opts.browse then
    gfx.text("B: back to pause menu", 160, 219, "bold", P.pink, "center")
  elseif opts.paused then
    gfx.text("PAUSED  ·  Press A to carry on", 160, 219, "bold", P.pink, "center")
  elseif t < 0.4 or math.floor(t * 2) % 2 == 0 then
    gfx.text("Press A to start", 160, 219, "bold", P.pink, "center")
  end
end

return guide
