# Bubbles: what they must pass (bubble thread, 27 Dec 2026)

What Gary would notice first if it looked fake:
1. Bubbles that are flat white lozenges or perfect marbles. A big one is a round, wobbling cap with a bright crown; a small one is a bead with one light.
2. A string of pearls: one size, even gaps. Air leaves in gulps, a big one first, small ones after it.
3. Breath that comes through closed glass.
4. A dive that leaves a few dots. It drags down a white cloud, white on top, blue at its thin edge, gone in two seconds.
5. Bubbles that reach the surface and leave nothing on it.
6. A jet as white smoke, a white stripe or a glass tube. A real thruster throws clear water; what shows is loose bubbles that stream back, hang and rise.
7. Too much of it. Her breath is calm (Gary, 28 Nov: the lush one looked too big in the game).

| Check | Number | Where |
|---|---|---|
| Rise by size | 1 mm .168 m/s, 10 mm .317 m/s | B1 |
| No hop, no jerk at 30 to 144 pictures a second | under 80 m/s2 between pictures | B2 |
| Her breath: 15 to 80 bubbles, by both ears, none through the glass | astray under 2 % | B3 |
| Rings where they open | 3 or more in 5 breaths | B3 |
| A roof stops them | 90 % and more | B5 |
| A dive: 25 to 110 bubbles, going down first | 70 % and more | B6 |
| Cost in the game's step | under .25 ms | B9 |
| Values handed from corner to pixel | 9 of its own (an Apple chip takes 15 beside Godot's 16) | tests/test_shader_slots.gd |
| The ship on its way: clear water | 3 to 110 births a second | tests/test_craft_air.gd A1 |
| The ship on the boost: air | twice the cruise and more, under 1,500 of the 2,048 places | A2 |
| Its tanks empty once as it starts down | over 60 bubbles, none two seconds later | A3 |
| Ship and Atlas at rest | none | A4 |

Atlas and the ship (adapters/godot/craft_air.gd): what Gary would notice first
1. A white tail behind Atlas all day long: he is always beside her. He shows air only when he hurries, and a cough as he starts; else his water is clear.
2. Bubbles inside the ship's glass ball. The water parts round it and takes them along.
3. Air that leaves where there is no duct, or straight back when the engine is tipped.
4. A ship that sinks like a stone in an empty sea: its tanks let their air go first, two plumes that climb past the ball.
5. The same trail whatever it does: rest, on its way, boost and dive must be told apart with the sound off.

Seen by eye, in this order: tools/bubble_lab.gd (their look, a minute), tools/bubble_girl.gd (her breath, a minute), the calm garden through the player's camera (tools/girl_garden_film.gd).

tools/bubble_girl.gd JET=1: the jets from the side (CAM=q) and as the player sees them (CAM=game).

tools/ship_look.gd SEAT=0 AO_ATLAS=1 DRIVE="0.8,2,0,0,-1,0,0;2.9,9,0,0,0,1": down, then the boost; AO_CRAFT_AIR=0 = without it.

Stand-ins, labelled: the water a gulp drags up is a speed that dies away (DRAFT_S), not a flow the bubbles share (HARD_PROBLEMS BUB-JET-1). Froth is a patch drawn as one: loose beads with clear water between them where it is clear, haze where it is thick.

Air under rock (adapters/godot/roof_air.gd, look/roof_air.gdshader): what Gary would notice first
1. Bubbles that stick to the ceiling where they hit and wink out. They slip up the slope and lead the eye to the high places.
2. A pool with ruler edges, or one that looks like a hole cut in the rock. Its edge is the rock's own, rounded like liquid, with a bright rim.
3. A pool that hangs in the water or stands through the rock. It is level and fills from the top down.
4. Breath that is black specks before a sunbeam. In a beam it is silver (look/place_lit.gdshaderinc).
5. Pools everywhere for ever. They sink back into the rock in minutes.

| Check | Number | Where |
|---|---|---|
| Speed along a slope | 2 sqrt(g a sin), within 10 % | tests/test_roof_air.gd R1 |
| Stays at the rock | never in it, under 3 cm off | R2 |
| One hollow, one pool, at its top | within 6 cm, nothing lost | R3 |
| Fills to its lip, then spills | lip 50 mm: 35 to 58 mm | R4 (planted fault: walls) |
| Goes on up at an open edge | every bubble | R5 |
| Every pool is drawn, at its level and its width | R8 | tests/test_roof_air.gd R8 |
| A pool left alone is gone | within ten minutes | R6 |
| Cost | under .25 ms a step | R7 |

In the First Cave (22,677 metre cubes of its water, 474 roof spots): 56 % of the air finds a way out, 44 % ends in a pool; of the 207 pools 95 are in clear view from four sides or more, the others lie in cracks between two rocks.
See it: tools/bubble_girl.gd ROOF=1.2 CAM=pool AT=24.5 (a minute); tools/roof_cave_film.gd (the First Cave, her own camera; LOOK=pool close by).

## Air that goes down with her (28 Dec 2026, adapters/godot/held_air.gd)
Gary, 28 Dec: "Dive bubbles can stick to her, but for not too long and should pop in a satisfying way/sequence", "Pop or disappear or rise up".
On the timed run that followed (0.2.0): "Bubbles seem a bit big to me", "way to scripted".
What Gary would notice first: beads that trail behind her when she turns; beads that leave in step or in a row; one staged big bubble; grit instead of bubbles; a pop that is a drawn circle, or several at once; air on parts that never left the water; beads still there long after.

| Check | Number | Where |
|---|---|---|
| Never out of the water: nothing on her, nothing worked out | 0 | tests/test_held_air.gd H1 |
| After a leap: hair and body, only what was out of the water | over 14 in her hair, over 20 on her suit | H2 |
| Each goes for its own reason: at most a quarter in the same tenth of a second, height does not say when (rank correlation under .6), half gone 0.5 to 2.5 s after her head is under, all within 5 s; pop, vanish and rise all there, some join; none drawn that is not there | see left | H3 (planted faults: glue, script) |
| Sits on her in the drawn pose | under 60 mm from the stiff cloth | H4 (planted fault: lag) |
| Treading water | under 15 bubbles a second | H5 |
| Cost while she holds air | under 1.2 ms on the cloud machine | H6 |

See it: tools/bubble_girl.gd DIVE=1 LEAP=1 DOWN=1.5 CAM=game FROM=1.8 TO=4.6 EVERY=2 (two minutes).

## Seen from over the water (28 Dec 2026, look/bubble.gdshader 0.4.0)
Until then a lens in the air saw no bubble at all, only the rings where they open. A bubble's light bends once at the level sea, as that of everything under it (look/port_view.gdshaderinc sea_seen); the bubble is worked out for an eye in the water on that bent ray and laid over the water already drawn. The surface writes depth, so what stands before a bubble is looked up in the depth picture.
What Gary would notice first: bubbles that hang in the air or slide over the bottom; bubbles that shine through her head; blue foam, or foam that burns white; a splash drawn as a star with rays; foam that lies there for ever, or goes out all at once.

| Check | Number | Where |
|---|---|---|
| A bubble stands where a stone at the same place is drawn | under 3 px at 480 wide, three heights of view | tests/test_bubbles_air.gd A1 (planted fault: straight) |
| A stone before it hides it | 0 px | A2 (planted fault: bare) |
| The lens a hand over the water | there, under 6 px off | A3 |
| Foam of a dive | over 10 patches, pushed out .25 to 1.2 m, gone in under 4 s | A4 |

Salt water holds single bubbles of 4 mm at the surface for 1 to 2 s (JMSE 2017, 5(3), 41): foam that lasts for minutes would be soap.
See it: tools/bubble_girl.gd DIVE=1 LEAP=1 DOWN=1.5 CAM=air FROM=1.3 TO=4.4 EVERY=2 (two minutes); tools/bubble_lab.gd SCENE=plunge OVER=45 FAR=2.4 DOWN=0.1 (one minute).

Stand-in, labelled: the ripples do not bend a bubble as they bend the bottom (it lies still on a moving picture for the moment it lives).

## Trails of her jets, the sub and Atlas (28 Dec 2026)
Gary, 28 Dec 07:59Z: "sub bubbles needed another later off bigger brighter bubbles so it doesn't look too much like white smoke". What he would notice first: a white plume, handfuls that stay together, grey rings over bright sand, bubbles that sink, all of one size, two lying at the same tilt.
- T1 balance (Gary, 28 Dec: first "white smoke", then without it "completely lost its mist trail. Find balance"): the fizz lives .1 to .5 s and only at the fans; behind it a thin mist, gone within two seconds, through which the water behind is still seen, and single clear bubbles that rise out of it (tools/bubble_girl.gd JET=1; tools/ship_look.gd). Seen, not measured.
- T2 sizes: 30 % of 2.6 to 5 mm, 44 % of 5 to 9, 26 % of 9 to 16 for her; Atlas 1.5 times, the sub 3.4 times that (as far as they are looked at from), none over 40 mm.
- T3 cost: under 800 births a second on the boost, under 1500 at once (tests/test_craft_air.gd A2); each brings five smaller ones that are drawn, not counted.
