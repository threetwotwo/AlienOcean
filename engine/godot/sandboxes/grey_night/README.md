# Grey night (sandbox S4, 23 Dec 2026)
The grey Coral Garden at midnight, under the moon. The day fish are in their corals. The eel that keeps to its hole by day is out, going from coral to coral
with its nose to the ground. Parrotfish sleep beside the corals, each in a clear bubble it has spun from its mouth. A finished bubble keeps its smell in, so
the eel goes right by. One kind has no bubble: the eel follows its smell up the current, it wakes in time, flees, and lies down somewhere else.

Play: `run_grey_night.command` (Mac) or the scene `grey_night.tscn`. Go slowly to a sleeper and look; the eel comes out after about 20 seconds.
Hurry past a sleeper and it wakes, flees, and lies open for half a game hour until a new bubble is spun. That is when the eel finds it.

Nobody is told where anyone is. A sleeper gives off smell by how much of its bubble is missing, the current carries it, and the eel has the nose it has by
day (`core/m35_lives/night.gd`, `scent.gd`). Nobody is ever caught: our choice. Test: `tests/run_grey_night.sh` (PASS.md), `GAME=1` adds the visitor.
The day fish go in by the light on their own eyes (`bed_lux` in the record); once in, a colony only checks the light, so the night costs less than the day.
Not in yet: the grouper by night, octopus, sharks on their night walk, her lamp, real bodies.
