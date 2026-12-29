# Changing the game

Most content is in `game/src/data/`, and you can change it without touching the rules. Change one thing at a time, then run the game. If it does not start, the error gives the file and line.

## Quick changes

| To change | Edit |
|--|--|
| What people say | `src/data/people.lua` |
| Task and call wording | `src/data/events.lua` |
| Speed of the clock | `cal.SECONDS_PER_MINUTE` in `src/game/calendar.lua` |
| How long the game takes | `src/game/mode.lua` |
| Starting money | `money = 250` in `game.new`, in `src/game/game.lua` |
| Office prices, wages | The tables at the top of `src/game/business.lua` |
| Colours | `src/data/palette.lua` |
| Keyboard keys | `KEYS` in `src/core/input.lua` |
| Mini-game difficulty | `M.duration` and `M.goal` in `src/minigames/payslip_sort.lua` |
| Version on the title screen | `VERSION` in `src/states/title.lua` |

## Add a client

Copy a row in `src/data/prospects.lua` and give it a new `id`:

```lua
{ id = "teashop", size = 1, name = "Steep Hill Tea Rooms", short = "Steep Hill", kind = "Tea room",
  owner = "Mo Brew", pay = 3, demand = 2,
  staff = { "Ivy", "Cal", "Bo" },
  pitch = "Loose leaves, tight margins. Can you help?",
  quirk = "Sends timesheets on the back of beer mats." },
```

- Give three or more `staff`. The payslip game puts the first three on its trays.
- Never change an `id` once people have saved games. The save refers to it.
- They will turn up as a random enquiry.

## Add a quiz task

Copy an entry in `E.tasks` in `src/data/events.lua`, such as `sickness`, and give it a new key. It joins the random mix from day 2 with no other changes. Use exactly three `options`, and set `correct` to the number of the right one.

New calls and messages work the same way, in `E.interrupts`.

## Add a rival firm

Add a line to `src/data/firms.lua`. The notes at the top of the file explain the numbers.

## Add a battle creature

1. In `src/data/creatures.lua`, copy `C.taxcode_gremlin` to a new name, and change the text, `hp` and queries.
2. In `src/art/creatures.lua`, write a function that draws it, 40 x 40 pixels. Add it in `atlas.build` next to `add("gremlin", ...)`, and use that name for `sprite`.
3. In `src/data/events.lua`, add a task with `method = "battle"` and `creature = "your_creature"`.
4. In `src/states/battle.lua`, two messages say "The gremlin". Change those to use `b.creature.name`.

## Add a mini-game

1. Copy `src/minigames/payslip_sort.lua`. The host screen needs these six things:

   | Name | What it is |
   |--|--|
   | `M.duration`, `M.goal` | Seconds allowed, and the score to reach |
   | `M.start(params)` | Set up a new round |
   | `M.update(dt, timeLeft)` | One frame of play |
   | `M.draw(timeLeft)` | Draw it |
   | `M.score()` | Score so far |

2. Add it to `GAMES` in `src/states/minigame.lua`.
3. Add a how-to-play page in `src/data/guides.lua` under the same name, and add that name to `order`.
4. Add a task in `src/data/events.lua` with `method = "minigame"` and `game = "your_game"`.

The countdown, timer, pause and result are done for you.

## Test it

The game can play itself. These scripts are in `game/tools/autotest.lua`.

**The tests use your real save folder and can replace your saved game.** Copy the save folder first (see [How it works](HOW-IT-WORKS.md#when-something-goes-wrong)). They also expect to start without a saved game, so move `save.dat` and `save.bak` out while you test.

In PowerShell, from the folder that contains `game`:

```powershell
$env:BP_AUTOTEST = "tour"
& "C:\Program Files\LOVE\love.exe" game
Remove-Item Env:BP_AUTOTEST
```

| Script | What it checks |
|--|--|
| `tour` | A whole day: town, mini-game, battle, night and day end |
| `guide` | The how-to-play screens |
| `growth` | Office, hiring, reviews, bidding and assigning |
| `modes` | The game length menu and victory screen |
| `calls` | Answering a call |
| `league`, `book`, `hq` | Those screens |
| `sizes` | Different window sizes and touch controls |
| `phantom` | Faulty controllers on Android tablets |
| `sim` | Plays hundreds of days to check the balance. Set `BP_SIMMODE` to `quick`, `medium` or `long` |

Screenshots and `log.txt` go in the save folder. Search the log for `ERROR`, `FAIL` and `WARN`.

On Linux without a screen: `BP_AUTOTEST=tour SDL_AUDIODRIVER=dummy xvfb-run -a love game`

## Build it

A `.love` file is a zip of the `game` folder's **contents**, with `main.lua` at the top level.

**With the script**, on Linux or in WSL on Windows (needs `zip` and `unzip`, plus `luajit` for the syntax check):

```bash
bash tools/build.sh
```

It creates a `dist` folder with:

- `BuffaloPayroll.love`, for PCs with LÖVE and for LÖVE on Android
- `BuffaloPayroll_PortMaster.zip`, to unzip into a handheld's ports folder. It has not been tried on a real handheld yet

**By hand on Windows:** open the `game` folder, select everything except `tools`, choose Compress to ZIP file, and rename the result to `BuffaloPayroll.love`.

## Keep your changes with git

The code is in the GitHub repository `MickFoxall/MickFoxall`. The zip has no git history, so make lasting changes in a clone of the repository.

| Command | What it does |
|--|--|
| `git switch -c my-change` | Start a branch: a safe copy to work on |
| `git diff` | Show what you have changed |
| `git add -A` | Choose the changes to include |
| `git commit -m "Add tea shop"` | Record them on your PC |
| `git push -u origin my-change` | Send the branch to GitHub, ready for a pull request |
