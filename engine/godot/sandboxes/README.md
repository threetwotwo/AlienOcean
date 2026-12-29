# Sandboxes: small playable modules on the one game core

Gary 11 Dec 2026 ("smaller game modules for each major module... a fish aquarium... consolidate the technology into a
final big game"); plan + audit: project files plans/sandboxes/PLAN.md (Gary tapped Proceed 11 Dec 14:50Z).

A sandbox is a small scene that shows one system working (fish in an aquarium, a sub at a dock, a robot in a yard)
on the SAME code the lagoon and atoll run. Consolidation is a switch, not a merge: the systems already live in
core/, adapters/godot/ and look/, and the main game turns their mounts on.

## Rules
1. One folder per sandbox here: a main scene (a GameRoot, the same one the game uses), `profile.json`
   (`"schema": "sandbox-profile/1"`: composition only), `PASS.md` (numbers first), `README.md`, a test in
   `tests/run_<name>.sh`, and a double-click `run_<name>.command` at the repo root.
2. No logic in a sandbox. Anything it needs goes into core/, adapters/godot/ or look/ where the game can use it.
   A sandbox folder holds only composition (room, tank, set dressing) and its profile.
3. One-way: nothing outside sandboxes/ references a sandbox; sandboxes reference only core/adapters/look/assets.
4. Pass lists hold only what a milestone needs, plus showcase items Gary asks for (glass). No sandbox-only polish.

## Checks (sandbox_check.py; warnings until 18 Dec 2026, then they fail the nightly)
- SB1 nothing outside sandboxes/ (and outside tests/ that test a sandbox) names `res://sandboxes/`. A test or maker in tests/ or tools/ whose name does not hold its sandbox's id is listed under "files" of that sandbox in registry.json
- SB2 no function body in a sandbox is a copy of one in core/, adapters/ or look/ (normalised-text hash)
- SB3 every sandbox in registry.json boots and passes its own test (needs GODOT; `--run`)

## Sandboxes (registry.json)
| id | what it shows | run | milestone it carries | state |
|---|---|---|---|---|
| S1 aquarium | maker fish schooling in a public-aquarium tank behind an acrylic window; the shared WaterVolume + GlassPane | run_aquarium.command | 0.8 fish alive | round 1 (11 Dec) |
| S0 test_level | the 0.6 test level (scenes/test_level.tscn) | run_test_level.command | 0.6 | exists |
| S0 blockout | the blockout gym (blockout/) | run_blockout.command | 0.9 stress | exists |
| S2 dock | sub + boat (Thalassa vessel code) | | 0.12 fast sub | after 0.8 passes |
| S3 companion yard | Tug, Lantern | | 1.2 | after 1.0 |
| S4 reef / level bench | level design tool output | | 0.11, 0.12 | level design thread owns |
| S4 grey_garden | the open world map's Coral Garden in plain grey: film, sample, ride, animals that trust her or hide | run_grey_garden.command | 0.12 (is the place worth staying in) | round 1 (22 Dec) |
| S4 grey_cathedral | the Blue Hole and the great cave hall under it in plain grey, in the locked cave rock | run_grey_cathedral.command | 0.12 (is the drop worth it) | round 1 (22 Dec) |
| S4 grey_garden_rooms | the calm garden with the sand between its reefs sunk into rooms, in plain grey: high way, low way, hidden room | run_grey_garden_rooms.command | 0.12 (does ground that hides and shows make her want to go on) | idea, 28 Dec |
| S4 grey_towers | the river from the bare sand to the Chimney in plain grey: towers, deep pools, an arch, a shaft whose water rises | run_grey_towers.command | 0.12 (is going low as good as going high) | idea, 29 Dec |
| S4 grey_low_way | from the great canyon by a crack in the reef into the First Cave and up the Chimney, in plain grey | run_grey_low_way.command | 0.12 (does the way pull her in, and does the cave bring release) | round 3 (22 Dec) |
| S4 grey_edge | down a slide of sand to the Arch, over the edge of the world, and into the hollow under the spot where she stood, in plain grey | run_grey_edge.command | 0.12 (does the edge pull her over, and is the room under it worth it) | round 1 (22 Dec) |
| S4 grey_trees (replaced by coral_trees, kept so the change can be undone; its record is still coral_trees' ground) | under the crowns of the coral trees to a stump beside the one hole of light, up through it, and down the Long Wall into a low cave, in plain grey | run_grey_trees.command | 0.12 (does the wood close and open, and does she stay on the stump) | round 1 (23 Dec) |
| S4 canyons | the low way finished: layered rock ledges with overhangs, sea fans and soft corals, then the crack into the First Cave with its beams of light | run_canyons.command | 0.12 (does it feel like the giant ray picture) | 23 Dec 2026, 8 of 8, not yet seen by Gary |
| S4 coral_trees | the same way through the finished forest: four giants with a story each and 81 trees round them, real sand, blue-green tips by night | run_coral_trees.command | 0.12 (do the trees inspire awe) | THE Coral Trees since 24 Dec: Gary agreed that this forest takes the place of his old pink trees |
| S4 grey_home_caves | the way home through the locked cave rock in plain grey: five rooms, each with its own round and its own light | run_grey_home_caves.command | 0.12 (is it five rooms or a corridor) | round 2 (22 Dec) |
| S4 grey_lives | the grey garden with animals that hunt together, follow a scent, are cleaned, and may ask her for help | run_grey_lives.command | 0.12 (do stories come out of senses and wants) | round 1 (22 Dec) |
| S4 grey_dusk | the rim of the Blue Hole at dusk: day fish go in, a quiet, night fish stream out of the cave | run_grey_dusk.command | 0.12 (does the day changing make a story) | round 1 (22 Dec) |
| S4 grey_night | the garden at midnight: the eel hunts by smell, parrotfish sleep in bubbles that hide theirs | run_grey_night.command | 0.12 (is a second visit another place) | round 1 (23 Dec) |
| S4 grey_grotto | the black grotto on the way home: flashlight fish that see only each other's lights; they go dark when she rushes and come back when she waits | run_grey_grotto.command | 0.12 (is the dark a place to stay in) | round 1 (23 Dec) |
| S4 grey_sleeper | the quiet chamber: she rests in the dark, small lights wake, an old turtle sleeps beside her and leads her up to the light when it needs air | run_grey_sleeper.command | 0.12 (is a rest worth it) | round 1 (23 Dec) |
| S4 grey_heap | the First Cave at full moon: three nurse sharks asleep in a heap wake each other, search the crack hole by hole and come home; she may follow one | run_grey_heap.command | 0.12 (is a second visit another place) | round 1 (23 Dec) |
| S4 cave_noon | the real First Cave toward noon: the sun's patch crawls over three sleeping nurse sharks and wakes them one after another; the curious one comes to look at her if she hangs still | run_cave_noon.command | 0.12 (is a second visit another place) | round 1 (25 Dec) |
| S4 grey_bloom | the coral trees three nights after full moon: tree after tree lets go of its eggs, they rise through the hole, and a whale shark follows their smell to her | run_grey_bloom.command | 0.12 (is a second visit another place) | round 1 (23 Dec) |
| S4 grey_giants | who lives in the four giant coral trees: batfish that go round through the Sisters' gate and take her along, sweepers, sweetlips, a root tent of young ones | run_grey_giants.command | 0.12 (does each tree have somebody she can name it by) | round 1 (23 Dec) |
| S4 grey_family | four clownfish with ranks in their anemone, with real bodies and faces: the mother stands before you, the smallest comes nearest in the end | run_grey_family.command | 0.12 (can she tell four fish apart by what they do, and read what each feels) | round 1 (24 Dec) |
| S4 grey_meeting | seven snappers, and the one that comes to your face when you are calm; the clownfish family is a few metres on | run_grey_meeting.command | 0.12 (does it feel as if one fish decided to come and look at you) | round 1 (24 Dec) |
| S4 grey_hatch | the same family from sunset on: who goes to bed when, both parents at the eggs, and the young going up toward the moon | run_grey_hatch.command | 0.12 (does an ordinary evening turn into a night she will remember) | round 1 (24 Dec) |
| S4 grey_heir | the family after its mother is gone, some days farther on at each visit: another grows into her place | run_grey_heir.command | 0.12 (does she notice who is missing, and who has come) | round 1 (24 Dec) |
| S4 grey_far | the Coral Garden with groups of one kind of fish always somewhere in the distance | run_grey_far.command | 0.12 (does the water feel lived in, without looking at any one fish) | round 1 (24 Dec) |
| S4 grey_days | the Coral Garden where the grouper and the moray have whole days and a memory: it waits for her where she comes in, moves house when the shark has been at its hole, and lives on while she is away | run_grey_days.command | 0.12 (is a second visit another place) | round 1 (23 Dec) |
