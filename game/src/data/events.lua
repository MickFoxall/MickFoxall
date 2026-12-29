-- Real-life payroll bureau headaches, as jokes and flavour (NOT payroll advice).
-- {client} {owner} {staff} are filled in when a task is created.
--
-- Fields used by the lists below:
--   channel     "phone", "email" or "app" (sets the icon and colour)
--   fee         £ before the client's own multiplier (CB.feeMult)
--   time        game minutes the task takes
--   brief       the inbox text; intro is what the client says at the door
--   options     always three answers; correct is the number of the right one
--               (they are shuffled on screen)
--   good, bad   the reply to a right or wrong answer

local E = {}

-- Town tasks: arrive by phone/email/app; resolved at the client's door.
-- method: "minigame" (payslip_sort) | "battle" (gremlin) | "quiz" (pick the best response)
E.tasks = {
  lost_payslips = {
    title = "Lost payslips", channel = "phone", method = "minigame", game = "payslip_sort", fee = 60, time = 30,
    brief = "{owner} rang: \"I've lost this week's payslips. All of them. The dog may be involved.\"",
    intro = "They're in a heap on the floor! Help me sort them to the right staff, quick!",
  },
  tax_code = {
    title = "Tax code change", channel = "email", method = "battle", creature = "taxcode_gremlin", fee = 80, time = 45,
    brief = "Email: new tax code notice for {staff} at {client}. Something's lurking in it...",
    intro = "This letter's been growling at me all morning. Can you have a look?",
  },
  late_timesheets = {
    title = "Late timesheets", channel = "app", method = "quiz", fee = 40, time = 15,
    brief = "App: {client}'s timesheets still aren't in, and the payroll cut-off is today.",
    intro = "Timesheets? Erm... I've got most of them. Ish.",
    question = "Some hours are missing and cut-off is today. Best move?",
    options = { "Get confirmed hours in writing today", "Guess the hours, it'll be fine", "Skip pay day this week" },
    correct = 1,
    good = "Lovely. Confirmed in writing, so everyone gets paid right. Accurate, on time, every time!",
    bad = "Hmm, guessing makes for wrong pay. Let's get the hours confirmed in writing instead.",
  },
  new_starter = {
    title = "New starter", channel = "email", method = "quiz", fee = 50, time = 15,
    brief = "Email: {client} hired someone new on Monday. No P45 in sight.",
    intro = "Our new starter's lovely, but they've no P45. Is that a problem?",
    question = "New starter, no P45. What do we need?",
    options = { "Their starter checklist info", "Their favourite biscuit", "A signed photo of a bison" },
    correct = 1,
    good = "Spot on. The starter checklist helps get their tax code right first time.",
    bad = "Tempting, but we need their starter checklist details. Biscuits are optional. Mostly.",
  },
  leaver = {
    title = "Leaver", channel = "phone", method = "quiz", fee = 45, time = 15,
    brief = "{owner} rang: \"{staff} left last Friday. Did I mention that? I'm mentioning it now.\"",
    intro = "So, {staff} has left. Sorry it's late notice!",
    question = "Someone's left. What do we sort out?",
    options = { "Final pay, holiday owed and a P45", "Nothing, they've gone", "Keep paying them, just in case" },
    correct = 1,
    good = "Final pay, any holiday owed, and their P45. Tidy!",
    bad = "Not quite. Leavers need their final pay, holiday owed and a P45.",
  },
  bank_change = {
    title = "Bank details change", channel = "app", method = "quiz", fee = 55, time = 15,
    brief = "App: {staff} at {client} changed bank details an hour before the payment cut-off. Suspicious?",
    intro = "Someone emailed saying they're {staff} with new bank details. Urgent, apparently.",
    question = "Last-minute bank change request. Best move?",
    options = { "Verify it with them on a known number", "Update it straight away", "Pay half to each account" },
    correct = 1,
    good = "Exactly. Always verify bank changes through a contact you already trust. Scammers hate this one trick!",
    bad = "Careful! Last-minute bank changes are a classic scam. Verify on a number you already trust.",
  },
  sickness = {
    title = "Sickness absence", channel = "phone", method = "quiz", fee = 40, time = 15,
    brief = "{owner} rang: \"{staff} is off with the lurgy all week.\"",
    intro = "{staff} is poorly. What do I need to tell you?",
    question = "An employee's off sick all week. What do we need?",
    options = { "The dates, to check sick pay", "A doctor's note from day one", "Nothing, sick days are unpaid" },
    correct = 1,
    good = "Perfect. With the dates we can check their sick pay entitlement properly.",
    bad = "Not quite. Just the dates for now, so we can check what sick pay they're due.",
  },
}

-- Tasks used on day 1 (a gentle tutorial). Order = client.
E.day1 = {
  { kind = "lost_payslips", client = "cobble", deadline = 13 * 60 },
  { kind = "tax_code", client = "velvet", deadline = 16 * 60 },
  { kind = "new_starter", client = "torque", deadline = 18 * 60 },
}

-- Interruptions: quick phone calls, emails and app queries while you're in town.
E.interrupts = {
  { channel = "phone", from = "Worried employee",
    text = "Hiya! My pay's lower than last month and I've not changed anything!",
    options = { "Let's go through your payslip", "Must be a computer glitch", "Have you tried shaking it?" },
    correct = 1, good = "Turns out it was overtime from last month. Mystery solved!", bad = "Best to check the payslip together first. Let's do that." },
  { channel = "email", from = "Frazzled manager",
    text = "We forgot to send the hours and pay day is tomorrow! Help?!",
    options = { "Send them now, we'll check options", "We'll guess the hours", "Pay day is cancelled" },
    correct = 1, good = "Hours received. Stampede mode: engaged!", bad = "Guessing isn't an option. Hours first, then we stampede." },
  { channel = "phone", from = "New employee",
    text = "I've been put on an emergency tax code! Is it an actual emergency?",
    options = { "No, it's usually temporary", "Yes, evacuate the building", "Ignore it forever" },
    correct = 1, good = "Phew! Usually it sorts out once the right code comes through.", bad = "No need to panic. It's usually temporary until the right code arrives." },
  { channel = "app", from = "Employee app",
    text = "Can I opt out of the workplace pension?",
    options = { "You can. Here's how it works", "Yes, I'd recommend it!", "Never, it's forbidden" },
    correct = 1, good = "Information sent. Their choice, explained clearly. Lovely.", bad = "We give the facts, not a nudge. It's their choice." },
  { channel = "email", from = "Small business owner",
    text = "We accidentally overpaid someone last month. Oops?",
    options = { "Let's agree a plan with them", "Take it all back next pay", "Pretend it never happened" },
    correct = 1, good = "A fair repayment plan, agreed in writing. Crisis averted.", bad = "Best to talk to them and agree a fair plan." },
  { channel = "app", from = "Employee app",
    text = "My student loan deduction looks wrong. Help?",
    options = { "Let's check your loan plan type", "Student loans aren't real", "Just pay it twice" },
    correct = 1, good = "Wrong plan type on file. Fixed and noted!", bad = "Let's check which plan they're on first. That's usually it." },
  { channel = "phone", from = "Company director",
    text = "I'm a director. Do I need a payslip too?",
    options = { "Yes, if you're paid via payroll", "Directors are paid in gold", "Only on Tuesdays" },
    correct = 1, good = "Payslip it is. Even the bosses get one!", bad = "If they're paid through payroll, they get a payslip." },
  { channel = "email", from = "Friendly accountant",
    text = "Could you send over the payroll journal for our client?",
    options = { "Sure, custom report on its way", "What's a journal?", "Only if you sing for it" },
    correct = 1, good = "Report sent. Partners in payroll! The accountants love you.", bad = "Custom reports are what we do. Let's send it properly." },
  { channel = "phone", from = "Café owner",
    text = "It's nearly 5 on a Friday and I forgot to tell you about a leaver...",
    options = { "No worries, send their last day", "Too late, sorry!", "Leavers aren't allowed" },
    correct = 1, good = "Last day noted. Never too late for a bison.", bad = "We can still sort it. Just need their last day." },
  { channel = "app", from = "Employee app",
    text = "Where's my P60? I need it for a mortgage!",
    options = { "It's in your app after year-end", "We don't do those", "Ask the canal ducks" },
    correct = 1, good = "Found it in the app. Mortgage, here they come!", bad = "P60s land in the app after year-end. Sent the link!" },
}

return E
