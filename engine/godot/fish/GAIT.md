# How each fish moves: pass numbers, what would look fake, sources

Gary, 28 Dec 2026: "Fish should be able to be identified by its movement alone, each should carry its own motion fingerprint. Right now all the clips you've shown me carry the same movement."

One record per species, `core/m31_school/gaits.json`, read by two layers:

| layer | file | what it does |
|---|---|---|
| journey | `core/m31_school/journey.gd` (engine free, in the school's step) | what the animal does second by second: runs, glides, hovers, hops, sits, backs up, tips down |
| gait | `fish/gait.gd` (drawing side) | which fins carry it (tail, side fins as oars or as wings, a wave along back and belly fins), how it turns, leans and bends, and what each stroke does to the body |

Need decides the work, not a clock: need = the push that drag and the gain of speed ask for, shared out between the fins. So a fish works when it speeds up and lies still in a glide.
A fish that a story moves (`thinks` is not the school) keeps the story's path, pitch and lean; it only gets its species' fins, tail and turning.
Off: `AO_GAIT=0` (exactly as before 28 Dec). A species without a record moves as before.

**Where to try a change:** the calm lagoon as a test level, itself untouched: `AO_FIT=0 STAGE=key R=13 REEF=1 CLIP=8 SCHOOLS="species:count@x,y,height~roam;..." FRAMES=dir FPS=15` with `tools/stage.gd` (AO_FIT=0 = one program for all fish: with a fitted one for each, nine species need more than 15 GB); one fish in a bare tank, in its own coat or in grey: `tools/fish_gaits.gd`.

**A new species** needs its record in gaits.json, each number with a source below or the word ESTIMATE, and `tests/test_gaits.gd` must still name every species.

## Pass numbers

| id | what | pass |
|---|---|---|
| F1 | all species on ONE grey body: a 12 s clip is named from movement alone | 95 % or more of all clips (17 species, 10 clips each) |
| F2 | every two species differ, in every clip, in things an eye can see | 2 or more |
| F3 | nobody gains speed with all its fins at rest | 0 frames |
| F4 | no jump in what is drawn | 60 BL/s2 at most (ESTIMATE) |
| box | a fish in a hard shell (`box` in its record; `tools/fish_box_check.gd`): tail beating and steering as far as it goes, mouth open | no point of the shell, its horns or the fins on it moved by 0.002 BL; planted: the same fish without its box bends |
| spin | the boxfish turns on the spot | 80 to 250 degrees, on average 76 to 147 degrees a second, 107 to 218 at its fastest (Walker 2000, a fish of 12 cm; ours is 3 cm and may be a little quicker) |
| nose | how far its strokes swing a boxfish's nose | 0.7 to 3.8 % of its length (Hove 2001) |
| F5 | who sits, sits on its belly, neither over the floor nor in it | 0.05 BL |
| F6 | who backs up slows down before it stops (until 2 Jan 2027 it stood dead within one picture: 58) | 25 BL/s2 |
| blind | a fresh eye that never saw the code names species from anonymous grey films | 13 of 15 or more. As it was before 28 Dec: 3 of 12. This way: 9 of 12, then 11 of 15, then (new films, new judge) 15 of 15. With the boxfish and the cowfish, among the eight that move most alike: 8 of 8, and again 8 of 8 (new films, new judge) |
| cost | main thread, 420 fish, against AO_GAIT=0 | aim: 0.5 ms more at most with all in sight (speed thread). Cloud, one core, 1920 x 1080: 0.8 ms more with all 420 in sight, 0.5 with 150 in sight and close, 0.6 less with none in sight. Not measured on the Mac |
| rest | every older fish test | as green as before |

**Near and far:** fish whose face is drawn, and of the rest the 60 largest on screen (FINE_MOST in school_node.gd), move all their fins and are swung by them; the others keep their own tail, turns and ways (`far()`).
**Speed:** from 3 body lengths a second a fish lays its back, belly and tail fins back, fully from 6 (ESTIMATE; FOLD_SPRINT in head_motion.gd), and raises them as it slows or turns.
**Eyes:** a fish's strokes swing its head; its eyes hold the view against that as they do in a turn (`_swung` in school_node.gd).

`--fault` gives the wrasse the surgeonfish's record: F1 and F2 must fail.

## A fish in a hard shell

The plates of a boxfish or a cowfish are grown into one shell from the lips to the stalk of the tail. Its record says so: `"box": {"ends": where the shell ends (0 snout .. 1 tail root), "flick": half the angle its tail beats through,
"rudder": [degrees for each degree a second it turns, most]}`. Then the swim is no wave but the stalk and the tail turning on the shell's rear edge; a turn bends nothing but that joint; nothing swells, the skull does not lift
off the neck and the gill cover opens only a crack. What is shell and what is stalk is told by how far a point lies off the stalk's own line, so the horns of a cowfish, which reach back past the stalk, stay with the shell.
It works on any export; a species needs only the word. The back and belly fins beat as paddles to the same side at the same time (`rays`, `waves` under 1), and `back` says from what speed the back fin joins in and how much it does before that.

A box cannot show life by bending, so it shows it in other ways (two blind judges, 28 Dec: "a turntable", "an ornament", "a wind-up toy with a hinged tail"). The words for them, free for any species:

| word | what | boxfish | cowfish |
|---|---|---|---|
| `box.turns` | how much of a turn comes in surges, one a stroke; how long the nose runs on past where it stops (s). The outer side fin pulls harder, the inner one backs water | 0.7, 0.06 | 0.35, 0.07 |
| `box.recoil` | a whole beat of the tail swings the shell this far the other way (deg) | 5 | 6 |
| `drift` | [deg, body lengths, a second]: its nose wanders, it leans, it rises and sinks while it hangs; it trims with its tail | 1.6, 0.016, 0.55 | 5, 0.05, 0.34 |
| `tail.burst` | from how hard a push on it is the tail that gives it, however slowly it still goes; the other fins lie down | | 1.95 to 2.15 |
| `side.apart`, `side.soft` | how far left and right come out of step; how soft the blade is | 0.05, 1.4 | 0.09, 1.8 |
| `goes.snap` | below 1: at full rate from the start of a turn to its end | 0.35 | |
| `goes.keeps` | how much of the current it swims off: it lives round one spot | 0.9 | 0.8 |

All of them ESTIMATES, but for the surge of a turn (Walker 2000 describes the side fins working against each other) and how far the nose swings with the strokes (Hove 2001).
**At its food every fish stays over it**, whatever the current: 5 cm a second is nothing to a trevally and two lengths a second to a boxfish of 3 cm.

## What the boxfish taught the others (2 Jan 2027; Gary 1 Jan: "How about other fish")
Everything a record leaves out comes from `fish/gait.gd`; all sizes are ESTIMATES but for those with a source.

| what | where | how much |
|---|---|---|
| a fish that hangs wanders a little: nose, lean, height | `drift` in 13 more records | 1 to 2.6 degrees, 0.008 to 0.022 BL; its pace 0.95 / root of the length in cm, as the boxfish and the cowfish |
| it rows itself round a turn: the outer side fin pulls harder, the inner one backs water (both together) or hardly works (in turn) | `side()`, every rower | +15 %, -35 % or -60 %, whole at 0.6 of its sharpest turn (Walker 2000 describes it for a boxfish) |
| its two side fins never mirror each other | `apart` | 0.04 of a stroke, 0.08 for who rows in turn |
| a quick pull, then a wait | `side.pause`: sergeant major 0.4, butterflyfish 0.25 of each stroke once it swims | surfperch: the pulling share falls from 0.78 to 0.45 of a stroke ([Drucker and Jensen 1996](https://cob.silverchair.com/jeb/article-pdf/199/10/2235/3391476/jexbio_199_10_2235.pdf)) |
| side fins beat faster the faster it swims | `side.hz`: snapper, squirrelfish, batfish, foxface had one pace at any speed | bluegill of 18 cm: 1.2 a second at 0.3 lengths a second, 2.1 at 1.0 ([Gibb 1994](https://sites.harvard.edu/glauder/files/2022/03/Gibb.et_.alPect.fin1994.pdf)); a smaller fish beats faster, by about length^-0.35 ([Drucker and Jensen, second paper](https://cob.silverchair.com/jeb/article-pdf/199/10/2243/3391875/jexbio_199_10_2243.pdf)) |
| clownfish 2.6 to 4.2, surgeonfish 1.8 to 3.8, Moorish idol 1.7 to 3.0 a second | `side.hz` | ESTIMATE, inside what those two fish give for their size; no count for the species themselves |
| soft back and belly fins ripple while it hangs | `rays`: clownfish, sergeant major, batfish, butterflyfish, foxface | 9 to 12 degrees, ESTIMATE |
| a tug at the rock bends its rear | `fish/eats.gd tug()` | 1.3 / BL for each rad of the shake, ESTIMATE |
| out of backing it brakes | `core/m31_school/school_sim.gd HALT` | 0.1 s, ESTIMATE. Cause of the dead stop: the line that keeps a fish above its slowest speed lifted it there at once |

## What Gary would notice first

1. A fish slides forward while nothing on it works. 2. Beats like a metronome. 3. A whole school starts and stops as one where the animal does not. 4. A snap from one act to the next.
5. It pecks at empty water. 6. A fin goes through the body. 7. The fin wave runs the wrong way for the way it swims. 8. A sitting fish floats, or sinks into the rock. 9. The bob of a stroke looks like a shaking camera.
10. It turns like a toy on a stand, without its body bending; or a stiff fish bends like an eel. 11. A side fin torn, jagged or pinched at its foot. 12. A pose held to the frame for seconds: nothing alive is that still.
13. A boxfish whose body gives, in a turn, a tail beat or a bite. 14. Its spread tail wagging as it putters: a living one keeps it furled. 15. A cowfish's horns that swing with its tail. 16. Sand that flies before the jet can have reached it. 17. A box that glides like a toy on a string while its fins whirr. 18. Eyes painted on. 19. A peck held for seconds. 20. A small fish that slides over the ground with the current.

## What real ones do, and where it is written

| species | moves by | source |
|---|---|---|
| all reef families here | share of swimming on side fins: *Thalassoma* 100 %, *Amphiprion* 100, *Abudefduf* 98, *Acanthurus* 99, *Zanclus* 100; *Lutjanus* about 93 % body and tail; *Chaetodon* 4 % side fins, 90 % side fins and tail together, 6 % tail; *Siganus* 91 % tail | Fulton 2007, [Coral Reefs](https://link.springer.com/content/pdf/10.1007/s00338-007-0195-0.pdf) |
| moon wrasse | wings up and down, both together, 2.9 beats a second at 22 cm/s to 4.2 at 59, through 125 to 173 degrees, the body heaves with each | bird wrasse, a close relative: Walker and Westneat [1997](https://cob.silverchair.com/jeb/article-pdf/200/11/1549/3405067/jexbio_200_11_1549.pdf), [2002](https://cob.silverchair.com/jeb/article-pdf/205/2/177/1241470/177.pdf) |
| Picasso triggerfish | soft back fin and belly fin at one rate; tail now and then from 1.5 BL/s, always above 3.5; side fins only below 1 BL/s | Korsmeyer 2002, [J Exp Biol](https://cob.silverchair.com/jeb/article-pdf/205/9/1253/1243803/1253.pdf). How many waves stand on the fin: ESTIMATE |
| hawkfish | sits, no swim bladder; in a hop side fins and tail in step, about 3.7 a second, 75 degrees | *Cirrhitichthys*, a relative: [PMC9617210](https://pmc.ncbi.nlm.nih.gov/articles/PMC9617210). Length of a sit: ESTIMATE |
| flashlight fish | zigzag, turns of 42 degrees on average at 18 to 27 cm/s | [PMC11234731](https://pmc.ncbi.nlm.nih.gov/articles/PMC11234731/). Ours turns 55 to 95: pushed, so that it reads |
| clownfish | 98.6 % of its time inside its anemone; side fins when slow, tail when faster | Mercader 2025, [Curr Biol](https://orbi.uliege.be/bitstream/2268/334708/1/Mercader%20et%20al%202025%20(Curr%20Biol).pdf). Rows in turn, waddle: Pixar's own study for Nemo, [CGW 2003](https://www.cgw.com/Publications/CGW/2003/Volume-26-Issue-5-May-2003-/Cover-Story-Depth-Perception.aspx). Beat rate: ESTIMATE |
| surgeonfish | flaps ("blue tangs flap", the same study); tips down to graze | rates scaled from the wrasse: ESTIMATE |
| damsel, sergeant major | rows both side fins together, 0.35 to 0.40 of a length a stroke | surfperch: Drucker and Jensen [1996](https://cob.silverchair.com/jeb/article-pdf/199/10/2235/3391476/jexbio_199_10_2235.pdf). Dash and stop: ESTIMATE |
| butterflyfish, foxface | which fins: the first row of this table | rates, how far it turns, how long it stands with its spines up: ESTIMATE |
| yellow boxfish | side fins and belly fin alone up to about 1 length a second, then the back fin too, in step with the belly fin, 4 to 5 beats a second at speed; the tail furled except for a few quick beats above 5 lengths a second; spins on the spot; the tail lies over as a rudder, up to a right angle, shut in a turn and open to hold a course | spotted boxfish, 10 to 15 cm: Hove 2001, [J Exp Biol](https://cob.silverchair.com/jeb/article-pdf/3143878/jexbio_204_8_1459.pdf); Walker 2000, [J Exp Biol](https://cob.silverchair.com/jeb/article/203/22/3391/8566/Does-a-rigid-body-limit-maneuverability); the yellow boxfish itself: Boute 2020, [paper](https://edepot.wur.nl/520703). A 3 cm fish beats faster: its side fins 9 to 12 a second here (Gary, 30 Dec, "I inteded to refer to its pectorals"; about twice the 12 cm fish's rate, as the square root of the length asks, and no more, for a screen of 30 pictures a second shows a faster fin as flicker), its back and belly fins 4 to 7: ESTIMATES. What it does second by second (buzz, stop, spin, straight up and down): ESTIMATE from life on film |
| longhorn cowfish | slow, seems to hang in the water, blows jets into the sand and eats what lies bare | [Wikipedia](https://en.wikipedia.org/wiki/Longhorn_cowfish). No beat rates found for it (Blake 1977 has them, behind a paywall): which fins as the boxfish, side fins 4 to 6 beats a second (twice as fast since 1 Jan, Gary), back and belly fins 2 to 3, how often it kicks with its tail: ESTIMATE |
| Moorish idol, trevally, snapper, squirrelfish, glassy sweeper, longfin batfish | no measured numbers found | ESTIMATE from life on film |
