# The terrain kit's places (sandbox S4, 29 Dec 2026)
A place is a short list of pieces in `places/NAME.json`: tower, bridge, pool, wall, hall, tunnel, ledges, lone, dune. Change a line, then:
`python3 tools/blockout/terrain_kit.py NAME --look` builds it (about 4 s), draws clay pictures from her height (about 12 s) and measures every way: room for her, heights, roof, how much of the way the goal is in sight.
`--level` writes the level she can swim (`NAME/`); `tests/test_grey_kit.gd -- --place NAME --who low|high` swims it.
Pieces fit because they share three floors (deep -17, sand -12, high -4.5 m), openings of 2.6 m or more, and one set of rock beds that runs through all of them. A new shape = a new piece here, never a second kit.
Grey only: size, place, outline. Real rock comes from the rock kit (tools/rock_cast).
Places: `river` (sand to Chimney), `river_bold` (same river, one great tower with ledges and bridges on two floors), `hollow` (out of the First Cave: bridge, lone stone, hill with a room and a hole in its roof).
