-- Game state (plain data only, so it can be saved) and the rules that change it.

local cal = require("src.game.calendar")
local events = require("src.data.events")
local clients = require("src.data.clients")
local util = require("src.core.util")
local save = require("src.core.save")
local log = require("src.core.log")
local CB = require("src.game.clientbook")
local B = require("src.game.business")

local game = {}

game.G = nil

function game.new(modeKey)
  local G = {
    mode = modeKey or "long",  -- game length: quick / medium / long (see mode.lua)
    day = 1,
    minute = cal.DAY_START,
    money = 250,
    rep = 50,            -- "Stampede Rating" 0-100
    shades = 0,          -- sunglasses power-ups held
    invoice = 0,         -- fees to collect on pay day
    pickups = {},        -- collected pickup ids
    herd = {},           -- client ids that joined the herd
    friends = { cobble = 0, torque = 0, littleherd = 0, velvet = 0 },
    talkedToday = {},
    tasks = {},
    nextTaskId = 1,
    weather = "rain",
    player = nil,        -- { x, y, dir } when saved mid-day
    today = { done = 0, missed = 0, fees = 0, rep = 0, calls = 0, callsMissed = 0 },
    totals = { done = 0, missed = 0, battles = 0, calls = 0 },
    started = false,     -- has the current day's briefing been seen?
  }
  game.G = G
  CB.init(G)
  game.startDay(G)
  return G
end

function game.load(G)
  game.G = G
  -- fill in anything newer versions added
  local fresh = {
    money = 0, rep = 50, shades = 0, invoice = 0, pickups = {}, herd = {},
    friends = { cobble = 0, torque = 0, littleherd = 0, velvet = 0 },
    talkedToday = {}, tasks = {}, nextTaskId = 1, weather = "clear",
    today = { done = 0, missed = 0, fees = 0, rep = 0, calls = 0, callsMissed = 0 },
    totals = { done = 0, missed = 0, battles = 0, calls = 0 },
  }
  for k, v in pairs(fresh) do if G[k] == nil then G[k] = v end end
  CB.init(G)
  G.day = math.max(1, tonumber(G.day) or 1)
  G.minute = util.clamp(tonumber(G.minute) or cal.DAY_START, cal.DAY_START, cal.DAY_END)
  return G
end

local function fill(s, t)
  return (s:gsub("{(%w+)}", function(k) return t[k] or k end))
end
game.fill = fill

local function makeTask(G, kind, clientId, deadline)
  local def = events.tasks[kind]
  local c = clients[clientId]
  if not def or not c then return nil end
  local staff = util.pick(c.staff)
  local vars = { client = c.short, owner = c.owner, staff = staff }
  local task = {
    id = G.nextTaskId,
    kind = kind,
    client = clientId,
    staff = staff,
    title = def.title,
    channel = def.channel,
    method = def.method,
    brief = fill(def.brief, vars),
    deadline = deadline,
    fee = math.floor(def.fee * CB.feeMult(G, clientId) / 5 + 0.5) * 5,
    done = false,
    missed = false,
  }
  G.nextTaskId = G.nextTaskId + 1
  return task
end

function game.taskVars(task)
  local c = clients[task.client]
  return { client = c.short, owner = c.owner, staff = task.staff or "someone" }
end

function game.generateTasks(G)
  G.tasks = {}
  if G.day == 1 then
    for _, t in ipairs(events.day1) do
      G.tasks[#G.tasks + 1] = makeTask(G, t.kind, t.client, t.deadline)
    end
    return
  end
  -- staff escalations from yesterday land in your inbox first
  local esc = G.escalations or {}
  G.escalations = nil
  local escKinds = { "tax_code", "bank_change", "sickness", "late_timesheets", "leaver" }
  for i, x in ipairs(esc) do
    if clients[x.client] and CB.isActive(G, x.client) then
      local t = makeTask(G, escKinds[love.math.random(1, #escKinds)], x.client, (12 + i * 2) * 60)
      if t then
        t.title = "Escalated: " .. t.title
        t.brief = x.staff .. " needs you: " .. t.brief
        G.tasks[#G.tasks + 1] = t
      end
    end
  end
  local count = CB.taskCount(G)
  if count <= 0 then return end
  local kinds = {}
  for k in pairs(events.tasks) do kinds[#kinds + 1] = k end
  table.sort(kinds) -- stable order before shuffling
  util.shuffle(kinds)
  local deadlines = { 10 * 60 + 30, 11 * 60 + 30, 13 * 60, 14 * 60 + 30, 16 * 60, 17 * 60 + 30, 19 * 60 }
  -- always at least one minigame and one battle so each day has variety
  local chosen = { "lost_payslips", "tax_code" }
  for _, k in ipairs(kinds) do
    if #chosen >= count then break end
    if k ~= "lost_payslips" and k ~= "tax_code" then chosen[#chosen + 1] = k end
  end
  -- more tasks than kinds? repeat quiz kinds
  while #chosen < count do chosen[#chosen + 1] = kinds[love.math.random(1, #kinds)] end
  while #chosen > count do table.remove(chosen) end
  util.shuffle(chosen)
  local dl = util.shuffle(deadlines)
  local picked = {}
  for i = 1, #chosen do picked[i] = dl[i] end
  table.sort(picked)
  -- demanding clients send more of the work
  local last
  for i, k in ipairs(chosen) do
    local cid = CB.pickClient(G, last, true)
    if cid then
      last = cid
      G.tasks[#G.tasks + 1] = makeTask(G, k, cid, picked[i])
    end
  end
end

function game.rollWeather(G)
  local r = love.math.random()
  if r < 0.45 then G.weather = "rain" elseif r < 0.75 then G.weather = "drizzle" else G.weather = "clear" end
  if G.day == 1 then G.weather = "drizzle" end
end

function game.startDay(G)
  G.minute = cal.DAY_START
  G.today = { done = 0, missed = 0, fees = 0, rep = 0, calls = 0, callsMissed = 0 }
  G.talkedToday = {}
  G.player = nil
  G.started = false
  game.rollWeather(G)
  CB.init(G)
  CB.startDay(G, cal.info(G.day))
  game.generateTasks(G)
end

function game.addRep(G, n)
  local before = G.rep
  G.rep = util.clamp(G.rep + n, 0, 100)
  G.today.rep = G.today.rep + (G.rep - before)
end

function game.addFriend(G, clientId, n)
  if not clientId or G.friends[clientId] == nil then return end
  G.friends[clientId] = util.clamp(G.friends[clientId] + n, 0, 10)
end

function game.inHerd(G, clientId)
  for _, id in ipairs(G.herd) do if id == clientId then return true end end
  return false
end

-- returns true if the client just joined the herd
function game.completeTask(G, task)
  if task.done then return false end
  task.done = true
  G.invoice = G.invoice + task.fee
  G.today.done = G.today.done + 1
  G.today.fees = G.today.fees + task.fee
  G.totals.done = G.totals.done + 1
  G.totals.fees = (G.totals.fees or 0) + task.fee
  game.addRep(G, 5)
  game.addFriend(G, task.client, 1)
  CB.onTaskDone(G, task.client)
  -- town clients join the herd (they help in query battles)
  local c = clients[task.client]
  if c and c.ability and not game.inHerd(G, task.client) then
    G.herd[#G.herd + 1] = task.client
    return true
  end
  return false
end

function game.pendingTasks(G)
  local list = {}
  for _, t in ipairs(G.tasks) do if not t.done and not t.missed then list[#list + 1] = t end end
  return list
end

-- called when the clock moves; returns list of newly missed tasks (or nil)
function game.checkDeadlines(G)
  local missedNow = nil
  for _, t in ipairs(G.tasks) do
    if not t.done and not t.missed and G.minute >= t.deadline then
      t.missed = true
      G.today.missed = G.today.missed + 1
      G.totals.missed = G.totals.missed + 1
      game.addRep(G, -8)
      CB.onTaskMissed(G, t.client)
      missedNow = missedNow or {}
      missedNow[#missedNow + 1] = t
    end
  end
  return missedNow
end

function game.taskFor(G, clientId)
  for _, t in ipairs(G.tasks) do
    if t.client == clientId and not t.done and not t.missed then return t end
  end
  return nil
end

-- Day end: returns summary, applies pay day, advances to next morning and saves.
function game.endDay(G)
  local info = cal.info(G.day)
  -- anything still open counts as missed
  for _, t in ipairs(G.tasks) do
    if not t.done and not t.missed then
      t.missed = true
      G.today.missed = G.today.missed + 1
      G.totals.missed = G.totals.missed + 1
      game.addRep(G, -8)
      CB.onTaskMissed(G, t.client)
    end
  end
  -- too many clients for the office? everyone suffers
  local over = CB.endDay(G)
  if over > 0 then game.addRep(G, -math.min(4, 2 * over)) end
  local summary = {
    info = info,
    done = G.today.done,
    missed = G.today.missed,
    fees = G.today.fees,
    rep = G.today.rep,
    calls = G.today.calls,
    callsMissed = G.today.callsMissed,
    payday = info.payday,
    paid = 0,
    perfect = (G.today.missed == 0 and G.today.callsMissed == 0),
  }
  -- word of mouth: a perfect day earns a referral lead (used by the future marketing module)
  if summary.perfect and summary.done > 0 then
    G.leads = (G.leads or 0) + 1
    summary.lead = true
  end
  summary.leads = G.leads or 0
  -- league table standing for today (before the rivals grow overnight)
  local okL, rank, total, moved = pcall(function() return require("src.game.league").recordDay(G) end)
  if okL then
    summary.rank, summary.total, summary.moved = rank, total, moved
    -- reaching #1 completes the game (you can keep playing afterwards)
    if rank == 1 and not G.wonDay then
      G.wonDay = G.day
      summary.champion = true
      log.info("CHAMPION on day %d", G.day)
    end
  else
    log.error("league: " .. tostring(rank))
  end
  summary.over = over
  -- your team handles their own clients' routine work
  local staffLines, staffFees, escalations = B.staffDay(G, function(id) return CB.typicalFee(G, id) end)
  G.invoice = G.invoice + staffFees
  G.totals.fees = (G.totals.fees or 0) + staffFees
  summary.staffLines, summary.staffFees = staffLines, staffFees
  G.escalations = escalations
  if info.payday then
    summary.paid = G.invoice
    summary.retainer = CB.retainer(G)
    summary.costs = B.weeklyCosts(G)
    G.money = G.money + G.invoice + summary.retainer - summary.costs
    G.totals.fees = (G.totals.fees or 0) + summary.retainer
    G.invoice = 0
    -- never a game over: an overdraft just costs a little rating
    if G.money < 0 then
      summary.overdraft = true
      game.addRep(G, -1)
    end
  end
  G.day = G.day + 1
  game.startDay(G)
  summary.saved = save.write(G)
  log.info("Day ended: done=%d missed=%d payday=%s", summary.done, summary.missed, tostring(summary.payday))
  return summary
end

return game
