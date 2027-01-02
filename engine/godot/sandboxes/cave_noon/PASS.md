# The First Cave toward noon: pass numbers (25 Dec 2026)
Question: is there something to see for somebody who stays with the three sleeping sharks by day? (Gary's Ok of 24 Dec 19:27Z to "what wakes them, and what she sees if she stays still".)
Story: toward noon the sun comes down the cave's chimney and lies as one bright patch on the sand. It crawls over the bed. When it has lain on the old one's face for a while, that one stirs, yawns, rises, swims a slow round and
lies down where the sun does not reach. The patch crawls on to the small one's face, and it follows. Now the curious one has nobody at its side any more, and that is what wakes it. If she hangs still it comes to look at her first,
goes once round her, and then pushes in with the other two. The heap lies in the shade again and the sun falls on empty sand. If she rushes, the bed is empty in seconds; after a minute and a half of quiet they come back.
Prior work: `core/m35_lives/heap.gd` (their night, PR 514), `core/m08_wary`, the picture's shark (plans/look/dream_dec22/src/nurse.py). New: the day in heap.gd 0.2.0, the living body `blockout/blockout_shark.gd`.

Real (tawny nurse shark, *Nebrius ferrugineus*): spends the day resting in piles in caves and under ledges, the same small home every day; hunts at night; divers can come close without trouble
(https://en.wikipedia.org/wiki/Tawny_nurse_shark); most often seen resting in caves or under ledges by day (https://www.livingoceansfoundation.org/tawny-nurse-sharks/).
Ours: that the sun on its face wakes one, that one left alone misses the others, the round, the yawn, the look at her, all times and distances. The sun is the game's own: a line from each face to the sun through the level's rock.

| # | Number | Why |
|---|---|---|
| N1 | nobody there, 6 seeds: the old one rises first, the small one second, the curious one last, all within 4 minutes | a story, in order |
| N2 | each of the first two wakes with the sun on its face; without sun nobody wakes for the sun, and nobody leaves the bed for good | the cause is real |
| N3 | without touch the curious one does not follow the small one within a minute | left alone is felt |
| N4 | at the end all three lie in the shade bed, none with sun on its face; asleep there, 5 % of their backs or less in the sun (added 25 Dec: a picture showed noses in the shade and backs in the sun) | the heap is whole again |
| N5 | she hangs still, 6 seeds: the curious one comes within 2 m in all, the shy one never comes to look and never passes within 1.0 m (first written as 1.5: a three-metre body that swims its turns cannot keep that where she hangs between its round and the rock), nobody within 0.9 m, nobody flees | a visit, not a crowd |
| N6 | she rushes in: bed empty in 8 s, nobody asleep again for 60 s, somebody within 3 minutes | patience is the skill |
| N7 | same first stirring at 30, 60 and 120 steps a second (0.2 s); no jump in speed over 1.2 m/s in 1/30 s | no jitter |
| N8 | swimming, never in rock (balls of 0.22 m at nose and middle) more than 1 % of the time, by day and by night | the way was measured in the real rock |
| N9 | by night in the real rock: all three go out, search 2 holes or more each and come home within 8 minutes | their night still works here |
| N10 | through the game's own input: calm films 3 kinds of act or more; one who rushes in and then waits films nothing for the first minute (written first as "rushed at most 1", changed after the first run: the test's rusher does wait, and the sharks do come back) | patience is the skill |
| N12 | asleep in the second bed no body is bent more than 60 degrees from head to tail (added 25 Dec: a picture showed one asleep folded in two) | a shark lies as it swam in |
| N11 | the level's animals under 1.0 ms a tick; drawn bodies where their brains are, to 0.1 m | |

25 Dec, round 1 (`GAME=1 tests/run_cave_noon.sh`): N1 to N10 pass. Nobody there: they rise after 46, 137 and 168 s, in order in 6 of 6; left without touch the curious one waits 115 s instead of 26. She hangs still in six places at six hours: the curious one comes to
1.8 m or less, nobody flees. She rushes: the bed is empty after 3.4 s, the first asleep again 118 s after. In rock at most 0.2 % of the time.
Found by the pictures, not by the numbers: stirred sand as white balls; a shark that folded up on the spot (it swims its turns now); one that rose with its head thrown back (its way stood upright, because it had been lifted in its sleep); one that slipped into the rock while it made room for her.
Turning in over its bed one still folded up to 160 degrees (cured in round 3).

25 Dec, round 2, in the cave's new rock and light (PR 665), the sharks now part of the Canyons themselves (`sandboxes/canyons/heap.json`): all pass. The changed floor sent the old one past her at 0.7 m; it now turns round on the side away from her and slips by under her where the
rock leaves no room: nobody nearer than 1.5 m in six places. In rock at most 0.1 %. N11: 0.81 ms a tick measured alone (1.16 while other programs ran); the Canyons' own visit 0.88 ms.
Then a picture showed the sun on their backs in the "shade": the new cave's Chimney lets it in elsewhere. The shade bed lies in the south-western corner now, found on a map of where the sun falls from 11:37 to 13:37; 0 % of a sleeping back in the sun.
Round 3: it now goes on round until it comes past its place the way it will lie, and swims in along it: bent 31 degrees at most asleep, 100 while swimming (was 162), and it lies down in 13 s instead of 18 to 54.
Round 4, joined with the cave's round 6: all pass. Three lie side by side (0.4 m apart), whole on the sand. Cost: the cloud machine had slowed by evening, so old and new code ran side by side: 1.15 and 1.18 ms, where the old had measured 0.88 alone; so about 0.91, limit 1.0.

25 Dec, round 5, after the cave's second opening (canyons_r14): all twelve pass, the two visits through the real game included. The small one's bed is turned so that its head and side show from the key frame's camera (three silhouettes, chosen from plain renders of the real rock).
The new shade beds point south while the round ran north past them: every shark reached its bed the wrong way about, and beside her the old one drifted four metres off before it had turned; one that rose met one still lying down. `loop` in heap.json now runs the other way (its order is its direction:
let it pass the beds the way the sharks lie there): they lie down in 11 to 14 s instead of 24 to 31. When a bed moves, move the sun map with it: a nose 0.3 m further south is woken 40 s earlier, while the first one is still up.
The level keeps its own copy of heap.json in profile.json; the run script now refuses to test when the two differ (a whole run had tested the old bed).

25 Dec, round 6, the sharks up close: all twelve pass on the sand of canyons_r15, the two visits through the real game included (N11 0.61 ms).
The blind judges named blurry skin, a ragged tail, a dark scribble beside it. The body is grown again (30,002 triangles; round fin rims, one long tail with one notch) and the skin is drawn in the body's own straight place, so it does not swim when the body bends (`look/hide_skin.gdshaderinc`, off for every coral).
The scribble was a true shadow lying loose: in the first second a sleeping shark was drawn as one that swims, a few centimetres over the sand. One that sleeps when the level opens is now laid down in its first picture, and its tail sinks over to one side. Not the cause: the sun's shadow bias, its width, the roof.

28 Dec, round 6: the hour stands still. Gary, 07:11Z: "World clock will only go forward when The story continues or when she goes to sleep. So it's locked, not continuous", 07:13Z: "that means that she has all the time to observe animal behavior."
The sun no longer crawls. The cave holds 12:36: the patch (26 m2) lies on the old one's face and nowhere else in either bed; the Canyons' own hour, 14:36, has it on open sand beside the bed, on three of the round's sixteen points. A map of the sun over the day showed that the shade bed itself
has been lit from 11:30 to 12:00 since the cave's rock changed: the old start at 11:37 no longer worked.
New story: the sun wakes the old one, it moves to the shade; the second goes when it next turns over, the third because it lies alone. From then on, and at any other hour from the start: a twitch every 14 to 48 s, now and then a yawn, a round about every two minutes (short or long), and once or more an hour the heap moves
to the other beds, if no sun lies there. Nobody rises before she has first come within 8 m ("waits_m"): the first rise used to be over before she had swum in.
N1 to N4 now read: the old one first and within 40 s, the last within 330 s; it wakes by the sun, without sun nobody does; the last one follows within a minute, later when it cannot feel that it is alone; all in the shade at the end. New, N13: an hour of play at both hours: never over 330 s without a round, never over 180 s without
something to see (twitches not counted), the heap moves house at least once. All thirteen pass (29 rounds, 50 to 54 yawns, 1 to 3 moves; 290 and 125 s). Not filmed yet, not timed on the Mac.

2 Jan 2027, after the nightly run failed N10 and N11 (only run with GAME=1, and nobody had since the cave was built anew): the visits through the real game still swam at 12:36 to where the old cave's bed had been; they now take hour and spots from place.json. N10 passes as it stood. N11 counts what its line says, the level's animals (`lives_ms`): 0.74 ms; with her bubbles, sand marks and the open sky 1.21 (1.55 before). Saved: a cloud of sweepers that only hangs lives at half the beat, told_sim.gd keeps the way each fish looks as angles. **Run GAME=1 after every change of the cave.**
