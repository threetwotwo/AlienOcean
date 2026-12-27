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

Seen by eye, in this order: tools/bubble_lab.gd (their look, a minute), tools/bubble_girl.gd (her breath, a minute), the calm garden through the player's camera (tools/girl_garden_film.gd).

tools/bubble_girl.gd JET=1: the jets from the side (CAM=q) and as the player sees them (CAM=game).

Stand-ins, labelled: the water a gulp drags up is a speed that dies away (DRAFT_S), not a flow the bubbles share (HARD_PROBLEMS BUB-JET-1). Froth is a patch drawn as one: loose beads with clear water between them where it is clear, haze where it is thick.
