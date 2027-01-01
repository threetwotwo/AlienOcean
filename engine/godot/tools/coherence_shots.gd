## Coherence shots 0.2.0 (thread "Raise the visual bar to coherence", 12 Dec 2026): the five scene cameras of plans/look/COHERENCE.md
## rendered through the game itself (TestLevel = scenes/test_level.tscn: GameRoot, the game preset, GrassField, the key-frame place,
## the girl, the game's two trevally schools), each as three aligned frames:
##   <view>.png        the game frame (the game camera with its underwater view, WorldRoot light, post)
##   <view>_mask.png   class mask: every mesh drawn flat in its class colour (CLASSES below), background black (water/sky)
##   <view>_depth.png  view distance, grey = metres / DEPTH_M (linear, written as exact sRGB bytes)
## The game is paused while a view is shot (its own clock pause, 0.6.0), so the three frames line up pixel for pixel. Read by tests/look_check.py coherence (LC4).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 5 --script res://tools/coherence_shots.gd -- \
##        <pieces_dir> <worldtex_dir> <dress_pieces_dir> <out_dir> [w h]
## 0.3.0 (13 Dec): the school camera backs off by the school's own spread, no fish of any school nearer than 4 m.
## 0.10.0 (22 Dec): AO_COH_PARTS=1 ranks what every part of a view takes to draw (cost.json, see PartGroups below).
## 0.4.0 (13 Dec): coral meshes drawn by kind in the mask (staghorn / brain / table, blue family; look_check counts them as coral and reports C5px per kind, report only).
## 0.5.0 (13 Dec): MSAA off by default. With 4x MSAA every silhouette against water got a dotted 1-px bright rim and rock detail
##        read softer; the game has no MSAA (FSR1 + TAA). Key A/B: papers/process/coherence/style_a1/a15/msaa_rim_ab.png.
## 0.6.0 (20 Dec): the game's own pause (SimClock.paused + the sea's hold), not SceneTree.paused, which froze every camera-following
##   system at the girl's eye for the fixed views (see _hold).
## 0.5.3 (20 Dec): fixed views stand on the dress's seat-time ground heights (DressCell.cam: GROUND_MASK, items excluded), not on
## on_sand(), which hit any collider under the camera (the gate camera sat on the arch in some runs, on the sand in others).
## 0.5.2 (14 Dec): AO_COH_VIEWS no longer drops views from the run: every view is still set up and waited out, only the
##   listed ones are saved. Shader TIME (grass sway, caustics, swim waves) and the TAA jitter phase run on the frame count, so a
##   subset run shot its views at other times than the full run: 24 % of the gate frame differed with no change (gate,wide alone).
## 0.5.1 (13 Dec): AO_TAA=1 turns TAA on (the game on the Mac runs FSR1 + TAA); every blind pair since A22 renders with it. AO_AO picks the AO mode.
## FIXED SHOT SETTINGS (12 Dec, after the aquarium thread found cloud previews shot before TAA settles): settle 48 frames per
## view, no MSAA (0.5.0; AO_MSAA=4 for 4x), rendered at 1.5x and filtered down (AO_COH_SS). Every coherence/style critique uses these.
## Env: AO_HOUR (default 10.5), AO_COH_SWIM (seconds the girl swims before the shots, default 6), AO_COH_SETTLE (frames per view
##      before saving, default 48: SDFGI and TAA settle), AO_COH_SS (supersample factor, default 1.5), AO_MSAA=4 (4x MSAA; off by default since 0.5.0), AO_TAA=1 (TAA as the game, 0.5.1), AO_AO=ssao|cortao|off, AO_COH_VIEWS (comma list, default all), AO_COH_FAULT=flatgirl|warmrock
##      (planted faults for LC4: the girl drawn unshaded white; the rocks lit by their own warm unshaded colour).
##      AO_STYLE=abzu|nemo is read by the owners' systems (plans/look/STYLE_AB.md switch contract); with AO_COH_STUDY=1 this tool
##      also overrides materials with its own STYLE STUDY (a whole-frame MOCK for the style pick, labelled as such; AO_COH_STUDY_SKIP=
##      rock,coral,... leaves the classes whose owners' candidates have landed) (12 Dec, Gary "do A and B and compare"): whole-scene material looks for a style pick,
##      not game code. abzu = flat colour fields, two soft light bands, one palette; nemo = soft-real lit materials, large painted
##      colour variation, subsurface + rim, no fine texture. AO_MSAA=4 turns on 4x MSAA (clean-pixel A/B).
##      AO_COH_LUT=<strip.png> (style A refine, 12 Dec): a palette-discipline LUT built by tools/palette_lut.py, set as the game
##      Environment's adjustment_color_correction (tonemap.glsl applies it last, in sRGB). A lever under test; the look thread moves
##      it into world_root once it passes. N*N x N strip, slice = blue along x, red within a slice, green down.
## 0.7.1 (22 Dec): AO_COH_CAMS=<json> adds cameras of your own, [{name, at, look, fov}] in layout coordinates: a close look at one spot.
## 0.9.0 (22 Dec, key frame lead): run it with --fixed-fps 5. The run-up (AO_COH_SWIM seconds of game) then takes 30 drawn frames, not 90:
##   the simulation still steps at 60 Hz (12 steps a frame), only the pictures nobody keeps are fewer. From the hold on, time runs at
##   1/15 s a frame as before, whatever the flag says (sway, caustics and TAA settle as they always did). --fixed-fps 15 works as it did.
##   Views that AO_COH_VIEWS leaves out are waited out as before but not drawn (about 3 minutes less each in the cloud).
## 0.11.0 (24 Dec, reef thread, for the look check's lagoon_key view, tests/run_look_check.sh): AO_COH_FAULT=coralpaint saves each view a second time as <view>_fault.png with the reef's
##   colour ramp off (every small coral in its file's own paint), in the same run. AO_COH_BARE=1 leaves out the girl and the schools, so the picture
##   is the place alone. A run ends after the last view AO_COH_VIEWS asks for.
## 0.7.0 (22 Dec): random swimmer views (tools/roam_views.gd) in place of the authored cameras: AO_COH_ROAM="<seed>:<zone>:<n>[,...]",
##   zone garden | islands | flats, or "@<views.json of an earlier run>" = the same places again after a layout change (AO_COH_ROAM_KEEP=1 keeps the fixed cameras in the run too). The girl (a stand-in body) is hidden: these views judge the place. AO_COH_SCAN=1 saves only
##   class mask + depth, 3 frames a view with the flat materials put on once, so hundreds of views can be measured
##   (tests/roam_check.py). Writes views.json beside the frames.
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Roam := preload("res://tools/roam_views.gd")
const DEPTH_M := 64.0
const VIEW_DT := 1.0 / 15.0
# class -> [sRGB colour (bytes), path patterns]. First match wins. Order matters (rubble before coral).
const CLASSES := [
	["girl", Color8(0, 255, 255), ["ActorRig"]],
	["fish", Color8(255, 0, 255), ["@school"]],
	["shell", Color8(255, 128, 0), ["ShellBeds"]],
	["grass", Color8(255, 255, 0), ["seagrass", "Grass"]],
	["rock", Color8(0, 255, 0), ["SB_Bommie", "SB_Skirt", "v8_head_", "v8_bommie_", "v8_pinnacle_", "rubble", "Rock", "Wall"]],
	["coral", Color8(0, 0, 255), ["kf_", "LG_boulder", "LG_brain", "LG_finger", "LG_staghorn", "LG_table", "colony", "Coral"]],
	["sand", Color8(255, 0, 0), ["LG_floor", "ReefSeabed", "Terrain", "terrain", "Seabed", "floor"]],
]
## coral kinds (0.4.0): coral meshes are drawn in the mask by kind (blue-family colours); look_check counts them all as coral and
## reports C5px per kind (the coral bar is per kind). First matching pattern wins; anything else stays plain coral blue.
const CORAL_KINDS := [["staghorn", Color8(0, 60, 255), ["staghorn"]], ["brain", Color8(0, 120, 255), ["brain"]], ["table", Color8(0, 180, 255), ["table"]]]
const HIDE := ["UnderwaterView", "Motes", "Bubbles", "_shadow", "SeaSurface", "GodRay"]

var MANIFEST := OS.get_environment("AO_DRESS") if OS.get_environment("AO_DRESS") != "" else "res://world_dress/lagoon_v8.json"   # the game default (TestLevel.DEFAULT_DRESS, 18 Dec)
var lvl: TestLevel
var g: GameRoot
var t0 := 0.0              # game clock when the girl starts her swim
var out := ""
var dc: DressCell
var views := []            # [name, kind, a, b, vfov]
var vi := -1
var want_views := PackedStringArray()   # AO_COH_VIEWS: the views saved (empty = all); all views are still run (0.5.2)
var stage := ""
var wait := 0
var settle := 24
var swim := 6.0
var ladder := []           # AO_COH_LADDER="24,48": the same view saved also after so many frames, to see when its light has settled
var saved := {}            # node -> material_override
var hidden := []
var _reef_flat := {}
var _reef_pick := Callable()   # a cell makes its instances a few a frame, in the lit material: a scan puts the flat one on again for every view
var cam_env_saved = null
var cam_comp_saved = null
var school_ids := {}
var fault := ""
var out_size := Vector2i(960, 540)
var ss := 1.5

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[3]; DirAccess.make_dir_recursive_absolute(out)
	out_size = Vector2i(int(a[4]) if a.size() > 4 else 960, int(a[5]) if a.size() > 5 else 540)
	ss = float(OS.get_environment("AO_COH_SS")) if OS.get_environment("AO_COH_SS") != "" else 1.5
	root.size = Vector2i(roundi(out_size.x * ss), roundi(out_size.y * ss))
	Engine.max_physics_steps_per_frame = 16   # 0.9.0: a frame of the run-up may hold 12 steps (the default 8 would drop game time)
	settle = int(OS.get_environment("AO_COH_SETTLE")) if OS.get_environment("AO_COH_SETTLE") != "" else 48
	swim = float(OS.get_environment("AO_COH_SWIM")) if OS.get_environment("AO_COH_SWIM") != "" else 6.0
	fault = OS.get_environment("AO_COH_FAULT")
	for f in OS.get_environment("AO_COH_LADDER").split(",", false): ladder.append(int(f))
	if OS.get_environment("AO_COH_SCAN") == "1": root.disable_3d = true   # a scan never draws the lit scene: skip its shader builds (minutes in the cloud)
	# 0.2.0: shot through TestLevel, the game's own entry (scenes/test_level.tscn), so the frames show what the player sees:
	# its preset (shadow cascades and quality), GrassField in place of the seagrass tiles, its schools. 0.1.0 built GameRoot
	# directly and drew the old seagrass tiles the game never shows (surfaces thread, 12 Dec: round 1's grass verdict was partly
	# that). The asset folders, the hour and a window are passed the way the game reads them (env), before TestLevel is made.
	var envs := {"AO_PIECES": _res(a[0]), "AO_WORLDTEX": _res(a[1]), "AO_DRESS_PIECES": _res(a[2]), "AO_DRESS": MANIFEST,
		"AO_HOUR": "10.5", "AO_WINDOWED": "1", "AO_PRESET": "quality"}
	for k in envs:   # the folders always come from the arguments; hour, window and preset only when not set
		if OS.get_environment(k) == "" or k in ["AO_PIECES", "AO_WORLDTEX", "AO_DRESS_PIECES"]: OS.set_environment(k, envs[k])
	dc = DressCell.new(); dc.setup(MANIFEST, a[2])
	lvl = TestLevel.new(); root.add_child.call_deferred(lvl)
	_wait_ready.call_deferred()

static func _res(p: String) -> String:
	return p if p.begins_with("res://") or p.begins_with("/") else "res://" + p

func _wait_ready() -> void:
	while not lvl.ready_done: await process_frame
	g = lvl.game
	# v8 (13 Dec): reef cells grown for this manifest by reef life (tools/reef, preset lagoon_v8), loaded when AO_REEF_DIR names their folder
	var reef_dir := OS.get_environment("AO_REEF_DIR")
	if reef_dir != "" and reef_dir != "off" and lvl.reef_cells.is_empty():   # 18 Dec: TestLevel loads them itself now (AO_REEF_DIR + AO_REEF_LIB)
		for f in DirAccess.get_files_at(reef_dir):
			if f.ends_with(".scn"): root.add_child(load(reef_dir.path_join(f)).instantiate())
		print("COH reef cells from ", reef_dir)
	root.size = Vector2i(roundi(out_size.x * ss), roundi(out_size.y * ss))   # again: the game's window setup resets it
	if OS.get_environment("AO_TAA") == "1": root.use_taa = true   # 0.5.1: TAA as in the game on the Mac (half_res -> FSR1 + TAA); blind pairs run with it (stipple/jaggies were judging-only, 13 Dec)
	if lvl.ui != null: lvl.ui.visible = false       # the button prompts are not part of the picture
	# 0.6.1 (22 Dec): the sea pinned at its mean level, as lagoon_shots and surface_shots do and as the offline key frame is drawn
	# (AO_TIDE=1 follows the moons). The tide had raised these views' sea above the layout's 2.4 m, which drowned the arch top.
	print("COH sea level before pin %.3f m (hours %.2f)" % [g.world_root.water.level, g.clock.hours])
	if OS.get_environment("AO_TIDE") != "1":
		g.world_root.water.gain = 0.0; g.world_root.water.set_clock(g.clock.hours)   # no tide: level, depth and current all follow
	print("COH sea level %.3f m" % g.world_root.water.level)
	g.input_source = _input                          # the girl swims the lane (the game's pad otherwise)
	# the girl's lane: the manifest's girl_lane when it has one (v8 layouts move heads into v7c's lane), else v7c's
	var gl: Dictionary = dc.manifest.get("girl_lane", {"from": [0.5, -1.5, 1.0], "to": [-5.2, 7.4, 1.0]})
	var lane_b := dc.to_world(gl["to"]); var lane_a := dc.to_world(gl["from"])
	var d := lane_b - lane_a; d.y = 0.0; d = d.normalized()
	lvl.teleports.append({"name": "coherence", "feet": lane_a + Vector3(0, -0.2, 0), "yaw": atan2(-d.x, -d.z), "swim": true})
	lvl.teleport(lvl.teleports.size() - 1); lvl.teleports.pop_back()
	g.cam.pitch = -0.12
	t0 = g.clock.t
	var m: Dictionary = g._dress.manifest
	var want := OS.get_environment("AO_COH_VIEWS").split(",", false)
	var all := [["girl", "game", null, null, 0.0]]
	var cam_names := ["key", "gate", "wide"]
	if OS.get_environment("AO_DRESS_CAMS") != "": cam_names.append_array(DressCell.load_manifest(OS.get_environment("AO_DRESS_CAMS")).keys())   # 0.8.0: extra check cameras
	for cn in cam_names:
		var c: Dictionary = m.cams[cn]
		# 0.5.3 (20 Dec): the dress's own seat-time ground heights (GROUND_MASK, items excluded). on_sand() hit whatever collider was
		# under the camera when the shot ran (no mask), so the gate camera stood on the arch in some runs and on the sand in others.
		var dcam: Array = g._dress.cam(cn)
		all.append([cn, "fixed", dcam[0], dcam[1], float(c.vfov)])
	# the school camera: 4.5 m from the first school's home, on the key camera's side, a little below it
	var home: Vector3 = g.schools[0].home
	var kc: Vector3 = g._dress.cam("key")[0]
	var away := kc - home; away.y = 0.0; away = away.normalized()
	all.append(["school", "fixed", home + away * 4.5 + Vector3(0, -0.3, 0), home, 50.0])
	if "fish" in want: all.append(["fish", "fixed", home + away, home, 50.0])      # 0.9.0: one of the first school at arm's length and a half, from its side (AO_COH_FISH_M), only when asked for by name
	var roam := OS.get_environment("AO_COH_ROAM")
	if roam != "":
		await physics_frame; await physics_frame      # the seated pieces' colliders are in the space
		var log := []
		var rv := []
		for part in roam.split(",", false):
			if part.begins_with("@"): rv.append_array(Roam.again(g, part.substr(1), log)); continue   # "@<views.json>": the places of an earlier run
			var f := part.split(":")
			rv.append_array(Roam.draw(g, int(f[0]), int(f[2]), f[1], log))
		var only := OS.get_environment("AO_COH_ROAM_ONLY").split(",", false)   # some of the drawn places, by number: AO_COH_ROAM_ONLY="0,9"
		if not only.is_empty():
			var keep := []; var kl := []
			for i in rv.size():
				if str(i) in only: keep.append(rv[i]); kl.append(log[i])
			rv = keep; log = kl
		var kp := OS.get_environment("AO_COH_ROAM_KEEP")   # 1 = every fixed camera too, or some by name: "key,wide"
		all = (all if kp == "1" else all.filter(func(v): return v[0] in kp.split(",", false))) + rv
		var jf := FileAccess.open(out.path_join("views.json"), FileAccess.WRITE); jf.store_string(JSON.stringify(log, " ")); jf.close()
		print("COH roam views ", rv.size())
	var cams := OS.get_environment("AO_COH_CAMS")
	if cams != "":
		for c in JSON.parse_string(FileAccess.get_file_as_string(cams)): all.append([String(c.name), "fixed", g._dress.to_world(c.at), g._dress.to_world(c.look), float(c.fov)])
	if OS.get_environment("AO_COH_NOGI") == "1":   # every roam view once more at the end with the bounce light (SDFGI) off: is a dark place dark because its probes hold nothing?
		for v in all.duplicate():
			if String(v[0]).begins_with("r") and roam != "": all.append([v[0] + "_nogi"] + v.slice(1))
	for v in all:
		if ab != "" and not want.is_empty() and not v[0] in want: continue
		views.append(v)   # 0.5.2: every view runs, so each is shot at the same frame (TIME, TAA jitter) as in a full run
	want_views = want
	stage = "swim"

func _input(t: float):
	var k = Packet.new()
	if t - t0 < swim: k.move = Vector2(0, 0.5)
	return k

func _process(_d: float) -> bool:
	if stage == "" or g == null or not g.ready_done: return false
	match stage:
		"swim":
			if g.clock.t - t0 >= swim:
				for s in g.school_nodes:
					for x in s.find_children("*", "GeometryInstance3D", true, false): school_ids[x] = true
					if s is GeometryInstance3D: school_ids[s] = true
				_hold()
				_apply_style()
				if OS.get_environment("AO_COH_ROAM") != "" or OS.get_environment("AO_COH_BARE") == "1": g.girl.visible = false
				if OS.get_environment("AO_COH_BARE") == "1": for s in g.school_nodes: s.visible = false
				if OS.get_environment("AO_COH_SCAN") == "1": stage = "scan"; _scan()
				else: _next_view()
		"parts": _parts_step()
		"beauty", "fault", "ab", "ba", "mask", "depth":
			wait -= 1
			if stage == "beauty" and (settle - wait) in ladder and wait > 0 and not root.disable_3d: RenderingServer.frame_post_draw.connect(_save.bind("%s_f%d" % [views[vi][0], settle - wait], stage), CONNECT_ONE_SHOT)
			if wait == 0:
				if want_views.is_empty() or views[vi][0] in want_views:
					RenderingServer.frame_post_draw.connect(_save.bind(views[vi][0], stage), CONNECT_ONE_SHOT)
					if stage == "beauty": _count_cost(views[vi][0])
			elif wait < -2:
				_advance()
	return false

## What the view costs to draw (the frame before the one saved): triangles and draw calls, eye and sun shadows. Written to cost.json.
var cost := {}
func _count_cost(name_: String) -> void:
	var R := RenderingServer; var c := _counts()
	if g.world_root != null:   # the light's state for this view: two views of one place that differ in shade can be told apart
		var wr = g.world_root
		c["light"] = {"sdfgi": wr.env.sdfgi_enabled, "ambient": wr.env.ambient_light_energy, "amb_sky": R.global_shader_parameter_get("water_amb_sky"), "amb_ref": str(R.global_shader_parameter_get("water_amb_ref")),
			"under": wr.last.get("under"), "ev100": wr.last.get("ev100"), "eye": str(g.cam.global_position)}
	cost[name_] = c
	var f := FileAccess.open(out.path_join("cost.json"), FileAccess.WRITE); f.store_string(JSON.stringify(cost, " ")); f.close()

## 0.10.0 (22 Dec, 60 fps thread): AO_COH_PARTS=1: after a view's picture, every part the level draws is hidden in turn
## (tools/perf_runner/part_groups.gd) and what it takes is written to cost.json under the view's "parts". About
## 2 frames a part; the picture is taken first and is not touched.
const PartGroups := preload("res://tools/perf_runner/part_groups.gd")
var parts_on := OS.get_environment("AO_COH_PARTS") == "1"
var _pg := {}; var _pk := []; var _pi := 0; var _pw := 0; var _p_before := {}
func _counts() -> Dictionary:
	var vp := root.get_viewport_rid(); var R := RenderingServer; var c := {}
	for t in [["main", R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", R.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
		c[t[0] + "_tris"] = R.viewport_get_render_info(vp, t[1], R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		c[t[0] + "_draws"] = R.viewport_get_render_info(vp, t[1], R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return c
func _parts_begin() -> void:
	stage = "parts"; _pg = PartGroups.collect(root); _pk = _pg.keys(); _pi = 0; _pw = 0; _p_before = _counts()
	cost[views[vi][0]]["parts"] = {}
func _parts_step() -> void:
	# the world is held, so one set of counts serves every part. A frame's counts can be read once the next one has begun: hide, read
	# three frames on, show it and hide the next. At the end everything is back and must count as at the start.
	if _pw < 3:
		if _pw == 0 and _pi < _pk.size(): PartGroups.show(_pg[_pk[_pi]], false)
		_pw += 1; return
	var now := _counts()
	if _pi < _pk.size():
		var d := {}
		for k in now: d[k] = _p_before[k] - now[k]
		cost[views[vi][0]].parts[_pk[_pi]] = d
		PartGroups.show(_pg[_pk[_pi]], true); _pi += 1
		if _pi < _pk.size(): PartGroups.show(_pg[_pk[_pi]], false)
		_pw = 1 if _pi < _pk.size() else 0
		return
	var f := FileAccess.open(out.path_join("cost.json"), FileAccess.WRITE); f.store_string(JSON.stringify(cost, " ")); f.close()
	print("PARTS ", views[vi][0], " ", _pk.size(), " counts at the end ", "as at the start" if now == _p_before else "MOVED: %s, were %s" % [now, _p_before])
	_restore(); _start("mask", 3)

func _hold() -> void:
	## 0.6.0 (20 Dec): hold the world with the GAME's own pause (SimClock.paused, as the Options menu: GameRoot then skips the
	## simulation but keeps its world phase), plus the sea's clock (FftSea.hold), not SceneTree.paused. The tree pause stopped every
	## node's _process and _physics_process, so everything that follows the camera stayed where it was for the girl's eye before
	## the pause: WorldRoot's eye (sky_eye, the eye's floor depth, eye wave, deep eye, grade floor, exposure adaptation to the view,
	## the half-res god rays' start point), SeaSurface's floor-map window, MoverShade's map, motes, spray, SeaMirror.
	## Every fixed view (key, gate, wide, school) was lit from the girl's eye. The game never pauses the tree.
	g.clock.paused = true
	var d := root.get_process_delta_time()
	if d > VIEW_DT * 1.01: Engine.time_scale = VIEW_DT / d   # 0.9.0: views settle at 15 frames a second of game time
	if ab != "": Engine.time_scale = 0.0   # shader TIME (sway, caustics) stands still between a view's two shots
	if g.sea is SeaSurface and (g.sea as SeaSurface).fft: (g.sea as SeaSurface).fft.hold = true

## 0.7.0: mask and depth of every view with the flat materials put on once per pass (a view then costs 3 cheap frames).
func _scan() -> void:
	for l in root.find_children("*", "Light3D", true, false) + root.find_children("*", "RoundLamp", true, false): l.visible = false   # flat colours need no light: no shadow maps to draw
	for s in ["mask", "depth"]:
		paused = true
		vi = 0
		_override(s)
		root.disable_3d = false
		for v in views:
			if v[1] == "fixed": _aim(v)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			_save(v[0], s)
		_restore()
	print("COHERENCE SCAN ", views.size(), " views -> ", out)
	quit(0)

## The camera on a fixed view, and everything that picks what it draws for the camera told so (the game is paused).
func _aim(v: Array) -> void:
	var cam: Camera3D = g.cam
	cam.global_position = v[2]
	cam.look_at(v[3], Vector3.UP)
	cam.fov = v[4]
	_repick()

func _repick() -> void:
	# reef cells (reef life 19 Dec): paused, ReefCell never re-picks and the terrain never moves morph_eye, so every fixed view drew
	# the colonies (and detail levels) picked for the girl's eye before the pause: give them this camera's eye and view now
	if not lvl.reef_cells.is_empty():
		var rc: Camera3D = g.cam
		for m in ReefCell._mats: (m as ShaderMaterial).set_shader_parameter("morph_eye", rc.global_position)
		for m in _reef_flat.values(): (m as ShaderMaterial).set_shader_parameter("morph_eye", rc.global_position)   # a scan's flat materials pick detail from the same eye
		var vw := ReefCell.view_of(rc, ReefCell.TURN_DEG)
		for c in lvl.reef_cells: c.pick_now(c.global_transform.affine_inverse() * rc.global_position, vw)
		if stage == "scan": for c in lvl.reef_cells: c.set_override(_reef_pick)
	# the schools cull their fish to the camera when they draw, and the game is paused here: redraw them for this camera, or only
	# the fish the girl's view held are drawn (0.2.0 fixed views showed 0 fish; fish thread found it, 12 Dec)
	for sn in g.school_nodes: sn.draw_now()

func _next_view() -> void:
	vi += 1
	if vi >= views.size() or (not want_views.is_empty() and not views.slice(vi).any(func(v): return v[0] in want_views)):
		print("COHERENCE SHOTS ", views.size(), " views -> ", out)
		quit(0); return
	var v: Array = views[vi]
	if v[0] == "school" and not g.school_nodes.is_empty() and OS.get_environment("AO_COH_SCHOOL_AIM") != "home":
		# the school drifts from its home: aim at school 0's median fish, on the key camera's side (fish thread, 12 Dec)
		var sn = g.school_nodes[0]; var xs := []; var ys := []; var zs := []
		for q in sn._cur: xs.append(q.x); ys.append(q.y); zs.append(q.z)
		if not xs.is_empty():
			xs.sort(); ys.sort(); zs.sort()
			var c := Vector3(xs[xs.size() / 2], ys[ys.size() / 2], zs[zs.size() / 2])
			var away: Vector3 = (v[2] - v[3]); away.y = 0.0; away = away.normalized()
			# 0.3.0 (round A1 critic, 13 Dec: "the fish clip the camera"): back off by the school's own spread so the whole school
			# fits the frame (90th-percentile 3-D radius r, d = 1.25 r / tan(vfov/2), at least 6 m), then further until no fish
			# is nearer than 4 m (an adult trevally, ~0.6 m, then spans at most ~16 % of the frame height). AO_COH_SCHOOL_DIST
			# overrides d.
			var rs := []
			for q in sn._cur: rs.append(q.distance_to(c))
			rs.sort()
			var r: float = rs[int(rs.size() * 0.9)] if not rs.is_empty() else 2.0
			var d := maxf(6.0, 1.25 * r / tan(deg_to_rad(v[4] * 0.5)))
			if OS.get_environment("AO_COH_SCHOOL_DIST") != "": d = float(OS.get_environment("AO_COH_SCHOOL_DIST"))
			# a fish of the other school can sit in the way: turn around the school first (it keeps the school's size in frame),
			# and only if every side is blocked, back off along the clearest side
			var near := INF; var best_ang := 0.0; var best_near := -1.0
			for ang in [0.0, 40.0, -40.0, 80.0, -80.0]:
				var dir: Vector3 = away.rotated(Vector3.UP, deg_to_rad(ang))
				var eye: Vector3 = c + dir * d + Vector3(0, -0.3, 0)
				var nn := INF
				for sx in g.school_nodes:   # every school: the second school can swim past the lens too
					for q in sx._cur: nn = minf(nn, eye.distance_to(q))
				if nn > best_near: best_near = nn; best_ang = ang
				if nn >= 4.0: break
			away = away.rotated(Vector3.UP, deg_to_rad(best_ang)); near = best_near
			for _i in 6:
				if near >= 4.0: break
				d += 1.0
				var eye2: Vector3 = c + away * d + Vector3(0, -0.3, 0)
				near = INF
				for sx in g.school_nodes:
					for q in sx._cur: near = minf(near, eye2.distance_to(q))
			v[2] = c + away * d + Vector3(0, -0.3, 0); v[3] = c
			print("coherence_shots: school camera %.1f m from the school centre, turned %d deg (90 %% radius %.1f m, nearest fish %.1f m, %d fish)" % [d, int(best_ang), r, near, rs.size()])
	if v[0] == "fish" and not g.school_nodes.is_empty():
		var sn = g.school_nodes[0]; var c := Vector3.ZERO; var pick := 0
		for q in sn._cur: c += q / sn._cur.size()
		for i in sn._cur.size(): if sn._cur[i].distance_to(c) > sn._cur[pick].distance_to(c): pick = i      # the one furthest out has no other in the way
		var side: Vector3 = sn.drawn_heading(pick).cross(Vector3.UP).normalized()
		if side.dot(sn._cur[pick] - c) < 0.0: side = -side
		v[3] = sn._cur[pick]; v[2] = v[3] + side * (float(OS.get_environment("AO_COH_FISH_M")) if OS.get_environment("AO_COH_FISH_M") != "" else 1.1)
	if String(v[0]).ends_with("_nogi") and g.world_root.env.sdfgi_enabled: g.world_root.sdfgi_wanted = false; g.world_root.env.sdfgi_enabled = false   # WorldRoot.apply runs every frame and gives the ambient back
	if v[1] == "fixed": _aim(v)
	else: _repick()
	_start("beauty", settle)

func _start(s: String, frames: int) -> void:
	stage = s; wait = frames
	# 0.6.0: the beauty frame runs under the game's own pause (_hold), so WorldRoot, the sea's floor map and every other
	# camera-following system follow this camera. The flat mask and depth frames freeze the tree as before: WorldRoot's
	# _process would show the underwater view's quad again (HIDE) and the eye's exposure would tint the flat colours.
	paused = s == "mask" or s == "depth"
	# 0.9.0: a view AO_COH_VIEWS leaves out keeps its frames (every view is shot at the full run's shader TIME) but not its drawing
	root.disable_3d = not (want_views.is_empty() or views[vi][0] in want_views)
	if s == "beauty" and fault != "" and fault != CORALPAINT: _plant_fault()
	if s == "mask" or s == "depth": _override(s)

func _advance() -> void:
	if stage == "beauty" and ab != "":
		_ab_count(ab + " as built"); _flip(); _start("ab", settle)
	elif stage == "ab":
		_ab_count(ab + " flipped"); _flip(); _start("ba", settle)
	elif stage == "ba": _ab_count(ab + " as built again"); _restore(); _start("mask", 3)
	elif stage == "beauty" and fault == CORALPAINT and not root.disable_3d: _coral_paint(false); _start("fault", settle)
	elif stage == "fault": _coral_paint(true); _restore(); _start("mask", 3)
	elif stage == "beauty" and parts_on and not root.disable_3d: _parts_begin()
	elif stage == "beauty": _restore(); _start("mask", 3)
	elif stage == "mask": _restore(); _start("depth", 3)
	else: _restore(); _next_view()

## 0.8.0 (60 fps thread, 22 Dec): AO_COH_AB=<TestLevel toggle or lever, or several with commas>: each view is shot a second time with that switch flipped
## (<view>_ab.png), then a third time as built (<view>_ba.png), in the same run and with shader TIME stopped. The first and third
## pictures differ only by what was still settling (SDFGI, exposure): judge the second against the third, with that as the noise.
## The triangles and draws of both are printed. With AO_COH_VIEWS only those views are run.
var ab := OS.get_environment("AO_COH_AB")
func _flip() -> void:
	for n in ab.split(","): lvl.set_toggle(n, not lvl.get_toggle(n))
	if views[vi][1] == "fixed":   # a level switch re-lights, which sets the lens back to the game's field of view: hold this view's
		g.world_root.set_fov(views[vi][4]); _aim(views[vi])
func _ab_count(what: String) -> void:
	var R := RenderingServer; var vp := root.get_viewport_rid(); var o := {}
	for t in [["main", R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", R.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
		o[t[0] + "_tris"] = R.viewport_get_render_info(vp, t[1], R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		o[t[0] + "_draws"] = R.viewport_get_render_info(vp, t[1], R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	for n in root.find_children("*", "SeaMirror", true, false) + root.find_children("*", "MoverShade", true, false):      # the second cameras: the mirror overhead, the soft shadows' map
		o[String(n.name)] = R.viewport_get_render_info((n._vp if n is SeaMirror else n._vps[0]).get_viewport_rid(), R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("AB ", views[vi][0], " ", what, " ", JSON.stringify(o))

func _save(view: String, s: String) -> void:
	var name := view + ("" if s == "beauty" else "_" + s) + ".png"
	var im := root.get_texture().get_image()
	if im.get_size() != out_size:   # supersampled: filter down (masks keep hard classes: nearest)
		im.resize(out_size.x, out_size.y, Image.INTERPOLATE_NEAREST if s == "mask" else Image.INTERPOLATE_LANCZOS)
	im.save_png(out.path_join(name))
	print("SHOT ", name)

func _class_of(n: Node) -> int:
	if school_ids.has(n): return 1
	var p := str(n.get_path())
	for i in CLASSES.size():
		for pat in CLASSES[i][2]:
			if pat != "@school" and p.contains(pat): return i
	return -1

static func _lin(c: Color) -> Color:
	return c.srgb_to_linear()

func _flat(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;\nuniform vec3 c;\nvoid fragment(){ ALBEDO = c; }\n"
	var m := ShaderMaterial.new(); m.shader = sh
	var l := _lin(col); m.set_shader_parameter("c", Vector3(l.r, l.g, l.b))
	return m

var _depth_mat: ShaderMaterial = null
func _depth() -> ShaderMaterial:
	if _depth_mat == null:
		var sh := Shader.new()
		# grey byte = d / DEPTH_M exactly: write the linear value whose sRGB encoding is that byte
		sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;\nvoid fragment(){ float v = clamp(length(VERTEX) / %.1f, 0.0, 1.0); float l = v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4); ALBEDO = vec3(l); }\n" % DEPTH_M
		_depth_mat = ShaderMaterial.new(); _depth_mat.shader = sh
	return _depth_mat

func _override(s: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	cam_env_saved = g.cam.environment; cam_comp_saved = g.cam.compositor
	g.cam.environment = env; g.cam.compositor = Compositor.new()
	root.use_taa = false
	if OS.get_environment("AO_TAA") == "1": root.use_taa = true   # the mask/depth override turned it off
	var mats := {}
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		var p := str(x.get_path())
		var hide := false
		for h in HIDE: if p.contains(h): hide = true
		if hide:
			if x.layers != 0: hidden.append([x, x.layers]); x.layers = 0      # by layer, not by visible: a node that picks what it draws each frame (SeaSurface 0.4.0) switched itself on again and stood in the mask
			continue
		saved[x] = x.material_override
		if s == "depth": x.material_override = _depth()
		else:
			var ci := _class_of(x)
			var col: Color = Color8(128, 128, 128) if ci < 0 else CLASSES[ci][1]
			if ci >= 0 and CLASSES[ci][0] == "coral":
				var pk := str(x.get_path()).to_lower()
				for kd in CORAL_KINDS:
					var hit := false
					for pat in kd[2]:
						if pk.contains(pat): hit = true
					if hit:
						col = kd[1]
						break
			if ci < 0 and vi == 0 and s == "mask": print("UNCLASSIFIED ", p, " [", x.get_class(), "]")
			if not mats.has(col): mats[col] = _flat(col)
			x.material_override = mats[col]
	# reef colonies (20 Dec): RenderingServer instances, not nodes, so the loop above never reached them and they kept their lit
	# material in the mask (coral share undercounted ~half in the engine-gap study). Same class colours, game detail window kept.
	if lvl != null and not lvl.reef_cells.is_empty():
		var rmats := {}; _reef_flat = rmats   # held here: the cells keep only the material RIDs, and a scan draws many frames with them
		var pick := func(kind: String) -> Material:
			var key := "depth" if s == "depth" else kind
			if not rmats.has(key):
				var m := ShaderMaterial.new(); m.shader = load("res://look/reef_mask.gdshader")
				if s == "depth": m.set_shader_parameter("mode", 1); m.set_shader_parameter("depth_m", DEPTH_M)
				else:
					var col: Color = _coral_col()
					for kd in CORAL_KINDS:
						for pat in kd[2]:
							if kind.contains(pat): col = kd[1]
					var l := _lin(col); m.set_shader_parameter("c", Vector3(l.r, l.g, l.b))
				rmats[key] = m
			return rmats[key]
		_reef_pick = pick
		for c in lvl.reef_cells: (c as ReefCell).set_override(pick)

func _coral_col() -> Color:
	for cl in CLASSES: if cl[0] == "coral": return cl[1]
	return Color8(0, 0, 255)

func _restore() -> void:
	for x in saved: if is_instance_valid(x): x.material_override = saved[x]
	if lvl != null: for c in lvl.reef_cells: (c as ReefCell).set_override(Callable())
	saved.clear()
	for h in hidden: if is_instance_valid(h[0]): h[0].layers = h[1]
	hidden.clear()
	if cam_env_saved != null or cam_comp_saved != null or stage != "beauty":
		g.cam.environment = cam_env_saved; g.cam.compositor = cam_comp_saved
		cam_env_saved = null; cam_comp_saved = null

## The reef's own material without its colour ramp, or whole again. The line is taken out of the shader the game runs, so the fault stays true to it.
const CORALPAINT := "coralpaint"
const RAMP := "coral_tone(own_p, COLOR.a, v_tone.x, v_tone.y)"      # (own_p = the coral's own paint, its stony foot as the level paints its stones)
var _ramp_shaders := {}
func _coral_paint(on: bool) -> void:
	for m in ReefCell._mats:      # (the materials of the light shadow copies stand among them and paint nothing: they have no ramp)
		var sm := m as ShaderMaterial
		if on: sm.shader = _ramp_shaders.get(sm, sm.shader); continue
		if not RAMP in sm.shader.code: continue
		_ramp_shaders[sm] = sm.shader
		var sh := Shader.new(); sh.code = sm.shader.code.replace(RAMP, "own_p"); sm.shader = sh
	if _ramp_shaders.is_empty(): push_error("coherence_shots: the reef's materials have no colour ramp to take away"); quit(2)

func _plant_fault() -> void:
	# planted faults (look_check.py coherence must FAIL on these): a stand-in lit by its own rig, not the scene's light
	var want := "girl" if fault == "flatgirl" else "rock"
	var col := Color(0.97, 0.97, 0.97) if fault == "flatgirl" else Color(0.85, 0.55, 0.30)
	var m := _flat(col)
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		var ci := _class_of(x)
		if ci >= 0 and CLASSES[ci][0] == want:
			saved[x] = x.material_override; x.material_override = m


# ---- style study (AO_STYLE) ----
const STYLE_ABZU := {   # class: [lit sRGB, shade sRGB, vertex colour share]. One palette: teal/cyan field + jewel accents (STYLE_AB.md H4)
	"rock": [Color(0.30, 0.62, 0.62), Color(0.10, 0.22, 0.42), 0.2],
	"coral": [Color(1.0, 0.62, 0.42), Color(0.52, 0.28, 0.46), 0.85], "grass": [Color(0.50, 0.80, 0.46), Color(0.18, 0.42, 0.42), 0.0],
	"fish": [Color(0.88, 0.94, 0.97), Color(0.22, 0.38, 0.62), 0.0], "girl": [Color(0.99, 0.84, 0.48), Color(0.46, 0.40, 0.58), 0.0],
	"shell": [Color(0.98, 0.93, 0.84), Color(0.55, 0.62, 0.70), 0.0], "sand": [Color(0.84, 0.86, 0.72), Color(0.38, 0.56, 0.64), 0.0]}
const SH_ABZU := """shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 lit; uniform vec3 shade; uniform float vcol; uniform float counter; uniform float dapple;
varying vec3 wn; varying vec3 wp;
void vertex(){ wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn2(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	vec3 n = normalize(wn);
	vec3 b = mix(lit, lit * COLOR.rgb * 1.6, vcol);
	if (counter > 0.5) b = mix(shade, b, smoothstep(-0.1, 0.5, -n.y + 0.25));   // countershade: dark back, light belly
	else b = mix(mix(shade, b, 0.55), b * 1.08, smoothstep(-0.6, 0.9, n.y));   // painted top light: up-facing forms lighter, undersides cooler
	if (dapple > 0.0) b *= 1.0 + dapple * (smoothstep(0.35, 0.75, vn2(wp.xz * 0.45 + vec2(vn2(wp.xz * 0.2) * 2.0))) - 0.5);   // soft broad painted light pools
	ALBEDO = clamp(b, 0.0, 1.0); ROUGHNESS = 1.0;
}
void light(){
	// two soft bands of the scene's own sun (shadows kept): flat colour fields, as Abzu
	float t = smoothstep(0.02, 0.22, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(0.22, 1.0, t) * ATTENUATION * LIGHT_COLOR / PI;
}"""
const SH_NEMO := """shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 base; uniform float vcol; uniform float sss; uniform float keep_tex;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec3 p){ return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vn(vec3 p){ vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
	           mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void fragment(){
	vec3 b = mix(base, COLOR.rgb, vcol);
	float v = vn(wp * 0.45) * 0.6 + vn(wp * 1.7) * 0.4;      // painted colour variation: big brush, no pixel-scale noise
	b *= 0.82 + 0.36 * v;
	b = mix(vec3(dot(b, vec3(0.3, 0.59, 0.11))), b, 1.18);   // a little richer colour, as a film grade does
	ALBEDO = clamp(b, 0.0, 1.0); ROUGHNESS = 0.72; SPECULAR = 0.35;
	SSS_STRENGTH = sss; BACKLIGHT = b * 0.25 * sss; RIM = 0.35; RIM_TINT = 0.6;
}
void light(){
	// soft wrap light (Pixar-like soft terminator), shadows kept
	float w = 0.45;
	DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + w) / (1.0 + w), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}"""
const STYLE_NEMO := {   # class: [base sRGB, vertex colour share, subsurface]; sand keeps its own shader (caustics) in A
	"rock": [Color(0.52, 0.60, 0.58), 0.6, 0.05], "coral": [Color(0.95, 0.55, 0.40), 0.85, 0.5],
	"grass": [Color(0.42, 0.62, 0.40), 0.0, 0.6], "girl": [Color(0.93, 0.74, 0.64), 0.0, 0.8], "shell": [Color(0.95, 0.9, 0.84), 0.0, 0.3]}
var _style_mats := {}

func _apply_lut(path: String) -> void:
	if path == "" or g.world_root == null or g.world_root.env == null: return
	var img := Image.load_from_file(path)
	if img == null: push_error("coherence_shots: AO_COH_LUT %s did not load" % path); return
	img.convert(Image.FORMAT_RGB8)
	var n := img.get_height()
	if img.get_width() != n * n: push_error("coherence_shots: AO_COH_LUT must be N*N x N, got %dx%d" % [img.get_width(), n]); return
	var slices: Array[Image] = []
	for b in n: slices.append(img.get_region(Rect2i(b * n, 0, n, n)))
	var t := ImageTexture3D.new()
	if t.create(Image.FORMAT_RGB8, n, n, n, false, slices) != OK: push_error("coherence_shots: LUT texture failed"); return
	g.world_root.env.adjustment_enabled = true
	g.world_root.env.adjustment_color_correction = t
	print("coherence_shots: LUT %s (%d^3) on the game environment" % [path.get_file(), n])

func _apply_style() -> void:
	var st := AoStyle.current()
	if OS.get_environment("AO_MSAA") == "4": root.msaa_3d = Viewport.MSAA_4X   # 0.5.0: MSAA off by default, as in the game (FSR1 + TAA, no MSAA); 4x drew a dotted bright rim on silhouettes against water
	if OS.get_environment("AO_AO") != "" and g.world_root != null: g.world_root.set_ao(OS.get_environment("AO_AO"))   # ssao | cortao | off (as lagoon_shots)
	_apply_lut(OS.get_environment("AO_COH_LUT"))
	# the whole-scene study overrides only on request (AO_COH_STUDY=1): in round 2 the owners' own AO_STYLE candidates are shot
	if OS.get_environment("AO_COH_STUDY") != "1" or (st != "abzu" and st != "nemo"): return
	var sun := Vector3(0.3, 1.0, 0.2)
	if g.world_root != null and g.world_root.get("light") != null: sun = g.world_root.light.global_transform.basis.z   # toward the sun (a DirectionalLight shines along -Z)
	var n := 0
	var skip_cls := OS.get_environment("AO_COH_STUDY_SKIP").split(",", false)
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		var p := str(x.get_path())
		var skip := false
		for hd in HIDE: if p.contains(hd): skip = true
		if skip: continue
		var skirt := p.contains("Skirt")   # rock skirts are sand-dusted aprons: in abzu painted as sand, in nemo their own material
		if skirt and st != "abzu": continue
		if p.contains("/Grass/") or p.ends_with("/Grass"): continue   # GrassField draws its blades in its shader; its owner's candidate applies
		var ci := _class_of(x)
		if ci < 0: continue
		var cls: String = "sand" if skirt else CLASSES[ci][0]
		if cls in skip_cls: continue   # AO_COH_STUDY_SKIP: classes whose owner's own candidate has landed
		var m: ShaderMaterial = null
		if st == "abzu" and STYLE_ABZU.has(cls):
			m = _style_mat("abzu_" + cls, SH_ABZU)
			m.set_shader_parameter("dapple", 0.22 if cls == "sand" else 0.0)
			var e: Array = STYLE_ABZU[cls]
			m.set_shader_parameter("lit", _v3(e[0])); m.set_shader_parameter("shade", _v3(e[1]))
			m.set_shader_parameter("vcol", e[2])
			m.set_shader_parameter("counter", 1.0 if cls == "fish" else 0.0)
		elif st == "nemo" and STYLE_NEMO.has(cls):
			m = _style_mat("nemo_" + cls, SH_NEMO)
			var e2: Array = STYLE_NEMO[cls]
			m.set_shader_parameter("base", _v3(e2[0])); m.set_shader_parameter("vcol", e2[1]); m.set_shader_parameter("sss", e2[2])
		if m != null: x.material_override = m; n += 1
	print("STYLE ", st, " on ", n, " meshes")

func _v3(c: Color) -> Vector3:
	var l := c.srgb_to_linear(); return Vector3(l.r, l.g, l.b)

func _style_mat(key: String, code: String) -> ShaderMaterial:
	if not _style_mats.has(key):
		var sh := Shader.new(); sh.code = code
		var m := ShaderMaterial.new(); m.shader = sh; _style_mats[key] = m
	return _style_mats[key]
