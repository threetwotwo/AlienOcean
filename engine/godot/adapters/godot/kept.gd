## Kept 0.2.0 (27 Dec 2026, speed thread): what a place works out each time it loads, though its files never changed, is worked out once and kept on disk (user://kept). Half of the calm garden's loading was such work:
## pictures of 4096 shrunk and packed for the graphics card (2 s each), stones simplified for their shadows and for the maps.
##   Kept.map(path, normal)          a picture as the card takes it
##   Kept.packed(texture, path)     a picture Godot has read, in a quarter of the memory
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

static var _age := {}
static func stamp_of(files: Array) -> String:
	var s := "%d %s" % [MAKE, Engine.get_version_info().hash]
	if not OS.has_feature("editor"): files = files + [OS.get_executable_path(), OS.get_executable_path().get_basename() + ".pck"]      # (a finished game packs its files: a new build is a new answer)
	for p: String in files:
		if not _age.has(p) or not p.ends_with(".gd"): var f := FileAccess.open(p, FileAccess.READ); _age[p] = "|%s %d %d" % [p.get_file(), FileAccess.get_modified_time(p) if f != null else 0, f.get_length() if f != null else -1]
		s += _age[p] + _read_in(p)      # (a script is asked about once: it does not change while the game runs, and every answer names five of them)
	return s
## What Godot says it has read in of this file (its own note beside the reading: the sums of the file and of what came out). A new file that Godot has not read yet still gives the OLD fish: kept under the new file's date, that
## answer stayed wrong for good (2 Jan 2027: a new cowfish with the old one's points, and no cowfish came)
static func _read_in(p: String) -> String:
	if p.ends_with(".gd") or not p.begins_with("res://") or not OS.has_feature("editor"): return ""
	var at := "res://.godot/imported/%s-%s.md5" % [p.get_file(), p.md5_text()]
	return FileAccess.get_file_as_string(at).md5_text() if FileAccess.file_exists(at) else ""

## A picture with its smaller copies (mips), packed (pack; normal = two channels, for a surface's slopes, their smaller copies brought back to length one: unit). null = there is no such picture
static func map(path: String, normal := false, mips := true, pack := true, unit := true) -> Image:
	var at := file_of("%s|%s%s%s%s" % [ProjectSettings.globalize_path(path), normal, mips, pack, unit]) + ".map"; var stamp := stamp_of([path]) if on else ""
	if on: var had := _picture(at, stamp, mips); if had != null: return had
	var img := Image.load_from_file(path)
	if img == null: return null
	if mips: img.generate_mipmaps(normal and unit)
	if pack: img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_GENERIC)
	made += 1; if not on: return img
	_keep(at, stamp, img); return img

static func _picture(at: String, stamp: String, mips: bool) -> Image:
	if not FileAccess.file_exists(at): return null
	var f := FileAccess.open(at, FileAccess.READ); if f == null or f.get_pascal_string() != stamp: return null
	var w := f.get_32(); var h := f.get_32(); var form := f.get_32(); var n := f.get_64(); var b := f.get_buffer(n)
	if b.size() != n or n == 0: return null
	kept += 1; return Image.create_from_data(w, h, mips, form, b)

static func _keep(at: String, stamp: String, img: Image) -> void:
	DirAccess.make_dir_recursive_absolute(DIR); var side := at + ".%d" % OS.get_process_id(); var o := FileAccess.open(side, FileAccess.WRITE); if not is_instance_valid(o): return
	var d := img.get_data(); o.store_pascal_string(stamp); o.store_32(img.get_width()); o.store_32(img.get_height()); o.store_32(img.get_format()); o.store_64(d.size()); o.store_buffer(d); var bad: int = o.get_error(); var ok := bad == 0; o.close()
	_move(side, at, ok)

## A picture Godot has read already, in a quarter of the memory (BC7; relief and gloss come out within .3 of 255 in the mean, sharp colour edges worse: leave those as they are). Packing takes seconds, so nobody waits for it: until it is done the picture stays as it is,
## a worker packs one after the other while she plays, and the next start takes the packed ones. In the game and in what times it, not in tools and tests (they would draw one thing today and another
## tomorrow). Nor where there is no card (the cloud unpacks each dot by hand: many times slower). AO_PACK=1 = in any of them, waiting for it; 0 = never
static var PACK := OS.get_environment("AO_PACK") if OS.get_environment("AO_PACK") != "" else "" if _tool() or RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU else "later"
static var packs := 0; static var _todo := []; static var _busy := -1
static func _tool() -> bool:
	var a := OS.get_cmdline_args(); var i := maxi(a.find("--script"), a.find("-s"))
	return i >= 0 and i + 1 < a.size() and not "/perf_runner/" in a[i + 1]

static func packed(t: Texture2D, path: String) -> Texture2D:
	if not on or not PACK in ["1", "later"] or not path.begins_with("res://") or "::" in path: return t
	var img := t.get_image(); if img == null or img.is_compressed() or not img.has_mipmaps() or img.get_width() < 256 or img.get_width() % 4 + img.get_height() % 4 > 0: return t
	var at := file_of("%s|bc7" % path) + ".map"; var stamp := stamp_of([path]); var had := _picture(at, stamp, true)
	if had == null and PACK == "1": _pack(at, stamp, img); had = _picture(at, stamp, true)
	if had == null:
		_todo.append([at, stamp, img])
		if _busy < 0: _next.call_deferred()
		return t
	packs += 1; var out := ImageTexture.create_from_image(had); out.resource_name = path; return out

## A painted shell's picture (look/painted_shell.gdshader: the ship, Atlas, her pack), with the smaller copies the import does not make. Its marks (tex_mark: paint rubbed through, silt, stains) are packed, .2 of 255 off in the mean;
## its relief (tex_skin) is not, it comes out 1.8 off and rough at every seam
static func shell(path: String, marks: bool) -> Texture2D:
	var im: Image = (load(path) as Texture2D).get_image(); im.generate_mipmaps(); var t := ImageTexture.create_from_image(im); return packed(t, path) if marks else t

static func _pack(at: String, stamp: String, img: Image) -> void:
	var c: Image = img.duplicate(); var bad: int = c.compress(Image.COMPRESS_BPTC); if bad == 0 and c.is_compressed(): _keep(at, stamp, c)

## (on the main thread, at the end of a frame: the first one once the place stands. One worker, one picture at a time; a game that is closed leaves the rest for the next time)
static func _next() -> void:
	if _busy >= 0:
		if not WorkerThreadPool.is_task_completed(_busy): return
		WorkerThreadPool.wait_for_task_completion(_busy); _busy = -1
	if _todo.is_empty(): return
	var q: Array = _todo.pop_front()
	_busy = WorkerThreadPool.add_task(_work.bind(q), false, "pack a picture")
static func _work(q: Array) -> void:
	_pack(q[0], q[1], q[2])
	if not _shut: _again.call_deferred()

static func _again() -> void:      # (the task that called this is about to end)
	if _shut or _busy < 0: return
	WorkerThreadPool.wait_for_task_completion(_busy); _busy = -1; _next()

## The game closes (quit_clean.gd): the picture in hand is finished, a second or so, the others wait for the next start. And the work is a function with a name: as a lambda it was freed with its script while it still ran, and
## the engine aborted, each time a game was closed in the minutes after its very first start (found 2 Jan 2027; tests/test_kept_quit.gd)
static var _shut := false
static func stop() -> void:
	_shut = true; _todo.clear()
	if _busy >= 0: WorkerThreadPool.wait_for_task_completion(_busy); _busy = -1

## what: its name, with every number that make() goes by. files: what it is made from, the scripts that make it among them
static func thing(what: String, files: Array, make: Callable) -> Variant:
	if not on: return make.call()
	var at := file_of(what) + ".res"; var stamp := stamp_of(files)
	if FileAccess.file_exists(at):
		var r := ResourceLoader.load(at, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		if r != null and r.get_meta("stamp", "") == stamp: kept += 1; return _nameless(r.get_meta("it"))
	var it: Variant = make.call(); made += 1; var box := Resource.new(); box.set_meta("stamp", stamp); box.set_meta("it", it)
	DirAccess.make_dir_recursive_absolute(DIR); var side := at.get_basename() + ".%d.res" % OS.get_process_id(); _move(side, at, ResourceSaver.save(box, side, ResourceSaver.FLAG_COMPRESS) == OK); return it

## An answer of a few numbers (a coral's area, the corners of a hull): all of them in one table, read once at the start and written once, at the end of a frame that made some. thing() has a file for each, and opening 1,500 of them
## costs more than such an answer is worth. what, files, make: as in thing(). No meshes, no pictures: anything var_to_bytes can hold
const TABLE := DIR + "/small.bin"
static var _small := {}; static var _read := false; static var _new := false
static func small(what: String, files: Array, make: Callable) -> Variant:
	if not on: return make.call()
	if not _read:
		_read = true; var f := FileAccess.open(TABLE, FileAccess.READ) if FileAccess.file_exists(TABLE) else null
		if f != null: var had = bytes_to_var(f.get_buffer(f.get_length())); if had is Dictionary: _small = had      # (half a file, or none: all is made anew)
	var stamp := stamp_of(files); var q = _small.get(what)
	if q is Array and q.size() == 2 and q[0] == stamp: kept += 1; return q[1]
	var it: Variant = make.call(); made += 1; _small[what] = [stamp, it]
	if not _new: _new = true; _store.call_deferred()
	return it
static func _store() -> void:
	_new = false; DirAccess.make_dir_recursive_absolute(DIR); var side := TABLE + ".%d" % OS.get_process_id(); var o := FileAccess.open(side, FileAccess.WRITE); if o == null: return
	o.store_buffer(var_to_bytes(_small)); var ok := o.get_error() == OK; o.close(); _move(side, TABLE, ok)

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
	if ok: var bad: int = DirAccess.rename_absolute(side, at); ok = bad == 0
	if not ok: DirAccess.remove_absolute(side)
