## Atlas remembers the species he has scanned after the game is closed (adapters/godot/atlas_memory.gd). Headless.
## Run: godot --headless --path . --script res://tests/test_atlas_memory.gd [-- --fault forgets|early|touches]     exit 0 = pass
##   forgets: nothing is written; early: a scan she never saw the end of counts; touches: tests use the player's own file
extends SceneTree
const Memory := preload("res://adapters/godot/atlas_memory.gd")
const Plug := preload("res://adapters/godot/atlas_plug.gd")
const Find := preload("res://core/m39_companion/atlas_find.gd")
const FILE := "user://test_atlas_memory.json"
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

func _begin(file: String) -> Node:
	OS.set_environment("AO_ATLAS_KEEP", file); var p := Plug.new(); p.plug_ready(null); return p

## A visit to `sp` that ends as `why`, `t` s into beat `beat`: only its end is played, the visit itself is test_atlas_meets.gd's
func _visit(p: Node, sp: String, why: String, beat: int, t: float, fault: String) -> void:
	var m = p.atlas.meets; m.waits.erase(sp); m.species = sp; m.id = sp + "_0"; m.find = Find.new(); m.find.beat = beat; m.find.t = t; m.done = true; m.known[sp] = true
	p._remember(); ok("AM2 nothing is written while he is at it (%s)" % sp, not Memory.read(p.keep).get("known", []).has(sp))
	m._end(p.atlas.flight, p.atlas.mind, why)
	if fault == "early": m.known[sp] = true
	if fault != "forgets": p._remember()

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	OS.set_environment("AO_ATLAS_KEEP", ""); var none := PackedStringArray(); var own := Memory.place() if fault != "touches" else Memory.FILE
	ok("AM1 this test has no file of a player's", own == "", own)
	ok("AM1 who plays has one; headless, scripts, runs with arguments and a first visit have none", Memory.played("macos", false, none, "") and not Memory.played("headless", false, none, "") and not Memory.played("macos", true, none, "") and not Memory.played("macos", false, PackedStringArray(["--gone", "3"]), "") and not Memory.played("macos", false, none, "1"))
	DirAccess.remove_absolute(FILE); var p := _begin(FILE); ok("AM3 the first time he knows nothing", p.atlas.meets.known.is_empty())
	_visit(p, "snapper", "shown", Find.SHOW, 9.0, fault); _visit(p, "clownfish", "she left", Find.JOY, 0.5, fault)
	ok("AM4 broken off before she saw it: it waits for her", p.atlas.meets.waits.has("clownfish") and not p.atlas.meets.known.has("clownfish"))
	p.free(); p = _begin(FILE); var k: Dictionary = p.atlas.meets.known
	ok("AM5 closed and opened again: he knows what she has seen, and only that", k.keys() == ["snapper"], str(k.keys()))
	ok("AM6 no scan again for the one he knows, one for the other", not p.atlas.meets.met("snapper", "snapper_1") and p.atlas.meets.met("clownfish", "clownfish_1"))
	_visit(p, "clownfish", "she left", Find.SHOW, 5.0, fault); p.free(); p = _begin(FILE)
	ok("AM7 the second is added, the first stays", p.atlas.meets.known.size() == 2 and p.atlas.meets.known.has("snapper"), str(p.atlas.meets.known.keys())); p.free()
	for text in ["", "{\"known\": [\"snap", "[1, 2]", "{\"known\": 7}", "{\"known\": [3, null, \"snapper\"]}"]:
		var f := FileAccess.open(FILE, FileAccess.WRITE); f.store_string(text); f.close(); p = _begin(FILE); var n: int = p.atlas.meets.known.size()
		ok("AM8 a broken file stops nothing: %s" % text, n == (1 if text.contains("null") else 0), "%d known" % n); p.free()
	ok("AM9 nothing left beside it", not FileAccess.file_exists(FILE + ".new")); DirAccess.remove_absolute(FILE)
	print("ATLAS MEMORY ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
