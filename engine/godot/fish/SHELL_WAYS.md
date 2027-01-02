# How crabs and shrimps move (28 Dec 2026)

Gary, 28 Dec: "Crustaceans need their own motion. Start a thread, use stand ins. Match fish motion/personality"; "Eye stalks. Emote. Cleaning. Swimming."; "Feeding"; on motion from the web: "Or mix them both"; for Atlas: "never completely still".

Prior work: the fish method (`GAIT.md`: one record a species, a test that names each by movement alone) is ported. `shell_animal.gd` keeps the feet; its bodies' own `_act` scripts stay for the switch-off.

## Parts
- `shell_ways.json`: a record a kind. `acts` = second by second, `says` = answers to her, a rival, food, a fright, `body` = carriage. `bodies` = which bones are arm, hand and mouth limb.
- `shell_mind.gd`: picks acts, walks, swims, tail-flips. `shell_ways.gd`: what limbs do. `shell_limb.gd`: a limb reaches for a PLACE, so new bodies need no new movement.
- Use: `body.move_as("boxer_crab", seed)`, `var mind := ShellMind.new(body, seed)`, `mind.start(at, look)`, then `mind.step(dt); mind.pose(dt)`. Set `mind.her`, `her_v`, `rival`, `food`, `floor_at`, `up_at`. Off everywhere: `AO_SHELL_WAYS=0`. In the levels (`blockout_shells.gd`, `blockout_duo.gd`, `blockout_cleaner.gd`): only with `AO_SHELL_WAYS=1` until Gary has said yes (`ShellWays.in_levels`).
- On a host that swims: hands look for their ground where the feet do (`body.ground`), `ShellAnimal.carry` takes the places along. `K12` of `tests/test_cleaner.gd`: a claw within 2 mm of the place it picks at in 90 of 100 (1.7).
- Hands miss when a doing reads where the body is before all doings of that tick are added up: `_here()` gives it as last drawn. It kneels as far as its hands need.

- Films in colour: `tools/shell_in_lagoon.gd` with `"ways": true` or `"today": true`; the cleaner on its fish: `tools/blockout/cleaner_shot.gd` (AIM=guest).

## Several close to her
From two within 1.8 m of her they take turns with the whole of it (`blockout_shells.gd`, `ShellAnimal.pose(..., light)`): of two, the nearer every second tick, the other every fourth; of three or more, each every fourth. In the ticks between (`ShellWays.between`) the tail's wave, hands at work and the legs under the hips move on, and body and tail go on as they went (`_go`, `_lean`, `_curls`): without that a swaying body moved in steps, 0.62 mm of change a tick against 0.10. Skipping the legs there made the feet tremble. Three anemone shrimps: 1.25 ms a tick without turns, .34 with (limit .40). The red cleaner and the mother together: .45 (test P5 does not stand beside that pair; the harlequin pair's limit is .6).
`folds` in a `body` record = how far its eyes lie down in fright (0 where the face has no room).

## A mother (`cleaner_shrimp_eggs`)
`"like": "cleaner_shrimp"` in a record = another kind's, but for what it says itself. A body in a folder of its own ("cleaner_shrimp/eggs/") takes the record KIND_FOLDER if there is one (`ShellAnimal.move_as`). `brood` = swimming legs in slow deep waves, the egg pieces (bones eggsa..) with them, tail carried high, lifted and let down every fourth beat; `tend` = one second claw after the other along the underside of her eggs as they are drawn, then to the mouth. She has no `brush` (it cut into the eggs), crouches half as deep, and looks to her eggs first after a fright. W7: 4 of 320 looks (her mate's moves on her body: 12 of 326).

## Pass numbers (`tests/test_shell_ways.gd`)
Named by movement alone in one body, 95 of 100, none under 90 (28 Dec 71 of 72; 2 Jan, seven kinds with the anemone shrimp, 84 of 84; all six given one record: 6 of 72). Hands within 0.15 units of their place in 90 of 100 ticks. No joint over 30 units/s or 35 degrees in 1/60 s outside a tail flip. Standing feet slip under 0.05 mm. Never still: body, a hand and a feeler each move in every half second. Under 0.5 ms a tick (cloud: 0.2 to 0.3).
The naming rule was changed once: the first (nearest neighbours) had a fault in its loop and got 37 of 72; the present one weighs each number by how well it tells kinds apart, on clips it has not learned from.

Blind judges on still frames 1/12 s apart, one body: 3 of 6, 1 of 6, then 4 of 6 (boxer and harlequin mixed up). New against today, own bodies: better in 5, 4, then 6 of 6. A last pass came after that and was not judged. Scores of the new ones stayed at 37 to 62 of 100.

## Parts that keep clear of each other (W7)
Gary, 28 Dec, on the first films: "Careful of clipping of body parts especially harlequin. But looks good". Measured on the drawn skin: an edge of one part through a face of another, minus what touches at rest. Pass: over 2 mm in at most 2 looks of 100, never over 6 mm.
Before, the harlequin cut in 320 looks of 320, 11 mm deep; now in 5 of 320, 2.4 mm. Cause: every limb went to its place alone and knew nothing of the others. `_apart()` in `shell_ways.gd` lets them feel each other: hind knees swing out from the belly while the foot stays (`splay`), great claws go ahead of the legs and off the middle, small hands go over the claws, each on its own side. Tails and hanging claws feel the ground too: before, the cleaner shrimp's tail fan went 14 mm into it in 102 looks of 326. A picking claw closes when it has arrived, not by the clock (K12: .5 mm from the skin of a real fish in 90 of 100). `linger` in a record is how long a claw stays out of the way.

## What Gary would notice first
A frozen pose; a turn without steps; hands that miss the mouth; a tail flip that floats; two kinds that answer a fright alike; eyes that do not look.

## Sources
| What | Number | From |
|---|---|---|
| Swimming limbs | each 0.17 of a beat behind the one behind it, about 65 degrees | own analysis of Oliveira Santos, Tack, Herrera-Amaya, Gunnarson, Wilhelmus, Zenodo 22907721, CC BY 4.0 (credit needed) |
| Boxer crab twitch | under 1 s, series of 4.0 at 0.6 a second; slow wide wave | Lybia ethogram, J. Shellfish Research 24 (3) |
| Cleaner's call | white forelegs rocked fast, feelers lashing | PMC6769148; Urocaridella's rocking dance: Eurekalert 584602 |
| Porcelain crab's nets | about 1 beat a second in still water, by turns | Trager and Genin |
| Combing a feeler | drawn through the mouth limbs in under a second, three times at most | Bauer 1977 |
| Harlequin | pulls tissue from a sea star with small claws | Micronesica 1973 |
| Eyes | held still while the body moves, then jump on | PMC6532708 |
| Mother and eggs | fans with the swimming legs, more as the eggs ripen, day and night; most likely cleans them with the second legs | Lysmata boggessi, doi.org/10.1007/s00227-019-3579-0 (abstract). Fans and flaps the whole tail: spiny lobster, doi.org/10.1186/s40850-016-0006-6. How fast (1.1 a second) is an ESTIMATE |
| Tail flip | 0.4 to 1.1 m/s | Crangon studies |
| Anemone shrimp | tail arched up over the back and swung as a sign, also as it walks; darts 10 to 15 cm; grazes slime; 1 to 2, up to 11 to 18 on one anemone; a frightened one flips its tail to get home | animaldiversity.org Thor_amboinensis; tfhmagazine.com, Thor amboinensis. How often it swings (0.95 a second) is an ESTIMATE |
Everything else is an ESTIMATE. An animator's cleaner shrimp ("Mysis Shrimp (V1)", ucdavisterc, CC BY 4.0) was only compared with, not used.

## Rough
Crab eye stalks need a second joint. In one body the boxer and harlequin are confused by eye. Not timed on the Mac.
