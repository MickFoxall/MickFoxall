-- On-screen touch controls (shown when there's no gamepad, e.g. Android tablet).
-- D-pad on the left, A/B/X/Y on the right, Start/Select and L/R along the top.
-- Feeds the input module through touch.isDown(button).

local gfx = require("src.core.gfx")
local save = require("src.core.save")

local touch = {}

touch.visible = false
touch.forced = false       -- F2 on PC toggles (mouse acts as a finger)
local recentTouch = -100
local downs = {}           -- button -> bool (this frame)
local pts = {}             -- reused point list {x,y}
for i = 1, 10 do pts[i] = { 0, 0 } end
local npts = 0

local L = {}               -- layout (screen pixels)

local BTN = { "a", "b", "x", "y", "l", "r", "start", "select" }

-- Two layouts:
--  * columns: the game is scaled into the middle and the controls get their
--    own side columns (most phones/tablets in landscape)
--  * overlay: translucent controls over the game (squarer screens)
function touch.layout()
  local sw, sh = love.graphics.getDimensions()
  if not touch.visible then
    if gfx.sideReserve ~= 0 then
      gfx.sideReserve = 0
      gfx.resize(sw, sh)
    end
    return
  end
  local u = math.min(sw, sh)
  local dr = math.floor(u * 0.12)          -- d-pad radius
  local side = math.floor(dr * 2.1)        -- column width needed
  -- would the game still be a good size with columns?
  local s = math.min((sw - 2 * side) / gfx.W, sh / gfx.H)
  local columns = s * gfx.H >= 0.7 * sh
  gfx.sideReserve = columns and side or 0
  gfx.resize(sw, sh)
  if columns then side = math.max(side, gfx.ox) end
  L.columns = columns

  local r, gap
  if columns then
    r = math.floor(side / 5.6)
  else
    r = math.floor(u * 0.075)
  end
  gap = math.floor(r * 1.55)
  local sr = math.floor(r * 0.75)
  L.r, L.sr, L.dr = r, sr, dr
  local margin = math.floor(u * 0.03)

  local lx, rx
  if columns then
    lx, rx = math.floor(side / 2), sw - math.floor(side / 2)
  else
    lx, rx = margin + dr, sw - margin - gap - r
  end
  L.dx, L.dy = lx, math.floor(sh * 0.58)
  if not columns then L.dy = sh - margin - dr end
  L.btn = {
    x = { rx, L.dy - gap },
    a = { rx + gap, L.dy },
    b = { rx, L.dy + gap },
    y = { rx - gap, L.dy },
  }
  if columns then
    L.btn.l = { lx, margin + sr }
    L.btn.r = { rx, margin + sr }
    L.btn.select = { lx, sh - margin - sr }
    L.btn.start = { rx, sh - margin - sr }
  else
    L.btn.l = { margin + sr * 2, margin + sr }
    L.btn.r = { sw - margin - sr * 2, margin + sr }
    L.btn.select = { sw / 2 - sr * 3, margin + sr }
    L.btn.start = { sw / 2 + sr * 3, margin + sr }
  end
end

-- Collect where the screen is being touched now (plus the mouse, in F2 test mode).
local function gatherPoints()
  npts = 0
  local ok, list = pcall(love.touch.getTouches)
  if ok and list then
    for i = 1, #list do
      if npts >= #pts then break end
      local x, y = love.touch.getPosition(list[i])
      npts = npts + 1
      pts[npts][1], pts[npts][2] = x, y
    end
  end
  if touch.forced and love.mouse.isDown(1) then
    npts = npts + 1
    if npts > #pts then npts = #pts end
    pts[npts][1], pts[npts][2] = love.mouse.getPosition()
  end
end

-- One frame: decide whether to show the buttons, then work out which ones are covered
-- by a finger.
function touch.update(dt)
  local mode = save.settings.showTouch or "auto"
  -- hide the buttons only once a real controller has actually been used,
  -- and bring them back as soon as the screen is touched again
  local input = require("src.core.input")
  local hasPad = input.padInUse() and input.lastSource == "gamepad"
  gatherPoints()
  if npts > 0 then recentTouch = love.timer.getTime() end
  local os = love.system.getOS()
  local mobile = (os == "Android" or os == "iOS")
  local was = touch.visible
  if mode == "on" or touch.forced then
    touch.visible = true
  elseif mode == "off" and not mobile then
    touch.visible = false
  else
    local recent = (love.timer.getTime() - recentTouch) < 30
    touch.visible = recent or ((not hasPad) and mobile)
  end
  if was ~= touch.visible then touch.layout() end

  for _, b in ipairs(BTN) do downs[b] = false end
  downs.up, downs.down, downs.left, downs.right = false, false, false, false
  if not touch.visible or not L.btn then return end

  local hitR = L.r * 1.35
  for i = 1, npts do
    local px, py = pts[i][1], pts[i][2]
    -- d-pad (8-way)
    local dx, dy = px - L.dx, py - L.dy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < L.dr * 1.5 and d > L.dr * 0.15 then
      local ang = math.atan2(dy, dx) -- radians, 0 = right, y down
      local deg = math.deg(ang)
      if deg > -67.5 and deg < 67.5 then downs.right = true end
      if deg > 112.5 or deg < -112.5 then downs.left = true end
      if deg > 22.5 and deg < 157.5 then downs.down = true end
      if deg < -22.5 and deg > -157.5 then downs.up = true end
    end
    for _, b in ipairs(BTN) do
      local p = L.btn[b]
      local rr = (b == "l" or b == "r" or b == "start" or b == "select") and L.sr * 1.4 or hitR
      local ex, ey = px - p[1], py - p[2]
      if ex * ex + ey * ey < rr * rr then downs[b] = true end
    end
  end
end

-- Is this on-screen button being pressed?
function touch.isDown(b)
  return downs[b] == true
end

-- Draw one round button.
local function ring(x, y, r, pressed, label, col, style)
  local lg = love.graphics
  local a = pressed and 0.75 or 0.38
  lg.setColor(col[1], col[2], col[3], a * 0.45)
  lg.circle("fill", x, y, r)
  lg.setColor(col[1], col[2], col[3], a + 0.2)
  lg.setLineWidth(math.max(2, r * 0.08))
  lg.circle("line", x, y, r)
  if label then
    local f = gfx.font(style or "bold")
    lg.setFont(f)
    lg.setColor(1, 1, 1, pressed and 1 or 0.8)
    lg.print(label, math.floor(x - f:getWidth(label) / 2), math.floor(y - f:getHeight() / 2))
  end
end

local MAG = { 0.78, 0.22, 0.79 }
local TEAL = { 0.17, 0.77, 0.71 }
local CORAL = { 0.84, 0.25, 0.35 }
local LILAC = { 0.89, 0.55, 0.94 }
local VIOLET = { 0.56, 0.49, 0.91 }

-- Draw the D-pad and buttons, brighter while pressed.
function touch.draw()
  if not touch.visible or not L.btn then return end
  local lg = love.graphics
  -- d-pad
  local r = L.dr
  lg.setColor(0.1, 0.09, 0.25, 0.45)
  lg.circle("fill", L.dx, L.dy, r)
  lg.setColor(0.56, 0.49, 0.91, 0.6)
  lg.setLineWidth(2)
  lg.circle("line", L.dx, L.dy, r)
  local arm = r * 0.62
  local s = r * 0.3
  local function tri(dir, ox, oy)
    local on = downs[dir]
    lg.setColor(1, 1, 1, on and 0.95 or 0.55)
    if dir == "up" then lg.polygon("fill", ox, oy - s, ox - s, oy + s * 0.4, ox + s, oy + s * 0.4)
    elseif dir == "down" then lg.polygon("fill", ox, oy + s, ox - s, oy - s * 0.4, ox + s, oy - s * 0.4)
    elseif dir == "left" then lg.polygon("fill", ox - s, oy, ox + s * 0.4, oy - s, ox + s * 0.4, oy + s)
    else lg.polygon("fill", ox + s, oy, ox - s * 0.4, oy - s, ox - s * 0.4, oy + s) end
  end
  tri("up", L.dx, L.dy - arm)
  tri("down", L.dx, L.dy + arm)
  tri("left", L.dx - arm, L.dy)
  tri("right", L.dx + arm, L.dy)
  -- face buttons
  ring(L.btn.a[1], L.btn.a[2], L.r, downs.a, "A", MAG)
  ring(L.btn.b[1], L.btn.b[2], L.r, downs.b, "B", CORAL)
  ring(L.btn.x[1], L.btn.x[2], L.r, downs.x, "X", TEAL)
  ring(L.btn.y[1], L.btn.y[2], L.r, downs.y, "Y", LILAC)
  ring(L.btn.l[1], L.btn.l[2], L.sr, downs.l, "L", VIOLET)
  ring(L.btn.r[1], L.btn.r[2], L.sr, downs.r, "R", VIOLET)
  ring(L.btn.select[1], L.btn.select[2], L.sr, downs.select, "SELECT", VIOLET, "tiny")
  ring(L.btn.start[1], L.btn.start[2], L.sr, downs.start, "START", VIOLET, "tiny")
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 1)
end

return touch
