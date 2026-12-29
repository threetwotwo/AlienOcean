## Atlas's memory 0.1.0 (companions thread, 29 Dec 2026): the species he has scanned are kept when the game is closed (Gary, 28 Dec: "Atlas remembers it"). One small file, user://atlas_knows.json.
## Written as soon as a new one has been shown to her, so a crash later loses nothing; first beside the old file, then in its place, so a crash while writing loses nothing either.
## Only a person who plays has one: headless runs, scripts (tests, films, speed runs) and runs with arguments of their own neither read nor write it, or the second test would find everything known already.
## AO_ATLAS_FRESH=1: he knows nothing yet and this visit is not kept. AO_ATLAS_KEEP=<file>: that file whoever asks (tests/test_atlas_memory.gd).
extends RefCounted
const FILE := "user://atlas_knows.json"
const KEEPS := false      # OFF: Gary, 29 Dec 01:41Z, on "Let Atlas remember scanned species after the game is closed?": "Not yet". Nothing is read or written until this is true.

static func place() -> String:
	if OS.get_environment("AO_ATLAS_KEEP") != "": return OS.get_environment("AO_ATLAS_KEEP")
	return FILE if KEEPS and played(DisplayServer.get_name(), Engine.get_main_loop().get_script() != null, OS.get_cmdline_user_args(), OS.get_environment("AO_ATLAS_FRESH")) else ""

static func played(display: String, scripted: bool, args: PackedStringArray, fresh: String) -> bool: return display != "headless" and not scripted and args.is_empty() and fresh != "1"

## {} when there is none, or none that can be read
static func read(file: String) -> Dictionary:
	if file == "" or not FileAccess.file_exists(file): return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(file)) != OK or not j.data is Dictionary: push_warning("Atlas's memory can't be read, he starts anew: " + file); return {}
	return j.data

static func write(file: String, d: Dictionary) -> bool:
	if file == "": return false
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null: push_warning("Atlas's memory can't be written: " + file); return false
	var whole := f.store_string(JSON.stringify(d)); f.close()
	return whole and DirAccess.rename_absolute(file + ".new", file) == OK
