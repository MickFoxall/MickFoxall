-- Words for the "How to play" screens (drawn by src/ui/guide.lua).
-- One page per kind of level. Keep them short: they must fit 320x240.

local payslips = require("src.minigames.payslip_sort")

return {
  -- order used when flicking through from the town's pause menu
  order = { "town", "payslip_sort", "battle" },

  town = {
    title = "YOUR WORK DAY",
    goal = "Finish today's tasks before their deadlines, then clock off at HQ.",
    steps = {
      "Follow the bouncing arrow to a client's door and press A.",
      "Calls, emails and app queries pop up. Answer quickly with X!",
      "Pick up pink sunglasses to use in query battles.",
      "Look both ways: trams don't stop for bison.",
    },
    controls = {
      { "D-PAD", "Walk" }, { "A", "Talk, open doors" },
      { "B", "Hold to run" }, { "X", "Answer / inbox" },
      { "L / R", "Switch task" }, { "START", "Pause menu" },
    },
  },

  payslip_sort = {
    title = payslips.title,
    goal = string.format("Sort %d payslips in %d seconds.", payslips.goal, payslips.duration),
    steps = {
      "Read the name on the payslip.",
      "Push it LEFT, UP or RIGHT into the tray with the same name.",
      "Don't trust the colours: they get smudged!",
      "A wrong tray costs you a moment, so stay accurate.",
    },
    controls = {
      { "LEFT", "Left tray" }, { "UP", "Top tray" },
      { "RIGHT", "Right tray" }, { "START", "Pause and help" },
    },
  },

  battle = {
    title = "QUERY BATTLE",
    goal = "Run down the creature's patience before Bella's composure runs out.",
    steps = {
      "Read the query, then pick the matching response.",
      "CONFUSION needs Explain. DATA needs Check Records.",
      "PANIC needs a Calm Cuppa. OFFICIAL needs Liaise.",
      "Got sunglasses? Put them on first for a much bigger hit.",
    },
    controls = {
      { "D-PAD", "Choose response" }, { "A", "Use it / next" },
      { "Y", "Sunglasses on / off" }, { "START", "Pause and help" },
    },
  },
}
