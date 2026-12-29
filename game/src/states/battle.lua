-- Query battle: a query creature asks awkward questions; pick the right
-- response. Right answers are super effective. Composure is Bella's HP.

local gfx = require("src.core.gfx")
local state = require("src.core.state")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local guide = require("src.ui.guide")
local audio = require("src.audio.audio")
local game = require("src.game.game")
local C = require("src.data.creatures")
local clients = require("src.data.clients")

local S = {}
local lg = love.graphics

local MAX_COMPOSURE = 30
local b = {}   -- battle state

-- Is this client in the herd? Each one gives a different battle bonus.
local function hasHerd(id)
  return game.G and game.inHerd(game.G, id)
end

-- Add a message to the queue. fn (optional) runs when that message appears, so damage
-- and sounds match the words.
local function queueMsg(text, fn)
  b.msgs[#b.msgs + 1] = { text = text, fn = fn }
end

-- Show the next queued message. Returns false when there are none left.
local function nextMsg()
  local m = table.remove(b.msgs, 1)
  if not m then
    b.msg = nil
    return false
  end
  b.msg = m
  b.shown = 0
  b.msgLen = util.ulen(m.text)
  b.visible, b.visibleN = "", -1
  if m.fn then m.fn() end
  return true
end

-- The creature asks its next query and the player gets to choose.
local function nextQuery()
  b.qi = b.qi % #b.queries + 1
  b.query = b.queries[b.qi]
  b.phase = "choose"
end

-- End the battle. update() then returns to town with the result.
local function finish(success)
  b.phase = "done"
  b.success = success
end

-- After both sides have acted: has someone won, or is there another query?
local function afterTurn()
  if b.enemyHp <= 0 then
    queueMsg(b.creature.outro, function() audio.play("fanfare") end)
    queueMsg("Query resolved! Accurate, on time, every time.")
    b.phase = "msgs"
    b.afterMsgs = function() finish(true) end
    return
  end
  if b.composure <= 0 then
    queueMsg("Bella's composure is gone... time for a breather and a biscuit.", function() audio.play("bad") end)
    queueMsg("Come back and try again before the deadline!")
    b.phase = "msgs"
    b.afterMsgs = function() finish(false) end
    return
  end
  b.phase = "msgs"
  b.afterMsgs = nextQuery
end

-- Bella uses response number mi. Works out the damage, then queues the messages that
-- apply it. A matching response does 10 to 13, a wrong one 3; sunglasses double it.
local function useMove(mi)
  local move = C.moves[mi]
  local q = b.query
  local correct = (move.beats == q.type)
  local crit = b.shadesOn
  b.shadesOn = false
  queueMsg("Bella used " .. move.name .. "!", function() audio.play("select") end)

  local dmg
  if correct then
    dmg = 10 + love.math.random(0, 3)
    if move.beats == "data" and hasHerd("torque") then dmg = dmg + 3 end
    if move.beats == "panic" and hasHerd("littleherd") then dmg = dmg + 3 end
  else
    dmg = 3
  end
  if crit then
    dmg = math.floor(dmg * (hasHerd("velvet") and 2.5 or 2))
  end
  local d = dmg
  queueMsg(correct and (crit and "SHADES ON! Dazzlingly accurate!" or "Spot on! It's super effective!")
    or (crit and "Shades on... but not the right answer." or "Not quite the right answer..."), function()
    b.enemyHp = math.max(0, b.enemyHp - d)
    b.enemyFlash = 0.35
    b.enemyShake = 0.3
    audio.play(correct and "hit" or "bad", correct and 1 or 0.8)
  end)
  if move.id == "cuppa" then
    queueMsg("A calming cuppa. Composure restored!", function()
      b.composure = math.min(MAX_COMPOSURE, b.composure + 6)
      audio.play("good")
    end)
  end
  if b.enemyHp - d > 0 then
    local hurt = correct and love.math.random(2, 3) or love.math.random(6, 9)
    queueMsg(correct and "The gremlin mutters crossly." or "The gremlin gets louder! Composure drops!", function()
      b.composure = math.max(0, b.composure - hurt)
      b.playerShake = 0.3
      audio.play("hit", 0.7)
    end)
    if hasHerd("cobble") and love.math.random() < 0.35 then
      queueMsg("Marnie from Cobble & Crumb sends biscuits! +5 composure", function()
        b.composure = math.min(MAX_COMPOSURE, b.composure + 5)
        audio.play("coin")
      end)
    end
  end
  b.phase = "msgs"
  b.afterMsgs = afterTurn
  nextMsg()
end

-- Set up a new battle. params: creature (key in creatures.lua), taskId and client.
function S:enter(params)
  local cr = C[params.creature] or C.taxcode_gremlin
  b = {
    creature = cr,
    taskId = params.taskId,
    client = params.client,
    enemyHp = cr.hp, enemyMax = cr.hp,
    composure = MAX_COMPOSURE,
    queries = util.shuffle(util.deepcopy(cr.queries)),
    qi = 0,
    msgs = {},
    msg = nil,
    phase = "msgs",
    sel = 1,
    t = 0,
    enemyFlash = 0, enemyShake = 0, playerShake = 0,
    shadesOn = false,
    introY = 0,
  }
  queueMsg(cr.intro, function() audio.play("ding", 0.6) end)
  queueMsg("It's clutching a query for " .. (clients[params.client] and clients[params.client].short or "a client") .. "!")
  b.afterMsgs = nextQuery
  -- how-to screen first; the creature makes its entrance once it's closed
  guide.reset()
  guide.open("battle", { onClose = nextMsg })
  audio.playMusic("battle")
  if game.G then game.G.totals.battles = (game.G.totals.battles or 0) + 1 end
end

-- One frame. b.phase is where we are: "msgs" (showing messages), "choose" (player
-- picks), "done" then "leaving" (going back to town).
function S:update(dt)
  if guide.isOpen() then guide.update(dt); return end
  if input.pressed.start and (b.phase == "msgs" or b.phase == "choose") then
    audio.play("select")
    guide.open("battle", { paused = true })
    return
  end
  b.t = b.t + dt
  b.enemyFlash = math.max(0, b.enemyFlash - dt)
  b.enemyShake = math.max(0, b.enemyShake - dt)
  b.playerShake = math.max(0, b.playerShake - dt)
  -- smooth bars
  b.hpShown = util.approach(b.hpShown or b.enemyHp, b.enemyHp, dt * 30)
  b.compShown = util.approach(b.compShown or b.composure, b.composure, dt * 30)

  if b.phase == "msgs" then
    if b.msg then
      if b.shown < b.msgLen then
        b.shown = math.min(b.msgLen, b.shown + dt * 70)
        if input.pressed.a then b.shown = b.msgLen end
      elseif input.pressed.a or input.pressed.b then
        if b.phase == "msgs" and not nextMsg() then
          local f = b.afterMsgs
          b.afterMsgs = nil
          if f then f() end
          if b.phase == "msgs" and not b.msg then nextMsg() end
        end
      end
    else
      local f = b.afterMsgs
      b.afterMsgs = nil
      if f then f() end
      if b.phase == "msgs" then nextMsg() end
    end
  elseif b.phase == "choose" then
    local s = b.sel
    if input.pressed.left and (s == 2 or s == 4) then b.sel = s - 1; audio.play("move") end
    if input.pressed.right and (s == 1 or s == 3) then b.sel = s + 1; audio.play("move") end
    if input.pressed.up and s >= 3 then b.sel = s - 2; audio.play("move") end
    if input.pressed.down and s <= 2 then b.sel = s + 2; audio.play("move") end
    if input.pressed.y then
      local G = game.G
      if b.shadesOn then
        b.shadesOn = false
        G.shades = G.shades + 1
        audio.play("back")
      elseif G and G.shades > 0 then
        b.shadesOn = true
        G.shades = G.shades - 1
        audio.play("pickup")
      else
        audio.play("bad")
      end
    end
    if input.pressed.a then useMove(b.sel) end
  elseif b.phase == "done" then
    b.phase = "leaving"
    state.switch("town", { from = "battle", success = b.success, taskId = b.taskId })
  end
end

local TYPE_COL = { confusion = P.lilac, data = P.teal, panic = P.coral, official = P.gold }

-- Draw the two fighters, their bars, the query, and either the messages or the four
-- responses.
function S:draw()
  lg.clear(P.bg[1], P.bg[2], P.bg[3], 1)
  -- backdrop: neon office floor
  for i = 0, 11 do
    local y = 100 + i * i * 1.2
    ui.setc(P.navy2, 0.6)
    lg.rectangle("fill", 0, math.floor(y), 320, 1)
  end
  ui.setc(P.magenta, 0.12)
  lg.ellipse("fill", 236, 92, 50, 10)
  ui.setc(P.violet, 0.15)
  lg.ellipse("fill", 70, 158, 56, 11)
  lg.setColor(1, 1, 1, 1)

  -- enemy
  local ex = 216 + (b.enemyShake > 0 and math.floor(math.sin(b.t * 60) * 3) or 0)
  local ey = 50 + math.floor(math.sin(b.t * 2.5) * 2)
  if b.enemyHp > 0 or (b.phase == "msgs" and b.enemyFlash > 0) then
    atlas.draw(b.creature.sprite, ex, ey)
    if b.enemyFlash > 0 and math.floor(b.enemyFlash * 20) % 2 == 0 then
      lg.setBlendMode("add")
      lg.setColor(1, 1, 1, 0.7)
      atlas.draw(b.creature.sprite, ex, ey)
      lg.setBlendMode("alpha")
      lg.setColor(1, 1, 1, 1)
    end
  end

  -- player
  local px = 46 + (b.playerShake > 0 and math.floor(math.sin(b.t * 60) * 3) or 0)
  atlas.draw("bisonBack", px, 122)
  if b.shadesOn then
    lg.setBlendMode("add")
    lg.setColor(P.hotPink[1], P.hotPink[2], P.hotPink[3], 0.3 + 0.2 * math.sin(b.t * 10))
    lg.draw(atlas.image, atlas.q("glow"), px + 24, 140, 0, 2.5, 2.5, 16, 16)
    lg.setBlendMode("alpha")
    lg.setColor(1, 1, 1, 1)
  end

  -- info panels
  ui.panel(8, 8, 128, 30)
  gfx.text(b.creature.name, 14, 11, "bold", P.text)
  gfx.text("Lv " .. b.creature.level, 130, 11, "tiny", P.muted, "right")
  gfx.text("PATIENCE", 14, 24, "tiny", P.muted)
  ui.bar(48, 26, 82, 4, (b.hpShown or b.enemyHp) / b.enemyMax, P.magenta)

  ui.panel(184, 124, 128, 32)
  gfx.text("BELLA", 190, 127, "bold", P.pink)
  gfx.text(string.format("%d/%d", math.ceil(b.compShown or b.composure), MAX_COMPOSURE), 306, 127, "tiny", P.muted, "right")
  gfx.text("COMPOSURE", 190, 140, "tiny", P.muted)
  ui.bar(232, 142, 74, 4, (b.compShown or b.composure) / MAX_COMPOSURE, P.teal)
  if game.G then
    ui.icon("shades", 190, 150)
    gfx.text("x" .. game.G.shades .. (b.shadesOn and "  SHADES ON!" or ""), 203, 148.5, "tiny", P.hotPink)
  end

  -- the query (speech bubble)
  if b.phase == "choose" and b.query then
    ui.panel(10, 46, 192, 36, 1, TYPE_COL[b.query.type])
    lg.setColor(P.navy[1], P.navy[2], P.navy[3], 1)
    lg.polygon("fill", 200, 58, 210, 62, 200, 68)
    lg.setColor(1, 1, 1, 1)
    gfx.text(C.typeNames[b.query.type] .. " QUERY", 16, 48, "tiny", TYPE_COL[b.query.type])
    gfx.text("\"" .. b.query.text .. "\"", 16, 56, "small", P.text, "left", 180)
  end

  -- bottom panel
  ui.panel(4, 166, 312, 70)
  if b.phase == "choose" then
    gfx.text("Pick the best response:", 12, 169, "smallb", P.muted)
    gfx.text(game.G and game.G.shades > 0 and "Y: Shades power-up" or "", 308, 169, "tiny", P.hotPink, "right")
    for i, mv in ipairs(C.moves) do
      local col = (i - 1) % 2
      local rowi = math.floor((i - 1) / 2)
      local x, y = 10 + col * 152, 182 + rowi * 25
      if i == b.sel then
        ui.pill(x, y, 146, 22, 0.95)
        gfx.text(mv.name, x + 8, y + 2, "bold", P.ink)
        gfx.text(mv.desc, x + 8, y + 12, "tiny", P.ink)
      else
        ui.setc(P.navy2)
        lg.rectangle("fill", x, y, 146, 22)
        lg.setColor(1, 1, 1, 1)
        gfx.text(mv.name, x + 8, y + 2, "bold", P.text)
        gfx.text(mv.desc, x + 8, y + 12, "tiny", P.muted)
      end
    end
  elseif b.msg then
    local n = math.floor(b.shown)
    if n ~= b.visibleN then
      b.visible = util.usub(b.msg.text, n)
      b.visibleN = n
    end
    gfx.text(b.visible, 14, 176, "body", P.text, "left", 290)
    if b.shown >= b.msgLen then
      ui.icon("arrow", 300, 222 + math.floor(math.abs(math.sin(b.t * 5)) * 2))
    end
  end
  guide.draw()
end

return S
