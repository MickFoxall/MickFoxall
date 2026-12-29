-- Buffalo Payroll: Stampede Season
-- LÖVE configuration. Runs on Windows/Linux (love .), Android (LÖVE for Android)
-- and PortMaster handhelds (Anbernic RG35XX SP / H700, 640x480).

-- LÖVE calls this once, before the window opens, passing a settings table for us to
-- change.
function love.conf(t)
  t.identity = "buffalopayroll"     -- save folder name (love.filesystem handles the OS path)
  t.appendidentity = false
  t.version = "11.4"                -- works on any LÖVE 11.x
  t.console = false
  t.accelerometerjoystick = false   -- Android: don't pretend the accelerometer is a gamepad
  t.externalstorage = false
  t.gammacorrect = false

  t.audio.mic = false
  t.audio.mixwithsystem = true

  t.window.title = "Buffalo Payroll: Stampede Season"
  t.window.icon = nil
  t.window.width = 640
  t.window.height = 480
  t.window.borderless = false
  t.window.resizable = true
  t.window.minwidth = 320
  t.window.minheight = 240
  t.window.fullscreen = false
  t.window.vsync = 1
  t.window.msaa = 0
  t.window.depth = nil
  t.window.stencil = nil
  t.window.highdpi = false
  t.window.usedpiscale = false

  -- Skip modules we don't use, saving memory on the handheld
  t.modules.physics = false
  t.modules.video = false
  t.modules.thread = false
end
