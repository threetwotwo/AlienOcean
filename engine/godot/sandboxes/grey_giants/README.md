# Grey giants (sandbox S4, 23 Dec 2026)
Who lives in the four giant coral trees, one star to a tree. The Sisters have seven longfin batfish that go round through the gate between the two trunks all day. The Grandmother's hollow is full of golden sweepers, with a carpet shark on the sand
under them. Ten sweetlips rest in the shade of the Fallen One. In the root tent of the One on Tiptoe the young ones grow up: batfish that pass for dead leaves, sweetlips that dance, cardinalfish between the roots.

Play: `run_grey_giants.command` (Mac) or the scene `grey_giants.tscn`. You start before the gate. Hang still beside it until the batfish know you (half a minute), then swim with them, slowly: they make room, wait when you stop and take you through the gate.
Rush them and they run for the far side of the round.

The batfish think for themselves (`core/m35_lives/round.gd`, record key "round": any small group that goes one round together); the others are colonies of `core/m08_wary`. Where everybody hangs is worked out by `tools/blockout/giants_homes.gd`: run it
again when a tree has changed its shape. Test: `tests/run_grey_giants.sh` (PASS.md), `GAME=1` adds the visits. Not in yet: the real fish, their faces, and the same animals at night.
