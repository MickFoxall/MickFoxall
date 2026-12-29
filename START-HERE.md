# Buffalo Payroll: Stampede Season

The complete source code for the game, version 0.6.

You play Bella the bison, who runs a payroll bureau in the made-up town of Millbrook Quays. Each working day you visit clients, answer calls, sort payslips and win "query battles". Over time you win clients, hire staff, move to better offices and climb a league table. Reaching number 1 completes the game.

It is written in **Lua** and runs on **LÖVE** (also called Love2D), a free engine for 2D games. There are no image or sound files: the pictures and music are all drawn and composed by the code when the game starts. The only assets are three fonts.

## Run it on Windows

1. Install LÖVE 11.5 from [love2d.org](https://love2d.org).
2. Drag the `game` folder onto `love.exe` (usually in `C:\Program Files\LOVE`).

Or from a terminal opened in this folder:

```
"C:\Program Files\LOVE\love.exe" game
```

There is nothing to compile. Edit a `.lua` file, save it and start the game again to see the change. On Linux, run `love game`.

| Button | Keyboard | What it does |
|--|--|--|
| D-pad | Arrows or WASD | Walk, move in menus |
| A | Z, J or Space | Talk, open doors, confirm |
| B | X, K or Backspace | Hold to run, go back |
| X | C or U | Answer a call, open the inbox |
| Y | V or I | Sunglasses, in battles |
| L / R | Q / E | Switch task, change page |
| Start | Enter or Esc | Pause menu |
| Select | Tab or F1 | Debug information |

## The guides

| Read this | When you want to |
|--|--|
| [Lua for SQL people](docs/LUA-FOR-SQL-PEOPLE.md) | Learn enough Lua to read the code, compared with SQL and SSIS |
| [How it works](docs/HOW-IT-WORKS.md) | See how the program fits together, and what each file does |
| [Game data](docs/GAME-DATA.md) | Look up what is in a save file: a data dictionary |
| [Game rules](docs/GAME-RULES.md) | Look up the sums behind fees, moods, bids and the league |
| [Changing the game](docs/CHANGING-THE-GAME.md) | Add clients, tasks, creatures or mini-games, then test and build |

Each code file also starts with a note on its purpose, and each function has a comment above it.

## What is in the folder

```
START-HERE.md        this page
ROADMAP.md           game lengths and ideas for later
docs/                the guides above
game/                the game itself
  main.lua           where the program starts
  conf.lua           window and engine settings
  assets/fonts/      the three fonts
  src/               the code, sorted by job (see "How it works")
  tools/             automated tests, left out of the finished game
tools/
  build.sh           makes the files you give to players
  portmaster/        extra files for handheld consoles
```

## Good to know

- **Payroll content is for jokes, not advice.** The tasks and answers are simplified.
- **The league uses some real firms' names, but the scores are invented.** The game says so on the league screen. Think about replacing the real names in `game/src/data/firms.lua` before sharing the game widely.
- **The fonts have their own licence.** Clash Display and Satoshi belong to Indian Type Foundry. See `tools/portmaster/licenses/`.
