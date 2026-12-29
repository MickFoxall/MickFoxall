-- Day/night tint, rain and neon lights. Cheap: one multiply rectangle,
-- additive glow sprites for lights, and a pooled sprite batch for rain.

local atlas = require("src.art.atlas")
local cal = require("src.game.calendar")

local sky = {}
local lg = love.graphics

local MAXDROPS = 130
local drops = {}
local rainBatch = nil
local splashT = {}
sky.level = 0          -- 0 clear, 0.45 drizzle, 1 rain
local target = 0

-- Create the raindrops once. They are reused for ever.
function sky.init()
  rainBatch = lg.newSpriteBatch(atlas.image, MAXDROPS * 2, "stream")
  for i = 1, MAXDROPS do
    drops[i] = { x = love.math.random() * 340 - 10, y = love.math.random() * 240, v = 190 + love.math.random() * 80, land = 60 + love.math.random() * 180 }
    splashT[i] = 0
  end
end

-- Set the weather. The rain then fades in or out.
function sky.setWeather(w)
  target = (w == "rain") and 1 or ((w == "drizzle") and 0.45 or 0)
end

-- Jump straight to the target weather, without the fade.
function sky.snap()
  sky.level = target
end

-- 0 = full daylight, 1 = full night
function sky.night(minute)
  if minute < 8.5 * 60 then return 0.25 * (1 - (minute - 8 * 60) / 30) end
  if minute < 16.5 * 60 then return 0 end
  if minute < 19 * 60 then return (minute - 16.5 * 60) / 150 * 0.8 end
  return 0.8 + math.min(0.2, (minute - 19 * 60) / 60 * 0.2)
end

-- multiply colour for the scene
function sky.tint(minute)
  local n = sky.night(minute)
  local r, g, b
  if minute >= 16.5 * 60 and minute < 19 * 60 then
    -- pink festival sunset
    local t = n / 0.8
    r = 1 - 0.15 * t
    g = 1 - 0.42 * t
    b = 1 - 0.2 * t
  else
    r, g, b = 1, 1, 1
  end
  if n >= 0.8 or minute < 8.5 * 60 then
    local t = math.min(1, n)
    r = 1 - 0.68 * t
    g = 1 - 0.68 * t
    b = 1 - 0.38 * t
  end
  -- clouds
  local c = sky.level * 0.12
  return r - c, g - c, b - c * 0.4
end

-- Fall, splash and recycle the raindrops.
function sky.update(dt)
  if sky.level < target then sky.level = math.min(target, sky.level + dt * 0.2)
  elseif sky.level > target then sky.level = math.max(target, sky.level - dt * 0.2) end
  local active = math.floor(MAXDROPS * sky.level)
  for i = 1, active do
    local d = drops[i]
    d.y = d.y + d.v * dt
    d.x = d.x - d.v * 0.18 * dt
    if d.y > d.land then
      splashT[i] = 0.12
      d.sx, d.sy = d.x, d.land
      d.y = -5 - love.math.random() * 30
      d.x = love.math.random() * 360 - 10
      d.land = 40 + love.math.random() * 200
    end
    if splashT[i] > 0 then splashT[i] = splashT[i] - dt end
  end
end

-- Darken the scene for the time of day, then add glows for lamps, windows and signs.
function sky.drawTintAndLights(minute, lights, camX, camY, time)
  local r, g, b = sky.tint(minute)
  if r < 0.999 or g < 0.999 or b < 0.999 then
    lg.setBlendMode("multiply", "premultiplied")
    lg.setColor(r, g, b, 1)
    lg.rectangle("fill", 0, 0, 320, 240)
    lg.setBlendMode("alpha")
  end
  local n = sky.night(minute)
  local strength = math.min(1, n * 1.4 + sky.level * 0.15)
  if strength > 0.02 then
    lg.setBlendMode("add")
    local q = atlas.q("glow")
    for i = 1, #lights do
      local L = lights[i]
      local sx, sy = L.x - camX, L.y - camY
      if sx > -40 and sx < 360 and sy > -40 and sy < 280 then
        local a = strength * (L.kind == "window" and 0.35 or 0.6)
        if L.kind == "sign" then a = math.max(a, 0.18) * (0.9 + 0.1 * math.sin(time * 3 + L.x)) end
        local c = L.col
        lg.setColor(c[1], c[2], c[3], a)
        local s = L.r / 16
        lg.draw(atlas.image, q, sx, sy, 0, s, s, 16, 16)
      end
    end
    lg.setBlendMode("alpha")
    lg.setColor(1, 1, 1, 1)
  end
end

-- Draw all the drops and splashes in one go.
function sky.drawRain()
  local active = math.floor(MAXDROPS * sky.level)
  if active <= 0 then return end
  rainBatch:clear()
  local qd, qs = atlas.q("drop"), atlas.q("splash")
  for i = 1, active do
    local d = drops[i]
    rainBatch:add(qd, math.floor(d.x), math.floor(d.y), 0, 1, 2)
    if splashT[i] > 0 and d.sx then rainBatch:add(qs, math.floor(d.sx), math.floor(d.sy)) end
  end
  lg.setColor(1, 1, 1, 0.8)
  lg.draw(rainBatch)
  lg.setColor(1, 1, 1, 1)
end

return sky
