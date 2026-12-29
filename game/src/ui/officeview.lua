-- Office & Team screen: move to a grander office, hire applicants, let staff go.
--   Up/Down choose, A decide, B close.

local gfx = require("src.core.gfx")
local input = require("src.core.input")
local util = require("src.core.util")
local P = require("src.data.palette")
local ui = require("src.ui.ui")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")
local Menu = require("src.ui.menu")
local B = require("src.game.business")
local CB = require("src.game.clientbook")

local V = {}

local G
local rows = {}
local sel = 1
local menu = nil
local msg, msgT, msgCol = nil, 0, P.text

local LIST_X, LIST_Y, ROW_H, VISIBLE = 18, 70, 11, 11
local top = 1

-- Show a message at the bottom for 4 seconds.
local function setMsg(t, c) msg, msgT, msgCol = t, 4, c or P.text end
-- Close the decision menu.
local function closeMenu() menu = nil end

-- Remake the list of rows: office, team, then applicants.
local function rebuild()
  rows = {}
  rows[#rows + 1] = { kind = "head", label = "OFFICE" }
  local nxt = B.nextOffice(G)
  rows[#rows + 1] = { kind = "office", label = nxt and ("Move to " .. nxt.short) or "Top floor reached" }
  rows[#rows + 1] = { kind = "head", label = "TEAM" }
  rows[#rows + 1] = { kind = "bella" }
  for _, s in ipairs(G.staff) do rows[#rows + 1] = { kind = "staff", id = s.id } end
  rows[#rows + 1] = { kind = "head", label = "APPLICANTS (new ones every Monday)" }
  for i = 1, #(G.candidates or {}) do rows[#rows + 1] = { kind = "cand", index = i } end
  if #(G.candidates or {}) == 0 then rows[#rows + 1] = { kind = "note", label = "No applicants this week." } end
  if sel > #rows then sel = #rows end
  if not rows[sel] or rows[sel].kind == "head" or rows[sel].kind == "note" then
    for i = 1, #rows do if rows[i].kind ~= "head" and rows[i].kind ~= "note" then sel = i; break end end
  end
end

-- Move the selection up (-1) or down (1), skipping headings.
local function move(dir)
  local i = sel
  for _ = 1, #rows do
    i = i + dir
    if i < 1 or i > #rows then return end
    local k = rows[i].kind
    if k ~= "head" and k ~= "note" then
      sel = i
      audio.play("move")
      if sel < top + 1 then top = math.max(1, sel - 1) end
      if sel > top + VISIBLE - 1 then top = sel - VISIBLE + 1 end
      return
    end
  end
end

-- Open the decisions for the selected row.
local function openMenu()
  local r = rows[sel]
  if not r then return end
  if r.kind == "office" then
    local nxt = B.nextOffice(G)
    if not nxt then setMsg("You're already at the top. Literally.", P.gold); return end
    menu = Menu.new({
      { label = string.format("Move for %s", util.money(nxt.cost)), action = function()
          local ok, text = B.upgrade(G)
          closeMenu()
          setMsg(text, ok and P.good or P.coral)
          audio.play(ok and "fanfare" or "bad")
          rebuild()
        end },
      { label = "Not yet", action = closeMenu },
    }, { x = 150, y = 150, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
  elseif r.kind == "cand" then
    local c = G.candidates[r.index]
    if not c then return end
    menu = Menu.new({
      { label = string.format("Hire for %s/wk", util.money(c.wage)), action = function()
          local ok, text = B.hire(G, r.index)
          closeMenu()
          setMsg(text, ok and P.good or P.coral)
          audio.play(ok and "fanfare" or "bad")
          rebuild()
        end },
      { label = "Maybe later", action = closeMenu },
    }, { x = 150, y = 150, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
  elseif r.kind == "staff" then
    local s = B.staffById(G, r.id)
    if not s then return end
    menu = Menu.new({
      { label = "Keep them on", action = closeMenu },
      { label = "Let them go...", action = function()
          menu = Menu.new({
            { label = "Yes, let " .. s.name:match("^(%S+)") .. " go", action = function()
                local _, text = B.letGo(G, s.id)
                closeMenu()
                setMsg(text, P.lilac)
                audio.play("back")
                rebuild()
              end },
            { label = "No, keep them", action = closeMenu },
          }, { x = 150, y = 150, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
        end },
    }, { x = 150, y = 150, w = 154, onCancel = closeMenu, style = "smallb", rowH = 12 })
  elseif r.kind == "bella" then
    setMsg("That's you! Give clients to staff in the Client Book to free up your day.", P.teal)
  end
end

-- Open the screen for game state g.
function V.open(g)
  G = g
  sel, menu, msg, top = 1, nil, nil, 1
  rebuild()
end

-- One frame. Returns true when the screen should close.
function V.update(dt)
  if msgT > 0 then msgT = msgT - dt end
  if menu then menu:update(dt); return false end
  if input.rep.down then move(1) end
  if input.rep.up then move(-1) end
  if input.pressed.a then audio.play("select"); openMenu()
  elseif input.pressed.b or input.pressed.start then audio.play("back"); return true end
  return false
end

-- Colour for a skill level.
local function skillCol(k) return k == 3 and P.gold or (k == 2 and P.lilac or P.teal) end

-- Draw the money summary, the list on the left and details on the right.
function V.draw()
  if not G then return end
  local lg = love.graphics
  ui.dim(0.65)
  ui.panel(10, 8, 300, 224)
  gfx.glowText("OFFICE & TEAM", 20, 12, "head", P.white, P.magenta)

  -- money summary
  local off = B.office(G)
  local costs = B.weeklyCosts(G)
  local income = CB.retainer(G)
  gfx.text("Bank " .. util.money(G.money), 300, 12, "smallb", G.money < 0 and P.bad or P.gold, "right")
  gfx.text(string.format("Weekly: retainers %s, wages %s, rent %s", util.money(income), util.money(B.wages(G)), util.money(off.rent)),
    300, 22, "tiny", P.muted, "right")

  -- current office
  gfx.text(off.name, 20, 32, "bold", P.text)
  gfx.text(string.format("Desks %d/%d", #G.staff, off.seats), 20, 43, "tiny", P.teal)
  gfx.text("Prestige", 76, 43, "tiny", P.muted)
  for i = 1, 5 do
    lg.setColor(1, 1, 1, i <= off.prestige and 1 or 0.2)
    atlas.draw("shades", 112 + (i - 1) * 14, 44)
  end
  lg.setColor(1, 1, 1, 1)
  gfx.text(off.desc, 20, 52, "tiny", P.pink)

  -- list
  for i = top, math.min(#rows, top + VISIBLE - 1) do
    local r = rows[i]
    local y = LIST_Y + (i - top) * ROW_H
    local selected = (i == sel)
    if r.kind == "head" then
      gfx.text(r.label, LIST_X, y + 1, "tiny", P.lilac)
    elseif r.kind == "note" then
      gfx.text(r.label, LIST_X + 4, y, "small", P.faint)
    else
      if selected then ui.pill(LIST_X - 2, y - 1, 128, ROW_H, 0.9) end
      local name, right, col = "", "", P.text
      if r.kind == "office" then
        name = r.label
        local nxt = B.nextOffice(G)
        right = nxt and util.money(nxt.cost) or ""
        col = P.gold
      elseif r.kind == "bella" then
        name = "Bella (you)"
        right = string.format("%d/%d", B.loadOf(G, "bella"), B.capOf(G, "bella"))
        col = B.loadOf(G, "bella") > B.capOf(G, "bella") and P.bad or P.teal
      elseif r.kind == "staff" then
        local s = B.staffById(G, r.id)
        name = s and s.name or "?"
        right = s and string.format("%d/%d", B.loadOf(G, s.id), B.capOf(G, s.id)) or ""
        col = s and (B.loadOf(G, s.id) > B.capOf(G, s.id) and P.bad or skillCol(s.skill)) or P.text
      elseif r.kind == "cand" then
        local c = G.candidates[r.index]
        name = c and c.name or "?"
        right = c and util.money(c.wage) or ""
        col = c and skillCol(c.skill) or P.text
      end
      gfx.text(name, LIST_X + 4, y - 1, selected and "bold" or "body", selected and P.white or P.text)
      gfx.text(right, LIST_X + 124, y, "tiny", col, "right")
    end
  end

  -- details for the selection
  ui.panel(150, 66, 154, 124, 1, P.violet)
  local r = rows[sel]
  local x, y = 158, 70
  if r and r.kind == "office" then
    local nxt = B.nextOffice(G)
    if nxt then
      gfx.text(nxt.name, x, y, "bold", P.white, "left", 140); y = y + 12
      gfx.text(nxt.desc, x, y, "tiny", P.pink, "left", 140); y = y + 18
      gfx.text(string.format("Desks: %d  (now %d)", nxt.seats, off.seats), x, y, "small", P.text); y = y + 10
      gfx.text(string.format("Prestige: %d  (now %d)", nxt.prestige, off.prestige), x, y, "small", P.text); y = y + 10
      gfx.text(string.format("Rent: %s/wk", util.money(nxt.rent)), x, y, "small", P.text); y = y + 10
      gfx.text(string.format("Cost to move: %s", util.money(nxt.cost)), x, y, "smallb", G.money >= nxt.cost and P.good or P.coral); y = y + 14
      gfx.text("Prestige wins better bids, nicer reviews, a little rating each week and league points.", x, y, "tiny", P.muted, "left", 140)
    else
      gfx.text("Stampede Tower Penthouse", x, y, "bold", P.gold, "left", 140)
      gfx.text("The grandest office in the north. Nowhere left to climb!", x, y + 14, "tiny", P.pink, "left", 140)
    end
  elseif r and r.kind == "bella" then
    gfx.text("Bella (you)", x, y, "bold", P.white); y = y + 12
    gfx.text("Owner. Clients you handle send their work to YOUR inbox to play.", x, y, "tiny", P.muted, "left", 140); y = y + 20
    gfx.text(string.format("Workload %d / %d", B.loadOf(G, "bella"), B.capOf(G, "bella")), x, y, "small", P.teal)
  elseif r and r.kind == "staff" then
    local s = B.staffById(G, r.id)
    if s then
      local sk = B.SKILL[s.skill]
      gfx.text(s.name, x, y, "bold", P.white); y = y + 12
      gfx.text(sk.name .. "  ·  " .. util.money(s.wage) .. "/wk", x, y, "smallb", skillCol(s.skill)); y = y + 10
      gfx.text(string.format("Workload %d / %d", B.loadOf(G, s.id), sk.cap), x, y, "small", P.text); y = y + 10
      local list = B.clientsOf(G, s.id)
      gfx.text(#list == 0 and "No clients yet: assign some in the Client Book." or (#list .. " client" .. (#list == 1 and "" or "s") .. " looked after"),
        x, y, "tiny", P.muted, "left", 140); y = y + 16
      gfx.text("\"" .. (s.perk or "") .. "\"", x, y, "tiny", P.pink, "left", 140); y = y + 18
      if s.skill < 3 then
        gfx.text(string.format("Promotion in %d weeks", math.max(0, B.promoWeeks(G, s.skill) - (s.weeks or 0))), x, y, "tiny", P.gold)
      end
    end
  elseif r and r.kind == "cand" then
    local c = G.candidates[r.index]
    if c then
      local sk = B.SKILL[c.skill]
      gfx.text(c.name, x, y, "bold", P.white); y = y + 12
      gfx.text(sk.name .. "  ·  " .. util.money(c.wage) .. "/wk", x, y, "smallb", skillCol(c.skill)); y = y + 10
      gfx.text(string.format("Can carry %d workload", sk.cap), x, y, "small", P.text); y = y + 12
      gfx.text("\"" .. c.perk .. "\"", x, y, "tiny", P.pink, "left", 140); y = y + 18
      local ok, why = B.canHire(G)
      gfx.text(ok and "A to hire" or why, x, y, "tiny", ok and P.good or P.coral, "left", 140)
    end
  end

  if msg and msgT > 0 then
    gfx.text(msg, 160, 200, "smallb", msgCol, "center", 280)
  else
    gfx.text("Staff do their clients' routine work for you. Wages and rent are paid on Fridays.", 160, 200, "tiny", P.faint, "center", 280)
  end
  gfx.text("Up/Down choose  ·  A decide  ·  B close", 160, 219, "tiny", P.muted, "center")
  if menu then
    gfx.layer()
    menu:draw()
  end
end

return V
