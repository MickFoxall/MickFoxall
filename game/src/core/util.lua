-- Small helpers: maths, safe serialisation, UTF-8-safe substrings.

local util = {}

local floor = math.floor

-- Keep v between lo and hi.
function util.clamp(v, lo, hi)
  if v < lo then return lo elseif v > hi then return hi end
  return v
end

-- Blend from a to b: t = 0 gives a, t = 1 gives b, 0.5 is halfway.
function util.lerp(a, b, t) return a + (b - a) * t end

-- Round to the nearest whole number.
function util.round(v) return floor(v + 0.5) end

-- Move v towards target by at most step, without overshooting (smooth bars).
function util.approach(v, target, step)
  if v < target then return math.min(v + step, target) end
  return math.max(v - step, target)
end

-- "#rrggbb" to the { r, g, b, a } table LÖVE uses, each from 0 to 1.
function util.hex(h, a)
  h = h:gsub("#", "")
  local r = tonumber(h:sub(1, 2), 16) or 0
  local g = tonumber(h:sub(3, 4), 16) or 0
  local b = tonumber(h:sub(5, 6), 16) or 0
  return { r / 255, g / 255, b / 255, a or 1 }
end

-- Shuffle a list in place and return it. rnd can supply a different random function.
function util.shuffle(t, rnd)
  rnd = rnd or love.math.random
  for i = #t, 2, -1 do
    local j = rnd(1, i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

-- A random item from a list, or nil if it is empty.
function util.pick(t, rnd)
  rnd = rnd or love.math.random
  if #t == 0 then return nil end
  return t[rnd(1, #t)]
end

-- Copy a table and everything inside it. Plain assignment only copies a reference, so
-- both names would share the same data.
function util.deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, val in pairs(v) do out[k] = util.deepcopy(val) end
  return out
end

-- "£1,234" style money formatting (whole pounds)
function util.money(n)
  n = floor((n or 0) + 0.5)
  local neg = n < 0
  local s = tostring(math.abs(n))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  if out:sub(1, 1) == "," then out = out:sub(2) end
  return (neg and "-£" or "£") .. out
end

-- Minutes since midnight as "HH:MM", for example 510 gives "08:30".
function util.clockString(minute)
  minute = floor(minute)
  local h = floor(minute / 60) % 24
  local m = minute % 60
  return string.format("%02d:%02d", h, m)
end

------------------------------------------------------------------------
-- UTF-8 aware prefix (so the typewriter effect never splits "£")
------------------------------------------------------------------------
local utf8ok, utf8 = pcall(require, "utf8")

-- Number of characters (not bytes: "£" is 1 character but 2 bytes).
function util.ulen(s)
  if utf8ok then
    local n = utf8.len(s)
    if n then return n end
  end
  return #s
end

-- The first n characters of a string, never cutting one in half.
function util.usub(s, n)
  if n <= 0 then return "" end
  if utf8ok then
    local off = utf8.offset(s, n + 1)
    if off then return s:sub(1, off - 1) end
    return s
  end
  return s:sub(1, n)
end

------------------------------------------------------------------------
-- Serialisation for save files (plain data only)
------------------------------------------------------------------------
-- Append value v to the list of text pieces in out, calling itself for nested tables.
-- Functions and other values that cannot be saved are left out.
local function ser(v, out, depth)
  if depth > 24 then error("save data nested too deeply") end
  local t = type(v)
  if t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then
      out[#out + 1] = "0"
    elseif v == floor(v) and math.abs(v) < 1e15 then
      out[#out + 1] = string.format("%d", v)
    else
      out[#out + 1] = string.format("%.10g", v)
    end
  elseif t == "string" then
    out[#out + 1] = string.format("%q", v)
  elseif t == "boolean" then
    out[#out + 1] = v and "true" or "false"
  elseif t == "table" then
    out[#out + 1] = "{"
    local n = #v
    for i = 1, n do
      ser(v[i], out, depth + 1)
      out[#out + 1] = ","
    end
    for k, val in pairs(v) do
      local kt = type(k)
      local isArray = (kt == "number" and k >= 1 and k <= n and floor(k) == k)
      if not isArray and (kt == "string" or kt == "number") then
        local vt = type(val)
        if vt == "number" or vt == "string" or vt == "boolean" or vt == "table" then
          out[#out + 1] = "["
          ser(k, out, depth + 1)
          out[#out + 1] = "]="
          ser(val, out, depth + 1)
          out[#out + 1] = ","
        end
      end
    end
    out[#out + 1] = "}"
  else
    out[#out + 1] = "nil"
  end
end

-- Turn a table of plain data into text that util.deserialize can read back.
function util.serialize(v)
  local out = {}
  ser(v, out, 0)
  return table.concat(out)
end

-- Turn saved text back into a table. The text is Lua, so it is run with an empty
-- environment: it can describe data but has no access to any functions.
function util.deserialize(s)
  if type(s) ~= "string" or #s == 0 then return nil, "empty" end
  if s:byte(1) == 27 then return nil, "binary data refused" end
  local chunk = "return " .. s
  local f, err
  if setfenv and loadstring then
    f, err = loadstring(chunk, "=save")
    if f then setfenv(f, {}) end
  else
    f, err = load(chunk, "=save", "t", {})
  end
  if not f then return nil, err end
  local ok, res = pcall(f)
  if not ok then return nil, res end
  if type(res) ~= "table" then return nil, "not a table" end
  return res
end

------------------------------------------------------------------------
-- Deterministic RNG (Park-Miller) for art generation
------------------------------------------------------------------------
local RNG = {}
RNG.__index = RNG

-- A random generator that always gives the same sequence for the same seed, so the town
-- and rival firms look identical in every game.
function util.rng(seed)
  local s = floor(seed or 1) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return setmetatable({ s = s }, RNG)
end

-- Next number from 0 up to 1.
function RNG:next()
  self.s = (self.s * 16807) % 2147483647
  return self.s / 2147483647
end

-- Next whole number from a to b, inclusive.
function RNG:int(a, b)
  return a + floor(self:next() * (b - a + 1))
end

return util
