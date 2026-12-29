# Lua for SQL people

Lua is a small language, and this guide covers nearly everything the game uses. The examples come from the game's code.

## The basics

```lua
-- This is a comment, just like in SQL
local fee = 60                      -- DECLARE @fee INT = 60
local name = "Bella" .. " Bison"    -- .. joins strings, like + in T-SQL
if fee ~= 0 and name then           -- ~= means "not equal", like <>
  fee = fee + 5
end
```

- `local` means the variable exists only in this block or file. The game uses it nearly everywhere.
- `nil` is similar to `NULL`, but `nil == nil` is **true**. There is no three-valued logic.
- Only `nil` and `false` count as false. `0` and `""` count as **true**.
- `#list` is the number of items in a list.

## Tables do everything

A Lua table can be a list, a row or a lookup. There is no other structure.

```lua
local staff = { "Aisha", "Dev", "Gaz" }        -- a list. staff[1] is "Aisha": counting starts at 1
local client = { name = "Torque Town", pay = 3 } -- a row. Read it with client.pay
local clients = { torque = client }             -- a lookup by key: clients["torque"] or clients.torque
```

Tables are passed **by reference**. After `local a = client`, changing `a.pay` changes `client.pay` too. To get a separate copy, use `util.deepcopy`.

## Loops, compared with queries

```lua
for i, name in ipairs(staff) do ... end    -- a list, in order
for id, row in pairs(clients) do ... end   -- a lookup, in NO fixed order (like SELECT with no ORDER BY)
```

Where SQL describes the result, Lua spells out the steps. This is from `src/game/business.lua`:

```lua
function B.loadOf(G, handler)
  local n = 0
  for _, e in pairs(G.book or {}) do
    if e.status == "active" and (e.handler or "bella") == handler then
      n = n + e.demand + (e.size or 1)
    end
  end
  return n
end
```

The same thing in SQL:

```sql
SELECT SUM(demand + COALESCE(size, 1))
FROM   book
WHERE  status = 'active'
AND    COALESCE(handler, 'bella') = @handler;
```

## Handy patterns

| Lua | Meaning |
|--|--|
| `x or 1` | `COALESCE(x, 1)` (but it also replaces `false`) |
| `cond and a or b` | `CASE WHEN cond THEN a ELSE b END` (goes wrong if `a` is `nil` or `false`) |
| `list[#list + 1] = item` | Add an item to the end of a list |
| `table.sort(list, fn)` | `ORDER BY`, where `fn(a, b)` returns true if `a` comes first |
| `string.format("%d of %s", n, s)` | `FORMATMESSAGE` |
| `pcall(fn, ...)` | `TRY ... CATCH`: returns true, or false and the error |
| `_` | A name for a value we are ignoring |

## Functions can be stored and passed around

```lua
{ label = "Resume", action = closeOverlay }                -- run closeOverlay when chosen
dialog.open(pages, function() state.switch("battle") end)  -- run this when the dialogue closes
```

A function passed in to be run later is called a **callback**. It is similar to an SSIS event handler such as OnPostExecute. This is how the menus and dialogue work.

A function can also return several values: `local won, message = CB.bid(G, id, 2)`.

## Files are modules

Most files follow the same shape:

```lua
local util = require("src.core.util")   -- load another file (dots mean folders)

local B = {}                            -- this file's public parts

local function helper() ... end         -- private: only this file can use it
function B.hire(G, index) ... end       -- public: other files can call it

return B                                -- what require() gives to other files
```

A file runs once, the first time it is required. After that, everyone shares the same copy.

## Dot or colon?

`menu:update(dt)` is short for `menu.update(menu, dt)`. The colon passes the table itself in as a hidden first value called `self`. If you get the error `attempt to index local 'self'`, a dot has usually been used where a colon was needed.

## Reading an error

```
src/game/business.lua:115: attempt to index local 's' (a nil value)
```

That means line 115 of `business.lua` tried to read a field from `s`, but `s` was `nil`. It is the most common Lua error, and usually means a lookup found nothing.
