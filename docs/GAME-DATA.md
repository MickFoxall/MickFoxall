# Game data

Everything about a game in progress is in one table called `G`. Saving writes `G` to `save.dat`, so this page describes the save file too.

If you think of it as a database, it looks like this:

```
G  (one row: day, money, rating and so on)
|-- G.tasks        today's inbox
|     client   ->  G.book key
|-- G.book         clients and enquiries, by client id
|     handler  ->  G.staff id, or "bella"
|-- G.staff        your team
|-- G.reviews      the latest 30 reviews
|-- G.genClients   invented businesses, by the same client id as G.book
```

Nothing enforces those links. Instead, `game.load` and `CB.init` tidy up when a game loads and each morning: missing fields are added, rows for unknown clients are removed, and clients of departed staff go back to Bella.

Fixed details, such as a client's name, are not in `G`. They are looked up by id in `src/data/clients.lua`.

## G: the main row

| Field | Meaning |
|--|--|
| `mode` | Game length: `quick`, `medium` or `long` |
| `day` | Working day number, from 1. Weekends are skipped, so 5 days is a week |
| `minute` | Time now, in minutes after midnight (480 is 08:00) |
| `money` | Bank balance in £. May be negative |
| `invoice` | Fees earned but not yet collected. Paid on Friday |
| `rep` | Stampede Rating, 0 to 100 |
| `shades` | Sunglasses held |
| `pickups` | Sunglasses already collected in town, by id |
| `herd` | List of town clients who help in battles |
| `friends` | Friendship with each town client, 0 to 10 |
| `talkedToday` | People already spoken to today |
| `weather` | `rain`, `drizzle` or `clear` |
| `player` | Where Bella is: `x`, `y`, `dir`. Empty at the start of a day |
| `started` | Has today's briefing been read? |
| `guideDay` | Last day the how-to screen was shown |
| `today` | Today's counters: `done`, `missed`, `fees`, `rep`, `calls`, `callsMissed` |
| `totals` | All-time counters: `done`, `missed`, `fees`, `battles`, `calls` |
| `leads`, `leadsUsed` | Word-of-mouth leads earned, and those already turned into enquiries |
| `league` | `rank`, `prev` (the day before) and `best` |
| `wonDay` | The day you reached number 1, if you have |
| `playTime` | Real seconds played |
| `office` | Office level, 1 to 5 |
| `candidates` | This week's three job applicants |
| `escalations` | Staff problems that will land in tomorrow's inbox |
| `news` | This morning's news lines |
| `reviewTotal` | Reviews received since the start |
| `nextTaskId`, `nextStaffId`, `nextGenId` | Id counters, like an identity column (`nextGenId` holds the last number used) |
| `saveVersion` | Save format, currently 1 |

## G.tasks: today's inbox

A list, replaced each morning.

| Field | Meaning |
|--|--|
| `id` | Task number |
| `kind` | Which template in `events.lua`, such as `tax_code` |
| `client` | Client id |
| `staff` | Name of the client's employee it concerns |
| `title`, `brief` | Text shown in the inbox |
| `channel` | `phone`, `email` or `app` |
| `method` | `quiz`, `minigame` or `battle` |
| `deadline` | Minutes after midnight |
| `fee` | £ added to the invoice when done |
| `done`, `missed` | True once it is finished or late |

## G.book: clients and enquiries

A lookup by client id. It holds past clients too, so nearly every use checks `status`.

| Field | Meaning |
|--|--|
| `status` | `active`, `enquiry`, `declined` (either side said no) or `gone` (a client who left) |
| `pay` | 1 to 5: how well they pay |
| `demand` | 1 to 5: how much work and drama they bring |
| `size` | 1 to 4: small, medium, large, enterprise. Missing means 1 |
| `mood` | 0 to 100: how happy they are |
| `handler` | Who does their work: `bella`, or a staff id |
| `weeks`, `joined` | Weeks with you, and the day they joined |
| `known` | False until you have worked with them for a week |
| `impression` | The demand hinted at before they sign. May be wrong by 1 |
| `expires` | Last day to bid |
| `since` | The day they were declined or left |
| `timesBefore` | How many times they have enquired before |
| `raisedWeek` | Last week you asked for higher fees (once a week only) |
| `stars`, `reviewCount`, `quotes` | Their own rating on the review site |

## G.staff: your team

| Field | Meaning |
|--|--|
| `id` | `s1`, `s2` and so on. Matches `handler` in `G.book` |
| `name`, `perk` | Name, and a line of character. Perks have no effect |
| `skill` | 1 junior, 2 experienced, 3 senior |
| `wage` | £ per week |
| `weeks` | Weeks since hired or last promoted |
| `hired` | The day they joined |

`G.candidates` has `name`, `skill`, `wage` and `perk`.

## The rest

- **`G.reviews`**: `stars`, `text`, `who`, `day`. Newest first, 30 kept.
- **`G.genClients`**: businesses invented during this game, by id (`g1`, `g2`...). Copied into the shared clients table on loading, and deleted 60 days after you part ways.
- **`G.news`**: `text` and `col`, a colour name from `palette.lua`.
- **`G.escalations`**: `client` and `staff`.

## The save files

| File | What it is |
|--|--|
| `save.dat` | The game. Written at the end of each day, on "Save", when quitting from town, before a mini-game or battle, and when the window loses focus in town |
| `save.bak` | The previous `save.dat`, used if the main one is damaged |
| `settings.dat` | Sound, A/B swap and touch buttons |
| `log.txt` | What happened, for finding faults |

They are plain text, so you can open `save.dat` and change `["money"]=250`. Keep a copy first.

**Adding a field?** Old saves will not have it. Read it with a default, such as `G.fame or 0`, or add it to the list in `game.load`.
