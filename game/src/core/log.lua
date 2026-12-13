-- Logging: writes to log.txt in the save folder and keeps recent lines in memory
-- so the debug overlay can show them. Never throws.

local log = {}

local FILE = "log.txt"
local MAX_BYTES = 64 * 1024
local MAX_LINES = 10

local recent = {}
local fsReady = false

log.lastError = nil       -- string or nil
log.lastErrorTime = -100  -- love.timer time of last error
log.errorCount = 0

local function now()
  if love.timer then return love.timer.getTime() end
  return 0
end

local function stamp()
  local ok, s = pcall(os.date, "%H:%M:%S")
  return ok and s or "--:--:--"
end

local function push(line)
  recent[#recent + 1] = line
  if #recent > MAX_LINES then table.remove(recent, 1) end
  if fsReady then
    pcall(love.filesystem.append, FILE, line .. "\n")
  end
  print(line)
end

function log.init()
  fsReady = (love.filesystem ~= nil)
  if not fsReady then return end
  local ok = pcall(function()
    local info = love.filesystem.getInfo(FILE)
    if info and info.size and info.size > MAX_BYTES then
      local old = love.filesystem.read(FILE)
      if old then love.filesystem.write("log_old.txt", old) end
      love.filesystem.write(FILE, "")
    end
  end)
  if not ok then fsReady = false end
  local d = "?"
  pcall(function() d = os.date("%Y-%m-%d %H:%M:%S") end)
  push("==== Buffalo Payroll session " .. d .. " ====")
end

local function fmt(f, ...)
  if select("#", ...) == 0 then return tostring(f) end
  local ok, s = pcall(string.format, f, ...)
  if ok then return s end
  return tostring(f)
end

function log.info(f, ...)
  push("[" .. stamp() .. "] " .. fmt(f, ...))
end

function log.warn(f, ...)
  push("[" .. stamp() .. "] WARN " .. fmt(f, ...))
end

function log.error(msg)
  msg = tostring(msg)
  log.lastError = msg
  log.lastErrorTime = now()
  log.errorCount = log.errorCount + 1
  push("[" .. stamp() .. "] ERROR " .. msg)
end

function log.recent()
  return recent
end

function log.path()
  if love.filesystem and love.filesystem.getSaveDirectory then
    return love.filesystem.getSaveDirectory() .. "/" .. FILE
  end
  return FILE
end

return log
