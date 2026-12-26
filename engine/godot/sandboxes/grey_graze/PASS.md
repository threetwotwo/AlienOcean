# The grazers: pass numbers (written before building, 25 Dec 2026)
Question: does a small school of convict surgeonfish read as fish that live off this rock? For the lagoon first, then the calm garden.
**What happens.** Some twenty striped fish come down on a sunlit stone, tip their heads down and pick at it, a few quick bites here, a few there. Now and then one lifts its head and looks round. When the stone is picked over a few set off, the others see them go and follow, and all come down on the next one. She may hang among them if she is calm: they
make room and graze on around her. If she rushes in they are off to another stone.
Prior work: `core/m35_lives/table.gd` (wrasses that come to a digging ray), `meeting.gd`, `swimmer_body.gd`, `core/m08_wary`, `blockout/family_sim.gd` (a mind that moves the game's own fish). M31's schools swim round a home; none of them eats. New: `core/m35_lives/graze.gd`.
Real: shoals of this very species (Palmyra, Mo'orea) cover about 9.5 m a minute and graze for about 0.6 of the time (Guerra et al. 2023, Ecology and Evolution); 25 to 500 fish. A group moves on once enough of it is seen to go (quorum responses, Ward et al. 2008). Ours: bites a visit, the food a stone holds and how fast it comes back, all distances to her.

| # | Number | Why |
|---|---|---|
| G1 | nobody there, 6 minutes: 0.45 to 0.75 of all fish-seconds spent grazing (on the way to the next bite counts); the group covers 5 to 15 m a minute | the real shoals |
| G2 | at every bite the mouth is within 1.5 cm of the stone and the nose points 30 degrees or more below the stone's face; no body's middle nearer than 3 cm to it | heads down, not hovering, not inside the rock |
| G3 | they visit 4 or more stones in 6 minutes; from the third to leave to the last under 12 s (first written: from the first; but one or two may set off and come back when nobody follows); on a stone 0.8 of them within its radius and a metre | they move on together, and not as one block |
| G4 | two fish nearer than 0.45 of a body for less than 1 % of the time; a fish has another nearer than 0.7 of a body, so that two read as one, for less than 1.8 % of its time (added 26 Dec); first and last bite on arrival spread over 1 s or more | no clump, no parade |
| G5 | she comes calmly, hangs still beside their stone and swims calmly after them when they move on, 2 minutes: on average 10 or more of them within 3 m of her, none nearer than 0.35 m to her eye, nobody frightened (first written as: she hangs over one stone for 60 s; but a stone feeds them for about 40 s, as the real pace asks) | she can be among them |
| G6 | she rushes in (3.5 m/s): all within 2.5 m of her are off inside 0.5 s, none touched, heads up; grazing again inside 30 s, somewhere else or once she is gone | rushing costs something |
| G7 | dark (night 1): no bite, they hang close over the stone; bites again in the morning | it sleeps in the reef at night |
| G8 | the same at 30, 60 and 120 steps a second (share of grazing within 0.1); outside a fright no change of speed over 0.35 m/s in 1/30 s | no jitter |
| G9 | 20 of them, a tick of the game (cloud machine): under 0.25 ms near her, under 0.15 ms far; aim 0.15 and 0.10 (was 0.5 before 0.2.0) | |
| G10 | in the real lagoon and the calm garden, a minute: they graze, a fish's middle in rock in under 1 % of looks, under 0.4 ms a tick (was 0.5), their places within 3 cm of the ground the game stands on | the world is not the test's |

25 Dec, 0.2.0 (they think in turns): G1 to G4 are measured twice as seen from near and once as from far, where they turn less often and do not nod; G2 holds for near, far only that no body is in the stone. G3 counts no fish that set off, found nobody with it and came back: those had been counted as the start of a move.

26 Dec, in the calm garden itself (its new layout, PR 714): 14 of them on two low stones on her right, a few strokes after her start and 6 to 9 m from her way (levels -16, -43 and -21, -44; two more ledges beside them), so she meets life before the garden. Chosen by what her way really sees: the bare tops of the hill behind her start (-24.5, -26) lie high or on its far side, at most a third of a ledge shows, and only from 11 m.
Where they pick is baked by `tools/blockout/graze_place.gd` into `world_dress/calm_garden_graze.json`: most corals of the garden stop no ray, so the plug's own search would have let them pick on corals. Bake again when the garden's stones or corals move. The garden's own check: G1 to G10 pass, its work a tick 0.35 ms without them, 0.45 with them (same machine, limit 0.60). This sandbox is now the garden with her start beside them.

26 Dec, 0.3.0: in the garden's picture two fish read as one butterfly. Measured: a fish had another within a body's length for 10 % of its time, within 0.7 for 2 to 3 %. It kept the mouths a length apart, not the bodies that hang behind them, and swam to its next bite through the middle of its neighbours. It now picks a bite where its body has room (`ROOM`) and the way there is free, and keeps clear more firmly while it moves, never downward: 5 to 6 % and about 1 %. The new part of G4 fails on 0.2.0 and passes on 0.3.0.
