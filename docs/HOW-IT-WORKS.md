# How it works

## The big idea: a loop, not a pipeline

An SSIS package starts, does its work and finishes. A game never finishes: it repeats the same two steps about 60 times a second until you quit. Each repeat is a **frame**.

```
love.load  ->  love.update  ->  love.draw
runs once      read buttons,    paint the
               move things      picture
                    ^               |
                    +---------------+
                     about 60 times a second
```

LÖVE calls these three functions, which are in `game/main.lua`.

- `update(dt)` changes things. `dt` is the time since the last frame, in seconds. Movement is `speed * dt`, so the game runs at the same pace on a fast PC and a slow handheld.
- `draw()` paints the whole picture again from nothing. It should not change the game.

## Screens

Each screen is a "state", with its own `enter`, `update` and `draw`. Only one is active at a time, and `src/core/state.lua` fades between them. They are all registered in `love.load`.

```
loading  ->  title
               |-- New Game -->  daystart
               |-- Continue -->  town

daystart  ->  town  ->  dayend  ->  daystart  (the next day)
              |  ^         |
              v  |         +-- reached number 1 -->  victory  ->  daystart
        minigame or
          battle
```

- To move: `state.switch("battle", { creature = "taxcode_gremlin", taskId = 7 })`. The table is passed to the battle's `enter`.
- `daystart` is the morning briefing and `dayend` is the evening summary. "Continue" goes to `daystart` if that day had not begun.
- The Client Book, office, reviews and league are not states. They are windows that the town draws on top of itself.
- If errors keep coming, `main.lua` switches to an `error` state, which leads back to the title.

## The layers

| Folder | Job | Rough equivalent |
|--|--|--|
| `src/data/` | Fixed content: clients, tasks, map, wording | Reference tables |
| `src/game/` | The rules, and changes to the save | Stored procedures |
| `src/core/` | Plumbing: screen, buttons, saving, logging | Connection managers and logging |
| `src/states/` | One file per screen | Packages |
| `src/ui/` | Windows, menus and dialogue | Reports and forms |
| `src/world/` | The town, people, tram and weather | |
| `src/art/`, `src/audio/` | Make the pictures and sound at startup | |

**One table holds the game.** It is called `G`, it lives at `game.G`, and it is exactly what gets saved. Files in `src/game/` read and change `G`, but never draw. See [Game data](GAME-DATA.md).

## One day, step by step

1. **Morning.** `daystart` shows the inbox and client news, which were prepared the night before.
2. **In town.** The clock runs from 08:00 to 20:00 in about 3 real minutes. It stops for menus, dialogue, mini-games and battles, so a day really takes 5 to 6 minutes.
3. **A task.** At the client's door, `startTask` in `town.lua` runs a quiz, a mini-game or a battle. Success calls `game.completeTask`, which adds the fee, rating and mood.
4. **Clock off.** `game.endDay` runs the end-of-day batch, in this order:
   1. Unfinished tasks count as missed.
   2. Overloaded handlers upset their clients.
   3. A perfect day earns a word-of-mouth lead.
   4. The league position is recorded, and reaching number 1 is noticed.
   5. Staff do their clients' routine work.
   6. On Fridays, fees and retainers come in, and wages and rent go out.
   7. The date moves on and `game.startDay` prepares the next morning. On Mondays that includes `CB.weekly`, the weekly batch.
   8. The game saves.

## Drawing

The game is drawn on a small 320 x 240 canvas, then enlarged to fit the screen. That gives the chunky pixels, and suits a 640 x 480 handheld exactly.

Text is different. `gfx.text(...)` does not draw at once: it adds the text to a queue, which is drawn at full resolution after the canvas has been enlarged. That keeps small words sharp.

This has one side effect. Text always lands on top of shapes drawn in the same layer, so **call `gfx.layer()` before drawing a window over something that has text**. It finishes everything so far, then starts a new layer above.

All positions in the code are in game pixels: `0, 0` is the top left and `320, 240` the bottom right.

## Buttons

Only `src/core/input.lua` knows about keyboards, controllers and touch. The rest of the game asks it about 12 button names:

| Ask | True when |
|--|--|
| `input.pressed.a` | A went down in this frame (use for actions) |
| `input.down.b` | B is held (use for running) |
| `input.rep.down` | Pressed, then repeating while held (use for menus) |

## When something goes wrong

Each step of a frame runs inside `safe(...)`, which works like `TRY ... CATCH`. An error is written to `log.txt`, a red banner appears and the game carries on. Press Select (Tab) for the debug overlay.

Saves and `log.txt` are in LÖVE's save folder:

| System | Folder |
|--|--|
| Windows | `%appdata%\LOVE\buffalopayroll` |
| Linux | `~/.local/share/love/buffalopayroll` |
| Handheld (PortMaster) | `buffalopayroll/conf/love/buffalopayroll` in the ports folder |

## Every file

**Start**

| File | What it does |
|--|--|
| `main.lua` | Start-up, the frame loop and error handling |
| `conf.lua` | Window size and engine settings |

**src/core: plumbing**

| File | What it does |
|--|--|
| `gfx.lua` | Canvas, scaling, fonts and the text queue |
| `input.lua` | Turns every kind of control into 12 buttons |
| `state.lua` | Switches screens, with a fade |
| `save.lua` | Saves, backups and preferences |
| `log.lua` | Writes `log.txt` |
| `debug.lua` | Debug overlay and error banner |
| `util.lua` | Maths, money and text helpers, and turning tables into text for saving |

**src/data: content**

| File | What it holds |
|--|--|
| `clients.lua` | The four clients with shops in town |
| `prospects.lua` | 18 businesses that may ask you to bid |
| `events.lua` | Task types, day 1's tasks, and calls and messages |
| `creatures.lua` | Battle creatures, their queries and Bella's responses |
| `firms.lua` | Rival firms, and words for generating more |
| `people.lua` | Townspeople: looks, timetables and lines |
| `townmap.lua` | The town layout |
| `guides.lua` | Wording of the how-to-play screens |
| `palette.lua` | Every colour |

**src/game: rules**

| File | What it does |
|--|--|
| `game.lua` | New game, tasks, rating and the end of the day |
| `clientbook.lua` | Clients: pay, demand, mood, enquiries, bids and leaving |
| `business.lua` | Staff, workload and offices |
| `reviews.lua` | Star ratings and review text |
| `league.lua` | Your score, rivals' scores and the ranking |
| `mode.lua` | Settings for Quick, Medium and Long games |
| `calendar.lua` | Dates, tax weeks, seasons and pay days |

**src/states: screens**

| File | Screen |
|--|--|
| `loading.lua` | Makes the art and music |
| `title.lua` | Title and main menu |
| `daystart.lua` | Morning briefing |
| `town.lua` | Walking about, tasks, calls and the pause menu (the biggest file) |
| `minigame.lua` | Countdown, timer and result for any mini-game |
| `battle.lua` | Query battles |
| `dayend.lua` | End-of-day summary |
| `victory.lua` | Reaching number 1 |
| `errorstate.lua` | Repeated errors |

**src/minigames**

| File | What it does |
|--|--|
| `payslip_sort.lua` | The payslip sorting game |

**src/ui: windows and controls**

| File | What it does |
|--|--|
| `ui.lua` | Panels, bars, stars and icons |
| `menu.lua` | Any vertical menu |
| `dialog.lua` | Speech boxes with choices |
| `guide.lua` | How-to-play screens |
| `touch.lua` | On-screen buttons for tablets |
| `clientbookview.lua`, `officeview.lua`, `reviewsview.lua`, `leagueview.lua` | The four management windows. The rules are in the matching `src/game` file |

**src/world: the town**

| File | What it does |
|--|--|
| `map.lua` | Builds the town, and handles walls and route finding |
| `entities.lua` | Bella, townspeople, the tram and sunglasses |
| `sky.lua` | Daylight, rain and neon glow |

**src/art and src/audio**

| File | What it does |
|--|--|
| `atlas.lua` | Paints every tile and sprite into one image |
| `pixelart.lua` | Small sprites, typed out as rows of letters |
| `creatures.lua` | The large battle sprites |
| `logo.lua` | The title logo |
| `painter.lua` | Shapes and lines used by the four files above |
| `synth.lua` | Turns notes into sound |
| `audio.lua` | The songs and effects, and playing them |

**Outside src**

| File | What it does |
|--|--|
| `game/tools/autotest.lua` | Plays the game by itself for testing |
| `tools/build.sh` | Builds the finished files |
| `tools/portmaster/` | Launcher and details for handhelds |
