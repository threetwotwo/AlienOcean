# Grey bloom: pass numbers (written before building, 23 Dec 2026)
Question: are the coral trees another place at night, and is there a night worth coming back for? (Outside critic, round 4: "nothing changes on a second loop ... a night cast in Garden, First Cave and coral trees".)
Story: three nights after full moon, late. She rests on the stump. Beads swell on one tree. It lets them go, and they rise pink through the hole in the crowns, in the light of the low moon. The next trees taste it in the
water and follow. Soldierfish come out to eat. Then something very large comes over the crowns, up the stream of eggs: a whale shark, mouth open. When the eggs are gone, so is it. On the night of the full moon none of this happens.
Prior work: `core/m35_lives` (scent, swimmer_body, the stage manager's "sooner"), `m08_wary` (reach, trust, temperament), the shark skin of `blockout_heap.gd`, the soft puffs of `blockout_silt.gdshader`; the place is `grey_trees` (map thread).
No earlier plan for a spawning night was found (ecosystem plan, relationships research, Unreal era digests). New: `core/m35_lives/bloom.gd`.

Real: corals spawn together some days after full moon, and the dark time between sunset and moonrise is what sets it off; moonlight after dusk holds it back (Lin et al. 2021, PNAS, https://ui.adsabs.harvard.edu/abs/2021PNAS..11801985L).
One to six nights after full moon, the bundles drift up, fish eat them, and whale sharks have come (ARC Centre, https://www.coralcoe.org.au/coral-spawning-great-barrier-reef.html). A soft coral tree is either female or male, lets go only in a gentle
current, and holds each egg at the polyp's mouth first (https://en.wikipedia.org/wiki/Dendronephthya_hemprichi; that kind spawns every day, ours does not).
Ours: that one tree sets off the next by taste (a signal in the water has been proposed, not shown), eggs the size of a pea (real ones are under a millimetre or two), every time and distance.

| # | Number | Why |
|---|---|---|
| B1 | on the night of the full moon no tree gives; three nights later 9 of 11 or more do, in 6 of 6 seeds | the moon decides, not a script |
| B2 | she rests on the stump: the first beads swell 20 to 90 s after she comes, and let go 12 s or more later; with nobody there it takes longer in every seed | a rest first, then time to see it coming |
| B3 | all trees that give do so within 180 s of the first in the middle case, and it takes 1.4 times longer or more when they cannot taste each other | one starts the next |
| B4 | the whale shark: within 15 m of the hole never before the first eggs, and after them in 5 of 6 seeds or more within 240 s; without a nose in 2 of 6 at most | it follows the stream |
| B5 | it swims through the eggs 3 times or more, and is gone within 4 minutes of the last egg | it comes for one thing |
| B6 | she waits in the stream calmly: it passes within 4 m, never nearer than 1.2 m from the middle of its body (added after a run in which it swam through her), and does not flee; she rushes at it: out of 20 m within 15 s, and not back for 60 s | patience is the skill |
| B7 | soldierfish: 60 % or more come out to eat, none before the first eggs; when she rushes in 80 % are back in the shade within 10 s | |
| B8 | the same first beads at 30, 60 and 120 steps a second (0.3 s); no jump in the whale shark's speed over 1.2 m/s in 1/30 s | no jitter |
| B9 | the whale shark's body never in rock (balls of 0.7 m); 95 % of the eggs start with free water over them | |
| B10 | through the game: calm films three kinds of act or more; rushed at most one | |
| B11 | the level's animals take under 1.0 ms a tick (cloud machine, quiet) | |
| B12 | in the game the drawn whale shark is where its brain is, to 0.1 m | |
| B13 | (added 23 Dec, new forest) a tree's glow stays 0.3 all through the full moon night; on its own night it passes 0.95 before it lets go and falls under 0.15 after; never faster than 0.12 a second | the forest's light means something |
| B14 | (added 23 Dec) of the trees still closed, the brightest is the next to open or the one after in 80 % of looks | she can read which one goes next, and be there |

Measured 23 Dec 2026: all 12 pass (tests/run_grey_bloom.sh, GAME=1; numbers in the pull request).
Changed on the way, and why: a taste spreads slowly every way between the trees, where the water hardly runs (with the current alone the next tree tasted nothing); the whale shark swims to where the eggs will be, not to where they were;
a big body takes 0.4 s to get up to speed when frightened (`dash` in swimmer_body.gd; small animals keep 0.09 s); hour 432.1 instead of 431.3, because the low second moon showed through the sea as a grey disc (a fault of the picture, handed to the water and light thread).

23 Dec, last run through the real game (GAME=1), at hour 432.1 with the spotted skin: 12 of 12. Resting: first eggs after 27 to 46 s, all trees done in 132 s
(198 s when they cannot taste each other). The giant is there 115 to 154 s after the first eggs, and never without its nose. She waits: it passes at 2.6 to 3.0 m.
She rushes: 20 m off in 13 to 14 s, back after 90 to 94 s. 0.19 ms a tick for the bloom, 0.38 ms for all the level's animals (cloud machine).
Not tested: on the Mac, by a person.

## Moved to the new forest (23 Dec 2026, written before the runs)
Prior work: the same core and drawing; the forest is `sandboxes/coral_trees` (map thread, PR 528), its glow `CoralForest.mood`. The place changes, the numbers above stay. The egg trees are the four giants and seven grown trees round the clearing;
the eggs sit at the growing tips that glow. The crowns' tops are at 5.5 m under the surface (they were at 9), so the whale shark passes low over them.
Measured 23 Dec in the new forest: 14 of 14 (GAME=1). First beads after 26 to 43 s, all trees done in 109 s (202 s when they cannot taste each other). The giant is over the clearing 112 to 231 s after the first eggs in 5 of 6 nights, in the sixth it stays west of it.
She waits in the stream: it passes at 2.5 to 2.6 m. The glow never moves faster than 0.03 a second, and the brightest closed tree is one of the next two in 93 % of 314 looks. 0.17 ms a tick for the bloom, 0.45 ms for all the level's animals.
Changed for the new place, and why: the egg trees lie up the current of the clearing and the Fallen One gives milk (with eggs in the far west the giant ate there and never came in); an egg lasts 160 s instead of 120, since the crowns are wider; she waits 2.6 m over the crowns' tops, 1 m over the old height.
After the forest's second round (finer tips, corals at the feet, PR 539) B4 fell to 4 of 6: the giant ate its way down the stream and stayed west. It now feeds into the current: 6 of 6, and 8 of 8 on nights it was not tuned on (102 to 239 s). 14 of 14 again; 0.24 ms the bloom, 0.61 ms all animals.
Not tested: on the Mac, by a person.

## The young tree (23 Dec 2026, written before building)
The story's end, found days later: one egg settled. In the lit sand beside the stump stands a pink shoot, a hand high, and it is taller at every visit; one day a small fish lives in it. Only if she has seen the eggs go. Prior work: `CoralForest.sapling` (map thread, PR 539), the save of `blockout_days.gd`, the damselfish of `blockout_colony.gd`. New: `core/m37_days/young.gd`, `blockout/blockout_young.gd`.
Real: a coral larva settles near light and near its own kind, and humbug damselfish live their whole life at one small coral. Ours: how fast it grows (a real one takes years), and that there is one.

| # | Number | Why |
|---|---|---|
| Y1 | nothing stands there before; nor after a full moon night, nor after a night on which she was near for under 10 s | it is hers |
| Y2 | the next visit 0.15 m, then taller each time by 1.2 to 1.5 times, 1.2 m at the eighth, never more; a visit under a minute does not count | seen to grow, not to be hurried |
| Y3 | its foot on the sand to 5 cm and nothing over it for 0.3 m round (added after a picture: it stood inside the stump's flare, a hand-high one could not be seen), 1.5 m or more from where she rests, 2 m of free water all round and over it | in the light, not in her way |
| Y4 | through the game: with the camera up she films it, by its name | |
| Y5 | from 0.45 m by day one small fish lives in it, two or three when it is grown; by night none | the wood renews its residents too |
| Y6 | it is there again after a restart; a broken or missing file only means a fresh start | |

Measured 23 Dec: Y1 to Y6 pass (tests/test_young_tree.gd, part of tests/run_grey_bloom.sh); 0.15, 0.20, 0.27, 0.37, 0.49, 0.66, 0.89, 1.20 m over eight visits. In the game a visitor who rests saw the eggs go, one who tore through did not.
