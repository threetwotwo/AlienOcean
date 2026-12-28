# How crabs and shrimps move (28 Dec 2026)

Gary, 28 Dec: "Crustaceans need their own motion. Start a thread, use stand ins. Match fish motion/personality"; "Eye stalks. Emote. Cleaning. Swimming."; "Feeding"; on motion from the web: "Or mix them both"; for Atlas: "never completely still".

Prior work: the fish method (`GAIT.md`: one record a species, a test that names each by movement alone) is ported. `shell_animal.gd` keeps the feet; its bodies' own `_act` scripts stay for the switch-off.

## Parts
- `shell_ways.json`: a record a kind. `acts` = second by second, `says` = answers to her, a rival, food, a fright, `body` = carriage. `bodies` = which bones are arm, hand and mouth limb.
- `shell_mind.gd`: picks acts, walks, swims, tail-flips. `shell_ways.gd`: what limbs do. `shell_limb.gd`: a limb reaches for a PLACE, so new bodies need no new movement.
- Use: `body.move_as("boxer_crab", seed)`, `var mind := ShellMind.new(body, seed)`, `mind.start(at, look)`, then `mind.step(dt); mind.pose(dt)`. Set `mind.her`, `her_v`, `rival`, `food`, `floor_at`, `up_at`. Hands on a fish: `ways.food_at`. Off: `AO_SHELL_WAYS=0`.

## Pass numbers (`tests/test_shell_ways.gd`)
Named by movement alone in one body, 95 of 100, none under 90 (now 71 of 72; all six given one record: 6 of 72). Hands within 0.15 units of their place in 90 of 100 ticks. No joint over 30 units/s or 35 degrees in 1/60 s outside a tail flip. Standing feet slip under 0.05 mm. Never still: body, a hand and a feeler each move in every half second. Under 0.5 ms a tick (cloud: 0.2 to 0.3).
The naming rule was changed once: the first (nearest neighbours) had a fault in its loop and got 37 of 72; the present one weighs each number by how well it tells kinds apart, on clips it has not learned from.

Blind judges on still frames 1/12 s apart, one body: 3 of 6, 1 of 6, then 4 of 6 (boxer and harlequin mixed up). New against today, own bodies: better in 5, 4, then 6 of 6. A last pass came after that and was not judged. Scores of the new ones stayed at 37 to 62 of 100.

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
| Tail flip | 0.4 to 1.1 m/s | Crangon studies |
Everything else is an ESTIMATE. An animator's cleaner shrimp ("Mysis Shrimp (V1)", ucdavisterc, CC BY 4.0) was only compared with, not used.

## Rough
Crab eye stalks need a second joint. Hands do not clean a real fish yet. In one body the boxer and harlequin are confused by eye. Not seen in coats, in the lagoon or on the Mac.
