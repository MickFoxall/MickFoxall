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
  PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(1.0), SHOT("02_daystart"),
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
  STATE("title"), W(0.5), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.6), PRESS("a"), STATE("town"), W(1),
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
  PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.5), PRESS("a"), STATE("town"), W(1),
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
  STATE("title"), W(0.3), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.4), PRESS("a"), STATE("town"), W(0.8),
  PRESS("start"), W(0.4), PRESS("down"), W(0.1), PRESS("down"), W(0.1), PRESS("down"), W(0.1), PRESS("down"), W(0.1),
  PRESS("down"), W(0.1), PRESS("down"), W(0.2), SHOT("l0_pause"),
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
  STATE("title"), W(0.3), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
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
        if CB.load(G) + CB.workload(e) <= CB.capacity(G) + 1 then CB.accept(G, id) end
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
  STATE("title"), W(0.3), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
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

-- long balance run: a sensible player for 1000 game days (~100 hours)
SCRIPTS.sim = {
  STATE("title"), W(0.3), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
  FN(function()
    local game = require("src.game.game")
    local CB = require("src.game.clientbook")
    local B = require("src.game.business")
    local R = require("src.game.reviews")
    local G = game.G
    local mode = require("src.game.mode")
    G.mode = os.getenv("BP_SIMMODE") or "long"
    local target = mode.get(G).days
    local maxTasks, minMoney, maxOver, worstRep = 0, 1e9, 0, 100
    for d = 1, math.floor(target * 1.4) do
      maxTasks = math.max(maxTasks, #G.tasks)
      for _, t in ipairs(G.tasks) do
        if love.math.random() < 0.85 then game.completeTask(G, t) end
      end
      -- bid on enquiries we have room for
      for _, id in ipairs(CB.enquiries(G)) do
        local e = G.book[id]
        if CB.load(G) + CB.workload(e) <= CB.capacity(G) then
          local pick = (CB.bidChance(G, id, 3) >= 0.55 and 3) or (CB.bidChance(G, id, 2) >= 0.5 and 2) or 1
          CB.bid(G, id, pick)
        end
      end
      -- drop nightmares
      for _, id in ipairs(CB.active(G)) do
        local e = G.book[id]
        if e.known and CB.trait(e) == "Nightmare" then CB.ditch(G, id) end
      end
      -- hire into free desks when we can afford it
      if #G.staff < B.seats(G) and G.money > 2000 and #G.candidates > 0 then
        local best = 1
        for i, c in ipairs(G.candidates) do if c.skill > G.candidates[best].skill then best = i end end
        B.hire(G, best)
      end
      -- move clients off Bella if she's busy and someone has room
      if B.loadOf(G, "bella") > 12 then
        for _, id in ipairs(B.clientsOf(G, "bella")) do
          local h = B.bestHandler(G, CB.workload(G.book[id]))
          if h ~= "bella" then G.book[id].handler = h; break end
        end
      end
      -- fix anyone overloaded
      for _, h in ipairs(B.team(G)) do
        if h ~= "bella" and B.loadOf(G, h) > B.capOf(G, h) then
          local ids = B.clientsOf(G, h)
          if ids[1] then G.book[ids[1]].handler = B.bestHandler(G, CB.workload(G.book[ids[1]])) end
        end
      end
      -- upgrade the office with a cushion
      local nxt = B.nextOffice(G)
      if nxt and G.money > nxt.cost * 1.3 and #G.staff >= B.seats(G) then B.upgrade(G) end
      local sum = game.endDay(G)
      minMoney = math.min(minMoney, G.money)
      maxOver = math.max(maxOver, sum.over or 0)
      worstRep = math.min(worstRep, G.rep)
      if sum.champion then log.info("SIM CHAMPION day %d (target %d)", G.day - 1, target) end
      if d % math.max(5, math.floor(target / 8)) == 0 then
        log.info("SIM score %d", require("src.game.league").playerScore(G))
        log.info("SIM day %4d: rank %3d  money %8d  rep %3d  stars %.1f  office %d  staff %2d  clients %2d  load %3d/%3d  bellaTasks %d",
          G.day, sum.rank or -1, G.money, G.rep, R.rating(G), G.office, #G.staff, #CB.active(G), CB.load(G), CB.capacity(G), #G.tasks)
      end
    end
    log.info("SIM summary: max Bella tasks/day %d, lowest money %d, worst overload %d, lowest rating %d", maxTasks, minMoney, maxOver, worstRep)
    love.event.quit()
  end),
}

local function DOWN(n) local t = {} for i = 1, n do t[#t + 1] = PRESS("down"); t[#t + 1] = W(0.08) end return t end
local function flat(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    if part.wait or part.press or part.shot or part.fn or part.hold or part.waitState or part.untilState or part.cond then
      out[#out + 1] = part
    else
      for _, p in ipairs(part) do out[#out + 1] = p end
    end
  end
  return out
end

SCRIPTS.growth = flat(
  STATE("title"), W(0.3), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
  FN(function()
    local G = require("src.game.game").G
    local CB = require("src.game.clientbook")
    G.money = 12000
    CB.newEnquiry(G); CB.newEnquiry(G)
  end),
  PRESS("start"), W(0.3), SHOT("g0_pause"), DOWN(4), PRESS("a"), W(0.5), SHOT("g1_office"),
  DOWN(3), PRESS("a"), W(0.3), SHOT("g2_hire_menu"), PRESS("a"), W(0.5), SHOT("g3_hired"),
  PRESS("b"), W(0.3), DOWN(5), PRESS("a"), W(0.5), SHOT("g4_reviews"),
  PRESS("r"), W(0.3), SHOT("g5_reviews_bureaus"), PRESS("r"), W(0.3), SHOT("g6_reviews_clients"),
  PRESS("b"), W(0.3), DOWN(3), PRESS("a"), W(0.5), DOWN(5), SHOT("g7_book_enquiry"),
  PRESS("a"), W(0.3), SHOT("g8_bid_menu"), PRESS("a"), W(0.5), SHOT("g9_bid_result"),
  PRESS("up"), W(0.1), PRESS("up"), W(0.1), PRESS("up"), W(0.1), PRESS("up"), W(0.1), PRESS("up"), W(0.1), PRESS("up"), W(0.1),
  PRESS("a"), W(0.3), PRESS("down"), W(0.1), PRESS("a"), W(0.3), SHOT("g10_assign"),
  FN(function() love.event.quit() end)
)

SCRIPTS.modes = {
  STATE("title"), W(0.5), PRESS("a"), W(0.4), SHOT("m1_mode_menu"), PRESS("up"), W(0.3), SHOT("m2_mode_quick"),
  PRESS("a"), STATE("daystart"), W(0.3), PRESS("a"), STATE("town"), W(0.5),
  FN(function()
    local G = require("src.game.game").G
    log.info("MODES picked %s", tostring(G.mode))
    G.playTime = 6.5 * 3600 + 23 * 60
    G.wonDay = 68
    require("src.core.state").switch("victory")
  end),
  W(2.0), SHOT("m3_victory"), PRESS("a"), STATE("daystart"), W(0.5),
  FN(function() love.event.quit() end),
}

-- the how-to screens: before each level, from the pause menu, and pausing inside a level
local function CHECK(label, f)
  return FN(function()
    if f() then log.info("GUIDE OK: %s", label) else log.error("GUIDE FAIL: " .. label) end
  end)
end
local function guideOpen() return require("src.ui.guide").isOpen() end
local function guideShut() return not guideOpen() end
local function theGame() return require("src.game.game").G end
local function mgTime() return upval(require("src.states.minigame").update, "timeLeft") end
local function battle() return upval(require("src.states.battle").update, "b") end

SCRIPTS.guide = {
  FN(function() A.keepGuide = true end),
  STATE("title"), W(0.5), PRESS("a"), W(0.3), PRESS("a"), STATE("daystart"), W(0.6), PRESS("a"), STATE("town"), W(0.3),
  FN(function() A.m0 = theGame().minute end),
  W(2), SHOT("i1_day"), CHECK("shown at start of day", guideOpen),
  CHECK("clock waits", function() return theGame().minute == A.m0 end),
  PRESS("a"), W(0.5), CHECK("A starts the day", guideShut),
  PRESS("start"), W(0.3), PRESS("up"), W(0.1), PRESS("up"), W(0.1), PRESS("up"), W(0.2), SHOT("i2_pause_menu"),
  PRESS("a"), W(0.4), SHOT("i3_from_pause"), CHECK("opens from pause menu", guideOpen),
  PRESS("r"), W(0.2), SHOT("i4_page2"), PRESS("r"), W(0.2), SHOT("i5_page3"), PRESS("r"), W(0.2),
  PRESS("b"), W(0.3), CHECK("B goes back", guideShut), SHOT("i6_back_in_pause"), PRESS("b"), W(0.3),
  FN(function() require("src.core.state").switch("minigame", { game = "payslip_sort", client = "cobble" }) end),
  STATE("minigame"), W(1), SHOT("i7_payslips"), CHECK("shown before payslips", guideOpen),
  PRESS("a"), W(4), PRESS("start"), W(0.3), FN(function() A.m0 = mgTime() end),
  W(2), SHOT("i8_payslips_paused"), CHECK("Start pauses payslips", guideOpen),
  CHECK("timer waits", function() return mgTime() == A.m0 end),
  PRESS("start"), W(0.5), CHECK("timer runs again", function() return guideShut() and mgTime() < A.m0 end),
  FN(function() A.solveSlips = true end), W(9), FN(function() A.solveSlips = false end),
  PRESS("a"), STATE("town"), W(0.5), CHECK("not repeated mid-day", guideShut),
  FN(function() require("src.core.state").switch("battle", { creature = "taxcode_gremlin", client = "velvet" }) end),
  STATE("battle"), W(1), SHOT("i9_battle"), CHECK("shown before battle", guideOpen),
  PRESS("a"), W(1.5), SHOT("i10_battle_intro"),
  CHECK("creature intro still plays", function() return battle().msg and battle().msg.text:find("scuttles") end),
  PRESS("a"), W(1.5), PRESS("a"), W(0.5),
  CHECK("battle reaches the choices", function() return battle().phase == "choose" end),
  PRESS("start"), W(0.4), CHECK("Start pauses battle", guideOpen),
  PRESS("b"), W(0.3), SHOT("i11_battle_resumed"),
  CHECK("battle resumes where it was", function() return guideShut() and battle().phase == "choose" end),
  FN(function() require("src.core.state").switch("dayend") end), STATE("dayend"), W(1.5),
  UNTIL("daystart"), W(0.6), PRESS("a"), STATE("town"), W(0.5),
  CHECK("shown again on day 2", function() return guideOpen() and theGame().day == 2 end),
  PRESS("a"), W(0.5),
  -- quit and continue: same day, so no repeat
  FN(function() require("src.states.town"):autosave(); require("src.core.state").switch("title") end),
  STATE("title"), W(0.5), PRESS("a"), STATE("town"), W(0.5),
  CHECK("not repeated after Continue", function() return guideShut() and theGame().day == 2 end),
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
  -- close how-to screens so the scripts can get on with it (unless one is testing them)
  local guide = require("src.ui.guide")
  if guide.isOpen() and not A.keepGuide then
    if not require("src.core.state").isFading() then input.virtual.a = true; pressBtn, pressFrames = "a", 2 end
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
