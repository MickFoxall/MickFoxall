-- The town: walk around, visit clients, answer calls/emails/app queries,
-- beat the deadlines, then clock off at HQ.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local save = require("src.core.save")
local log = require("src.core.log")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local Menu = require("src.ui.menu")
local dialog = require("src.ui.dialog")
local guide = require("src.ui.guide")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")
local map = require("src.world.map")
local E = require("src.world.entities")
local sky = require("src.world.sky")
local cal = require("src.game.calendar")
local game = require("src.game.game")
local events = require("src.data.events")
local clients = require("src.data.clients")
local T = require("src.data.townmap")

local leagueView = require("src.ui.leagueview")
local bookView = require("src.ui.clientbookview")
local officeView = require("src.ui.officeview")
local reviewsView = require("src.ui.reviewsview")
local CB = require("src.game.clientbook")

local S = {}
local TS = 16
local lg = love.graphics

local time = 0
local camX, camY = 0, 0
local worldDay = nil
local selTask = 1
local toasts = {}          -- { text, t, col }
local overlay = nil        -- nil | "pause" | "inbox" | "herd" | "league" | "book"
local bookFrom = nil
local pauseMenu = nil
local ringing = nil        -- { data, left, ringT }
local nextCall = 30
local endingDay = false
local lastMinuteInt = -1
local clockStr, dateStr = "", ""
local moneyStr, repStr, shadesStr = "", "", ""
local lastMoney, lastRep, lastShades = -1, -1, -1

------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------
local toast

-- Open the Client Book. fromPause decides whether closing it returns to the pause menu.
-- The book reports rating changes back through the function passed in.
local function openBook(fromPause)
  bookView.open(game.G, function(dr) game.addRep(game.G, dr) end)
  overlay = "book"
  bookFrom = fromPause and "pause" or nil
end

-- Open Office & Team.
local function openOffice(fromPause)
  officeView.open(game.G)
  overlay = "office"
  bookFrom = fromPause and "pause" or nil
end

-- Open Hoofprint Reviews.
local function openReviews(fromPause)
  reviewsView.open(game.G)
  overlay = "reviews"
  bookFrom = fromPause and "pause" or nil
end

-- Show a short message near the top of the screen for about 3 seconds (3 at most).
toast = function(text, col)
  toasts[#toasts + 1] = { text = text, t = 3.2, col = col or P.text }
  if #toasts > 3 then table.remove(toasts, 1) end
end

-- Jump the clock forward: tasks and calls take game time.
local function advanceTime(mins)
  local G = game.G
  G.minute = math.min(cal.DAY_END, G.minute + mins)
  if mins >= 5 then toast(string.format("+%d min", mins), P.muted) end
end

-- Sprite name for a client owner's face, or nil if they have no character in town.
local function portraitFor(clientId)
  local c = clients[clientId]
  if c and c.ownerId and atlas.q(c.ownerId .. "_down_0") then return c.ownerId .. "_down_0" end
  return nil
end

-- Find a townsperson by id. Not used at the moment.
local function npcById(id)
  for _, n in ipairs(E.npcs) do if n.id == id then return n end end
  return nil
end

-- Pixel position of the door where a client's work is done. Clients without a building
-- use HQ.
local function doorPos(clientId)
  local c = clients[clientId]
  -- remote clients' work is done at HQ
  local b = map.buildingsById[(c and c.remote) and "hq" or clientId]
  if not b then return nil end
  return b.door * TS + 8, (b.y + b.h - 1) * TS
end

-- Save, including where Bella is standing. Also called by main.lua when the app closes
-- or loses focus.
function S:autosave()
  local G = game.G
  if not G then return end
  G.player = { x = E.player.x, y = E.player.y, dir = E.player.dir }
  save.write(G)
end

------------------------------------------------------------------------
-- world setup
------------------------------------------------------------------------
-- Set up the town for a new day or a loaded game: positions, pickups, weather and
-- timers.
local function initWorld()
  local G = game.G
  worldDay = G.day
  if G.player and G.player.x then
    E.player.x, E.player.y, E.player.dir = G.player.x, G.player.y, G.player.dir or "down"
  else
    local a = T.anchors.hq_door
    E.placePlayer(a[1], a[2], "down")
  end
  E.initNPCs(G.minute)
  E.initPickups(G.pickups)
  sky.setWeather(G.weather)
  sky.snap()
  selTask = 1
  toasts = {}
  ringing = nil
  nextCall = 25 + love.math.random() * 15
  endingDay = false
  E.tram.running, E.tram.wait = false, 3
end

------------------------------------------------------------------------
-- tasks
------------------------------------------------------------------------
-- Mark a task done and celebrate. ownerLine (optional) is what the client says.
local function finishTask(task, ownerLine)
  local G = game.G
  local joined = game.completeTask(G, task)
  audio.play("coin")
  toast(string.format("%s done! +%s to invoice", task.title, util.money(task.fee)), P.good)
  if joined then
    toast(clients[task.client].short .. " joined your herd!", P.gold)
    audio.play("fanfare")
  end
  if ownerLine then
    dialog.open({ { speaker = clients[task.client].owner, portrait = portraitFor(task.client), text = ownerLine } })
  end
end

-- Begin a task at the client's door, using its method from events.lua: a quiz (answered
-- here), a mini-game or a battle (which switch to another screen and come back through
-- S:enter).
local function startTask(task)
  local def = events.tasks[task.kind]
  local c = clients[task.client]
  local vars = game.taskVars(task)
  local pages = {
    { speaker = c.owner, portrait = portraitFor(task.client), text = game.fill(def.intro or "Help!", vars) },
  }
  if def.method == "quiz" then
    pages[#pages + 1] = {
      speaker = "Bella", portrait = "bison_down_0", text = game.fill(def.question, vars),
      choices = {},
    }
    local order = util.shuffle({ 1, 2, 3 })
    for i, oi in ipairs(order) do
      local opt = def.options[oi]
      pages[#pages].choices[i] = {
        text = game.fill(opt, vars),
        action = function()
          if oi == def.correct then
            advanceTime(def.time or 15)
            finishTask(task, nil)
            dialog.insert({ { speaker = c.owner, portrait = portraitFor(task.client), text = game.fill(def.good, vars) } })
          else
            audio.play("bad")
            advanceTime(10)
            game.addRep(game.G, -1)
            dialog.insert({ { speaker = c.owner, portrait = portraitFor(task.client), text = game.fill(def.bad, vars) } })
          end
        end,
      }
    end
    dialog.open(pages)
  elseif def.method == "minigame" then
    dialog.open(pages, function()
      S:autosave()
      state.switch("minigame", { game = def.game, taskId = task.id, client = task.client })
    end)
  elseif def.method == "battle" then
    dialog.open(pages, function()
      S:autosave()
      state.switch("battle", { creature = def.creature, taskId = task.id, client = task.client })
    end)
  end
end

-- Find one of today's tasks by id.
local function taskById(id)
  for _, t in ipairs(game.G.tasks) do if t.id == id then return t end end
  return nil
end

------------------------------------------------------------------------
-- interactions
------------------------------------------------------------------------
-- End the day.
local function clockOff()
  endingDay = true
  S:autosave()
  state.switch("dayend")
end

-- Copy a list of choices, leaving out any marked hidden.
local function withoutHidden(list)
  local out = {}
  for _, it in ipairs(list) do if not it.hidden then out[#out + 1] = it end end
  return out
end

-- The HQ menu: work for clients without a building, Client Book, Office & Team, clock
-- off, save.
local function hqDoor()
  local G = game.G
  local pending = #game.pendingTasks(G)
  -- remote clients' tasks (they have no building) are done at the HQ desk
  local nextRemote, nRemote = nil, 0
  for _, t in ipairs(game.pendingTasks(G)) do
    if clients[t.client] and clients[t.client].remote then
      nRemote = nRemote + 1
      nextRemote = nextRemote or t
    end
  end
  local remoteLabel = nextRemote and string.format("Do remote work: %s (%d waiting)", clients[nextRemote.client].short, nRemote) or ""
  dialog.open({
    {
      speaker = "Buffalo Payroll HQ", portrait = "bison_down_0",
      text = "HQ, sweet HQ. Kettle's on, shades are on. What's the plan?",
      choices = withoutHidden({
        { text = remoteLabel, hidden = (nextRemote == nil), action = function()
          if nextRemote then startTask(nextRemote) end
        end },
        { text = "Open the Client Book", action = function()
          openBook()
        end },
        { text = "Office & Team", action = function()
          openOffice()
        end },
        { text = "Clock off for the day", action = function()
          if pending > 0 then
            dialog.insert({ {
              speaker = "Bella", portrait = "bison_down_0",
              text = string.format("Still %d task%s open. They'll count as missed. Clock off anyway?", pending, pending == 1 and "" or "s"),
              choices = {
                { text = "Yes, clock off", action = function() clockOff() end },
                { text = "No, back to it!", action = function() end },
              },
            } })
          else
            clockOff()
          end
        end },
        { text = "Save progress", action = function()
          S:autosave()
          toast("Saved. Accurate, on time, every time.", P.teal)
        end },
        { text = "Back to work", action = function() end },
      }),
    },
  })
end

-- Chat to a townsperson. The first chat each day adds friendship, and a client with an
-- open task then starts it.
local function talkTo(n)
  local G = game.G
  n.talking = true
  local def = n.def
  local pages = { { speaker = def.name, portrait = def.id .. "_down_0", text = util.pick(def.lines) } }
  if not G.talkedToday[def.id] then
    G.talkedToday[def.id] = true
    if def.client then game.addFriend(G, def.client, 0.25) end
  end
  local task = def.client and game.taskFor(G, def.client)
  dialog.open(pages, function()
    n.talking = false
    if task then
      startTask(task)
    end
  end)
end

-- The A button: talk to whoever is in front of Bella, or use the door or sign there.
local function interact()
  local G = game.G
  -- people first
  local n = E.npcInFront()
  if n then talkTo(n); return end
  local tx, ty = E.frontTile()
  local b = map.doorAt(tx, ty)
  if b then
    audio.play("door")
    if b.kind == "hq" then hqDoor(); return end
    if b.kind == "houses" then
      dialog.open({ { text = "Nobody's home. Probably at work. Their payroll's sorted, though." } })
      return
    end
    local task = game.taskFor(G, b.client)
    local be = G.book and G.book[b.client]
    if task then
      startTask(task)
    elseif be and be.status ~= "active" then
      local c = clients[b.client]
      dialog.open({ { speaker = c.name, portrait = portraitFor(b.client),
        text = "We parted ways with " .. c.short .. ". They wave through the window. Mostly politely." } })
    else
      local c = clients[b.client]
      local f = G.friends[b.client] or 0
      dialog.open({ { speaker = c.name, portrait = portraitFor(b.client),
        text = c.blurb .. string.format("  (Friendship %d/10%s)", math.floor(f), game.inHerd(G, b.client) and ", in your herd" or "") } })
    end
    return
  end
  local terr = map.terrainAt(tx, ty)
  if terr == "x" then
    dialog.open({ { text = T.signs[2] } })
  elseif terr == "w" then
    dialog.open({ { text = T.signs[1] } })
  end
end

------------------------------------------------------------------------
-- calls, emails, app queries
------------------------------------------------------------------------
-- Answer the ringing call, email or app query. The answers are shuffled each time.
local function answerCall()
  local G = game.G
  local r = ringing
  ringing = nil
  local d = r.data
  G.today.calls = G.today.calls + 1
  G.totals.calls = (G.totals.calls or 0) + 1
  local cid = r.client
  local cs = cid and clients[cid] and clients[cid].short
  local from = cs and (d.from .. "  ·  " .. cs) or d.from
  local page = { speaker = from, channel = d.channel, text = d.text, choices = {} }
  local order = util.shuffle({ 1, 2, 3 })
  for i, oi in ipairs(order) do
    page.choices[i] = { text = d.options[oi], action = function()
      if oi == d.correct then
        game.addRep(G, 2)
        audio.play("good")
        if cid then CB.onCall(G, cid, true) end
        dialog.insert({ { speaker = from, channel = d.channel, text = d.good } })
        toast("Query sorted! +2 rating", P.good)
      else
        game.addRep(G, -1)
        if cid then CB.onCall(G, cid, false) end
        audio.play("bad")
        dialog.insert({ { speaker = "Bella", portrait = "bison_down_0", text = d.bad } })
      end
      advanceTime(5)
    end }
  end
  dialog.open({ page })
end

-- Count down to the next call, and down again while one is ringing. The more demanding
-- your clients, the more calls in a day (2 to 7).
local function updateCalls(dt)
  local G = game.G
  if ringing then
    ringing.left = ringing.left - dt
    ringing.ringT = ringing.ringT - dt
    if ringing.ringT <= 0 then
      ringing.ringT = 1.6
      audio.play(ringing.data.channel == "phone" and "phone" or (ringing.data.channel == "email" and "email" or "app"))
    end
    if ringing.left <= 0 then
      G.today.callsMissed = G.today.callsMissed + 1
      game.addRep(G, -1)
      if ringing.client then CB.onCallMissed(G, ringing.client) end
      toast(ringing.data.channel == "phone" and "Missed call... they'll ring back grumpy." or "Message ignored. -1 rating", P.bad)
      ringing = nil
    end
    return
  end
  -- demanding clients ring more
  local dem = 0
  for _, id in ipairs(CB.active(G)) do dem = dem + G.book[id].demand end
  if #CB.active(G) == 0 then return end
  local maxCalls = math.max(2, math.min(7, 1 + math.floor(dem / 3)))
  if G.today.calls + G.today.callsMissed >= maxCalls then return end
  if G.minute > cal.DAY_END - 45 then return end
  nextCall = nextCall - dt
  if nextCall <= 0 then
    nextCall = 30 + love.math.random() * 25
    ringing = { data = util.pick(events.interrupts), left = 14, ringT = 0, client = CB.pickClient(G) }
  end
end

------------------------------------------------------------------------
-- pause / inbox / herd
------------------------------------------------------------------------
-- Back to walking around.
local function closeOverlay() overlay = nil end

local openPause
-- The Settings page of the pause menu.
local function openSettings()
  pauseMenu = Menu.new({
    { label = "Sound", value = function() return save.settings.mute and "Off" or "On" end, action = function() audio.toggleMute() end },
    { label = "Swap A/B", value = function() return save.settings.swapAB and "On" or "Off" end, action = function()
      save.settings.swapAB = not save.settings.swapAB
      input.swapAB = save.settings.swapAB
      save.writeSettings()
    end },
    { label = "Touch buttons", value = function()
        local m = save.settings.showTouch or "auto"
        return m == "on" and "On" or (m == "off" and "Off" or "Auto")
      end, action = function()
        local m = save.settings.showTouch or "auto"
        local os = love.system.getOS()
        local mobile = (os == "Android" or os == "iOS")
        -- never offer "Off" on a touch-only device: you couldn't turn it back on
        if mobile then save.settings.showTouch = (m == "on") and "auto" or "on"
        else save.settings.showTouch = (m == "auto" and "on") or (m == "on" and "off") or "auto" end
        save.writeSettings()
      end },
    { label = "Back", action = function() openPause() end },
  }, { x = 95, y = 80, w = 130, onCancel = function() openPause() end })
end

-- The pause menu.
openPause = function()
  overlay = "pause"
  pauseMenu = Menu.new({
    { label = "Resume", action = closeOverlay },
    { label = "Inbox", action = function() overlay = "inbox" end },
    { label = "My Herd", action = function() overlay = "herd" end },
    { label = "Client Book", action = function() openBook(true) end },
    { label = "Office & Team", action = function() openOffice(true) end },
    { label = "Hoofprint Reviews", action = function() openReviews(true) end },
    { label = "League Table", action = function() leagueView.open(game.G); overlay = "league" end },
    { label = "How to Play & Controls", action = function() guide.open("town", { paused = true, browse = true }) end },
    { label = "Settings", action = function() openSettings() end },
    { label = "Save & Quit to Title", action = function()
      S:autosave()
      overlay = nil
      state.switch("title")
    end },
  }, { x = 85, y = 60, w = 150, onCancel = closeOverlay })
end

------------------------------------------------------------------------
-- state callbacks
------------------------------------------------------------------------
-- Arrive in town. params is empty for a new day; after a mini-game or battle it holds {
-- from, success, taskId } and the task is finished here.
function S:enter(params)
  local G = game.G
  if not G then
    log.error("town entered with no game")
    state.switch("title", nil, true)
    return
  end
  G.started = true
  if worldDay ~= G.day or params.reset then initWorld() end
  overlay = nil
  audio.playMusic("town")
  -- returning from a mini-game or battle
  if params.from then
    local task = params.taskId and taskById(params.taskId)
    local def = task and events.tasks[task.kind]
    if def then advanceTime(def.time or 30) end
    if task and params.success then
      local vars = game.taskVars(task)
      local lines = {
        lost_payslips = "Sorted! Every payslip in the right hands. You're a marvel, Bella.",
        tax_code = "That gremlin's gone quiet. Tax code updated and everyone's happy!",
      }
      finishTask(task, lines[task.kind] or "Brilliant, thank you!")
    elseif task then
      dialog.open({ { speaker = clients[task.client].owner, portrait = portraitFor(task.client),
        text = "Not quite there yet... have another go before the deadline?" } })
    end
    if params.taskId and G.minute >= cal.DAY_END then endingDay = false end
  end
  lastMinuteInt = -1
  -- how-to screen at the start of each work day (once a day, remembered in the save)
  guide.reset()
  if G.guideDay ~= G.day then
    guide.open("town", { onClose = function() G.guideDay = G.day end })
  end
end

-- One frame of town life. Whatever is on top gets the buttons and everything beneath it
-- waits: how-to screen first, then dialogue, then menus, then the town itself. That is
-- why there are so many early returns.
function S:update(dt)
  local G = game.G
  if not G then return end
  time = time + dt
  map.update(dt)
  sky.update(dt)
  audio.setRain(sky.level)

  for i = #toasts, 1, -1 do
    toasts[i].t = toasts[i].t - dt
    if toasts[i].t <= 0 then table.remove(toasts, i) end
  end

  -- the clock, calls and people all wait while the how-to screen is up
  if guide.isOpen() then guide.update(dt); return end

  if dialog.isOpen() then
    dialog.update(dt)
    E.updateNPCs(dt, G.minute)
    return
  end

  if overlay == "pause" then
    pauseMenu:update(dt)
    if input.pressed.start then closeOverlay() end
    return
  elseif overlay == "league" then
    if leagueView.update(dt) then overlay = "pause" end
    return
  elseif overlay == "book" or overlay == "office" or overlay == "reviews" then
    local v = (overlay == "book" and bookView) or (overlay == "office" and officeView) or reviewsView
    if v.update(dt) then
      overlay = bookFrom
      if overlay == "pause" then openPause() end
    end
    return
  elseif overlay == "inbox" or overlay == "herd" then
    if input.pressed.b or input.pressed.a or input.pressed.start or input.pressed.x then
      audio.play("back")
      overlay = (overlay == "herd") and "pause" or nil
      if overlay == "pause" and not pauseMenu then openPause() end
    end
    return
  end

  if endingDay then return end

  -- clock
  G.minute = math.min(cal.DAY_END, G.minute + dt / cal.SECONDS_PER_MINUTE)
  local mi = math.floor(G.minute)
  if mi ~= lastMinuteInt then
    lastMinuteInt = mi
    local missed = game.checkDeadlines(G)
    if missed then
      for _, t in ipairs(missed) do
        toast("Deadline missed: " .. t.title .. " (-8 rating)", P.bad)
        audio.play("bad")
      end
    end
  end
  if G.minute >= cal.DAY_END then
    endingDay = true
    dialog.open({ { speaker = "Bella", portrait = "bison_down_0",
      text = "The street lamps buzz on. That's the day done. Time to clock off!" } }, function()
      clockOff()
    end)
    return
  end

  -- input
  if input.pressed.start then audio.play("select"); openPause(); return end
  if input.pressed.x then
    if ringing then answerCall() else overlay = "inbox"; audio.play("select") end
    return
  end
  local pending = game.pendingTasks(G)
  if #pending > 0 then
    if input.pressed.r then selTask = (selTask % #pending) + 1; audio.play("move") end
    if input.pressed.l then selTask = ((selTask - 2) % #pending) + 1; audio.play("move") end
  end
  if selTask > #pending then selTask = 1 end
  if input.pressed.a then interact(); return end

  E.updatePlayer(dt)
  E.updateNPCs(dt, G.minute)
  E.updateTram(dt, camX, function()
    audio.play("hit")
    toast("Ding ding! Mind the tram, Bella!", P.coral)
    local p = E.player
    if p.y < 16 * TS + 12 then p.y = 14 * TS + 14 else p.y = 18 * TS + 14 end
  end)
  E.checkPickups(function(pk)
    G.pickups[pk.id] = true
    G.shades = G.shades + 1
    audio.play("pickup")
    toast(string.format("Pink sunglasses! Shades: %d (Y in query battles)", G.shades), P.hotPink)
  end)
  updateCalls(dt)
end

------------------------------------------------------------------------
-- drawing
------------------------------------------------------------------------
-- Rebuild the top bar's texts only when a value has changed.
local function refreshHudStrings(G)
  local mi = math.floor(G.minute)
  if clockStr == "" or mi ~= S._lastClock then
    S._lastClock = mi
    clockStr = util.clockString(mi)
    dateStr = cal.label(G.day)
  end
  if G.money ~= lastMoney or G.invoice ~= S._lastInv then
    lastMoney, S._lastInv = G.money, G.invoice
    moneyStr = util.money(G.money)
  end
  if G.rep ~= lastRep then lastRep = G.rep; repStr = tostring(G.rep) end
  if G.shades ~= lastShades then lastShades = G.shades; shadesStr = tostring(G.shades) end
end

-- Point at the door for the selected task: bouncing above it, or at the screen edge if
-- it is out of view.
local function drawTargetArrow(G)
  local pending = game.pendingTasks(G)
  local task = pending[selTask]
  if not task then return end
  local dx, dy = doorPos(task.client)
  if not dx then return end
  local sx, sy = dx - camX, dy - camY
  if sx > 8 and sx < 312 and sy > 22 and sy < 200 then
    local bob = math.floor(math.abs(math.sin(time * 4)) * 3)
    ui.icon("arrow", sx - 3, sy - 12 - bob)
  else
    local cx, cy = 160, 120
    local ang = math.atan2(sy - cy, sx - cx)
    local ex = util.clamp(cx + math.cos(ang) * 150, 10, 310)
    local ey = util.clamp(cy + math.sin(ang) * 110, 24, 196)
    lg.setColor(1, 1, 1, 0.8 + 0.2 * math.sin(time * 6))
    atlas.draw("arrow", ex, ey, false, 1, 1, ang - math.pi / 2)
    lg.setColor(1, 1, 1, 1)
  end
end

-- Draw the top bar, the task tracker, the ringing notice and the toasts.
local function drawHud(G)
  refreshHudStrings(G)
  -- top bar
  ui.setc(P.navy, 0.85)
  lg.rectangle("fill", 0, 0, 320, 15)
  ui.setc(P.magenta, 0.7)
  lg.rectangle("fill", 0, 15, 320, 1)
  lg.setColor(1, 1, 1, 1)
  gfx.text(dateStr, 4, 2.5, "smallb", P.pink)
  gfx.text(clockStr, 56, 2.5, "smallb", P.white)
  local wicon = (G.weather == "clear") and "sun" or ((G.weather == "rain") and "rainCloud" or "cloud")
  ui.icon(wicon, 82, 4)
  ui.icon("coin", 196, 4)
  gfx.text(moneyStr, 205, 2.5, "smallb", P.gold)
  ui.icon("star", 248, 4)
  gfx.text(repStr, 257, 2.5, "smallb", P.white)
  ui.icon("shades", 276, 5)
  gfx.text(shadesStr, 290, 2.5, "smallb", P.hotPink)
  -- day progress bar under clock
  local frac = (G.minute - cal.DAY_START) / (cal.DAY_END - cal.DAY_START)
  ui.setc(P.teal, 0.8)
  lg.rectangle("fill", 0, 15, math.floor(320 * frac), 1)
  lg.setColor(1, 1, 1, 1)

  -- task tracker
  local pending = game.pendingTasks(G)
  ui.panel(4, 216, 228, 20, 0.95)
  local task = pending[selTask]
  if task then
    local left = task.deadline - G.minute
    local urgent = left < 60
    gfx.text(string.format("%d/%d  %s", selTask, #pending, task.title), 10, 218, "bold", urgent and P.coral or P.text)
    gfx.text(string.format("%s · by %s%s", clients[task.client].short, util.clockString(task.deadline),
      clients[task.client].remote and " · at HQ" or ""), 10, 227, "small", P.muted)
    gfx.text("L/R switch · X inbox", 226, 227, "tiny", P.faint, "right")
  else
    gfx.text("All tasks done! Head to HQ to clock off.", 10, 222, "bold", P.good)
  end

  -- ringing notification
  if ringing then
    local ch = ringing.data.channel
    local label = ch == "phone" and "Phone ringing!" or (ch == "email" and "New email!" or "App query!")
    local col = ch == "phone" and P.teal or (ch == "email" and P.lilac or P.coral)
    local shake = math.floor(math.sin(time * 40) * 1.5)
    ui.panel(234 + shake, 20, 82, 26, 1, col)
    ui.icon(ch == "phone" and "bubble" or (ch == "email" and "payslip" or "gremlinMini"), 239 + shake, 27)
    gfx.text(label, 250 + shake, 22, "smallb", col)
    gfx.text("Press X to answer", 250 + shake, 31, "tiny", P.text)
    ui.bar(239, 42, 72, 2, ringing.left / 14, col)
  end

  -- toasts
  local ty = 20
  for i = 1, #toasts do
    local tt = toasts[i]
    local a = math.min(1, tt.t * 2)
    gfx.text(tt.text, 160, ty, "smallb", tt.col, "center", nil, "outline", 0, a)
    ty = ty + 10
  end
end

-- Draw today's tasks with their status.
local function drawInbox(G)
  ui.dim(0.6)
  ui.panel(14, 20, 292, 200)
  gfx.text("INBOX", 24, 25, "head", P.lilac)
  gfx.text("B to close", 296, 27, "tiny", P.faint, "right")
  local y = 42
  for _, task in ipairs(G.tasks) do
    local status, col
    if task.done then status, col = "DONE", P.good
    elseif task.missed then status, col = "MISSED", P.bad
    else status, col = "by " .. util.clockString(task.deadline), P.gold end
    gfx.text(task.title .. "  ·  " .. clients[task.client].short, 24, y, "bold", task.done and P.muted or P.text)
    gfx.text(status, 296, y, "smallb", col, "right")
    gfx.text(task.brief, 24, y + 9, "small", P.muted, "left", 270)
    y = y + ((#G.tasks > 4) and 27 or 30)
  end
  gfx.text(string.format("To invoice on pay day: %s", util.money(G.invoice)), 24, 206, "smallb", P.gold)
end

-- Draw the clients who help in battles, and their friendship hearts.
local function drawHerd(G)
  ui.dim(0.6)
  ui.panel(14, 20, 292, 200)
  gfx.text("MY HERD", 24, 25, "head", P.lilac)
  gfx.text("B to close", 296, 27, "tiny", P.faint, "right")
  if #G.herd == 0 then
    gfx.text("No clients in your herd yet. Finish a task for a client and they'll join!", 160, 110, "body", P.muted, "center", 240)
    return
  end
  local y = 44
  for _, id in ipairs(G.herd) do
    local c = clients[id]
    atlas.draw(c.ownerId .. "_down_0", 24, y)
    gfx.text(c.name, 44, y - 1, "bold", P.text)
    local s = c.stats
    gfx.text(string.format("ACC %d  SPD %d  CHARM %d  PAT %d", s.acc, s.spd, s.charm, s.pat), 44, y + 8, "tiny", P.teal)
    gfx.text(c.ability.name .. ": " .. c.ability.desc, 44, y + 15, "tiny", P.muted)
    local f = math.floor(G.friends[id] or 0)
    for h = 1, 5 do ui.icon((f >= h * 2) and "heart" or "heartEmpty", 250 + (h - 1) * 9, y + 2) end
    y = y + 38
  end
end

-- Draw everything from back to front: ground, people, treetops, lighting, rain, then
-- the text and menus.
function S:draw()
  local G = game.G
  if not G then return end
  -- camera
  camX = util.clamp(math.floor(E.player.x - 160), 0, map.pw - 320)
  camY = util.clamp(math.floor(E.player.y - 8 - 120), 0, map.ph - 240)
  local night = sky.night(G.minute)

  lg.translate(-camX, -camY)
  map.drawGround(night)
  map.drawSigns(time)
  E.draw(time, camX, camY)
  map.drawOverhead()
  lg.origin()

  sky.drawTintAndLights(G.minute, map.lights, camX, camY, time)
  sky.drawRain()

  -- HQ name on its sign (sharp text)
  local hq = map.buildingsById.hq
  if hq then
    local hx = (hq.x + hq.w / 2) * TS - camX
    local hy = (hq.y + 1) * TS + 3 - camY
    if hx > -60 and hx < 380 and hy > -20 and hy < 250 then
      gfx.text("BUFFALO PAYROLL", hx, hy, "tiny", P.white, "center", nil, "glow")
    end
  end

  drawTargetArrow(G)
  drawHud(G)

  if overlay or dialog.isOpen() then gfx.layer() end
  if overlay == "pause" then
    ui.dim(0.55)
    gfx.glowText("PAUSED", 160, 40, "title", P.white, P.magenta, "center")
    pauseMenu:draw()
  elseif overlay == "inbox" then
    drawInbox(G)
  elseif overlay == "herd" then
    drawHerd(G)
  elseif overlay == "league" then
    leagueView.draw()
  elseif overlay == "book" then
    bookView.draw()
  elseif overlay == "office" then
    officeView.draw()
  elseif overlay == "reviews" then
    reviewsView.draw()
  end
  dialog.draw()
  guide.draw()
end

return S
