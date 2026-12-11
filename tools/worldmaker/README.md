# World Maker 0.1.0

World Maker is a level design tool. You write the intent (a world record: rim, passes, places), and the tool grows the ground and exports the files the engine streams. Every export carries one stamp, and readers refuse files that don't match it.
- Started by the level design thread, 11 Dec 2026. Plan: project files `plans/level_design/PLAN.md`; critic loop: `plans/level_design/CRITIC_TERRAIN.md`.
- Prior work: this is a port, not a rebuild. It uses World Sketch `gen.js`, the erosion module (`erosion.js`, `bake.js`, `presets.js`, `heightmap.js`, `flank.js`, `erosion_bake.js`), and the substrate rule of `tools/world/export_substrate.js`.

## Use it in 5 minutes (any project)
1. Write a manifest like `profiles/atoll/world.json`. It has these entries:
   - `roots`: names for your folders.
   - `record`: a world record (`gen.js` schema), with an md5 pin.
   - `bake`: an erosion bake (`lib/bake.js` output), with an md5 pin.
   - `ground`: the ground of record. Today the only kind is `baked-height`, the absolute heights a bake exported.
   - `export.dir`: where the files go.
2. Run `node worldmaker.js build my_world.json`. Point a root elsewhere with `--root pf=/my/files`.
3. Run `node worldmaker.js check <export dir>` before you trust a folder. In Godot, `WorldHeight.load_dir()` does the same check.
4. To make a new ground from a record or a heightmap, run `node lib/bake.js --preset <atoll-maldives|volcanic-high|limestone-coast|deep-canyon|mountain-land> ...`. The usage is in its header.

## Outputs (format `height-grid/1`, rows = +z south, little-endian)
- `island_1m_cm.i16`: int16 height in cm.
- `flank_8m_dm.i16`: int16 height in dm.
- `substrate_1m.rgba`: R zone, G loose (x 2/255 m), B hard (x 1/255), A shelter (x 1/255).
- `island.json`: the descriptor. Its `worldmaker` block holds:
  - the md5 and size of every file
  - the inputs' md5s
  - the world stamp
  - the drift count: cells where the ground of record and record + bake disagree by more than 5 cm.

## Stages
S1 landform (`gen.js`) -> S2 ground of record + drift check -> S4 substrate -> S6 export + stamp. Each stage is cached in `.wm_cache/` by the hash of its inputs. An uncached build takes about 6 s (`gen.js` at 1 m is about 5 s); a cached build takes about 0.4 s.

## Test
`test/run_tests.sh [--godot BIN]` checks:
- W1: two builds give the same bytes.
- W2: the atoll profile reproduces the game's files byte for byte.
- W3: `check` passes, and an uncached build takes 90 s or less.
- Planted faults are caught: a stale input pin, a changed exported byte, a truncated grid, a missing root.
- G1: the game loads the stamped world and refuses a changed byte.

## Profiles
- `profiles/atoll`: the streamed atoll, ground of record since 11 Dec. This is Terrain's stand-in v18 (12 Nov), rebuilt as record + bake dz (`ground.kind` `record-plus-dz`, drift 0). An independent critic preferred it to bake 29 (3.6 vs 3.2, project files `plans/level_design/r1/critique_r1.md`).
- `profiles/atoll_b29`: the previous ground (bake 29 exported to cm). It is kept as the byte-for-byte regression case and as a fallback.

## Known
- Bake 29 has drift: 3,369 cells, up to 5.3 m. Its record and `gen.js` changed after the bake. The v18 profile has none.
- v18 regressions logged by the critic are next in the look rounds: a pit at the moved canyon foot, dunes too tall for 3.5 m of water, the Blue Hole ring breaking the surface, more ground over 45 degrees at the Giants, and place cameras that don't fit the new pins.
