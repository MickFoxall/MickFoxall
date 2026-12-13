-- Save/load via love.filesystem (the OS-specific folder is handled by LÖVE).
-- save.dat  : game progress   (save.bak keeps the previous good copy)
-- settings.dat : sound / button preferences

local util = require("src.core.util")
local log = require("src.core.log")

local save = {}

local SAVE = "save.dat"
local BACKUP = "save.bak"
local SETTINGS = "settings.dat"
local SAVE_VERSION = 1

save.settings = {
  mute = false,
  swapAB = false,
  musicVol = 0.6,
  sfxVol = 0.9,
  showTouch = "auto", -- "auto" | "on" | "off"
}

local function readTable(name)
  local info = love.filesystem.getInfo(name)
  if not info then return nil, "missing" end
  local data, err = love.filesystem.read(name)
  if not data then return nil, err end
  return util.deserialize(data)
end

local function writeTable(name, t)
  local ok, data = pcall(util.serialize, t)
  if not ok then return false, data end
  local wok, werr = love.filesystem.write(name, data)
  if not wok then return false, werr end
  return true
end

function save.loadSettings()
  local t = readTable(SETTINGS)
  if type(t) == "table" then
    for k, v in pairs(t) do
      if save.settings[k] ~= nil and type(v) == type(save.settings[k]) then
        save.settings[k] = v
      end
    end
  end
  return save.settings
end

function save.writeSettings()
  local ok, err = writeTable(SETTINGS, save.settings)
  if not ok then log.error("settings save failed: " .. tostring(err)) end
  return ok
end

function save.exists()
  return love.filesystem.getInfo(SAVE) ~= nil or love.filesystem.getInfo(BACKUP) ~= nil
end

function save.write(G)
  if type(G) ~= "table" then return false end
  G.saveVersion = SAVE_VERSION
  -- keep the previous good save as a backup
  local old = love.filesystem.getInfo(SAVE) and love.filesystem.read(SAVE)
  if old and #old > 0 then pcall(love.filesystem.write, BACKUP, old) end
  local ok, err = writeTable(SAVE, G)
  if ok then
    log.info("Saved (day %s, %s)", tostring(G.day), util.clockString(G.minute or 0))
  else
    log.error("save failed: " .. tostring(err))
  end
  return ok
end

function save.read()
  local t, err = readTable(SAVE)
  if type(t) == "table" and t.saveVersion then return t end
  if err and err ~= "missing" then log.warn("save.dat unreadable (%s), trying backup", tostring(err)) end
  local b, berr = readTable(BACKUP)
  if type(b) == "table" and b.saveVersion then
    log.warn("Loaded backup save")
    return b
  end
  if berr and berr ~= "missing" then log.error("backup unreadable: " .. tostring(berr)) end
  return nil
end

function save.delete()
  pcall(love.filesystem.remove, SAVE)
  pcall(love.filesystem.remove, BACKUP)
end

return save
