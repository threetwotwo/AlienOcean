## Kept 0.1.1 (27 Dec 2026, speed thread): what a place works out each time it loads, though its files never changed, is worked out once and kept on disk (user://kept). Half of the calm garden's loading was such work:
## pictures of 4096 shrunk and packed for the graphics card (2 s each), stones simplified for their shadows and for the maps.
##   Kept.map(path, normal)          a picture as the card takes it
##   Kept.thing(what, files, make)   any answer of make() that Godot can store (meshes too)
## One file each, by its path or its name: made anew when a file it came from (time or length), a script named among them, or the engine is another. Written beside and moved there whole.
## A kept answer is the made one, byte for byte (tests/test_kept.gd). AO_KEPT=0 = always made.
class_name Kept
extends RefCounted

const DIR := "user://kept"
const MAKE := 2      # raise it when what is written here is made another way
static var on := OS.get_environment("AO_KEPT") != "0"
static var kept := 0; static var made := 0

static func file_of(name: String) -> String: return DIR.path_join(name.md5_text())

static func stamp_of(files: Array) -> String:
	var s := "%d %s" % [MAKE, Engine.get_version_info().hash]
	if not OS.has_feature("editor"): files = files + [OS.get_executable_path(), OS.get_executable_path().get_basename() + ".pck"]      # (a finished game packs its files: a new build is a new answer)
	for p: String in files:
		var f := FileAccess.open(p, FileAccess.READ); s += "|%s %d %d" % [p.get_file(), FileAccess.get_modified_time(p) if f != null else 0, f.get_length() if f != null else -1]
	return s

## A picture with its smaller copies (mips), packed (pack; normal = two channels, for a surface's slopes, their smaller copies brought back to length one: unit). null = there is no such picture
static func map(path: String, normal := false, mips := true, pack := true, unit := true) -> Image:
	var at := file_of("%s|%s%s%s%s" % [ProjectSettings.globalize_path(path), normal, mips, pack, unit]) + ".map"; var stamp := stamp_of([path]) if on else ""
	if on and FileAccess.file_exists(at):
		var f := FileAccess.open(at, FileAccess.READ)
		if f != null and f.get_pascal_string() == stamp:
			var w := f.get_32(); var h := f.get_32(); var form := f.get_32(); var n := f.get_64(); var b := f.get_buffer(n)
			if b.size() == n and n > 0: kept += 1; return Image.create_from_data(w, h, mips, form, b)
	var img := Image.load_from_file(path)
	if img == null: return null
	if mips: img.generate_mipmaps(normal and unit)
	if pack: img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_GENERIC)
	made += 1; if not on: return img
	DirAccess.make_dir_recursive_absolute(DIR); var side := at + ".%d" % OS.get_process_id(); var o := FileAccess.open(side, FileAccess.WRITE); if o == null: return img
	var d := img.get_data(); o.store_pascal_string(stamp); o.store_32(img.get_width()); o.store_32(img.get_height()); o.store_32(img.get_format()); o.store_64(d.size()); o.store_buffer(d); var ok := o.get_error() == OK; o.close()
	_move(side, at, ok); return img

## what: its name, with every number that make() goes by. files: what it is made from, the scripts that make it among them
static func thing(what: String, files: Array, make: Callable) -> Variant:
	if not on: return make.call()
	var at := file_of(what) + ".res"; var stamp := stamp_of(files)
	if FileAccess.file_exists(at):
		var r := ResourceLoader.load(at, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		if r != null and r.get_meta("stamp", "") == stamp: kept += 1; return _nameless(r.get_meta("it"))
	var it: Variant = make.call(); made += 1; var box := Resource.new(); box.set_meta("stamp", stamp); box.set_meta("it", it)
	DirAccess.make_dir_recursive_absolute(DIR); var side := at.get_basename() + ".%d.res" % OS.get_process_id(); _move(side, at, ResourceSaver.save(box, side, ResourceSaver.FLAG_COMPRESS) == OK); return it

## What is read out of a kept file has that file for its path ("user://kept/ab12.res::ArrayMesh_x"), a made one has none; and the reef knows a coral's skin, shade and sway by its mesh's path, or by its name
## where it has no path (ReefCell._file). So from the second start on every coral was of no kind: sea fans dull, no slime on the soft ones (27 Dec). The path goes, the name stays.
static func _nameless(v: Variant) -> Variant:
	if v is Array: for q in v: _nameless(q)
	elif v is Dictionary: for q in v.values(): _nameless(q)
	elif v is Resource:
		if v.resource_path.begins_with(DIR): v.resource_path = ""
		if v is Mesh: for i in v.get_surface_count(): _nameless(v.surface_get_material(i))
	return v

static func _move(side: String, at: String, ok: bool) -> void:
	if not ok or DirAccess.rename_absolute(side, at) != OK: DirAccess.remove_absolute(side)
