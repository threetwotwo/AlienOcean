# The terrain kit's places (sandbox S4, 29 Dec 2026)
A place is a short list of pieces in `places/NAME.json`: tower, bridge, pool, wall, hall, tunnel, ledges, lone, dune. Change a line, then:
`python3 tools/blockout/terrain_kit.py NAME --look` builds it (about 4 s), draws clay pictures from her height (about 12 s) and measures every way: room for her, heights, roof, how much of the way the goal is in sight.
`--level` writes the level she can swim (`NAME/`); `tests/test_grey_kit.gd -- --place NAME --who low|high` swims it.
Pieces fit because they share three floors (deep -17, sand -12, high -4.5 m), openings of 2.6 m or more, and one set of rock beds that runs through all of them. A new shape = a new piece here, never a second kit.
Grey only: size, place, outline. Real rock comes from the rock kit (tools/rock_cast).
Places: `river` (sand to Chimney), `river_bold` (same river, one great tower with ledges and bridges on two floors), `hollow` (out of the First Cave: bridge, lone stone, hill with a room and a hole in its roof). `slide` (to the Arch: open sand past five stones, or a dark gallery with three windows beside it), `puzzle_*` (the puzzle thread's test rooms, on its own branch).
`free` in a place = spots other places need, `[name, map x, map y, radius, metres of rock allowed]`; the kit says TAKEN and fails if rock stands there. `goal` = points in open water in front of the goal, never inside its rock (the kit says WRONG goal).
`join` in a place = other places built in as they are, each along its own line (`cave_to_chimney` = hollow + river: First Cave to Chimney in one swim). A way may borrow theirs: `"river:low:10"` = that way from its 11th point on. Change the first place and the joined one follows at the next build.
`seed` on a piece = its outline. Give every piece one before you add or remove others, else outlines change with the list.
`river` starts on the garden's own bare sand (29 Dec): the garden's broken gate stands at its beginning (stand-ins; the real one: tools/blockout/broken_gate.py), the towers behind it. `river_bold` and `sandboxes/grey_towers` still have the older start, which overlaps the gate: for looking only, not for placing.
