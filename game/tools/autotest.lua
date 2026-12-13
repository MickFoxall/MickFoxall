-- Developer-only automated play-through (enabled with BP_AUTOTEST=<script>).
-- Presses buttons on a timeline and takes screenshots into the save folder.
-- Not included in the .love build.

local input = require("src.core.input")
local log = require("src.core.log")

local A = {}
local steps = {}
local i = 1
local wait = 0
local holdBtn, holdT = nil, 0
local pressBtn, pressFrames = nil, 0

local function W(s) return { wait = s } end
local function PRESS(b) return { press = b } end
local function HOLD(b, s) return { hold = b, dur = s } end
local function SHOT(n) return { shot = n } end
local function FN(f) return { fn = f } end
local function STATE(n) return { waitState = n } end
local function UNTIL(n) return { untilState = n } end
local function COND(f, t) return { cond = f, limit = t or 60 } end

-- read a local upvalue (by name) from a function, for test peeking only
local function upval(fn, want)
  local n = 1
  while true do
    local name, v = debug.getupvalue(fn, n)
    if not name then return nil end
    if name == want then return v end
    n = n + 1
  end
end

local SCRIPTS = {}

SCRIPTS.tour = {
  STATE("title"), W(1.0), SHOT("01_title"),
  PRESS("a"), STATE("daystart"), W(1.0), SHOT("02_daystart"),
  PRESS("a"), STATE("town"), W(1.0), SHOT("03_town"),
  -- walk to the cafe (door at 6,13; stand at 6,14)
  HOLD("left", 2.0), W(0.2), SHOT("04_walk"),
  HOLD("left", 0.6),
  FN(function()
    local E = require("src.world.entities")
    E.placePlayer(6, 14, "up")
  end),
  W(0.3), PRESS("a"), W(1.2), SHOT("05_dialog"),
  UNTIL("minigame"), W(1.0), SHOT("06_minigame_howto"),
  PRESS("a"), W(3.5), SHOT("07_minigame_play"),
  FN(function() A.solveSlips = true end),
  W(9), SHOT("08_minigame_result"),
  FN(function() A.solveSlips = false end),
  UNTIL("town"), W(1.0), SHOT("09_back_in_town"),
  PRESS("a"), W(0.6), PRESS("a"), W(0.5),
  -- battle at the Velvet Tram (door 37)
  FN(function()
    local E = require("src.world.entities")
    E.placePlayer(37, 14, "up")
  end),
  W(0.4), UNTIL("battle"), W(1.0), SHOT("10_battle_intro"),
  PRESS("a"), W(1.0), PRESS("a"), W(0.8), PRESS("a"), W(0.6), SHOT("11_battle_choose"),
  FN(function() A.solveBattle = true end),
  W(30), FN(function() A.solveBattle = false end),
  STATE("town"), W(1.2), SHOT("12_after_battle"),
  PRESS("a"), W(0.6), PRESS("a"), W(0.6),
  -- night time + rain check
  FN(function()
    local game = require("src.game.game")
    game.G.minute = 19 * 60 + 20
    game.G.weather = "rain"
    require("src.world.sky").setWeather("rain"); require("src.world.sky").snap()
  end),
  W(1.5), SHOT("13_night_rain"),
  PRESS("x"), W(0.5), SHOT("14_inbox"), PRESS("b"), W(0.3),
  PRESS("start"), W(0.5), SHOT("15_pause"), PRESS("b"), W(0.3),
  PRESS("select"), W(0.6), SHOT("16_debug"), PRESS("select"),
  FN(function()
    local game = require("src.game.game")
    game.G.minute = 20 * 60 - 1
  end),
  W(1.5), SHOT("17_day_over_dialog"), UNTIL("dayend"), W(1.5), SHOT("18_dayend"),
  W(0.5), UNTIL("daystart"), W(1.0), SHOT("19_day2"),
  FN(function() love.event.quit() end),
}

-- force the phone to ring and answer it
SCRIPTS.calls = {
  STATE("title"), W(0.5), PRESS("a"), STATE("daystart"), W(0.6), PRESS("a"), STATE("town"), W(1),
  FN(function()
    local events = require("src.data.events")
    -- poke the town's call timer by waiting; speed up calls
  end),
  COND(function()
    local T = require("src.states.town")
    local uc = upval(T.update, "updateCalls")
    return uc and upval(uc, "ringing") ~= nil
  end, 90),
  W(0.8), SHOT("c1_ringing"), PRESS("x"), W(1.5), SHOT("c2_call"),
  PRESS("a"), W(0.5), PRESS("a"), W(1.0), SHOT("c3_reply"), PRESS("a"), W(0.5),
  FN(function() love.event.quit() end),
}


SCRIPTS.sizes = {
  STATE("title"), W(0.5),
  FN(function() love.window.setMode(640, 480, { resizable = true }) ; love.resize(640, 480) end), W(0.5), SHOT("s1_title_640"),
  PRESS("a"), STATE("daystart"), W(0.5), PRESS("a"), STATE("town"), W(1),
  SHOT("s2_town_640"),
  FN(function()
    love.window.setMode(1920, 1200, { resizable = true }); love.resize(1920, 1200)
    require("src.ui.touch").forced = true
  end), W(0.8), SHOT("s3_town_tablet_touch"),
  PRESS("start"), W(0.5), SHOT("s4_pause_tablet"), PRESS("b"), W(0.3),
  FN(function()
    local E = require("src.world.entities")
    E.placePlayer(37, 14, "up")
  end),
  W(0.3), UNTIL("battle"), W(0.5),
  PRESS("a"), W(0.8), PRESS("a"), W(0.8), PRESS("a"), W(0.6), SHOT("s5_battle_tablet"),
  FN(function() love.event.quit() end),
}

-- pretend to be an Android tablet that reports phantom "joysticks" with stuck axes
local function fakeStick(name, gamepad, axes)
  local j = {}
  function j:getName() return name end
  function j:isGamepad() return gamepad end
  function j:isConnected() return true end
  function j:getAxisCount() return #axes end
  function j:getAxis(n) return axes[n] or 0 end
  function j:getHatCount() return 0 end
  function j:getButtonCount() return 0 end
  function j:isDown() return false end
  function j:isGamepadDown() return false end
  function j:getGamepadAxis(a) return a == "lefty" and axes[2] or axes[1] end
  return j
end

SCRIPTS.phantom = {
  STATE("title"), W(0.3),
  FN(function()
    local fakes = { fakeStick("uinput-fpc", false, { 0, 1.0, -1.0 }), fakeStick("Phantom Pad", true, { 0, -1.0 }) }
    love.joystick.getJoysticks = function() return fakes end
    love.joystick.getJoystickCount = function() return #fakes end
    love.system.getOS = function() return "Android" end
    local input = require("src.core.input")
    input.refreshJoysticks()
    log.info("phantom pads: %s", input.describeJoysticks())
    A.sel0 = upval(require("src.states.title").update, "menu").sel
  end),
  W(2.5), SHOT("p1_title_phantom"),
  FN(function()
    local sel = upval(require("src.states.title").update, "menu").sel
    local touch = require("src.ui.touch")
    if sel ~= A.sel0 then log.error("PHANTOM: menu moved by itself (%d -> %d)", A.sel0, sel)
    else log.info("PHANTOM OK: menu stayed on %d", sel) end
    if not touch.visible then log.error("PHANTOM: touch buttons hidden") else log.info("PHANTOM OK: touch visible") end
    love.event.quit()
  end),
}

SCRIPTS.league = {
  STATE("title"), W(0.3), PRESS("a"), STATE("daystart"), W(0.4), PRESS("a"), STATE("town"), W(0.8),
  PRESS("start"), W(0.4), PRESS("down"), W(0.1), PRESS("down"), W(0.1), PRESS("down"), W(0.2), SHOT("l0_pause"),
  PRESS("a"), W(0.6), SHOT("l1_league"),
  FN(function()
    local L = require("src.game.league")
    local G = require("src.game.game").G
    local list, you = L.table(G)
    log.info("LEAGUE rank %d of %d, top %s %d, bottom %s %d", you, #list, list[1].name, list[1].pts, list[#list].name, list[#list].pts)
    for _, d in ipairs({ 1, 250, 500, 1000 }) do
      G.day = d
      local l2 = L.table(G)
      log.info("LEAGUE day %d: #1 %s %d, #50 %d, #150 %d", d, l2[1].name, l2[1].pts, l2[50].pts, l2[150].pts)
    end
    G.day = 1
  end),
  PRESS("l"), W(0.2), PRESS("r"), W(0.2), PRESS("r"), W(0.3), SHOT("l2_league_paged"),
  PRESS("b"), W(0.3), PRESS("start"), W(0.3),
  FN(function() require("src.states.town").__forceEnd = true end),
  FN(function() require("src.core.state").switch("dayend") end), W(1.2), SHOT("l3_dayend"),
  FN(function() love.event.quit() end),
}

-- simulate 60 days of play (roughly 80% of tasks done), then look at the Client Book
SCRIPTS.book = {
  STATE("title"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
  FN(function()
    local game = require("src.game.game")
    local CB = require("src.game.clientbook")
    local G = game.G
    for d = 1, 60 do
      for _, t in ipairs(G.tasks) do
        if love.math.random() < 0.8 then game.completeTask(G, t) end
      end
      -- accept enquiries while there's room, like a sensible player
      for _, id in ipairs(CB.enquiries(G)) do
        local e = G.book[id]
        if CB.load(G) + e.demand + 1 <= CB.capacity(G) + 1 then CB.accept(G, id) end
      end
      -- ditch a nightmare
      for _, id in ipairs(CB.active(G)) do
        local lbl = CB.trait(G.book[id])
        if lbl == "Nightmare" and G.book[id].known then CB.ditch(G, id) end
      end
      local sum = game.endDay(G)
      for _, n in ipairs(G.news) do log.info("BOOK d%d news: %s", G.day, n.text) end
      if d % 10 == 0 then
        log.info("BOOK day %d: clients %d, load %d/%d, tasks %d, money %d, rep %d, rank %s, over %d",
          G.day, #CB.active(G), CB.load(G), CB.capacity(G), #G.tasks, G.money, G.rep, tostring(sum.rank), sum.over or 0)
      end
    end
    -- make sure there is an enquiry to look at
    if #CB.enquiries(G) == 0 then CB.newEnquiry(G) end
    G.minute = 9 * 60
  end),
  W(0.3), PRESS("start"), W(0.3), PRESS("down"), W(0.1), PRESS("down"), W(0.1), PRESS("down"), W(0.2),
  PRESS("a"), W(0.5), SHOT("b1_book"),
  PRESS("down"), W(0.1), PRESS("down"), W(0.1), PRESS("a"), W(0.4), SHOT("b2_book_menu"),
  PRESS("b"), W(0.2), PRESS("b"), W(0.2), PRESS("b"), W(0.3),
  FN(function() require("src.core.state").switch("daystart") end), W(1.0), SHOT("b3_daystart"),
  FN(function() love.event.quit() end),
}

SCRIPTS.hq = {
  STATE("title"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
  FN(function()
    local game = require("src.game.game")
    local CB = require("src.game.clientbook")
    local G = game.G
    local id = CB.newEnquiry(G)
    CB.accept(G, id)
    G.tasks[#G.tasks + 1] = { id = 999, kind = "leaver", client = id, staff = "Lee", title = "Leaver",
      channel = "phone", method = "quiz", brief = "test", deadline = 19 * 60, fee = 50, done = false, missed = false }
    local E = require("src.world.entities")
    E.placePlayer(23, 14, "up")
  end),
  W(0.4), PRESS("a"), W(1.2), SHOT("h1_hq_menu"),
  PRESS("a"), W(1.2), SHOT("h2_remote_task"),
  FN(function() love.event.quit() end),
}

function A.start(name)
  steps = SCRIPTS[name] or SCRIPTS.tour
  log.info("AUTOTEST %s (%d steps)", name, #steps)
  local origUpdate = love.update
  love.update = function(dt)
    A.update(dt)
    origUpdate(dt)
  end
end

local function curState()
  return require("src.core.state").name
end

function A.update(dt)
  -- release one-frame presses
  if pressBtn then
    pressFrames = pressFrames - 1
    if pressFrames <= 0 then input.virtual[pressBtn] = nil; pressBtn = nil end
    return
  end
  if holdBtn then
    holdT = holdT - dt
    if holdT <= 0 then input.virtual[holdBtn] = nil; holdBtn = nil end
    return
  end
  -- helpers that play the minigames
  if A.solveSlips then
    local st = require("src.core.state")
    if st.name == "minigame" then
      local mg = require("src.minigames.payslip_sort")
      -- peek at the current slip via upvalue-free hack: use debug.getupvalue
      local upname, g = debug.getupvalue(mg.update, 1)
      local n = 1
      while upname and upname ~= "g" do n = n + 1; upname, g = debug.getupvalue(mg.update, n) end
      if g and g.slip and not g.slip.flying and g.penalty <= 0 and g.slip.y <= g.slip.ty + 2 then
        local dirs = { "left", "up", "right" }
        input.virtual[dirs[g.slip.owner]] = true
        pressBtn, pressFrames = dirs[g.slip.owner], 2
        return
      end
    end
  end
  if A.solveBattle then
    local st = require("src.core.state")
    if st.name == "battle" then
      local B = require("src.states.battle")
      local name, b = nil, nil
      local n = 1
      repeat name, b = debug.getupvalue(B.update, n); n = n + 1 until name == "b" or name == nil
      if b and b.phase == "choose" then
        local C = require("src.data.creatures")
        for mi, mv in ipairs(C.moves) do
          if mv.beats == b.query.type then b.sel = mi end
        end
      end
      input.virtual.a = true
      pressBtn, pressFrames = "a", 2
      wait = 0.15
    end
  end
  if wait > 0 then wait = wait - dt; return end
  local s = steps[i]
  if not s then return end
  if s.wait then wait = s.wait; i = i + 1
  elseif s.press then input.virtual[s.press] = true; pressBtn, pressFrames = s.press, 2; i = i + 1; wait = 0.05
  elseif s.hold then input.virtual[s.hold] = true; holdBtn, holdT = s.hold, s.dur; i = i + 1
  elseif s.shot then
    love.graphics.captureScreenshot("shot_" .. s.shot .. ".png")
    log.info("AUTOTEST shot %s", s.shot)
    i = i + 1
  elseif s.fn then
    local ok, err = pcall(s.fn)
    if not ok then log.error("autotest fn: " .. tostring(err)) end
    i = i + 1
  elseif s.untilState then
    if curState() == s.untilState and not require("src.core.state").isFading() then i = i + 1
    else
      input.virtual.a = true; pressBtn, pressFrames = "a", 2; wait = 0.35
      s.timeout = (s.timeout or 0) + 0.4
      if s.timeout > 30 then log.warn("AUTOTEST gave up on " .. s.untilState); i = i + 1 end
    end
  elseif s.cond then
    local ok, r = pcall(s.cond)
    if ok and r then i = i + 1
    else s.timeout = (s.timeout or 0) + dt
      if s.timeout > s.limit then log.warn("AUTOTEST condition timed out"); i = i + 1 end
    end
  elseif s.waitState then
    if curState() == s.waitState and not require("src.core.state").isFading() then i = i + 1
    else s.timeout = (s.timeout or 0) + dt
      if s.timeout > 20 then log.warn("AUTOTEST timeout waiting for " .. s.waitState); i = i + 1 end
    end
  end
end

return A
