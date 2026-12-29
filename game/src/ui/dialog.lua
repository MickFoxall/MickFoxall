-- Dialogue box with typewriter text, portrait, channel badge and choices.
-- page = { speaker, text, portrait (sprite name), channel ("phone"|"email"|"app"|nil),
--          choices = { { text, action = fn(choiceIndex) } } }

local input = require("src.core.input")
local gfx = require("src.core.gfx")
local util = require("src.core.util")
local ui = require("src.ui.ui")
local P = require("src.data.palette")
local atlas = require("src.art.atlas")
local audio = require("src.audio.audio")

local dialog = {}

local pages = nil
local idx = 1
local shown = 0          -- characters revealed
local textLen = 0
local visible = ""
local visibleN = -1
local onDone = nil
local sel = 1
local t = 0
local CPS = 75

local CHANNEL = {
  phone = { label = "PHONE CALL", col = P.teal },
  email = { label = "EMAIL", col = P.lilac },
  app = { label = "APP QUERY", col = P.coral },
}

-- Is a dialogue box on screen?
function dialog.isOpen() return pages ~= nil end

-- Restart the typewriter for the current page.
local function startPage()
  local pg = pages[idx]
  shown, visibleN, sel = 0, -1, 1
  textLen = util.ulen(pg.text or "")
end

-- Show a list of pages. done (optional) runs after the last one is closed.
function dialog.open(list, done)
  if not list or #list == 0 then
    if done then done() end
    return
  end
  pages, idx, onDone = list, 1, done
  startPage()
  input.consume()
end

-- insert pages right after the current one
function dialog.insert(list)
  if not pages then return end
  for i = #list, 1, -1 do table.insert(pages, idx + 1, list[i]) end
end

-- Go to the next page, or close and call done.
local function advance()
  idx = idx + 1
  if idx > #pages then
    local cb = onDone
    pages, onDone = nil, nil
    if cb then cb() end
  else
    startPage()
  end
end

-- One frame: type out the text, then wait for A or a choice. The first press shows the
-- whole text at once.
function dialog.update(dt)
  if not pages then return end
  t = t + dt
  local pg = pages[idx]
  if shown < textLen then
    shown = math.min(textLen, shown + dt * CPS)
    if input.pressed.a or input.pressed.b then shown = textLen end
    return
  end
  if pg.choices then
    local n = #pg.choices
    if input.rep.up then sel = ((sel - 2) % n) + 1; audio.play("move")
    elseif input.rep.down then sel = (sel % n) + 1; audio.play("move") end
    if input.pressed.a then
      audio.play("select")
      local c = pg.choices[sel]
      local chosen = sel
      if c and c.action then c.action(chosen) end
      advance()
    end
  else
    if input.pressed.a or input.pressed.b then
      audio.play("move", 1.4)
      advance()
    end
  end
end

-- Draw the box, portrait, name, text and choices.
function dialog.draw()
  if not pages then return end
  local pg = pages[idx]
  if not pg then return end
  local x, y, w, h = 6, 158, 308, 76
  -- more than three choices: grow the box upwards so they don't cover the text
  local extra = pg.choices and math.max(0, #pg.choices - 3) or 0
  y, h = y - extra * 12, h + extra * 12
  ui.panel(x, y, w, h)
  local tx = x + 8
  -- portrait
  if pg.portrait and atlas.q(pg.portrait) then
    ui.panel(x + 6, y + 8, 36, 36, 1, P.teal)
    atlas.draw(pg.portrait, x + 8, y + 10, false, 2, 2)
    tx = x + 48
  end
  -- name tag + channel badge
  local tagX = x + 6
  if pg.channel and CHANNEL[pg.channel] then
    local ch = CHANNEL[pg.channel]
    local bw = gfx.textWidth("tiny", ch.label) + 10
    ui.setc(ch.col)
    love.graphics.rectangle("fill", tagX, y - 9, bw, 9)
    love.graphics.setColor(1, 1, 1, 1)
    gfx.text(ch.label, tagX + 5, y - 8.5, "tiny", P.ink)
    tagX = tagX + bw + 3
  end
  if pg.speaker then
    local nw = gfx.textWidth("smallb", pg.speaker) + 12
    ui.panel(tagX, y - 10, nw, 11, 1, P.violet)
    gfx.text(pg.speaker, tagX + 6, y - 9, "smallb", P.pink)
  end
  -- text
  local n = math.floor(shown)
  if n ~= visibleN then
    visible = util.usub(pg.text or "", n)
    visibleN = n
  end
  local tw = x + w - 8 - tx
  gfx.text(visible, tx, y + 7, "body", P.text, "left", tw)
  -- choices
  if pg.choices and shown >= textLen then
    local cy = y + h - 6 - #pg.choices * 12
    for i, c in ipairs(pg.choices) do
      local yy = cy + (i - 1) * 12
      if i == sel then
        ui.pill(tx - 2, yy, tw + 4, 11, 0.95)
        gfx.text(c.text, tx + 14, yy + 1, "bold", P.ink)
        ui.icon("shades", tx + 1 + math.floor(math.sin(t * 8)), yy + 4, 1)
      else
        gfx.text(c.text, tx + 14, yy + 1, "body", P.muted)
      end
    end
  elseif shown >= textLen then
    -- bouncing "next" marker
    local by = y + h - 9 + math.floor(math.abs(math.sin(t * 5)) * 2)
    ui.icon("arrow", x + w - 12, by, 0.9)
  end
end

return dialog
