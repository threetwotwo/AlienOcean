# M37 Days: pass numbers (23 Dec 2026, written before the first run)
Question: do four animals that live all the time, by their own wants and memories, give days that read as days and stories that run over many of them?
(Gary 23 Dec 11:53Z: "even more complex stories and entire routines. Focus on a few species/characters too.") * = our own guess.
Prior work: Atlas core (a day in steps, chronicle, promote and report, save; compiled and run again today, ideas ported, not the C++: it counts thousands of
other fish on the old map), behaviour/contract/SCHEDULE.md (what is done at which hour), core/m35_lives (the near brains these days feed), relationships lab.
| # | Number | Why |
|---|---|---|
| D1 | the same 30 days whether run in one jump or 5 minutes at a time | she may sleep through a week, or watch it |
| D2 | saved on day 11, loaded, run on: the same chronicle | a save is the world |
| D3 | grouper and turtle asleep for 70 % or more of the dark hours, moray and shark out for 50 % or more of them | a day can be read |
| D4 | the grouper strikes at least 1.5 times as often an hour in the half light as by full day | real coral groupers hunt most at dawn and dusk |
| D5 | the grouper is cleaned before noon on 50 to 90 % of days, and no two days of 30 have the same list of acts at the same hours* | a habit she can learn, not a timetable |
| D6 | alone for 30 days, over 24 seeds: a house moved in 60 % or more, a falling out that is made up in 40 % or more; neither in every one more than 6 times* | long stories come up by themselves, and stay rare enough to matter |
| D7 | helped once a day for 6 days, it waits for her at the place she comes in on day 7 in 80 % or more of 24 seeds; rushed once a day: never | what she does counts tomorrow |
| D8 | it eats at least once in any 4 days; no want at its top for more than 24 h | nobody starves to make a story |
| D9 | never two in one hole; everybody is always somewhere | |
| D10 | taken over by a near brain for an hour and handed back: the day goes on from there, and the others' chronicle up to that hour is the same | the two brains agree |
| D11 | 30 days of all four in under 1.5 s, and one step under 0.05 ms (cloud machine) | |

## Results, 23 Dec (cloud machine)
PASS D1 2170 lines in one jump, 2170 by the minute
PASS D2 saved on day 11 (38 KB), loaded and run on
PASS D3 asleep in the dark hours, %: { "grouper": 99.0, "moray": 44.0, "turtle": 91.0, "shark": 0.0 }
PASS D4 hunts an hour, half light over day: 3.6
PASS D5 cleaned before noon on 88 % of days, 0 days alike
PASS D6 moved in 22 of 24, fell out and made up in 15, most in one month 4; moves [3, 4, 0, 3, 3, 2, 2, 2, 3, 3, 3, 2, 3, 3, 2, 3, 0, 2, 4, 3, 3, 3, 2, 2], peace [1, 1, 1, 1, 1, 0, 1, 0, 1, 1, 2, 1, 1, 1, 0, 0, 0, 1, 2, 0, 0, 0, 0
PASS D7 waits for her on day 7: helped 24 of 24, rushed 0
PASS D8 longest without food 71 h, longest with a want at its top 23 h (sharkhunger)
PASS D9 two in one hole: 0
PASS D10 handed back after an hour: 119 lines in the day after
PASS D11 30 days in 141 ms, a step 0.015 ms
