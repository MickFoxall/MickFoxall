-- Procedural chiptune synth. Renders songs and sound effects into SoundData
-- at startup, in small chunks so the loading screen stays responsive.

local synth = {}

synth.RATE = 22050
local RATE = synth.RATE
local floor, sin, pi = math.floor, math.sin, math.pi
local TWO_PI = 2 * pi

local NOTE = { C = 0, ["C#"] = 1, Db = 1, D = 2, ["D#"] = 3, Eb = 3, E = 4, F = 5, ["F#"] = 6, Gb = 6,
  G = 7, ["G#"] = 8, Ab = 8, A = 9, ["A#"] = 10, Bb = 10, B = 11 }

-- A note name such as "C#4" to its MIDI number (A4 is 69). Returns nil for rests.
function synth.midi(tok)
  local name, oct = tok:match("^([A-G][#b]?)(%-?%d)$")
  if not name or not NOTE[name] then return nil end
  return (tonumber(oct) + 1) * 12 + NOTE[name]
end

-- MIDI note number to frequency in hertz.
function synth.freq(m) return 440 * 2 ^ ((m - 69) / 12) end

-- chord "Am", "F", "G7", "Em", "B", "Dm", "Bb", "C#m"
local function parseChord(s)
  local root, rest = s:match("^([A-G][#b]?)(.*)$")
  if not root then return 57, { 0, 4, 7 } end
  local base = NOTE[root] or 0
  local tones
  if rest:sub(1, 1) == "m" then tones = { 0, 3, 7 } else tones = { 0, 4, 7 } end
  if rest:find("7") then tones[#tones + 1] = (rest:sub(1, 1) == "m") and 10 or 10 end
  return base, tones
end

-- Song -> list of note events per channel
-- event: { s0 = startSample, s1 = endSample, f = freq, v = volume, w = wave, duty }
local function buildEvents(song)
  local events = {}
  local stepLen = floor(RATE * 60 / song.bpm / 4) -- 16th note
  local bars = #song.chords
  local passes = song.passes or 2
  local total = stepLen * 16 * bars * passes

  local function add(s0, s1, f, v, w, duty, kind)
    events[#events + 1] = { s0 = s0, s1 = s1, f = f, v = v, w = w, duty = duty or 0.5, kind = kind }
  end

  -- melody tokens (8th notes)
  local mel = {}
  for tok in song.melody:gmatch("%S+") do
    if tok ~= "|" then mel[#mel + 1] = tok end
  end

  for pass = 0, passes - 1 do
    local passOff = pass * stepLen * 16 * bars
    -- melody
    local i = 1
    while i <= #mel do
      local tok = mel[i]
      local m = synth.midi(tok)
      if m then
        local len = 1
        while mel[i + len] == "." do len = len + 1 end
        local s0 = passOff + (i - 1) * 2 * stepLen
        local s1 = s0 + len * 2 * stepLen
        local duty = (pass == 0) and 0.25 or 0.5
        add(s0, s1 - floor(stepLen * 0.15), synth.freq(m), song.leadVol or 0.22, "pulse", duty, "lead")
        i = i + len
      else
        i = i + 1
      end
    end
    -- chords: bass + arpeggio
    for b = 1, bars do
      local root, tones = parseChord(song.chords[b])
      local barOff = passOff + (b - 1) * 16 * stepLen
      local bassMidi = 36 + root
      if bassMidi > 47 then bassMidi = bassMidi - 12 end
      local pat = song.bass or "R . R5 . R . R5 O"
      local idx = 0
      for tok in pat:gmatch("%S+") do
        local mm
        if tok == "R" then mm = bassMidi
        elseif tok == "R5" then mm = bassMidi + 7
        elseif tok == "O" then mm = bassMidi + 12
        elseif tok == "R3" then mm = bassMidi + tones[2] end
        if mm then
          local s0 = barOff + idx * 2 * stepLen
          add(s0, s0 + floor(stepLen * 1.7), synth.freq(mm), song.bassVol or 0.3, "tri", nil, "bass")
        end
        idx = idx + 1
        if idx >= 8 then break end
      end
      if pass > 0 or song.arpAlways then
        for st = 0, 15 do
          local t = tones[(st % #tones) + 1]
          local mm = 60 + root + t + ((st % 8 >= 4) and 12 or 0)
          if mm > 84 then mm = mm - 12 end
          local s0 = barOff + st * stepLen
          add(s0, s0 + floor(stepLen * 0.6), synth.freq(mm), song.arpVol or 0.07, "pulse", 0.125, "arp")
        end
      end
      -- drums
      local d = song.drums or "k...s...k.k.s..."
      for st = 0, 15 do
        local c = d:sub(st + 1, st + 1)
        local s0 = barOff + st * stepLen
        if c == "k" then add(s0, s0 + floor(RATE * 0.13), 0, 0.5, "kick", nil, "drum")
        elseif c == "s" then add(s0, s0 + floor(RATE * 0.11), 0, 0.22, "snare", nil, "drum")
        elseif c == "h" then add(s0, s0 + floor(RATE * 0.03), 0, 0.08, "hat", nil, "drum") end
      end
    end
  end
  table.sort(events, function(a, b) return a.s0 < b.s0 end)
  return events, total
end

-- Rendering job: call job:step(budgetSamples) until it returns true
local Job = {}
Job.__index = Job

-- Prepare a song for rendering. The sound is made later, by calling step().
function synth.songJob(song)
  local events, total = buildEvents(song)
  local self = setmetatable({}, Job)
  self.events = events
  self.total = total
  self.pos = 0
  self.data = love.sound.newSoundData(total, RATE, 16, 1)
  self.active = {}     -- currently sounding events
  self.nextEv = 1
  self.noise = 12345
  self.master = song.master or 0.8
  return self
end

-- How much is rendered, from 0 to 1.
function Job:progress() return self.pos / self.total end

-- Render the next n samples: add up every note sounding at that moment, each with its
-- own wave shape and fade. Returns true when the song is finished.
function Job:step(n)
  local data = self.data
  local events, active = self.events, self.active
  local last = math.min(self.total, self.pos + n)
  local noise = self.noise
  for s = self.pos, last - 1 do
    -- start new events
    while events[self.nextEv] and events[self.nextEv].s0 <= s do
      active[#active + 1] = events[self.nextEv]
      self.nextEv = self.nextEv + 1
    end
    local mix = 0
    local i = 1
    while i <= #active do
      local e = active[i]
      if s >= e.s1 then
        active[i] = active[#active]
        active[#active] = nil
      else
        local t = (s - e.s0) / RATE
        local dur = (e.s1 - e.s0) / RATE
        -- envelope
        local env = 1
        if t < 0.004 then env = t / 0.004 end
        local rel = dur - t
        if rel < 0.02 then env = env * (rel / 0.02) end
        local w = e.w
        local v
        if w == "pulse" then
          local ph = (t * e.f) % 1
          v = (ph < e.duty) and 1 or -1
          env = env * (1 - 0.35 * math.min(1, t / 0.4))
        elseif w == "tri" then
          local ph = (t * e.f) % 1
          v = 4 * math.abs(ph - 0.5) - 1
        elseif w == "kick" then
          local f = 45 + 110 * math.exp(-t * 30)
          v = sin(TWO_PI * f * t) * math.exp(-t * 18)
        else
          noise = (noise * 16807) % 2147483647
          v = (noise / 1073741823.5 - 1)
          if w == "snare" then v = v * math.exp(-t * 28) + sin(TWO_PI * 190 * t) * math.exp(-t * 40) * 0.5
          else v = v * math.exp(-t * 90) end
        end
        mix = mix + v * e.v * env
        i = i + 1
      end
    end
    mix = mix * self.master
    if mix > 1 then mix = 1 elseif mix < -1 then mix = -1 end
    data:setSample(s, mix)
  end
  self.noise = noise
  self.pos = last
  return self.pos >= self.total
end

-- Simple one-shot effect: list of segments { f0, f1, dur, wave, vol, duty }
function synth.sfx(segments)
  local total = 0
  for _, sg in ipairs(segments) do total = total + floor(sg[3] * RATE) end
  total = math.max(total, 1)
  local data = love.sound.newSoundData(total, RATE, 16, 1)
  local pos = 0
  local noise = 777
  for _, sg in ipairs(segments) do
    local f0, f1, dur, wave, vol, duty = sg[1], sg[2], sg[3], sg[4] or "pulse", sg[5] or 0.4, sg[6] or 0.5
    local n = floor(dur * RATE)
    local phase = 0
    for i = 0, n - 1 do
      local t = i / RATE
      local k = i / n
      local f = f0 + (f1 - f0) * k
      phase = phase + f / RATE
      local v
      if wave == "pulse" then v = ((phase % 1) < duty) and 1 or -1
      elseif wave == "tri" then v = 4 * math.abs((phase % 1) - 0.5) - 1
      elseif wave == "sine" then v = sin(TWO_PI * phase)
      else
        noise = (noise * 16807) % 2147483647
        v = noise / 1073741823.5 - 1
      end
      local env = 1
      if t < 0.003 then env = t / 0.003 end
      env = env * (1 - k) ^ 1.2
      local val = v * vol * env
      if val > 1 then val = 1 elseif val < -1 then val = -1 end
      if pos + i < total then data:setSample(pos + i, val) end
    end
    pos = pos + n
  end
  return data
end

-- Looping rain ambience: filtered noise
function synth.rain(seconds)
  local n = floor(seconds * RATE)
  local data = love.sound.newSoundData(n, RATE, 16, 1)
  local noise, lp, lp2 = 4242, 0, 0
  for i = 0, n - 1 do
    noise = (noise * 16807) % 2147483647
    local v = noise / 1073741823.5 - 1
    lp = lp + (v - lp) * 0.25
    lp2 = lp2 + (lp - lp2) * 0.5
    -- crossfade the loop seam
    local edge = math.min(i, n - 1 - i) / (RATE * 0.05)
    local env = math.min(1, edge)
    data:setSample(i, lp2 * 0.5 * env)
  end
  return data
end

return synth
