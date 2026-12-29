# Kelp forest (sandbox S4, 29 Dec 2026)
A test place for giant kelp (Gary, 29 Dec: "And kelp. That's a big one."). Nothing in the main game leads here; where it stands is Gary's choice.
Why it grows here (Gary's rule for every giant plant: "What conditions enable for such a thing to grow"): ribs of rock to hold on to, open water with a steady stream, sun, 15 to 19 m of depth.

1. `python3 tools/kelp/grow_kelp.py sandboxes/kelp_forest assets/world/lagoon_keyframe/style_nemo` grows the ground, the rocks (the game's own four) and the plants: every foot on rock, young plants round a clearing, her way left open.
2. `adapters/godot/kelp_forest.gd` draws them, `adapters/godot/kelp_rope.gd` + `look/kelp_rope.glsl` let every stem hang in the water as a rope of 40 points, `look/kelp.gdshader` puts stem, air bulbs and leaves on it.
   A level asks for it with `"kelp": "kelp.json"`. `AO_KELP=0` leaves the plants out.
3. Light: `world_dress/light/kelp_forest.json`.

Play: the scene `kelp_forest.tscn`. Test: `tests/run_kelp_forest.sh`. Quick pictures over plain sand, no girl, 90 s: `tools/kelp/kelp_bench.gd`; films with her: `tools/kelp/kelp_film.gd`.
Plan, plant facts, sources: plans/kelp/DESIGN.md in the project files.
