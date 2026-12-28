# The cleaner at work (28 Dec 2026, ecosystem thread)
Gary's find, 28 Dec 03:41Z: two morays in one hole, a tiny shrimp on their teeth and brow. "We may take some inspiration." Morays wait (03:45Z). First step: a squirrelfish of the calm garden's shade and a cleaner shrimp. Tried in a test copy of the garden first; its place is now `world_dress/calm_garden_cleaner.json` (ledge, guest's place, and the shade's own places), in the garden's record under "dwell".

Prior work: shade.gd (the squirrelfish), shell_animal.gd + cleaner_shrimp.gd (QxF5's), acting.gd "clean" (pose), drawn_skin.gd (the skin one sees). New: a shell animal that rides on a host (carry), the drawn skin of a swimming fish on the CPU (fish/fish_skin.gd), the act (core/m35_lives/clean.gd).

## The act
The shrimp stands on its ledge and calls. One fish, the one that has waited longest, comes, hangs still beside the ledge, opens mouth and covers. The shrimp hops over, walks round its eye from place to place and picks, and hops back. The fish goes home; after a while the next one comes.
She near and calm: it goes on, nearer than a body length and a half it ends in good order (shrimp first). A rush: the fish is gone, the shrimp is back on its ledge and hides.

## What Gary would notice first if it looked fake
1. Feet that slide over the skin or tread air. 2. A shrimp that jumps from place to place, or hops like a machine. 3. A fish that hangs like a model, or one that trembles under the shrimp. 4. The two look at nothing. 5. A shrimp as long as the fish's head. 6. Every guest the same, by the clock.

## Numbers
| | what | pass |
|---|---|---|
| K1 | skin on the CPU against the drawn one (the shader's own steps, one point each at 12 places, 4 moments) | 1.5 mm at most |
| K2 | a standing foot against the skin under it, in the fish's frame | slips 0.5 mm at most, off the skin 1 mm at most |
| K3 | the shrimp's middle, frame to frame, in the fish's frame | 2 mm at most while it walks; in a hop no faster than 0.5 m/s, frightened 1.5 |
| K4 | the guest while it is cleaned | drifts 2 cm at most, slower than 3 cm/s |
| K5 | the shrimp's length | a sixth of the fish's, 5 to 6 cm (life: 5 to 6) |
| K6 | an hour with nobody there | 8 to 60 guests (30 at first; more, so that a passer-by sees it: 28 Dec), every fish at least once, stays from 10 to 60 s, no two alike |
| K7 | calm visitor at 1.6 m | it goes on; at 0.8 m it ends in order: the shrimp is off before the fish moves off |
| K8 | a rush | the fish flees in 0.2 s, the shrimp lets go in the same tick and is on its ledge within 1 s |
| K9 | fish against rock while it is cleaned | nothing of it nearer than 1 cm |
| K10 | cost | under 0.25 ms a tick over the shade alone |
| K12 | its hands, with AO_SHELL_WAYS=1 (fish/SHELL_WAYS.md) | a claw within 2 mm of the place it picks at, 90 of 100 |
| K11 | she sees it from her way | the guest at least 120 px of 1920, nothing before head or ledge |

## State, 28 Dec 08:20Z: in the calm garden (Gary's card, 08:06Z: "Yes, put it in")
K2 to K9, K11 pass (tests/run_grey_cleaner.sh; the guest up to 275 px of 1920). K1 is judged by close pictures only, not measured point by point. K10: near her the fish and the shrimp take about .3 ms on the cloud machine, over the limit; farther off than 11 m the shrimp takes .003 (it works from 9 m on). Not timed on the Mac; AO_CLEANER=0 leaves the shrimp out for a comparison.
The shrimp is the clear one (glass_shrimp, size .8, 5 to 6 cm; Gary's card 05:40Z "Yes, let it clean fish"). A blind critic on the film before this one: story 5, fish 5, shrimp 2 (it melted into the cheek; no answer from the fish; no ending). Since then: its spots and rim are plainer, it leaps in an arc and gathers itself first, the fish's eye follows it and the fish leans in, and each visit ends with the leap home.
