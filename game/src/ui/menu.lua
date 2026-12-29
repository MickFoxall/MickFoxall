-- Vertical neon menu. items = { { label = "...", action = fn, value = fn|nil, disabled = bool } }

local input = require("src.core.input")
local gfx = require("src.core.gfx")
local ui = require("src.ui.ui")
local P = require("src.data.palette")
local audio = require("src.audio.audio")

local Menu = {}
Menu.__index = Menu

-- Create a menu. opts: x, y, w, rowH, panel, onCancel (B button), align and style.
function Menu.new(items, opts)
  opts = opts or {}
  local self = setmetatable({}, Menu)
  self.items = items
  self.sel = 1
  self.x, self.y, self.w = opts.x or 100, opts.y or 120, opts.w or 120
  self.rowH = opts.rowH or 13
  self.panel = opts.panel ~= false
  self.onCancel = opts.onCancel
  self.align = opts.align or "center"
  self.style = opts.style or "bold"
  self.t = 0
  self:skipDisabled(1)
  return self
end

-- Move on from items that cannot be selected.
function Menu:skipDisabled(dir)
  local n = #self.items
  for _ = 1, n do
    local it = self.items[self.sel]
    if it and not it.disabled and not it.hidden then return end
    self.sel = ((self.sel - 1 + dir) % n) + 1
  end
end

-- One frame: up and down move, A chooses, B cancels.
function Menu:update(dt)
  self.t = self.t + dt
  local n = #self.items
  if n == 0 then return end
  if input.rep.up then
    self.sel = ((self.sel - 2) % n) + 1
    self:skipDisabled(-1)
    audio.play("move")
  elseif input.rep.down then
    self.sel = (self.sel % n) + 1
    self:skipDisabled(1)
    audio.play("move")
  end
  local it = self.items[self.sel]
  if input.pressed.a and it and not it.disabled then
    audio.play("select")
    if it.action then it.action(it) end
  elseif input.pressed.b and self.onCancel then
    audio.play("back")
    self.onCancel()
  elseif it and it.onLeftRight and (input.pressed.left or input.pressed.right) then
    audio.play("move")
    it.onLeftRight(input.pressed.left and -1 or 1)
  end
end

-- Height of the menu in game pixels.
function Menu:height()
  local h = 0
  for _, it in ipairs(self.items) do if not it.hidden then h = h + self.rowH end end
  return h + 6
end

-- Draw the items. A value function is called each frame, so "Sound: On" is always
-- current.
function Menu:draw()
  local x, y, w = self.x, self.y, self.w
  local h = self:height()
  if self.panel then ui.panel(x, y, w, h) end
  local yy = y + 3
  for i, it in ipairs(self.items) do
    if not it.hidden then
      local selected = (i == self.sel)
      if selected then
        ui.pill(x + 3, yy, w - 6, self.rowH - 1, 0.95)
        -- little sunglasses cursor
        ui.icon("shades", x + 5 + math.floor(math.sin(self.t * 6) * 1.5), yy + 4)
      end
      local label = it.label
      if it.value then label = label .. ": " .. it.value() end
      local col = selected and P.ink or (it.disabled and P.faint or P.text)
      local ty = yy + (self.rowH - 1 - gfx.lineHeight(self.style)) / 2
      if self.align == "center" then
        gfx.text(label, x + w / 2, ty, self.style, col, "center")
      else
        gfx.text(label, x + 20, ty, self.style, col)
      end
      yy = yy + self.rowH
    end
  end
end

return Menu
