-- Music + sound effects. Everything is generated at startup (no audio files).
-- audio.jobs() returns the work list for the loading screen.

local synth = require("src.audio.synth")
local log = require("src.core.log")
local save = require("src.core.save")

local audio = {}

-- How the songs are written:
--   bpm      speed in beats per minute
--   chords   one per bar; the bass and arpeggio follow them
--   melody   8 notes per bar, bars split by "|". "A4" plays a note, "." holds it
--            for longer and "-" is a rest
--   bass     R root note, R5 fifth, O octave above, "." rest
--   drums    16 steps per bar: k kick, s snare, h hi-hat, "." nothing
-- synth.lua turns this into sound. Each song plays through twice, then loops.
-- Original compositions --------------------------------------------------
local SONGS = {
  title = { -- "Neon Stampede"
    bpm = 118,
    chords = { "Am", "F", "C", "G", "Am", "F", "G", "E" },
    melody = "A4 . C5 . E5 . D5 C5 | C5 . A4 . F4 . A4 C5 | G4 . C5 . E5 . G5 E5 | D5 . . . B4 G4 - - |"
      .. " A4 . C5 . E5 . A5 G5 | F5 . E5 . C5 . A4 C5 | B4 . D5 . G5 . F5 D5 | E5 . . . G#4 . B4 . |",
    bass = "R . R5 . O . R5 R",
    drums = "k...s...k.k.s...",
    arpAlways = true,
  },
  town = { -- "Mill Lane Morning"
    bpm = 104,
    chords = { "F", "Am", "Bb", "C", "F", "Dm", "Gm", "C" },
    melody = "F4 A4 C5 . A4 . C5 . | E5 . C5 . A4 . E4 . | D5 . Bb4 . F4 . Bb4 D5 | C5 . . . G4 . - - |"
      .. " A4 C5 F5 . E5 . C5 . | D5 . A4 . F4 . A4 . | G4 Bb4 D5 . C5 . Bb4 A4 | G4 . . . E4 . G4 . |",
    bass = "R . R5 . R . R5 .",
    drums = "k.h.s.h.k.h.s.h.",
    leadVol = 0.18,
  },
  battle = { -- "Query Clash"
    bpm = 140,
    chords = { "Em", "Em", "C", "D", "Em", "Em", "C", "B" },
    melody = "E5 . B4 . E5 G5 F#5 E5 | D5 . B4 . G4 . B4 . | C5 . E5 . G5 . E5 C5 | D5 . F#5 . A5 . F#5 D5 |"
      .. " E5 . G5 . B5 . A5 G5 | F#5 . E5 . D5 . B4 . | C5 E5 G5 E5 C5 E5 G5 C6 | B5 . . . D#5 . F#5 . |",
    bass = "R R O R R5 R O R",
    drums = "k.h.s.hkk.h.s.hh",
    leadVol = 0.2,
  },
}

-- f0, f1, seconds, wave, volume, duty
local SFX = {
  move   = { { 880, 880, 0.035, "pulse", 0.25, 0.25 } },
  select = { { 660, 660, 0.05, "pulse", 0.3, 0.25 }, { 990, 990, 0.08, "pulse", 0.3, 0.25 } },
  back   = { { 440, 440, 0.05, "pulse", 0.3 }, { 330, 330, 0.08, "pulse", 0.3 } },
  coin   = { { 988, 988, 0.06, "pulse", 0.3, 0.25 }, { 1319, 1319, 0.18, "pulse", 0.3, 0.25 } },
  good   = { { 523, 523, 0.06, "pulse", 0.3 }, { 659, 659, 0.06, "pulse", 0.3 }, { 784, 784, 0.06, "pulse", 0.3 }, { 1047, 1047, 0.16, "pulse", 0.3 } },
  bad    = { { 180, 90, 0.28, "pulse", 0.35, 0.5 } },
  hit    = { { 0, 0, 0.12, "noise", 0.45 }, { 220, 80, 0.1, "pulse", 0.3 } },
  ding   = { { 1568, 1568, 0.35, "sine", 0.4 }, { 1568, 1568, 0.45, "sine", 0.35 } },
  pickup = { { 784, 784, 0.04, "pulse", 0.3, 0.25 }, { 1047, 1047, 0.04, "pulse", 0.3, 0.25 }, { 1319, 1319, 0.04, "pulse", 0.3, 0.25 }, { 1568, 1568, 0.04, "pulse", 0.3, 0.25 }, { 2093, 2093, 0.14, "pulse", 0.25, 0.25 } },
  door   = { { 0, 0, 0.07, "noise", 0.3 }, { 120, 90, 0.06, "tri", 0.4 } },
  paper  = { { 0, 0, 0.08, "noise", 0.18 } },
  tick   = { { 1000, 1000, 0.04, "pulse", 0.25, 0.25 } },
  go     = { { 784, 1568, 0.25, "pulse", 0.3, 0.25 } },
  phone  = { { 1400, 1400, 0.06, "pulse", 0.22, 0.5 }, { 1100, 1100, 0.06, "pulse", 0.22, 0.5 }, { 1400, 1400, 0.06, "pulse", 0.22, 0.5 }, { 1100, 1100, 0.06, "pulse", 0.22, 0.5 } },
  email  = { { 1175, 1175, 0.06, "sine", 0.35 }, { 1568, 1568, 0.14, "sine", 0.3 } },
  app    = { { 1760, 1760, 0.04, "pulse", 0.2, 0.125 }, { 2349, 2349, 0.09, "pulse", 0.2, 0.125 } },
  fanfare = { { 523, 523, 0.1, "pulse", 0.3 }, { 659, 659, 0.1, "pulse", 0.3 }, { 784, 784, 0.1, "pulse", 0.3 }, { 1047, 1047, 0.12, "pulse", 0.3 }, { 784, 784, 0.08, "pulse", 0.25 }, { 1047, 1047, 0.35, "pulse", 0.3 } },
}

local music = {}   -- name -> Source
local sfx = {}     -- name -> { Source, Source, Source }
local sfxIdx = {}
local rainSrc = nil
local current, currentName = nil, nil
local fadeVol = 1

-- The music and sound work for the loading screen, in the format described in
-- loading.lua.
function audio.jobs()
  local list = {}
  for _, name in ipairs({ "title", "town", "battle" }) do
    list[#list + 1] = {
      label = "Composing " .. name .. " theme",
      start = function() return synth.songJob(SONGS[name]) end,
      finish = function(job)
        local ok, src = pcall(love.audio.newSource, job.data)
        if ok then
          src:setLooping(true)
          music[name] = src
        else
          log.error("music source: " .. tostring(src))
        end
      end,
    }
  end
  list[#list + 1] = {
    label = "Tuning sound effects",
    once = function()
      for name, segs in pairs(SFX) do
        local ok, err = pcall(function()
          local data = synth.sfx(segs)
          local pool = {}
          for i = 1, 3 do pool[i] = love.audio.newSource(data) end
          sfx[name] = pool
          sfxIdx[name] = 1
        end)
        if not ok then log.error("sfx " .. name .. ": " .. tostring(err)) end
      end
      local ok, err = pcall(function()
        rainSrc = love.audio.newSource(synth.rain(2.0))
        rainSrc:setLooping(true)
      end)
      if not ok then log.error("rain: " .. tostring(err)) end
    end,
  }
  return list
end

-- Apply the mute setting.
function audio.applyVolume()
  local s = save.settings
  love.audio.setVolume(s.mute and 0 or 1)
end

-- Start a song by name and fade it in. Does nothing if it is already playing.
function audio.playMusic(name)
  if currentName == name and current and current:isPlaying() then return end
  if current then current:stop() end
  current, currentName = music[name], name
  if current then
    fadeVol = 0
    current:setVolume(0)
    current:play()
  end
end

-- Stop the music.
function audio.stopMusic()
  if current then current:stop() end
  current, currentName = nil, nil
end

-- Play a sound effect. Three copies of each take turns, so quick repeats can overlap.
-- pitch (optional) is 1 for normal, higher for squeakier.
function audio.play(name, pitch)
  local pool = sfx[name]
  if not pool then return end
  local i = sfxIdx[name]
  local src = pool[i]
  sfxIdx[name] = (i % #pool) + 1
  src:stop()
  src:setVolume(save.settings.sfxVol or 0.9)
  src:setPitch(pitch or 1)
  src:play()
end

-- Set the rain sound's loudness, from 0 (off) to 1.
function audio.setRain(level)
  if not rainSrc then return end
  if level > 0 then
    rainSrc:setVolume(0.35 * level)
    if not rainSrc:isPlaying() then rainSrc:play() end
  elseif rainSrc:isPlaying() then
    rainSrc:stop()
  end
end

-- Fade in the current song.
function audio.update(dt)
  if current then
    if fadeVol < 1 then
      fadeVol = math.min(1, fadeVol + dt * 1.5)
    end
    current:setVolume(fadeVol * (save.settings.musicVol or 0.6))
  end
end

-- Switch all sound on or off, and remember it.
function audio.toggleMute()
  save.settings.mute = not save.settings.mute
  audio.applyVolume()
  save.writeSettings()
end

return audio
