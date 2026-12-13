-- Rival firms for the League Table (family edition, just for fun).
--
-- The scores are invented by the game and say nothing about any real firm.
--
-- To ADD A FIRM, copy a line into the right group:
--   { "Firm name", "Area" , strength },
-- strength is roughly where they start on day 1:
--   local bureaus 150 - 2500, regional/national 3000 - 20000, giants 25000+
-- Names must be plain text. Keep it friendly.

local F = {}

-- The giants: the Big 4 and other global names
F.giants = {
  { "Deloitte", "Global", 62000 },
  { "PwC", "Global", 60000 },
  { "EY (Ernst & Young)", "Global", 57000 },
  { "KPMG", "Global", 55000 },
  { "Accenture", "Global", 51000 },
  { "ADP", "Global", 47000 },
  { "Grant Thornton", "UK", 31000 },
  { "BDO", "UK", 30000 },
  { "RSM UK", "UK", 28000 },
  { "Forvis Mazars", "UK", 26000 },
}

-- National and regional firms and payroll providers
F.national = {
  { "Crowe UK", "UK", 19000 },
  { "Azets", "UK", 18500 },
  { "Moore Kingston Smith", "UK", 16000 },
  { "PKF", "UK", 15500 },
  { "Saffery", "UK", 14000 },
  { "MHA", "UK", 13500 },
  { "Xeinadin", "UK", 13000 },
  { "Moorepay", "UK", 12500 },
  { "Sage", "UK", 12000 },
  { "IRIS Software Group", "UK", 11500 },
  { "Dayforce", "Global", 11000 },
  { "Menzies", "UK", 10000 },
  { "Haines Watts", "UK", 9500 },
  { "SJD Accountancy", "Manchester", 9000 },
  { "Gravita", "UK", 8000 },
  { "Kreston Reeves", "UK", 7500 },
  { "Price Bailey", "UK", 7000 },
  { "Bishop Fleming", "UK", 6500 },
  { "Hazlewoods", "UK", 6000 },
  { "Albert Goodman", "UK", 5600 },
  { "DJH", "UK", 5200 },
  { "Sumer", "UK", 5000 },
  { "Paycheck Plus", "Manchester", 4600 },
  { "Beever and Struthers", "Manchester", 4300 },
  { "Cowgill Holloway", "Bolton", 4000 },
  { "Kay Johnson Gee", "Manchester", 3800 },
  { "Hurst", "Stockport", 3500 },
  { "Harold Sharp", "Manchester", 3200 },
  { "Moore and Smalley", "Preston", 3100 },
  { "Champion Accountants", "Blackburn", 3000 },
}

-- Small local firms and bureaus around Lancashire and Manchester
F.locals = {
  { "Amanda Towers & Co", "Lancashire", 2200 },
  { "Smith & Goulding", "Chorley", 2000 },
  { "Abrams Ashton", "Chorley", 1900 },
  { "Towers & Gornall", "Preston", 1700 },
  { "Cassons", "Lancashire", 1650 },
  { "Duncan Sheard Glass", "Southport", 1500 },
  { "Buckshaw Payroll", "Chorley", 1200 },
  { "Payroll Heaven", "Withington", 1100 },
  { "LyraPay", "Manchester", 1000 },
  { "Secure Payroll Bureau", "Lancashire", 900 },
  { "Vantage 360", "Lancashire", 850 },
  { "Taxwise Accounting", "Manchester", 800 },
  { "Clear Start Accountants", "Manchester", 760 },
  { "Admiral Tax", "Manchester", 700 },
  { "YRF Accountants", "Manchester", 650 },
  { "F9 Consulting", "Manchester", 600 },
  { "Accounts and Legal", "Manchester", 560 },
}

-- Made-up bureaus that fill the league out to a few hundred. Generated from
-- these words so the list stays small in memory and identical every game.
F.fakeFirst = {
  "Ledger", "Payslip", "Penny", "Tally", "Abacus", "Brass", "Cobble", "Red Rose",
  "Canal", "Pennine", "Worker Bee", "Tram Line", "Rainy Day", "Barm Cake", "Hotpot",
  "Tick Box", "Mill Town", "Clog", "Eccles", "Parkin", "Moorland", "Spindle",
  "Shuttle", "Chimney", "Ginnel", "Brew", "Butty", "Corrie", "Bobbin", "Lamp Post",
}
F.fakeSecond = {
  "Payroll", "Wages", "Payroll Bureau", "Bookkeeping", "& Co", "Accounts",
  "Payslips Ltd", "Pay Pals", "Numbers", "Tax Co-op",
}
F.fakeTowns = {
  "Bolton", "Wigan", "Bury", "Rochdale", "Oldham", "Stockport", "Salford",
  "Preston", "Blackburn", "Burnley", "Accrington", "Lancaster", "Blackpool",
  "Chorley", "Leyland", "Darwen", "Ramsbottom", "Leigh", "Ancoats", "Didsbury",
}
F.fakeCount = 260

return F
