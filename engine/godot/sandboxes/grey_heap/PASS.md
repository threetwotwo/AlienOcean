# Grey heap: pass numbers (written before building, 23 Dec 2026)
Question: is the First Cave another place at night? (Outside critic, round 4: "nothing changes on a second loop ... a night cast in Garden, First Cave and coral trees".)
Story: by day three tawny nurse sharks lie asleep in a heap. At night she finds them by moonlight. The boldest wakes first and bumps the others awake. They swim out low over the floor,
each putting its head into hole after hole, and come home to the same bed. She may follow one. A curious one may come and look at her. If she rushes in, the heap breaks up and is gone.
Prior work: `core/m31_school`, `m35_lives` (swimmer_body, wants), `m08_wary` (reach, trust, nature: one temperament an animal), the day heap of `grey_low_way`. New: `core/m35_lives/heap.gd`.

Real (tawny nurse shark, *Nebrius ferrugineus*): piled up in a favourite cave or crevice by day, hunts the sea floor at night, returns to the same area every day, sucks prey out of holes
(https://www.floridamuseum.ufl.edu/discover-fish/species-profiles/tawny-nurse-shark/); swims slowly just above the floor "poking their heads into depressions and holes", eats mainly
octopus, is placid with divers, up to 3.2 m (https://en.wikipedia.org/wiki/Tawny_nurse_shark).
Ours: that the bold one starts and wakes the rest by touch, the thump others come to, the curious one's visit, a round of a few minutes, all times and distances. Nothing is ever seen caught: a puff of sand.

| # | Number | Why |
|---|---|---|
| H1 | until the first wakes all three lie within 1.7 m of the middle of the heap | one heap, not three sharks |
| H2 | nobody there, 12 seeds: the boldest goes first in 9 or more, the shyest last in 9 or more | who they are shows |
| H3 | from the first to the last to leave: 60 s at most in the middle case, and at least 1.5 times longer when they cannot feel each other | one wakes the next |
| H4 | holes where there was something: 65 % or more of those they put their head in; without a nose they find at most 0.7 times as much | they search, they are not led |
| H5 | after a round each lies in its own place again (0.5 m); 90 % of rounds, within 7 minutes | home is home |
| H6 | she rests in the cave: the curious one comes within 2 m of her in 5 of 6 seeds or more, the shy one never by its own choice within 2 m | a visit, not a crowd |
| H7 | she rushes in: the bed is empty in 8 s, none looks at her and none is back within 60 s (made exact after the first run: after she has then lain still for a minute and a half, the curious one may come) | patience is the skill |
| H8 | she follows one 3.5 m behind at its own pace: in 5 of 6 seeds or more it searches 3 holes or more and flees from her never | the walk can be shared |
| H9 | the same first waking at 30, 60 and 120 steps a second (0.15 s); no jump in speed over 1.2 m/s in 1/30 s | no jitter |
| H10 | in the level: no body in rock (a ball of 0.25 m) more than 1 % of the time | |
| H11 | through the game: calm films three kinds of act or more; rushed at most one | |
| H12 | the level's animals take under 1.0 ms a tick | |
| H13 | in the game the drawn sharks are where their brains are, to 0.1 m | added after story 6: a body once stayed behind |

## Results
23 Dec, round 1 (`GAME=1 tests/run_grey_heap.sh`): 13 of 13. Nobody there: the boldest goes first in 12 of 12, the shyest last in 11. 8 s from the first to the last out; 50 s when they cannot feel each other. A shark
searches 3 or 4 holes a night walk, 91 % of them with something in; without a nose they find a quarter as much. 36 of 36 walks end in the shark's own place. She follows one: 4 holes each time, nobody flees. The level's animals take 0.44 ms a tick.
The light: hour 360.7 is the night of the full moon. Its beam, bent by the water, passes the crack in the roof and falls on the heap (found by casting rays for every quarter hour of a month). The lamp in the record ("cave.pools") stands for what that patch
throws back at the walls; with it switched off the heap is still lit. The clock runs at a third of the other night levels' pace, so the patch stays on the bed for about ten minutes.
Changed on the way: a hole 3 m off the way was passed though they smelled it (now the nose takes them there from 4.6 m); a hole held one animal, so the second shark found nothing (now one or two); they brushed one wall on the way home (now
each side of the way knows its room); they lay like planks over a hollow (at rest the body is soft and lies on what is under it, the last one on the other two).
Not in yet: a night for the coral trees (no grey level of that place), the real shark, what lies in the holes.
