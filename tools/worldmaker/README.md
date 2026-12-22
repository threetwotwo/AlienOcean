# World Maker 0.3.0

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

## An authored place seen from anywhere (22 Dec 2026)
- `node rules.js <manifest> <pieces dir> --roam 71:garden:150` looks at the layout from 150 random swimmer places and gives the share of empty and flat views (`lib/roam.js`; rocks only, no reef colonies). Use `--zone_of <base manifest>` to stand in the same places for two layouts. Use a new seed for each round.
- `node grow_islands.js <manifest> <pieces dir> <out.json> --yaw <deg> --seed 1` grows outer islands round the place. The rules are in its header. `--yaw` is the turn the game gives the place (`tools/floor/print_yaw.gd`), which keeps the heads on the drawn floor. A new layout needs a new version number, a new floor pack and reef growth on the new heads.
- `node grow_meadows.js <manifest> <pieces dir> <ground.json> --seed 1` grows the ground seagrass covers between the islands. Add `--meadows <ground.json>` to `rules.js --roam` to judge the layout with stand-in grass; the seagrass maker grows the leaves.
- `node roam_level.js` looks at a grey level from many places in 8 directions; its arguments are in its header.

## Outputs (format `height-grid/1`, rows = +z south, little-endian)
- `island_1m_cm.i16`: int16 height in cm.
- `flank_8m_dm.i16`: int16 height in dm.
- `substrate_1m.rgba`: R zone, G loose (x 2/255 m), B hard (x 1/255), A shelter (x 1/255).
- `rock_wall.bin` (S3 rock, `rock-mesh/3`: a byte per vertex after the indices, 0 = rock overhead, else 128 + 127 x pond, the sediment share where the rock is up-facing and flat or hollow (R22); the caves block stays `rock-mesh/2`, 0/255 sky): the Wall face grown in 3-D on the drawn ground, two levels per 64 m tile (lod 1 = collision). The island grid is recessed under it, never holed; the rock rides 7 m out over the reef top and the recess stays 4 m inside that edge, so the lowered ground (which the live 2 m mesh carries up to ~4 m outward) never shows as a trench beside the rim (K3b).
- `coral_heads.bin` (S3 heads, `coral-mesh/1`): the Giant Heads coral-tree forest, two levels per 32 m tile with the builder's own colour per vertex (lod 1 = collision). Godot: `adapters/godot/coral_pieces.gd`.
- `island.json`: the descriptor. Its `rock` and `heads` blocks carry each stage's format note, cameras (`views`), measures and pieces. Its `worldmaker` block holds:
  - the md5 and size of every file
  - the inputs' md5s
  - the world stamp
  - the drift count: cells where the ground of record and record + bake disagree by more than 5 cm.

## Stages
S1 landform (`gen.js`) -> S2 ground of record + drift check -> S3 rock (`lib/rock_wall.js`, profile `rock.wall`) -> S3 heads (`lib/rock_heads.js`, profile `rock.heads`) -> S4 substrate -> S6 export + stamp. Each stage is cached in `.wm_cache/` by the hash of its inputs, so a heads edit leaves the Wall cached. Uncached: S1 about 5 s, S3 rock about 14 s, S3 heads about 8 min; a cached build takes under 1 s. `--no-rock` / `--no-heads` skip the 3-D stages (cameras kept, for before/after shots).
- S3 heads ports the approved Unreal-era Giant Heads builder (v56, Gary "Keep v56" 12 Nov 2026) unchanged into `lib/heads/` (heads.js, trees.js, crown.js, subdiv.js, the ageing record, a pinned QEM decimator). Its source was found in the 27 Nov archive (project files `archive/ue_era/world.tar.gz`, `world/rock/heads/`). Only the ground changed: `lib/heads/ground.js` is set to the build's own drawn live ground. The layout is `profiles/atoll/heads_layout_v9g.json` (37 trees).

## Test
`test/run_tests.sh [--godot BIN]` checks:
- W1: two builds give the same bytes.
- W2: the atoll profile reproduces the game's files byte for byte.
- W3: `check` passes, and an uncached build takes 90 s or less.
- Planted faults are caught: a stale input pin, a changed exported byte, a truncated grid, a missing root.
- K1-K10: S3 rock checks (`test/rock_checks.js`): determinism, seam, roofs, ledges, buttresses, budgets, time.
- H2-H8: S3 heads checks (`test/heads_checks.js`): faithful port (lod 0 within 1 % of v56), every trunk seated, keep-clear discs empty, file parses, collision budget, colour in the approved range; H5 the Wall's bytes are untouched. `RUN_HEADS=1` adds H1 (two uncached heads builds, same bytes).
- Planted faults also cover a ground raised through a Wall notch and a bad index in the coral file.
- G1: the game loads the stamped world and refuses a changed byte. G2: the game loads the heads with collision, and rays meet every trunk (`tests/test_coral_pieces.gd`).

## Profiles
- `profiles/atoll`: the streamed atoll, ground of record since 11 Dec. This is Terrain's stand-in v18 (12 Nov), rebuilt as record + bake dz (`ground.kind` `record-plus-dz`, drift 0). An independent critic preferred it to bake 29 (3.6 vs 3.2, project files `plans/level_design/r1/critique_r1.md`).
- `profiles/atoll_b29`: the previous ground (bake 29 exported to cm). It is kept as the byte-for-byte regression case and as a fallback.

## Known
- Bake 29 has drift: 3,369 cells, up to 5.3 m. Its record and `gen.js` changed after the bake. The v18 profile has none.
- v18 regressions logged by the critic are next in the look rounds: a pit at the moved canyon foot, dunes too tall for 3.5 m of water, the Blue Hole ring breaking the surface, more ground over 45 degrees at the Giants, and place cameras that don't fit the new pins.
