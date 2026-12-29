# Game rules

The numbers behind the game, and where to change them. If this page and the code ever differ, the code is right.

## Game length

From `src/game/mode.lua`. All three share the same rules, with different settings.

| | Quick | Medium | Long |
|--|--|--|--|
| Target, in game days | 75 | 330 | 650 |
| Office prices | 25% | 50% | 100% |
| Rent | 45% | 70% | 100% |
| Time to promotion | 25% | 60% | 100% |
| Perfect days needed for a new enquiry | 1 | 2 | 3 |
| Extra enquiries each Monday | 1 | 0 | 0 |
| Most open enquiries at once | 4 | 3 | 3 |
| League scale (`scoreK`: higher is slower) | 9,500 | 30,000 | 46,000 |

## Money

```
task fee         = base fee x (0.6 + 0.2 x pay) x (1 + 0.35 x (size - 1)), to the nearest £5
weekly retainer  = £30 x pay x size, for each active client
staff job fee    = the same as a task fee, with a base of £55
```

Task and staff fees build up in `G.invoice`. On Friday:

```
bank = bank + invoice + retainers - wages - rent
```

You cannot go bust. Being overdrawn costs 1 rating each Friday and stops you hiring.

## Rating (0 to 100)

| What happens | Change |
|--|--|
| Task done | +5 |
| Deadline missed | -8 |
| Call answered well | +2 |
| Call answered badly, or ignored | -1 |
| Wrong quiz answer (you can try again) | -1 |
| Someone overloaded at the end of the day | -2 per point over, at most -4 |
| Parting with a client whose mood is under 40 | -3 |
| A client leaves in a huff | -5 |
| Every Monday | + office prestige |

## Client mood (0 to 100, starts at 65)

| What happens | Change |
|--|--|
| Task done | +6 |
| Deadline missed | -(10 + 2 x demand) |
| Call answered well / badly | +3 / -4 |
| Call ignored | -(2 + demand) |
| Staff finish a job / let one slip | +3 / -6 |
| Their handler is overloaded | -2 per point over, at most -6 a day |
| You ask for more money | -15 if they agree, -25 if not |
| Every Monday, demand 4 or 5 | -3 |
| Every Monday, drifting to normal | +4 if under 60 (stopping at 60), -2 if over 70 |

On Mondays, a client with a mood under 20 has a 50% chance of leaving.

**Asking for higher fees** works with a chance of `0.35 + mood / 200`. If they refuse and their mood drops below 30, there is a 40% chance they leave.

**Things that happen to clients** each Monday: 7% grow (pay +1, demand +1), 6% get a tough new finance boss (demand +2, mood -10), 6% relax (demand -1) and 4% run short of cash (pay -1, demand +1). Otherwise there is a 12% chance that demand moves by 1.

## Workload and staff

Each client uses `demand + size` workload. Bella can carry 16.

| Skill | Carries | Typical wage | Promoted after (Long game) |
|--|--|--|--|
| Junior | 8 | £150 | 12 weeks |
| Experienced | 11 | £260 | 24 more weeks |
| Senior | 14 | £400 | |

A promotion adds £80 a week to the wage.

**Your inbox** only has work from clients Bella handles: `1 + total demand / 3` tasks, between 2 and 5, and at most 3 in the first week. Day 1 is always the same three tasks. A staff escalation can add one more.

**Staff** do 1 or 2 jobs a day for each of their clients. The chance of a job going well is:

```
0.72 + 0.08 x skill - 0.05 x demand - 0.05 x points over capacity     (kept between 0.35 and 0.97)
```

## Offices

Prices are for the Long game.

| Office | Desks | Prestige | Price | Weekly rent |
|--|--|--|--|--|
| Market Street back room | 1 | 0 | | |
| Mill Floor Office | 3 | 1 | £8,000 | £150 |
| Canal-side Loft | 6 | 2 | £45,000 | £450 |
| Northern Quarter Studio | 10 | 3 | £180,000 | £1,200 |
| Stampede Tower Penthouse | 16 | 5 | £650,000 | £3,500 |

## Winning clients

New enquiries arrive every Monday, and from word of mouth. You have until the 5th day after they arrive to bid.

| Bid | Pay level | Base chance | Pull |
|--|--|--|--|
| Budget | -1 | 88% | 0.5 |
| Fair | same | 60% | 1.0 |
| Premium | +1 | 30% | 1.3 |

```
chance   = base + standing - wanted x pull       (kept between 5% and 97%)
standing = (your stars - 3.5) x 0.3 + prestige x 0.05 + league bonus
wanted   = (their stars - 3.5) x 0.15 + (their pay - 3) x 0.07
```

| League place | Bonus |
|--|--|
| Top 20 | +0.22 |
| 21 to 50 | +0.15 |
| 51 to 100 | +0.08 |
| 101 to 150 | 0 |
| 151 to 200 | -0.05 |
| Below 200 | -0.10 |

## Reviews

Each Monday, every client has a 45% chance of leaving a review. Mood 80 or more gives 5 stars, 60 gives 4, 40 gives 3, 20 gives 2, and lower gives 1. A prestigious office sometimes adds a star. Your rating is the average of the last 20 reviews, plus two imaginary 4-star ones so that a single bad review does not hurt too much.

## The league

```
raw = 4 x rating
    + 3 x weekly retainers + 80 x clients
    + 120 x staff + 1,200 x prestige
    + 400 x (your stars - 3)
    + 30 x herd + 10 x leads
    + 2 x tasks done + 0.004 x total fees + 3 x battles + 3 x days played

score = the higher of  raw x raw / scoreK  and  0.15 x raw
```

There are about 320 rivals. Their scores grow slightly every day, by a fixed amount for each firm. You win when you are number 1 at the end of a day.

## Query battles

Bella has 30 composure. The Tax-Code Gremlin has 36 patience.

- The matching response takes 10 to 13 patience, and any other takes 3. Sunglasses double it.
- A wrong answer costs Bella 6 to 9 composure, and a right one 2 to 3.
- Calm Cuppa always restores 6 composure.

| Client in your herd | Bonus |
|--|--|
| Cobble & Crumb | 35% chance of +5 composure each turn |
| Torque Town | +3 against DATA |
| Little Herd | +3 against PANIC |
| Velvet Tram | Sunglasses are worth 2.5 times instead of 2 |

## Payslip sorting

Sort 10 payslips in 25 seconds. After the first five, about 60% are smudged and may show the wrong colour. A wrong tray costs about a third of a second.
