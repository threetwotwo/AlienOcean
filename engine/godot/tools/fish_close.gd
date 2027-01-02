## Fish close-ups 0.1.0 (fish thread, 22 Dec 2026): one fish at arm's length in the game's own water (blockout pool, noon), the way the school
## draws it (fish/creature_school_mesh.gd meshes and materials), so eye, mouth and head are judged where a swimmer sees them.
## Run: AO_STYLE=nemo xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/fish_close.gd -- OUT_DIR ID[,ID...] [W H] [VIEWS]
##   ID = a folder of assets/creatures, with "@0", "@1" or "@2" to draw that level (default: the nearest there is)
##   VIEWS (default side,q,front,half,far): side / q / front / tail / pect (the side fin's root) fill the frame with the head (0.42 body lengths off: 0.25 m for a 60 cm fish, 0.11 m for a 25 cm one);
##   half = the whole fish, 1.55 lengths off (0.9 m / 0.4 m); far = 6 lengths (3.6 m / 1.5 m); school = 10 lengths, the nearest fish of the school view.
##   meet / turn / whole: the whole fish head-on, three-quarters and from the side as a swimmer meets it, 2.4 lengths off through a longer lens. greet: head-on from a little
##   above, where most photographs of a living fish's face are taken from. all = whole with the tail's tips in the frame. From 0.42 lengths a
##   head-on face is a wide-angle face: brow and nose swell, eyes and bands go out of sight. Judge a front view here, beside photos of living fish.
##   AO_CLOSE_SET="name=value,fins:name=value|name=value": shader values laid over the fish (body, eye and fins, or the one named), each "|" part its own
##   picture _v0, _v1...: one light term off at a time in one run, for finding what draws a fault
##   AO_CLOSE_HEAD="feed@0.12,feed@0.21,0.5/0/1/0": the head in motion (fish/head_motion.gd), each part its own picture _h0, _h1...: a clip at a time (s), or
##   the four drives (jaw/throat/cover/skull, 0 .. 1), with the eyes' gaze after them if wanted (/toward the nose/up, -1 .. 1) and the mouth's corners (/1 up .. -1 down) and how far the eye stands out (/1 .. -1 drawn in); "act:6.5:feed=1.7,yawn=3" = the frames of a clip (24 a second)
##   Unsaid: a living fish, breathing, its eye on the camera, as it lies at rest. "still" = as built, a mannequin: every close picture until 25 Dec showed that, and four blind judges found nobody at home
##   AO_CLOSE_FIT=1: each material with the smaller program it has in the game (look/program_fit.gd); without it the whole one, so that values can be laid over it.
##   AO_CLOSE_DARK=0.1: under a roof of rock, no sun and this share of the water's light (WorldRoot.roof_light). AO_CLOSE_DEPTH=2: how deep it hangs (m; 1.1). AO_CLOSE_CROWD=80: so many of its school behind it (needs AO_CLOSE_HEAD for their lamps)
##   AO_CLOSE_SERVE=FILE: stay open when done (the world takes minutes to stand, a picture seconds) and take the next order when FILE appears: a JSON
##   {"out", "ids", "views", "set", "head"}, all but out as last time when left out. Fish and their shaders are read again from the disk
##   (run --import first for a new export). "quit": true ends it. FILE is removed when taken (between two pictures: it cuts the order before it short); OUT_DIR/done is written when an order is finished.
##   AO_CLOSE_LIGHT=calm_garden_keyframe: the light a level's manifest gives (world_dress/<name>.json: sun, hour, water), over a bare sand floor at that level's depth, the fish 2 m above it
##   (AO_CLOSE_TURN=90 turns the place under the sun: a face met head-on is lit from behind when the sun lies on the flank; unless AO_CLOSE_DEPTH says): a coat judged only in the noon pool can turn rusty or pale where the game shows it.
##   It stands in the sun; AO_CLOSE_SHADE=1 leaves the level's broad drifting shades where they fall (since 26 Dec the calm garden's lies on this spot).
##   AO_CAUS_T=7: the sun's moving net on it held at this second (also "net" in an order), so that two pictures to be compared are lit alike: left running, one fish may stand in a
##   bright knot of the net and the other in a dark cell, two and a half times apart (25 Dec: a new coat looked bleached beside the old one, and only the net had moved).
## Out: OUT_DIR/<id>_<view>.png
extends SceneTree

var CreatureMesh = load("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const VIEWS := {        # direction from the fish to the eye (x = ahead of it), distance in body lengths, aim along the body (0 = snout)
	"gill": [Vector3(-0.6, 0.06, 1), 0.34, 0.33],      # (the gill opening from a little behind, where its inside shows most on a breath)
	"pect": [Vector3(0.35, 0.12, 1), 0.3, 0.36], 	"tail": [Vector3(-0.35, 0.12, 1), 0.36, 0.9],
	"side": [Vector3(0.05, 0.02, 1), 0.42, 0.15], "q": [Vector3(0.75, 0.1, 0.72), 0.42, 0.12], "front": [Vector3(1, 0.04, 0.16), 0.42, 0.1],
	"half": [Vector3(0.45, 0.12, 0.9), 1.55, 0.48], "far": [Vector3(0.3, 0.1, 1), 6.0, 0.48], "school": [Vector3(0.1, 0.05, 1), 10.0, 0.48], "below": [Vector3(0.5, -0.5, 0.7), 0.7, 0.15],
	"row": [Vector3(0.0, 0.0, 1), 1.5, 0.0],
	"eye": [Vector3(0.05, 0.02, 1), 5.0, 0.0, 34.0], "eyeq": [Vector3(0.75, 0.1, 0.72), 5.0, 0.0, 34.0],      # (its eye alone, from so many eye radii)
	"nose": [Vector3(0.75, 0.1, 0.72), 3.0, 0.0, 34.0],      # (its nostrils, two eye radii before the eye)
	"stern": [Vector3(-0.1, 0.06, 1), 1.4, 0.92, 17.0], "sternq": [Vector3(-0.85, 0.16, 0.7), 1.4, 0.92, 18.0], "fan": [Vector3(-0.3, 0.06, 1), 1.4, 0.94, 25.0], "fanq": [Vector3(-0.85, 0.16, 0.7), 1.4, 0.95, 24.0],      # (the root of the tail and the tail whole, each from the side and from behind)
	"back": [Vector3(0.45, 0.42, 1), 1.0, 0.42, 26.0],      # (where the back fin stands on the back)
	"top": [Vector3(0.3, 1, 0.05), 1.7, 0.4, 26.0], "nape": [Vector3(0.75, 0.9, 0.3), 0.8, 0.28, 26.0],      # (from above: how the marks cross the back)
	"keel": [Vector3(0.3, -1, 0.35), 2.4, 0.45, 26.0],      # (from below: a fish that tips on its nose to feed shows its belly)
	"face": [Vector3(0.62, 0.06, -0.8), 0.36, 0.13],
	"mouth": [Vector3(0.4, 0.03, 1), 0.95, 0.075, 14.0], "chin": [Vector3(0.85, -0.5, 0.65), 1.05, 0.11, 16.0], "throat": [Vector3(0.3, -0.75, 0.75), 1.15, 0.18, 20.0],      # (lips and their corner; under the chin from ahead; the gill covers' meeting from below: through a longer lens, so that nothing swells)
	"ahead": [Vector3(1, 0.03, 0.0), 2.4, 0.1, 17.0],      # (head-on, to lay beside a living fish met head-on: how wide, where the eyes sit and whether they lean in)
	"meet": [Vector3(1, 0.06, 0.12), 2.4, 0.1, 17.0], "photo": [Vector3(1, 0.47, 0.0), 2.4, 0.08, 11.0],      # (as divers photograph a face: from 25 degrees above)
	 "greet": [Vector3(1, 0.36, 0.25), 2.4, 0.12, 17.0], "turn": [Vector3(0.75, 0.08, 0.72), 2.4, 0.38, 21.0], "whole": [Vector3(0.12, 0.04, 1), 2.4, 0.56, 24.0], "all": [Vector3(0.12, 0.04, 1), 2.8, 0.66, 28.0],
	"tall": [Vector3(0.12, 0.04, 1), 2.8, 0.66, 37.0], "tallturn": [Vector3(0.75, 0.08, 0.72), 2.4, 0.42, 34.0], "wings": [Vector3(0.12, 0.04, 1), 5.6, 0.7, 44.0], "wingsturn": [Vector3(0.75, 0.08, 0.72), 5.6, 0.6, 42.0], "wingsmeet": [Vector3(1, 0.06, 0.12), 5.6, 0.4, 40.0],      # (a fish three times as tall as it is long: a young batfish)
	"tallmeet": [Vector3(1, 0.06, 0.12), 2.4, 0.1, 30.0], "hero": [Vector3(0.42, -0.16, 1), 2.8, 0.6, 38.0]}      # (their own lens, degrees)
var SETTLE := int(OS.get_environment("AO_CLOSE_SETTLE")) if OS.get_environment("AO_CLOSE_SETTLE") != "" else 40      # frames a picture stands before it is taken (TAA wants 16)
const SETTLE_STEP := 14      # the same fish in the same view, its head moved on

var out := ""
var ids: PackedStringArray
var g: GameRoot
var cam: Camera3D
var jobs := []
var views: PackedStringArray
var idle := false
var ji := -1
var hold := 0
var shown: MultiMeshInstance3D
var assets := {}
var home := Vector3.INF      # where the pictures are taken from the girl's place, read once
var away := Vector3.ZERO

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]; ids = a[1].split(","); DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(int(a[2]) if a.size() > 2 else 1280, int(a[3]) if a.size() > 3 else 720)
	root.use_taa = OS.get_environment("AO_CLOSE_TAA") != "0"      # as the game draws (FSR1 + TAA): without it every edge and every ray thinner than a pixel stands as a row of beads the game never shows (23 Dec)
	var place := OS.get_environment("AO_CLOSE_LEVEL")
	if place != "": level = KitPlay.new(); level.g = KitPlay.make_game(place); g = level.g; root.add_child.call_deferred(level); views = a[4].split(",") if a.size() > 4 else PackedStringArray(["turn"]); _order(); return      # (_in_level, once it stands)
	g = GameRoot.new(); g.blockout = true; g.use_sea = true; g.blockout_station = "lagoon pool 2.4 m"
	root.add_child.call_deferred(g)
	g.ready.connect(func():      # (the fish's materials read the world's shader globals: not before it stands)
		views = a[4].split(",") if a.size() > 4 else PackedStringArray(["side", "q", "front", "half", "far"]); _order()
		cam = Camera3D.new(); cam.far = 400.0; cam.near = 0.02; g.add_child(cam); g.world_root.attach_camera(cam); cam.current = true; g.cam.current = false
		_level_light(OS.get_environment("AO_CLOSE_LIGHT")); _hold_net(OS.get_environment("AO_CAUS_T"))
		for r in g.find_children("*", "AnimatableBody3D", true, false): if "species" in r: r.visible = false      # (the grey whale swims its loop: behind one picture of a pair and not the other)
		g.mounts.set_mount("camera", false); g.girl.visible = false)      # (the game's camera rig set its own lens, 74 degrees, every tick: until 24 Dec every close-up was a wide-angle one)

## AO_CLOSE_LEVEL=res://sandboxes/calm_garden/profile.json AO_CLOSE_AT="-0.3,-0.3,-7.9" (metres east, north, up from the water): the fish hangs in the level itself, with its water, light and film, and what
## stands behind it. Slow to open (minutes, 9 to 12 GB); the word on how a fish looks in the game. The bare floor of AO_CLOSE_LIGHT is for quick work: from 24 to 26 Dec its film was not the level's and nobody saw it.
var level: KitPlay
func _in_level() -> void:
	cam = g.cam; g.mounts.set_mount("camera", false); g.girl.visible = false; root.use_taa = OS.get_environment("AO_CLOSE_TAA") != "0"; root.size = Vector2i(int(OS.get_cmdline_user_args()[2]), int(OS.get_cmdline_user_args()[3])); cam.near = 0.02
	for c in level.find_children("*", "CanvasLayer", true, false): c.visible = false
	var q := OS.get_environment("AO_CLOSE_AT").split(","); home = Vector3(float(q[0]), LagoonWaterField.SURFACE_Y + float(q[2]), -float(q[1])); _hold_net(OS.get_environment("AO_CAUS_T"))

## AO_CLOSE_SUN=1 (also "sun" in an order): where the fish stands in the level's broad drifting gaps of sun (adapters/godot/sun_map.gd), held there: 1 = in full sun (unless said), 0 = in the shade between them,
## "run" = as they drift. The calm garden takes 84 % of its sun away between the gaps and they pass in a minute or two: until 27 Dec one picture stood in the sun and the next in the shade, one and the same yellow
## back read L* 62 and 84, and an old and a new coat could not be told from a change of light.
func _hold_sun(share: String) -> void:
	var map: SunMap = g.world_root.sun_map
	if not is_instance_valid(map): return
	map.held_time = -1.0
	if share == "run" or float(SunMap.level.get("clouds", 0.0)) <= 0.0: return
	var C: Array[Vector3] = []; var code := FileAccess.get_file_as_string("res://look/sun_map.gdshader").get_slice("const vec3 C[5]", 1).get_slice(";", 0)
	for m in RegEx.create_from_string("vec3\\((-?[\\d.]+), (-?[\\d.]+), (-?[\\d.]+)\\)").search_all(code): C.append(Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3))))
	var up: float = g.world_root.water.level; var sun: Vector3 = g.world_root._sun_w; var edge: Vector2 = SunMap.level.get("cloud_edge", SunMap.GAP_EDGE); var want := clampf(float(share), 0.0, 1.0)
	var e := (SunMap.entry(home + away, up, sun) - SunMap.entry(SunMap.level.get("cloud_at", Vector3.ZERO) + Vector3(0, up, 0), up, sun)) / float(SunMap.level.get("cloud_m", 16.0)); var best := -INF; var at := 0.0; var got := 0.0
	for t in 1000:
		var x := 0.0
		for c in C: x += cos(TAU * (c.x * e.x + c.y * e.y - c.z * (t - float(SunMap.level.get("cloud_t", 0.0))) / 1000.0)) / 5.0
		var open := smoothstep(edge.x, edge.y, x); var fit := -absf(open - want) + 0.001 * (x if want > 0.5 else -x)      # (as deep in the gap, or in the shade, as it comes)
		if fit > best: best = fit; at = t; got = open
	map.held_time = at; print("CLOSE SUN %.2f held at %d s" % [got, at])

func _hold_net(at: String) -> void:
	if at == "": return
	g.world_root.caustics.frozen_time = float(at)
	# the sun's net on a fish itself runs on the shaders' TIME (look/creature_light sun_under), which nothing held: the same fish stood in the sun in one picture and in the shade in the next,
	# a third of its brightness apart (25 Dec, pairs of an old and a new coat could not be told from a change of light). A TIME that rolls over at once stands still.
	ProjectSettings.set_setting("rendering/limits/time/time_rollover_secs", 1.0 / 64.0)

func _level_light(name: String) -> void:
	if name == "": return
	var says: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/%s.json" % name)); var deep := float(says.get("water", {}).get("depth", 6.0))
	if OS.get_environment("AO_CLOSE_TURN") != "": says.sun.turn = float(says.sun.turn) + float(OS.get_environment("AO_CLOSE_TURN"))
	if OS.get_environment("AO_CLOSE_SHADE") != "1": says.sun.clouds = 0.0      # (in the sun between a level's drifting shades: where they fall changes with every step of the level's light, and a fish drawn today stood in the sun, tomorrow in the shade)
	WorldRoot.set_light(says, Transform3D(Basis.IDENTITY, Vector3.UP * (LagoonWaterField.SURFACE_Y - deep)), self); g.world_root.hours = float(says.get("moment", {}).get("hour", g.world_root.hours))
	away = Vector3(600, 0, 0)      # (clear of the pools: their floors would stand over it)
	var sand := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.78, 0.7, 0.58); m.roughness = 0.95
	sand.mesh = pl; sand.material_override = m; sand.position = Vector3(g.girl.body.global_position.x, LagoonWaterField.SURFACE_Y - deep, g.girl.body.global_position.z) + away; g.add_child(sand)
	g.world_root.use_world_height(Floor.new(deep))      # (the world asks how deep the sea is under the eye, and 600 m out it was the open ocean's: its water, and Godot's film in place of the level's own, which greys every bright yellow: 26 Dec)
	if OS.get_environment("AO_CLOSE_DEPTH") == "": OS.set_environment("AO_CLOSE_DEPTH", str(deep - 2.0))

## AO_CLOSE_LIGHT: the bare floor under the fish, as the world's height record gives it.
class Floor:
	var surface_y := LagoonWaterField.SURFACE_Y; var deep: float
	func _init(d: float) -> void: deep = d
	func y_at(_x: float, _z: float, _r: float) -> float: return surface_y - deep

func _order() -> void:
	jobs = []; ji = -1
	for id in ids:
		for v in views:
			for t in OS.get_environment("AO_CLOSE_SET").split("|"):
				var hs := _heads()
				for h in hs.size(): jobs.append([id, v, t, hs[h], h])

## AO_CLOSE_SERVE: the next order, if one lies there.
func _serve(file: String) -> void:
	if not FileAccess.file_exists(file): return
	var o = JSON.parse_string(FileAccess.get_file_as_string(file)); DirAccess.remove_absolute(file)
	if not o is Dictionary: return
	if o.get("quit", false): quit(0); return
	out = o.get("out", out); DirAccess.make_dir_recursive_absolute(out)
	if o.has("ids"): ids = String(o.ids).split(",")
	if o.has("views"): views = String(o.views).split(",")
	if o.has("set"): OS.set_environment("AO_CLOSE_SET", o.set)
	if o.has("head"): OS.set_environment("AO_CLOSE_HEAD", o.head)
	_hold_net(str(o.get("net", "")))
	if o.has("sun"): OS.set_environment("AO_CLOSE_SUN", str(o.sun))
	OS.set_environment("AO_CLOSE_ROW", String(o.get("row", ""))); OS.set_environment("AO_CLOSE_WHO", String(o.get("who", ""))); OS.set_environment("AO_CLOSE_FINS", String(o.get("fins", ""))); OS.set_environment("AO_CLOSE_FOLD", String(o.get("fold", ""))); if o.has("crowd"): OS.set_environment("AO_CLOSE_CROWD", str(int(o.crowd)))
	var sh: Shader = load("res://fish/creature_school.gdshader"); var inc := FileAccess.get_file_as_string("res://fish/creature_school.gdshader")
	if sh.code != inc: sh.code = inc; ProgramFit._made.clear(); ProgramFit._texts.clear(); print("CLOSE new shader text")      # (the fitted programs are kept by the shader, not by its text: they stayed the old ones)
	if not o.get("reload", true): _order(); hold = 0; idle = false; print("CLOSE ORDER ", o); return      # (the same files: nothing is read again, each reading keeps its memory)
	assets = {}
	for id in ids:
		var d: String = CreatureMesh.dir_of(id.get_slice("@", 0))
		for f in DirAccess.get_files_at(d): if f.ends_with(".glb"): ResourceLoader.load(d + f, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
	_order(); hold = 0; idle = false; print("CLOSE ORDER ", o)

func _next() -> bool:
	ji += 1
	if ji >= jobs.size(): return false
	var id: String = jobs[ji][0]; var at_lod := int(id.get_slice("@", 1)) if "@" in id else -1; var key := id.get_slice("@", 0)
	if not assets.has(key): assets[key] = CreatureMesh.load_species(key)
	var s: Dictionary = assets[key]
	if s.is_empty(): push_error("no such fish: " + key); quit(2); return false
	if shown != null: shown.queue_free()
	if home == Vector3.INF: home = g.girl.body.global_position      # (once: she drifts while the pictures are taken, and a fish of 7 cm stood in a bright knot of the light net in one and in a dark cell in the next, 25 Dec)
	var sun_ := OS.get_environment("AO_CLOSE_SUN"); _hold_sun(sun_ if sun_ != "" else "1")
	var at: Vector3 = home + away; var bl: float = s.bl_m
	if level == null: at = Vector3(at.x + 3.0, g.world_root.water.level - (float(OS.get_environment("AO_CLOSE_DEPTH")) if OS.get_environment("AO_CLOSE_DEPTH") != "" else 1.1), at.z + 3.0)
	shown = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = s.meshes[at_lod if at_lod >= 0 else (0 if s.meshes.size() < 4 else 3)]; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * bl), at)); mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	_set_terms(mm, String(jobs[ji][2]))
	if OS.get_environment("AO_CLOSE_FIT") == "1": for q in CreatureMesh.materials(mm.mesh): ProgramFit.fit(q)
	# company: the rest of a school behind it, each its own way and blink (a light organ is judged by its school, not by one lamp)
	# AO_CLOSE_ROW="114,116,103,112" with the view "row": these fish by number side by side, in twos up to four and in fours past that, nobody else
	var row := OS.get_environment("AO_CLOSE_ROW").split(",", false); var cols := 2 if row.size() < 5 else 4
	var crowd := row.size() - 1 if row.size() > 0 else int(OS.get_environment("AO_CLOSE_CROWD")); var rng := RandomNumberGenerator.new(); rng.seed = 7
	if crowd > 0:
		mm.instance_count = 1 + crowd; mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * bl), at)); mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
		for i in crowd:
			var out := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.55, 0.6), rng.randf()); var far := lerpf(4.0, 34.0, out.z * out.z)      # body lengths off, away from the eye
			if row.size() > 0: mm.set_instance_transform(i + 1, Transform3D(Basis().scaled(Vector3.ONE * bl), at + Vector3(-1.32 * ((i + 1) % cols), -0.56 * ((i + 1) / cols), 0) * bl)); mm.set_instance_custom_data(i + 1, Color(0, 0, 0, 0)); continue
			var dir := -(VIEWS[jobs[ji][1]][0] as Vector3).normalized(); var side := dir.cross(Vector3.UP).normalized()
			mm.set_instance_transform(i + 1, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)) .scaled(Vector3.ONE * bl * rng.randf_range(0.8, 1.1)), at + (dir * far + side * out.x * far * 0.75 + Vector3.UP * out.y * far * 0.75) * bl)); mm.set_instance_custom_data(i + 1, Color(rng.randf() * TAU, 1.0, 0.0, 0.5))
	var hs := String(jobs[ji][3])
	if hs != "still" and s.swim.has("head_motion"):
		var turn := views.find(jobs[ji][1]) + 5 * ids.find(jobs[ji][0]); var hm := HeadMotion.new(s.swim, 1 + crowd, 1 + turn); var d := Color(0, 0, 0, 0); var seat := 0.0; var hard := 0.0
		for i in crowd: hm.put_light(0, i + 1, float(rng.randf() < 0.75), i + 1)
		if hs == "":      # as a living one hangs there: somewhere in its breath, each view and each fish at another moment, its near eye on whoever looks at it
			hm.hold_acts()
			var way: Vector3 = VIEWS[jobs[ji][1]][0]; var to := way if absf(way.normalized().z) < 0.7 else Vector3(HeadMotion.GAZE_REST.x, HeadMotion.GAZE_REST.y, signf(way.z)) * Vector3(HeadMotion.GAZE_FAR, HeadMotion.GAZE_FAR, 1.0)      # (seen from the side it looks where it swims: at the viewer, its pupil stood in the middle and stared)
			for f in 70 + 23 * turn: hm.look(0, to); hm.advance(1.0 / 30.0)
			d = hm.now(0); hm.put_gaze(0, 0, hm.gaze(0), hm.skin(0)); seat = HeadMotion.seat(hm.stand(0)); hard = hm.pull(0)
		elif "@" in hs: d = hm.drives(hs.get_slice("@", 0), float(hs.get_slice("@", 1)))
		else:
			for j in 4: d[j] = float(hs.get_slice("/", j))
			if hs.get_slice_count("/") > 5: var gz := Vector2(float(hs.get_slice("/", 4)), float(hs.get_slice("/", 5))); hm.put_gaze(0, 0, Color(gz.x, gz.y, gz.x, gz.y))
		# AO_CLOSE_WHO=7: fish number 7 (and 8, 9 ... behind it) instead of the species itself; AO_CLOSE_FINS="1.8/0.4/1/1": how far its side fins stand off (and "/-0.5/-0.5" more: how far their tips hang behind)
		var who := OS.get_environment("AO_CLOSE_WHO"); var whos := PackedInt64Array(); for i in 1 + crowd: whos.append(int(row[i]) if row.size() > 0 else int(who) + i)
		var fo := OS.get_environment("AO_CLOSE_FINS"); if fo != "": for i in (1 + crowd if row.size() > 0 else 1): hm.put_fins(0, i, Color(float(fo.get_slice("/", 0)), float(fo.get_slice("/", 1)), float(fo.get_slice("/", 2)), float(fo.get_slice("/", 3))), Vector2(float(fo.get_slice("/", 4)), float(fo.get_slice("/", 5))) if fo.get_slice_count("/") > 5 else Vector2.ZERO)
		# AO_CLOSE_FOLD="1/0.8/0.8/0.5": back fin's spines, its soft rays, belly fin, tail folded; unsaid, as a cruising fish in the game holds them ("0/0/0/0": all spread, as built. Every close picture until
		# 25 Dec showed that, and two blind judges called the back fins sails)
		var fu := OS.get_environment("AO_CLOSE_FOLD"); var fold := Color(float(fu.get_slice("/", 0)), float(fu.get_slice("/", 1)), float(fu.get_slice("/", 2)), float(fu.get_slice("/", 3))) if fu != "" else HeadMotion.FOLD_CRUISE
		for i in (1 + crowd if row.size() > 0 else 1): hm.put_unpaired(0, i, fold)
		var wt: ImageTexture = CreatureMesh.who_table(whos, {}, 0.0 if who == "" and row.size() == 0 else 1.0)
		if hs.get_slice_count("/") > 7: seat = HeadMotion.seat(float(hs.get_slice("/", 7)))
		if hs == "": hm.put_head(0, 0, 0)
		else: hm.put(0, 0, d); hm.put_mouth(0, 0, HeadMotion.at_rest(d))
		hm.put_light(0, 0, 1.0, 0, hard, seat, float(hs.get_slice("/", 6)) if hs.get_slice_count("/") > 6 else hm.corner(0) if hs == "" else 0.0); hm.flush(); for q in CreatureMesh.materials(mm.mesh): q.set_shader_parameter("head_tex", hm.tex); q.set_shader_parameter("who_tex", wt)
	shown.multimesh = mm; shown.custom_aabb = AABB(at - Vector3.ONE * 5.0, Vector3.ONE * 10.0); g.add_child(shown)
	# its shadow is thrown as the game throws it (adapters/godot/school_node.gd): by the school's own light copy, not by the near fish itself. Thrown by itself, a thin belly fin lay
	# in its own shadow every other point of the shadow's map: small bricks of light and dark no player ever saw (25 Dec)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var shade := MultiMeshInstance3D.new(); var sm: MultiMesh = mm.duplicate(); sm.instance_count = 0; sm.mesh = s.meshes[mini(2, s.meshes.size() - 1)]; sm.instance_count = mm.instance_count
	for i in mm.instance_count: sm.set_instance_transform(i, mm.get_instance_transform(i)); sm.set_instance_custom_data(i, mm.get_instance_custom_data(i))
	shade.multimesh = sm; shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; shade.custom_aabb = shown.custom_aabb; shown.add_child(shade)
	var v: Array = VIEWS[jobs[ji][1]]; var aim := at + Vector3((0.5 - v[2]) * bl, 0, 0) if jobs[ji][1] != "row" else at + Vector3(-0.66 * (cols - 1), -0.28 * (ceili(row.size() / float(cols)) - 1), 0) * bl
	if String(jobs[ji][1]).begins_with("eye") or jobs[ji][1] == "nose":
		for k in mm.mesh.get_surface_count():
			var se = mm.mesh.surface_get_material(k).get_shader_parameter("seat_eye")
			if se != null and se.w > 0.0: aim = mm.get_instance_transform(0) * Vector3(se.x, se.y, se.z); v = [v[0], float(v[1]) * se.w, 0.0, v[3]]; aim.x += 2.0 * se.w * bl if jobs[ji][1] == "nose" else 0.0; break
	g.world_root.cam_attr.frustum_near = minf(0.02, 0.1 * float(v[1]) * bl)      # (the lens's own near limit, 2 cm, wins over cam.near: it cut an 8 cm fish's cheek open)
	cam.fov = float(v[3]) if v.size() > 3 else 50.0; g.world_root.set_fov(cam.fov); cam.look_at_from_position(aim + (v[0] as Vector3).normalized() * (float(v[1]) if jobs[ji][1] != "row" else 0.62 * cols) * bl, aim, Vector3.UP); 
	var dark := OS.get_environment("AO_CLOSE_DARK")
	if dark != "": g.world_root.roof_light = float(dark)
	g.world_root.apply(cam.global_position.y)
	if ji == 0: print("sun %.0f degrees up, film %.2f, floor %.1f m under the eye's surface" % [rad_to_deg(asin(clampf(g.world_root._sun_w.y, -1.0, 1.0))), g.world_root.agx_fx.film, g.world_root.floor_depth_at(cam.global_position.x, cam.global_position.z)])
	if dark != "": g.world_root.light.visible = false
	hold = SETTLE if ji < 2 or jobs[ji][0] != jobs[ji - 1][0] or jobs[ji][1] != jobs[ji - 1][1] else SETTLE_STEP
	return true

func _done() -> void:
	print("CLOSE DONE"); FileAccess.open(out.path_join("done"), FileAccess.WRITE).store_string("ok")
	if OS.get_environment("AO_CLOSE_SERVE") == "": quit(0)
	else: idle = true

## One variant's shader values on a copy of the fish's materials: "name=value,fins:name=value" (body and fins, or the material named).
func _value(t: String) -> Variant:      # one number, or a vector written 1/2/3
	var n := t.split_floats("/"); return n[0] if n.size() == 1 else Vector2(n[0], n[1]) if n.size() == 2 else Vector3(n[0], n[1], n[2]) if n.size() == 3 else Vector4(n[0], n[1], n[2], n[3])

func _set_terms(mm: MultiMesh, terms: String) -> void:
	if terms == "": return
	mm.mesh = mm.mesh.duplicate()
	for i in mm.mesh.get_surface_count():
		var m0 = mm.mesh.surface_get_material(i)
		if not (m0 is ShaderMaterial) or m0.get_shader_parameter("cl_own_fill") == null: continue
		var see = m0.get_shader_parameter("fin_see"); var fins: bool = see != null and float(see) > 0.0; var gaze = m0.get_shader_parameter("eye_gaze"); var eye: bool = gaze != null and float(gaze) > 0.0; var sm: ShaderMaterial = m0.duplicate(); mm.mesh.surface_set_material(i, sm)
		var last := sm
		while last.next_pass: last.next_pass = last.next_pass.duplicate(); last = last.next_pass
		for kv in terms.split(",", false):
			var key := kv.get_slice("=", 0); var of := key.get_slice(":", 0) if ":" in key else ""
			if of == "" or (of == "eye" and eye) or (of != "eye" and (of == "fins") == fins): for q in CreatureMesh.materials_of(sm): q.set_shader_parameter(key.get_slice(":", 1) if of != "" else key, _value(kv.get_slice("=", 1)))

## AO_CLOSE_HEAD's parts; "act:SECONDS:breathe=0,feed=1.7,yawn=3" = a clip: the fish breathing all through, each act begun at its time, 24 pictures a second.
func _heads() -> PackedStringArray:
	var e := OS.get_environment("AO_CLOSE_HEAD")
	if not e.begins_with("act:"): return e.split(",")
	var out_ := PackedStringArray(); var hm: HeadMotion = null; var acts := e.get_slice(":", 2).split(",")
	var s: Dictionary = CreatureMesh.load_species(ids[0].get_slice("@", 0)); assets[ids[0].get_slice("@", 0)] = s; hm = HeadMotion.new(s.swim, 1); hm.hold_acts()
	for f in int(float(e.get_slice(":", 1)) * 24.0):
		for a in acts: if absf(float(a.get_slice("=", 1)) - f / 24.0) < 0.5 / 24.0: hm.play(0, a.get_slice("=", 0))
		var d := hm.now(0); out_.append("%.4f/%.4f/%.4f/%.4f" % [d.r, d.g, d.b, d.a]); hm.advance(1.0 / 24.0)
	return out_

func _name(j: Array) -> String:
	var v := "" if j[2] == "" else "_v%d" % OS.get_environment("AO_CLOSE_SET").split("|").find(j[2])
	var h := "" if j[3] == "" else "_h%03d" % int(j[4])
	return "%s_%s%s%s" % [String(j[0]).replace("@", "_L"), j[1], v, h]

func _process(_d: float) -> bool:
	if level != null and cam == null and g.ready_done and level.kit != null: _in_level()
	if g == null or not g.ready_done or cam == null: return false
	if idle: _serve(OS.get_environment("AO_CLOSE_SERVE")); return false
	if hold == 0:
		if ji >= 0: root.get_texture().get_image().save_png(out.path_join(_name(jobs[ji]) + ".png")); print("CLOSE ", jobs[ji])
		var next := OS.get_environment("AO_CLOSE_SERVE"); if next != "" and FileAccess.file_exists(next): _serve(next); return false      # (a new order need not wait for the rest of this one)
		if not _next(): _done()
		return false
	hold -= 1
	return false
