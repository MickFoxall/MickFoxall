# Buffalo Payroll: Stampede Season, game length and progression

## Game length (chosen at New Game)
"Complete" means reaching **#1 in the League Table**: Buffalo Payroll becomes the
ultimate payroll bureau. A celebration screen shows your stats, then you can keep playing.

| Mode   | Aim                                 | Play time | Game days |
|--------|-------------------------------------|-----------|-----------|
| Quick  | about a week of an hour a day       | ~7 hours  | ~75       |
| Medium | about a month of an hour a day      | ~30 hours | ~330      |
| Long   | about two months of an hour a day   | ~60 hours | ~650      |

One game day takes about 5–6 minutes. Each mode tunes office prices and rent, staff
promotion speed, how often clients enquire, and how the league score is scaled
(`game/src/game/mode.lua`). A 1,000-day simulated "sensible player" (`BP_SIMMODE=<mode>
BP_AUTOTEST=sim`) reaches #1 at about 88–95% of the target in Quick and Long, and about
75–90% in Medium. Real players are a little slower, so the targets are about right.

## What is in the game
- Daily loop: tasks, calls, emails and app queries, payslip mini-game, query battles.
- Client Book: good and bad clients, pay versus demand, weekly client news, bids.
- Hoofprint Reviews: ratings for your bureau, made-up rival bureaus and clients.
- Office & Team: hire staff, assign clients, five offices with prestige.
- League Table: about 320 firms, from local bureaus to the Big 4.

## Always reasonable
- Your own inbox only holds tasks from clients you handle yourself: 2–6 tasks a day.
- Overload penalties are capped, and an overdraft only costs a little rating. There's no game over.
- Features are introduced with tips as the business grows.

## Ideas for later modules
- Marketing: flyers, radio, social media, tram adverts, an expo mini-game, future-tech ads.
- Your own apps and an AI assistant; services and automation for other payroll bureaus.
- More mini-games, creatures, seasons, year-end and festivals; a New Game+ "Stampede Mode".
