-- Characters in town. All names and characters are original.
-- client: the town client they own (nil for passers-by)
-- look: colours for the shared townsperson sprite. H hair, F face, G face shade,
--   U top, V top shade, W trousers or skirt, O shoes
-- schedule: list of { startMinute, anchorName } (anchors live in townmap.lua)

return {
  {
    id = "marnie", name = "Marnie Crumb", client = "cobble",
    look = { H = "#e07a4a", F = "#f2c9a0", G = "#d9a77e", U = "#2cc4b5", V = "#1d8f86", W = "#3a3550", O = "#1a1730" },
    schedule = { { 0, "cobble_front" }, { 12 * 60, "park_bench" }, { 13 * 60, "cobble_front" }, { 18 * 60, "velvet_front" } },
    lines = {
      "Morning, Bella! Barm cake? No? More for me, love.",
      "If my payslips go missing again I'm blaming the pigeons.",
      "You lot are faster than my coffee machine. And that's saying summat.",
    },
  },
  {
    id = "kev", name = "Kev Sprocket", client = "torque",
    look = { H = "#2a1f1a", F = "#c68a5e", G = "#a8704a", U = "#3a4a8a", V = "#2a3566", W = "#2a2540", O = "#141020" },
    schedule = { { 0, "torque_front" }, { 12 * 60 + 30, "bridge" }, { 13 * 60 + 30, "torque_front" } },
    lines = {
      "Timesheets? They're in the glovebox. Probably.",
      "I can fix a gearbox blindfolded. Payroll though? That's wizardry.",
      "Accurate, on time, every time. Like a well-tuned engine, that.",
    },
  },
  {
    id = "wendy", name = "Wendy Wobble", client = "littleherd",
    look = { H = "#e28bf0", F = "#8d5a3b", G = "#6e4430", U = "#f5c04a", V = "#c99a30", W = "#8f7de8", O = "#3a2147" },
    schedule = { { 0, "littleherd_front" }, { 12 * 60, "park_pond" }, { 13 * 60, "littleherd_front" } },
    lines = {
      "Thirty toddlers and one glue stick. Send help. And payslips.",
      "The kids think you're a real buffalo. I haven't the heart to tell them.",
      "Pension letters make my eyes go funny. You explain it lovely, though.",
    },
  },
  {
    id = "rosa", name = "Rosa Neon", client = "velvet",
    look = { H = "#c637c9", F = "#e0a98a", G = "#c08a6c", U = "#1b1640", V = "#0f0c22", W = "#251f48", O = "#d6405a" },
    schedule = { { 0, "park_path" }, { 11 * 60, "velvet_front" } },
    lines = {
      "Shades indoors? Iconic. I respect it.",
      "Tips go through payroll now? Fancy. Very proper.",
      "Pop in after work. First mocktail's on the house.",
    },
  },
  {
    id = "pip", name = "Pip", client = nil,
    look = { H = "#f0e0a0", F = "#f2c9a0", G = "#d9a77e", U = "#d6405a", V = "#a83048", W = "#2a3566", O = "#141020" },
    schedule = { { 0, "towpath_w" }, { 10 * 60, "plaza" }, { 13 * 60, "park_path" }, { 16 * 60, "towpath_e" } },
    lines = {
      "Paper! Get yer paper! Headline: 'Local bison saves pay day'.",
      "I found some sunglasses by the canal once. Weird town, this.",
    },
  },
  {
    id = "bert", name = "Old Bert", client = nil,
    look = { H = "#d8d4ea", F = "#e0a98a", G = "#c08a6c", U = "#6e6894", V = "#4a4566", W = "#3b3654", O = "#141020" },
    schedule = { { 0, "park_bench2" }, { 11 * 60, "towpath_e" }, { 15 * 60, "park_bench2" } },
    lines = {
      "Rain? This isn't rain. You should've seen '87.",
      "Trams were all horses when I were a lad. Well, nearly.",
      "Back in my day the payslips were carved in stone.",
    },
  },
}
