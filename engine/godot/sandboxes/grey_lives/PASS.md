# Grey lives: pass numbers (22 Dec 2026)
Question: do animals that only act on their own wants and senses make small stories she can find, wait for and film?
(Gary 17:13Z: "They need to create stories"; 17:32Z: "Emergent gameplay with added scripting when camera is close, from the brains and
sense organs and trails of animals".) Written before the measured runs. * = our own guess. Only Gary can judge whether it is a story.

| # | Number | Why |
|---|---|---|
| L1 | the moray comes out for 45 to 70 % of the grouper's signals it answers | real: 58 % of 120 (Bshary et al. 2006) |
| L2 | nobody watching: in 7 minutes at least 2 kinds of act between two animals in every run* | they live for themselves |
| L3 | with her near and calm: at least 3 kinds of act between two animals in 5 minutes, and never more than 60 s without one going on* | worth following |
| L4 | her in a rush: both flee and hide, no act to film; the calm one is trusted | patience is the skill |
| L5 | no two of the runs have the same order of events | never the same twice |
| L6 | the eel finds the coral a scent came from in at least 60 % of its tries, and is wrong or loses it in some* | it follows a trail, it is not told |
| L7 | no animal acts on what it has not sensed: behind a coral or behind its back, quiet and out of reach, she is not noticed | the October rule |
| L8 | the stage manager off or on: the share of asks answered and of strikes landed stays the same (within chance), the time with nothing going on falls | it leans on the timing, never the outcome |
| L9 | no body in the ground or more than 0.15 m in a coral; no shake (jump in speed under 45 m/s2 outside a strike) | no jitter |
| L10 | the same kinds of act at 30, 60 and 120 steps a second | does not depend on frame rate |
| L11 | under 0.5 ms a step alone (cloud machine) | |

## Results
The ray's table (core/m35_lives/table.gd): numbers written before the runs, 22 Dec.
| # | Pass | Why |
|---|---|---|
| T1 | the ray digs at least 4 times in 5 minutes | something to find |
| T2 | a small fish stays 40 to 84 s (median), and at least 4 are there at once | real: 40 to 84 s, shoals of 5 to 8 (Garrone-Neto & Sazima) |
| T3 | the first small one is there 1.5 to 30 s after the first dig* | they see the cloud and swim; nobody appears |
| T4 | the trevally takes over in 6 of 8 runs, and the small ones keep at least 0.6 m more room while it is there* | who yields to whom can be seen |
| T5 | they are close again after it has left, in 5 of 8 runs* | it goes round, it does not end |
| T6 | in a rush: the ray flees, the table is empty, nobody comes to her | patience is the skill |
| T7 | at least 4 pits, never more than 10 m from one to the next* | the trail can be followed |
| T8 | she stirs the sand slowly: small ones come to look in 3 of 4 runs* | she is part of it (our idea) |
| T9 | none in the ground; no jump in speed over 8 (ray) and 12 m/s2 (trevally) | no jitter |

22 Dec, round 1 (tests/run_grey_lives.sh, 25 runs): 11 of 11. L1 25 of 52 (48 %). L3 5 to 7 kinds of act in 5 minutes, longest gap 36 s. L6 34
trails, 28 led to a coral, 5 lost. L8 answers 6 of 14 off, 4 of 12 on; strikes 3 of 22 off, 3 of 16 on (few of each, so only a large bias would
show); time with nothing going on 22 % off, 14 % on. L11 0.30 ms.
The first count of L5 said 22 of 23: two of the runs were one seed at 60 and at 120 steps a second, which rightly gave the same story. L5 now
counts one run a seed.
Through the real game (GAME=1): a calm visit of 4 min had, in order, a missed hunt, the moray asked and staying in, the grouper asking her, her
coming too fast and it fleeing, a second plea, her help, a catch, the cleaners, a bite, a rest. 6 clips. The rushed one: both hid, 0 clips.
22 Dec, round 2, on the newer grey garden (coral islands, watchtower): L1 first said 11 of 33 (33 %). Not the eel: the runs it counted share seeds, so
one answer was counted several times. L1 now counts 24 runs of their own seed. Everything else passed.
Cost: each body looks only at the corals near it (same run to the last digit on 4 seeds), 0.19 ms a step for the pair, from 0.37. Colonies beyond 10 m are
drawn 30 times a second. grey_garden P10: 1.05 to 0.93 ms.
22 Dec, round 3, the ray's table, joined with main: 20 of 20. T1 7 to 9 digs. T2 a small one stays 56 s, 6 to 8 at once. T3 3 to 10 s. T4 the trevally takes
over 2 to 4 times a run; the small ones 0.7 m from the ray without it, 2.0 m with it. T5 8 of 8. T7 pits 3.2 m apart, at most 8.6. T8 4 of 4. L1 36 of 64. L11 0.43 ms
(0.33 to 0.42 in four runs alone) for four animals and eight small fish.
Faults the checks found: an eel 1.75 m in the ground, where a table coral stands on a slope: its underside pushed down as fast as the ground pushed up.
Now a body in too low a gap is eased downhill, where the gap opens. A trevally fleeing up a reef face rose slower than the reef: it now rises as fast as it swims.
grey_garden P10 (limit 1.0 ms), calm visitor, run in turns: main 0.97 and 1.04, this branch 0.97 and 1.07. It sits at its limit with or without the animals.
Not tested: on the Mac, by a person.
