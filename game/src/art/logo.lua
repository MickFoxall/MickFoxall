-- Title-screen emblem: a pixel recreation of the Buffalo Payroll logo.
-- A shaggy buffalo head (in pink sunglasses) behind a chunky white "BUFFALO"
-- wordmark with "PAYROLL" underneath. Built once at startup.

local painter = require("src.art.painter")
local log = require("src.core.log")

local logo = {}

local W, H = 224, 118
local CLASH = "assets/fonts/clash-display-600.ttf"

-- Draw the buffalo's head from simple shapes, back to front.
local function paintHead(p)
  local fur, furD, mane = "#4a2c4f", "#3a2140", "#6e3d66"
  local horn, hornD = "#efe3cf", "#bfae94"
  -- horns (left, then mirrored right)
  local function hornAt(m)
    local function X(x) return m and (100 - x) or x end
    p:line(X(32), 32, X(18), 27, 5, horn)
    p:line(X(18), 27, X(10), 16, 4, horn)
    p:line(X(10), 16, X(9), 6, 2.6, horn)
    p:line(X(10), 8, X(9), 3, 1.5, hornD)
    p:line(X(30), 36, X(18), 31, 2, hornD)
  end
  hornAt(false); hornAt(true)
  -- ears
  p:ellipse(19, 44, 7, 4, furD)
  p:ellipse(81, 44, 7, 4, furD)
  -- head mass
  p:ellipse(50, 46, 30, 28, fur)
  p:ellipse(50, 30, 25, 16, mane)
  -- shaggy fringe
  for i = 0, 20 do
    local a = math.pi * (0.1 + 0.8 * i / 20)
    local x = 50 + math.cos(a) * 27
    local y = 30 - math.sin(a) * 15
    p:ellipse(x, y, 3, 4, mane)
  end
  for i = 0, 8 do
    p:line(30 + i * 5, 20, 31 + i * 5 + (i % 2) * 2, 34, 1.2, "#7e4a76")
  end
  -- beard
  p:poly({ 30, 58, 70, 58, 67, 76, 63, 90, 58, 80, 53, 92, 48, 81, 42, 90, 37, 77 }, furD)
  p:poly({ 26, 54, 34, 62, 30, 72, 22, 62 }, furD)
  p:poly({ 74, 54, 66, 62, 70, 72, 78, 62 }, furD)
  -- snout
  p:ellipse(50, 64, 14, 10, "#8a5a74")
  p:ellipse(50, 68, 12, 6, "#6a4058")
  p:ellipse(44, 65, 2.6, 2, "#1a0f22")
  p:ellipse(56, 65, 2.6, 2, "#1a0f22")
  p:hline(46, 54, 71, "#3a2140")
  -- sunglasses
  local function lens(x0)
    p:rect(x0, 37, 23, 15, "#f05cc8")
    p:rect(x0 + 2, 39, 19, 11, "#2a1747")
    p:rect(x0 + 2, 39, 19, 3, "#4a2a6a")
    p:px(x0, 37, { 0, 0, 0, 0 }); p:px(x0 + 22, 37, { 0, 0, 0, 0 })
    p:px(x0, 51, { 0, 0, 0, 0 }); p:px(x0 + 22, 51, { 0, 0, 0, 0 })
    for i = 0, 3 do p:px(x0 + 5 + i, 46 - i, "#ffffff") end
    p:px(x0 + 10, 43, "#ffffff"); p:px(x0 + 11, 42, "#ffffff")
  end
  lens(23); lens(54)
  p:rect(46, 39, 8, 3, "#f05cc8")
  p:line(23, 40, 16, 38, 1, "#f05cc8")
  p:line(77, 40, 84, 38, 1, "#f05cc8")
  -- festival powder
  p.rng = require("src.core.util").rng(77)
  p:speckle(10, 8, 80, 84, "#c637c9", 0.06, true)
  p:speckle(10, 8, 80, 84, "#d6405a", 0.04, true)
  p:speckle(10, 8, 80, 60, "#e28bf0", 0.03, true)
  p:ellipse(36, 24, 3, 2, "#c637c9")
  p:ellipse(64, 28, 2.5, 2, "#d6405a")
  p:ellipse(73, 58, 2, 2, "#c637c9")
  p:ellipse(28, 66, 2, 1.5, "#e28bf0")
  -- glasses were speckled too: repaint glints
  p:outline("#0a0818")
end

-- Render text with a TTF into a mask table, at a given size
local function textMask(str, size, spacing)
  local lg = love.graphics
  local font = lg.newFont(CLASH, size)
  local tw = 0
  for i = 1, #str do tw = tw + font:getWidth(str:sub(i, i)) + (i < #str and spacing or 0) end
  local th = font:getHeight()
  local cw, ch = math.ceil(tw) + 4, math.ceil(th) + 4
  local canvas = lg.newCanvas(cw, ch)
  lg.push("all")
  lg.setCanvas(canvas)
  lg.clear(0, 0, 0, 0)
  lg.setFont(font)
  lg.setColor(1, 1, 1, 1)
  local x = 2
  for i = 1, #str do
    local c = str:sub(i, i)
    lg.print(c, math.floor(x), 2)
    x = x + font:getWidth(c) + spacing
  end
  lg.setCanvas()
  lg.pop()
  local id = canvas:newImageData()
  -- find tight vertical bounds
  local mask = {}
  local minY, maxY, minX, maxX = ch, -1, cw, -1
  for y = 0, ch - 1 do
    for x = 0, cw - 1 do
      local _, _, _, a = id:getPixel(x, y)
      if a >= 0.5 then
        mask[y * cw + x] = true
        if y < minY then minY = y end
        if y > maxY then maxY = y end
        if x < minX then minX = x end
        if x > maxX then maxX = x end
      end
    end
  end
  canvas:release()
  font:release()
  return { mask = mask, w = cw, h = ch, x0 = minX, y0 = minY, x1 = maxX, y1 = maxY }
end

-- Stamp a mask into painter p at (dx,dy) with outline + extrude
local function stamp(p, m, dx, dy, fill, fillLow, extrude, extrudeCol, outlineCol, outlineR)
  local function inMask(x, y)
    if x < 0 or y < 0 or x >= m.w or y >= m.h then return false end
    return m.mask[y * m.w + x] == true
  end
  local function inBody(x, y)
    if inMask(x, y) then return true end
    for d = 1, extrude do
      if inMask(x - d, y - d) then return true end
    end
    return false
  end
  local ox, oy = dx - m.x0, dy - m.y0
  local x0, x1 = m.x0 - outlineR - 1, m.x1 + extrude + outlineR + 1
  local y0, y1 = m.y0 - outlineR - 1, m.y1 + extrude + outlineR + 1
  -- outline
  for y = y0, y1 do
    for x = x0, x1 do
      if not inBody(x, y) then
        local near = false
        for oy2 = -outlineR, outlineR do
          for ox2 = -outlineR, outlineR do
            if (ox2 * ox2 + oy2 * oy2) <= outlineR * outlineR + 1 and inBody(x + ox2, y + oy2) then
              near = true
              break
            end
          end
          if near then break end
        end
        if near then p:px(x + ox, y + oy, outlineCol) end
      end
    end
  end
  -- extrude + fill
  local hgt = math.max(1, m.y1 - m.y0)
  for y = y0, y1 do
    for x = x0, x1 do
      if inMask(x, y) then
        local t = (y - m.y0) / hgt
        p:px(x + ox, y + oy, (t > 0.72) and fillLow or fill)
      elseif inBody(x, y) then
        p:px(x + ox, y + oy, extrudeCol)
      end
    end
  end
end

-- Paint the head, stamp the two words over it, and keep the result as logo.image.
function logo.build()
  local id = love.image.newImageData(W, H)
  local p = painter.new(id, 99)
  -- head behind
  p:setOrigin(62, 0, 100, 96)
  paintHead(p)
  p:setOrigin(0, 0, W, H)

  local ok, err = pcall(function()
    local big = textMask("BUFFALO", 38, 1)
    local bw = big.x1 - big.x0 + 1
    stamp(p, big, math.floor((W - bw) / 2) - 1, 57, "#ffffff", "#f0b3e6", 3, "#c637c9", "#0f0c22", 2)
    local small = textMask("PAYROLL", 15, 4)
    local sw = small.x1 - small.x0 + 1
    stamp(p, small, math.floor((W - sw) / 2), 101, "#e28bf0", "#8f7de8", 1, "#5a2a7a", "#0f0c22", 2)
  end)
  if not ok then log.error("logo wordmark: " .. tostring(err)) end

  logo.image = love.graphics.newImage(id)
  logo.image:setFilter("nearest", "nearest")
  logo.w, logo.h = W, H
end

return logo
