-- Query creatures for "query battles". Each turn the creature asks a query
-- of a certain type; the right response is super effective.
--   C.moves      Bella's four responses. "beats" is the query type each one answers
--   C.<name>     a creature: sprite (atlas.lua), hp (its patience), intro and outro
--                lines, and the list of queries it can ask

local C = {}

-- Bella's responses
C.moves = {
  { id = "explain", name = "Explain", beats = "confusion", desc = "Clear, friendly explanation." },
  { id = "check", name = "Check Records", beats = "data", desc = "Dig into the numbers." },
  { id = "cuppa", name = "Calm Cuppa", beats = "panic", desc = "Tea and reassurance. Restores composure." },
  { id = "liaise", name = "Liaise", beats = "official", desc = "Handle the official letters." },
}

C.typeNames = { confusion = "CONFUSION", data = "DATA", panic = "PANIC", official = "OFFICIAL" }

C.taxcode_gremlin = {
  name = "Tax-Code Gremlin",
  sprite = "gremlin",
  level = 3,
  hp = 36,
  intro = "A Tax-Code Gremlin scuttles out of the filing cabinet!",
  outro = "The Tax-Code Gremlin is satisfied and wanders off to read the small print.",
  queries = {
    { type = "confusion", text = "My tax code is 1257L. Is that a bus route?!" },
    { type = "data", text = "My payslip says I worked 400 hours this week!" },
    { type = "panic", text = "WHERE IS MY MONEY?! It's 6am on pay day!" },
    { type = "official", text = "There's a letter about my tax code and I'm scared to open it." },
    { type = "confusion", text = "What does 'week 1 / month 1' mean? Is it a calendar?" },
    { type = "data", text = "My name's spelt GREMLINN. Two Ns. Fix it!" },
    { type = "panic", text = "I've been paid twice! Or not at all! I CAN'T TELL!" },
    { type = "official", text = "My new code has a K in it. Is that a karate grade?" },
  },
}

return C
