-- Working-week calendar. Day 1 = Monday 6 April (start of the UK tax year).
-- Only Mon-Fri are played; Friday is pay day.

local cal = {}

local MONTHS = { "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec", "Jan", "Feb", "Mar" }
local MONTH_DAYS = { 30, 31, 30, 31, 31, 30, 31, 30, 31, 31, 28, 31 }
local WEEKDAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday" }
local SHORT = { "Mon", "Tue", "Wed", "Thu", "Fri" }

cal.DAY_START = 8 * 60   -- 08:00
cal.DAY_END = 20 * 60    -- 20:00
cal.SECONDS_PER_MINUTE = 0.25  -- 12 game hours = 3 real minutes

-- returns table describing workday n (1-based)
function cal.info(n)
  n = math.max(1, math.floor(n))
  local week = math.floor((n - 1) / 5)
  local dow = (n - 1) % 5
  local offset = (week * 7 + dow) % 365 -- calendar days since 6 April
  local m, d = 1, 6 + offset
  while d > MONTH_DAYS[m] do
    d = d - MONTH_DAYS[m]
    m = m % 12 + 1
  end
  local taxWeek = (week % 52) + 1
  local season
  -- m counts from April (1 = Apr): spring Apr-May, summer Jun-Aug, autumn Sep-Nov, winter Dec-Mar
  if m <= 2 then season = "Spring" elseif m <= 5 then season = "Summer"
  elseif m <= 8 then season = "Autumn" else season = "Winter" end
  local event = nil
  if n == 1 then event = "New tax year!"
  elseif taxWeek == 1 and dow == 0 then event = "New tax year!"
  elseif m == 2 and d <= 7 then event = "P60 season"
  elseif m == 12 then event = "Year-end rush" end
  return {
    day = n,
    weekday = WEEKDAYS[dow + 1],
    short = SHORT[dow + 1],
    dow = dow,
    date = d,
    month = MONTHS[m],
    monthIndex = m,
    taxWeek = taxWeek,
    taxYear = math.floor(week / 52) + 1,
    season = season,
    event = event,
    payday = (dow == 4),
  }
end

-- Short date such as "Mon 6 Apr".
function cal.label(n)
  local i = cal.info(n)
  return string.format("%s %d %s", i.short, i.date, i.month)
end

return cal
