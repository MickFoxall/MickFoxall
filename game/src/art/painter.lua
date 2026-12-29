-- Tiny pixel painter on top of love.image ImageData.
-- All coordinates are integers in the target ImageData.

local util = require("src.core.util")
local P = require("src.data.palette")

local painter = {}
painter.__index = painter

local floor = math.floor
local colorCache = {}

-- colour from "#rrggbb", palette char, or {r,g,b,a}
local function col(c)
  if type(c) == "table" then return c end
  local cached = colorCache[c]
  if cached then return cached end
  local v
  if #c == 1 then
    local h = P.chars[c]
    v = h and util.hex(h) or { 1, 0, 1, 1 }
  else
    v = util.hex(c)
  end
  colorCache[c] = v
  return v
end
painter.col = col

-- Create a painter for an image. The seed fixes its random speckles.
function painter.new(imageData, seed)
  local self = setmetatable({}, painter)
  self.id = imageData
  self.w, self.h = imageData:getWidth(), imageData:getHeight()
  self.rng = util.rng(seed or 1234)
  self.ox, self.oy = 0, 0 -- current origin (for sprites packed into an atlas)
  self.cw, self.ch = self.w, self.h -- current clip size
  return self
end

-- Work within one region: 0,0 becomes its top left corner and nothing is painted
-- outside it.
function painter:setOrigin(x, y, w, h)
  self.ox, self.oy = x, y
  self.cw, self.ch = w or self.w, h or self.h
end

-- Paint one pixel.
function painter:px(x, y, c, a)
  x, y = floor(x), floor(y)
  if x < 0 or y < 0 or x >= self.cw or y >= self.ch then return end
  local ax, ay = x + self.ox, y + self.oy
  if ax < 0 or ay < 0 or ax >= self.w or ay >= self.h then return end
  local cc = col(c)
  self.id:setPixel(ax, ay, cc[1], cc[2], cc[3], a or cc[4] or 1)
end

-- Read one pixel (transparent if outside the region).
function painter:get(x, y)
  x, y = floor(x), floor(y)
  if x < 0 or y < 0 or x >= self.cw or y >= self.ch then return 0, 0, 0, 0 end
  return self.id:getPixel(x + self.ox, y + self.oy)
end

-- Filled rectangle.
function painter:rect(x, y, w, h, c, a)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do self:px(xx, yy, c, a) end
  end
end

-- Horizontal line.
function painter:hline(x1, x2, y, c) for x = x1, x2 do self:px(x, y, c) end end
-- Vertical line.
function painter:vline(x, y1, y2, c) for y = y1, y2 do self:px(x, y, c) end end

-- Filled ellipse around cx, cy.
function painter:ellipse(cx, cy, rx, ry, c, a)
  for y = floor(cy - ry), floor(cy + ry + 1) do
    for x = floor(cx - rx), floor(cx + rx + 1) do
      local dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
      if dx * dx + dy * dy <= 1 then self:px(x, y, c, a) end
    end
  end
end

-- thick line made of discs
function painter:line(x1, y1, x2, y2, r, c)
  local d = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
  local steps = math.max(1, floor(d * 2))
  for i = 0, steps do
    local t = i / steps
    self:ellipse(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, r, r, c)
  end
end

-- filled polygon (scanline), pts = {x1,y1,x2,y2,...}
function painter:poly(pts, c)
  local miny, maxy = math.huge, -math.huge
  for i = 2, #pts, 2 do
    miny = math.min(miny, pts[i]); maxy = math.max(maxy, pts[i])
  end
  local n = #pts / 2
  for y = floor(miny), floor(maxy) do
    local sy = y + 0.5
    local xs = {}
    for i = 1, n do
      local j = (i % n) + 1
      local x1, y1 = pts[i * 2 - 1], pts[i * 2]
      local x2, y2 = pts[j * 2 - 1], pts[j * 2]
      if (y1 <= sy and y2 > sy) or (y2 <= sy and y1 > sy) then
        xs[#xs + 1] = x1 + (sy - y1) / (y2 - y1) * (x2 - x1)
      end
    end
    table.sort(xs)
    for k = 1, #xs - 1, 2 do
      for x = floor(xs[k] + 0.5), floor(xs[k + 1] - 0.5) do self:px(x, y, c) end
    end
  end
end

-- ASCII art: rows of single chars, '.' or ' ' = transparent
function painter:ascii(x, y, rows, flip, remap)
  for r = 1, #rows do
    local row = rows[r]
    local len = #row
    for i = 1, len do
      local ch = row:sub(i, i)
      if ch ~= "." and ch ~= " " then
        if remap and remap[ch] then ch = remap[ch] end
        local px = flip and (x + len - i) or (x + i - 1)
        self:px(px, y + r - 1, ch)
      end
    end
  end
end

-- Draw a 1px outline around opaque pixels in the current region
function painter:outline(c, diagonal)
  local w, h = self.cw, self.ch
  local mask = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local _, _, _, a = self:get(x, y)
      mask[y * w + x] = a > 0.5
    end
  end
  local function solid(x, y)
    if x < 0 or y < 0 or x >= w or y >= h then return false end
    return mask[y * w + x]
  end
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if not mask[y * w + x] then
        local n = solid(x - 1, y) or solid(x + 1, y) or solid(x, y - 1) or solid(x, y + 1)
        if not n and diagonal then
          n = solid(x - 1, y - 1) or solid(x + 1, y - 1) or solid(x - 1, y + 1) or solid(x + 1, y + 1)
        end
        if n then self:px(x, y, c) end
      end
    end
  end
end

-- Sprinkle colour over opaque pixels (powder / texture)
function painter:speckle(x, y, w, h, c, chance, onlyOpaque)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      if self.rng:next() < chance then
        if onlyOpaque then
          local _, _, _, a = self:get(xx, yy)
          if a > 0.5 then self:px(xx, yy, c) end
        else
          self:px(xx, yy, c)
        end
      end
    end
  end
end

return painter
