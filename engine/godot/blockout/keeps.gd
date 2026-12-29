## Keeps 0.1.0 (ecosystem thread, 29 Dec 2026): whether a place's animals remember an earlier play. While the game is being tested nothing does: every play starts fresh (Gary, 29 Dec: "Game still at its testing phase. No persistence").
## All saving code stays: AO_KEEP=1 in the environment switches it back on, for every place at once. Tests of the saving itself do so (test_grey_days_alone.gd, test_young_tree.gd).
extends RefCounted
static func on() -> bool: return OS.get_environment("AO_KEEP") == "1"
## Where a place keeps what its animals lived through; "" = it keeps nothing.
static func path(file: String) -> String: return "user://" + file if on() and file != "" else ""
