-- Client Book screen: who you work for, who wants to work with you, and
-- the decisions: keep, raise fees, say goodbye, take on, or decline.
--   Up/Down pick a client, A decide, B close.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")
local Menu = require("src.ui.menu")
local clients = require("src.data.clients")
local CB = require("src.game.clientbook")
local B = require("src.game.business")
local R = require("src.game.reviews")

local V = {}

local G
local rows = {}      -- { kind = "head"|"client", id, label }
local sel = 1
local top = 1
local menu = nil
local msg, msgT, msgCol = nil, 0, P.text
local onRepChange = nil

local LIST_X, LIST_Y, ROW_H, VISIBLE = 18, 46, 11, 14

-- Show a message at the bottom for 4 seconds.
local function setMsg(text, col)
  msg, msgT, msgCol = text, 4, col or P.text
end

-- Remake the list of rows from the save, after opening the screen or any decision.
-- Headings and notes cannot be selected.
local function rebuild()
  rows = {}
  rows[#rows + 1] = { kind = "head", label = "YOUR CLIENTS" }
  local act = CB.active(G)
  for _, id in ipairs(act) do rows[#rows + 1] = { kind = "client", id = id } end
  if #act == 0 then rows[#rows + 1] = { kind = "note", label = "Nobody! Take on an enquiry." } end
  local enq = CB.enquiries(G)
  rows[#rows + 1] = { kind = "head", label = "ENQUIRIES" }
  for _, id in ipairs(enq) do rows[#rows + 1] = { kind = "client", id = id } end
  if #enq == 0 then rows[#rows + 1] = { kind = "note", label = "None right now." } end
  if sel > #rows then sel = #rows end
  if sel < 1 then sel = 1 end
  if rows[sel].kind ~= "client" then
    for i = 1, #rows do if rows[i].kind == "client" then sel = i; break end end
  end
end

-- The selected client's id and book row, or nil.
local function current()
  local r = rows[sel]
  if r and r.kind == "client" then return r.id, G.book[r.id] end
  return nil
end

-- Move the selection up (-1) or down (1), skipping headings and scrolling if needed.
local function move(dir)
  local n = #rows
  local i = sel
  for _ = 1, n do
    i = i + dir
    if i < 1 or i > n then return end
    if rows[i].kind == "client" then sel = i; audio.play("move"); break end
  end
  if sel < top then top = sel end
  if sel >= top + VISIBLE then top = sel - VISIBLE + 1 end
  if top > 1 and rows[top - 1].kind == "head" and sel - (top - 1) < VISIBLE then top = top - 1 end
end

-- Close the decision menu.
local function closeMenu() menu = nil end

-- Open the decisions for the selected client: keep, assign, raise fees or part ways for
-- clients; three bids or decline for enquiries.
local function openMenu()
  local id, e = current()
  if not id then return end
  local c = clients[id]
  local items
  if e.status == "active" then
    items = {
      { label = "Keep them", action = function() closeMenu(); setMsg("Steady as she goes.", P.teal) end },
      { label = "Assign to...", action = function()
          local team = {}
          for _, h in ipairs(B.team(G)) do
            local hh = h
            team[#team + 1] = {
              label = string.format("%s  %d/%d", B.nameOf(G, hh), B.loadOf(G, hh), B.capOf(G, hh)),
              action = function()
                e.handler = hh
                closeMenu()
                if hh == "bella" then
                  setMsg(c.short .. " is yours: their work comes to your inbox.", P.teal)
                else
                  setMsg(B.nameOf(G, hh) .. " now looks after " .. c.short .. ".", P.teal)
                end
                if B.loadOf(G, hh) > B.capOf(G, hh) then
                  setMsg(B.nameOf(G, hh) .. " is now OVERLOADED. Their clients will suffer.", P.coral)
                end
              end,
            }
          end
          team[#team + 1] = { label = "Cancel", action = closeMenu }
          menu = Menu.new(team, { x = 150, y = 120, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
        end },
      { label = "Ask for higher fees", action = function()
          local text, left = CB.raiseFees(G, id)
          closeMenu()
          setMsg(text, left and P.bad or P.gold)
          audio.play(left and "bad" or "select")
          rebuild()
        end },
      { label = "Say goodbye...", action = function()
          menu = Menu.new({
            { label = "Yes, part ways", action = function()
                local text, dr = CB.ditch(G, id)
                if dr ~= 0 and onRepChange then onRepChange(dr) end
                closeMenu()
                setMsg("Goodbye, " .. c.short .. ". " .. text, dr < 0 and P.coral or P.lilac)
                audio.play("back")
                rebuild()
              end },
            { label = "No, keep them", action = closeMenu },
          }, { x = 170, y = 150, w = 130, onCancel = closeMenu })
        end },
    }
  else
    items = {}
    for i, bid in ipairs(CB.BIDS) do
      local bi = i
      local pct = math.floor(CB.bidChance(G, id, bi) * 100 + 0.5)
      items[#items + 1] = {
        label = string.format("%s  %s/wk  %d%%", bid.label:gsub(" bid", ""), util.money(CB.bidPay(G, id, bi) * CB.RETAINER * (e.size or 1)), pct),
        action = function()
          local won, text = CB.bid(G, id, bi)
          closeMenu()
          if won then
            if CB.over(G) > 0 then text = text .. " But someone's overloaded now!" end
            setMsg(text, won and P.good or P.muted)
            audio.play("fanfare")
          else
            setMsg(text, P.coral)
            audio.play("bad")
          end
          rebuild()
        end,
      }
    end
    items[#items + 1] = { label = "Politely decline", action = function()
          CB.decline(G, id)
          closeMenu()
          setMsg("You declined " .. c.short .. ". Maybe another time.", P.muted)
          rebuild()
        end }
    items[#items + 1] = { label = "Think about it", action = closeMenu }
  end
  menu = Menu.new(items, { x = 150, y = 128, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
end

-- repChange(n) is called when a decision changes your rating
function V.open(g, repChange)
  G = g
  onRepChange = repChange
  sel, top, menu, msg = 1, 1, nil, nil
  rebuild()
end

-- returns true when the screen should close
function V.update(dt)
  if msgT > 0 then msgT = msgT - dt end
  if menu then menu:update(dt); return false end
  if input.rep.down then move(1) end
  if input.rep.up then move(-1) end
  if input.pressed.a then
    if current() then audio.play("select"); openMenu() end
  elseif input.pressed.b or input.pressed.start then
    audio.play("back")
    return true
  end
  return false
end

-- A palette colour by name, with a safe default.
local function colOf(key) return P[key] or P.text end

-- Draw a row of small squares, n of max filled in. All grey if not known yet.
local function pips(x, y, n, max, col, known)
  local lg = love.graphics
  for i = 1, max do
    if not known then
      lg.setColor(P.faint[1], P.faint[2], P.faint[3], 0.6)
    elseif i <= n then
      lg.setColor(col[1], col[2], col[3], 1)
    else
      lg.setColor(P.border[1], P.border[2], P.border[3], 1)
    end
    lg.rectangle("fill", x + (i - 1) * 8, y, 6, 6)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Draw the workload bar, the list on the left and the selected client's details on the
-- right.
function V.draw()
  if not G then return end
  local lg = love.graphics
  ui.dim(0.65)
  ui.panel(10, 8, 300, 224)
  gfx.glowText("CLIENT BOOK", 20, 12, "head", P.white, P.magenta)

  -- capacity
  local load, cap = CB.load(G), CB.capacity(G)
  local over = CB.over(G) > 0
  gfx.text(string.format("Workload %d / %d", load, cap), 300, 12, "smallb", over and P.bad or P.text, "right")
  ui.bar(210, 24, 90, 4, load / math.max(1, cap), over and P.bad or (load >= cap - 1 and P.gold or P.teal))
  gfx.text(string.format("Retainers %s / week", util.money(CB.retainer(G))), 20, 30, "tiny", P.gold)
  if over then gfx.text("Someone's OVERLOADED: reassign or say goodbye", 300, 31, "tiny", P.bad, "right") end

  -- list
  for i = 0, VISIBLE - 1 do
    local r = rows[top + i]
    if not r then break end
    local y = LIST_Y + i * ROW_H
    if r.kind == "head" then
      gfx.text(r.label, LIST_X, y + 1, "tiny", P.lilac)
    elseif r.kind == "note" then
      gfx.text(r.label, LIST_X + 4, y, "small", P.faint)
    else
      local e = G.book[r.id]
      local c = clients[r.id]
      if top + i == sel then ui.pill(LIST_X - 2, y - 1, 128, ROW_H, 0.9) end
      local label, key = CB.trait(e)
      local dotCol = (e.status == "enquiry" or not e.known) and P.faint or colOf(key)
      lg.setColor(dotCol[1], dotCol[2], dotCol[3], 1)
      lg.rectangle("fill", LIST_X + 1, y + 3, 4, 4)
      lg.setColor(1, 1, 1, 1)
      gfx.text(c.short, LIST_X + 9, y - 1, (top + i == sel) and "bold" or "body", (top + i == sel) and P.white or P.text)
      if e.status == "active" and e.mood < 30 then gfx.text("!", LIST_X + 122, y - 1, "bold", P.bad, "right") end
    end
  end

  -- details
  local id, e = current()
  ui.panel(150, 40, 154, 152, 1, P.violet)
  if id then
    local c = clients[id]
    local x, y = 158, 44
    gfx.text(c.name, x, y, "bold", P.white, "left", 140)
    y = y + (gfx.textWidth("bold", c.name) > 140 and 22 or 12)
    gfx.text(string.format("%s  ·  %s  ·  %s", CB.SIZES[e.size or 1] or "", c.kind or "", c.owner or ""), x, y, "tiny", P.muted)
    y = y + 10
    local label, key, desc = CB.trait(e)
    if e.status == "enquiry" or not e.known then
      gfx.text(CB.hint(e), x, y, "smallb", P.lilac)
      y = y + 9
      gfx.text(e.status == "enquiry" and "You'll only know for sure once they sign." or "Still getting to know them...", x, y, "tiny", P.faint, "left", 140)
    else
      gfx.text(label, x, y, "smallb", colOf(key))
      y = y + 9
      gfx.text(desc, x, y, "tiny", P.muted, "left", 140)
    end
    y = y + 17
    -- public rating on the review site
    if e.stars then
      ui.stars(x, y + 1, e.stars)
      gfx.text(string.format("%.1f  (%d reviews)", e.stars, e.reviewCount or 0), x + 44, y, "tiny", P.gold)
      y = y + 10
    end
    gfx.text("Pay", x, y, "small", P.muted)
    pips(x + 44, y + 2, e.pay, 5, P.gold, true)
    gfx.text(util.money(CB.weeklyFee(e)) .. "/wk", 300, y, "tiny", P.gold, "right")
    y = y + 10
    gfx.text("Demand", x, y, "small", P.muted)
    local known = e.known and e.status ~= "enquiry"
    pips(x + 44, y + 2, e.demand, 5, P.coral, known)
    gfx.text(known and ("+" .. CB.workload(e) .. " load") or "? load", 300, y, "tiny", P.coral, "right")
    y = y + 10
    if e.status == "active" then
      gfx.text("Mood", x, y, "small", P.muted)
      ui.bar(x + 44, y + 3, 60, 4, e.mood / 100, e.mood < 30 and P.bad or (e.mood < 55 and P.gold or P.good))
      gfx.text(string.format("%d wk", e.weeks or 0), 300, y, "tiny", P.muted, "right")
      y = y + 10
      local h = e.handler or "bella"
      local hl, hc = B.loadOf(G, h), B.capOf(G, h)
      gfx.text(string.format("Handled by %s  %d/%d", B.nameOf(G, h), hl, hc), x, y, "tiny", hl > hc and P.bad or P.teal)
      y = y + 10
    else
      gfx.text(string.format("Decide within %d day%s", math.max(0, (e.expires or G.day) - G.day + 1),
        ((e.expires or G.day) - G.day + 1) == 1 and "" or "s"), x, y, "tiny", P.gold)
      y = y + 10
    end
    local q
    if e.status == "enquiry" then
      q = "\"" .. (c.pitch or "") .. "\""
      if e.quotes then q = q .. "  Reviews: \"" .. e.quotes[1] .. "\"" end
    else
      q = "\"" .. (c.quirk or c.blurb or "") .. "\""
    end
    gfx.text(q, x, y, "tiny", P.pink, "left", 140)
  end

  -- footer
  if msg and msgT > 0 then
    gfx.text(msg, 160, 200, "smallb", msgCol, "center", 280)
  else
    gfx.text("Pay vs demand: the best payers are often the hardest work... not always.", 160, 200, "tiny", P.faint, "center", 280)
  end
  gfx.text("Up/Down choose  ·  A decide  ·  B close", 160, 219, "tiny", P.muted, "center")

  if menu then
    gfx.layer()
    menu:draw()
  end
end

return V
