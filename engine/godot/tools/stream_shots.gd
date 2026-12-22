## Stream shots 0.1.0 (open world streaming thread, 4 Dec 2026): pictures of the streamed 4 x 4 km open world (GameRoot world =
## "island") for the 0.12.0 page. For each shot the girl (the streaming viewer) is moved to a place, the streamer settles, and a
## camera of our own frames the view; the tier view tints LIVE green, FAR amber, HORIZON blue.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan \
##        --script res://tools/stream_shots.gd -- <out_dir> [w h [before]]   ("before": the old reef-ring world, top + 3/4 views)
extends SceneTree

var g: GameRoot
var cam: Camera3D
var out := "user://stream_shots"
var shots := []
var si := -1
var wait := 0
var settled := 0
var ss := 1.0
var out_size := Vector2i(1280, 720)
var settle_n := 12
var before := false
var turn := false                  # "turn": the look turnaround (Gary 5 Dec "looks right from all angles"): 6 above + 10 under
var above := false                 # "above": in-game drone views over the island, real sea, sky and light (Gary 4 Dec)
var game_shader := {}
const MAP := preload("res://tools/stream_map.gdshader")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	var w := int(a[1]) if a.size() > 2 else 1280
	var h := int(a[2]) if a.size() > 2 else 720
	before = a.size() > 3 and a[3] == "before"
	above = a.size() > 3 and a[3] == "above"
	turn = a.size() > 3 and a[3] == "turn"
	DirAccess.make_dir_recursive_absolute(out)
	# coherence shot settings (plans/look/COHERENCE.md, two-style study 12 Dec): AO_SHOT_SS supersample (render larger, save at w x h),
	# AO_MSAA 2/4/8, AO_SETTLE frames after the streamer goes quiet (default 12)
	ss = float(OS.get_environment("AO_SHOT_SS")) if OS.get_environment("AO_SHOT_SS") != "" else 1.0
	out_size = Vector2i(w, h)
	root.size = Vector2i(roundi(w * ss), roundi(h * ss))
	var ms := OS.get_environment("AO_MSAA")
	if ms != "": root.msaa_3d = {"2": Viewport.MSAA_2X, "4": Viewport.MSAA_4X, "8": Viewport.MSAA_8X}.get(ms, Viewport.MSAA_DISABLED)
	if OS.get_environment("AO_SETTLE") != "": settle_n = int(OS.get_environment("AO_SETTLE"))
	g = GameRoot.new()
	g.world = "" if before else "island"
	# the game's own look (as the test level): lagoon pieces, the shared ground material, the authored lagoon dressing
	var TL := preload("res://adapters/godot/test_level/test_level.gd")
	if DirAccess.dir_exists_absolute(TL.DEFAULT_PIECES): g.pieces_dir = TL.DEFAULT_PIECES
	if DirAccess.dir_exists_absolute(TL.DEFAULT_WORLDTEX): g.worldtex_dir = TL.DEFAULT_WORLDTEX
	if DirAccess.dir_exists_absolute(TL.DEFAULT_DRESS_PIECES): g.dress_manifest = TL.DEFAULT_DRESS; g.dress_pieces = TL.DEFAULT_DRESS_PIECES
	g.use_camera = false
	g.bubbles_on = false
	g.with_mannequin = false
	g.spawn_feet = Vector3(24.0, 1.2, 22.0)
	g.ready.connect(_setup)
	root.add_child(g)
	process_frame.connect(_tick)

var map_env := Environment.new()
var map_attr := CameraAttributesPractical.new()
var game_attr: CameraAttributes
var game_env: Environment

func _setup() -> void:
	map_env.background_mode = Environment.BG_COLOR; map_env.background_color = Color(0.05, 0.07, 0.12)
	map_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam = Camera3D.new(); cam.near = 0.1; cam.fov = 60.0
	g.add_child(cam); cam.current = true
	g.world_root.attach_camera(cam)
	game_attr = cam.attributes; game_env = cam.environment
	if before:
		shots = [["0_before_top", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), false, false],
			["0_before_threequarter_above", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), false, false]]
		_next(); return
	var wh: WorldHeight = g.world_height
	if OS.get_environment("AO_NODEPTH") == "1": RenderingServer.global_shader_parameter_set("water_depth_rect", Vector4.ZERO)   # A/B: water without the world depth map
	if turn:
		_turn_shots(wh)
		var only := OS.get_environment("AO_ONLY")         # comma list of shot name prefixes (quick A/B)
		if only != "": shots = shots.filter(func(sh): return Array(only.split(",")).any(func(o): return sh[0].begins_with(o)))
		_next(); return
	if above:
		var sy := wh.surface_y
		var lag := Vector3(24, sy - 1.0, 22)
		shots = [
			["a1_lagoon_30m", lag, Vector3(60, sy + 30, 90), Vector3(0, sy - 3, -40), false, true],
			["a2_reef_edge_120m", lag, Vector3(-260, sy + 120, -260), Vector3(-120, sy - 10, -120), false, true],
			["a3_atoll_400m", lag, Vector3(500, sy + 400, 500), Vector3(0, sy - 20, 0), false, true],
			["a4_straight_down_250m", lag, Vector3(-40, sy + 250, -60), Vector3(-40.5, sy, -60.5), false, true],
			["a5_atoll_1200m", lag, Vector3(0, sy + 1200, 700), Vector3(0, sy, -50), false, true],
		]
		_next(); return
	var s := wh.surface_y
	# a reef-wall spot: walk out from the lagoon to where the ground first falls past 18 m deep
	var wall := Vector3.ZERO
	for r in range(150, 900, 4):
		var d := s - wh.y_at(-r * 0.7, -r * 0.7)
		if d > 18.0: wall = Vector3(-r * 0.7, 0.0, -r * 0.7); break
	var wy := wh.y_at(wall.x, wall.z)
	# in-water views: the camera 5 m over the ground, looking 25 m along the slope (fog distance 65 m)
	var gv := func(x: float, z: float, dx: float, dz: float, up: float = 5.0) -> Array:
		var c := Vector3(x, wh.y_at(x, z) + up, z)
		var l := Vector3(x + dx, wh.y_at(x + dx, z + dz) + 1.0, z + dz)
		return [c, l]
	var slope := func(dir: Vector2, depth: float) -> Vector2:     # first spot out along dir where the ground is depth m down
		for r in range(100, 1500, 2):
			if s - wh.y_at(dir.x * r, dir.y * r) > depth: return dir * r
		return dir * 1500.0
	var e40: Vector2 = slope.call(Vector2(1, 0), 40.0)
	var n40: Vector2 = slope.call(Vector2(0, -1), 40.0)
	var v3: Array = gv.call(e40.x + 15.0, e40.y, -25.0, 0.0)
	var v6: Array = gv.call(wall.x - 6.0, wall.z - 6.0, 18.0, 18.0, 4.0)
	var v7: Array = gv.call(wall.x - 20.0, wall.z - 20.0, 14.0, 14.0, 2.0)
	var v8: Array = gv.call(n40.x, n40.y - 15.0, 0.0, 25.0)
	v7[1] = Vector3(wall.x, s - 2.0, wall.z)   # from low on the slope, up toward the reef crest and the surface
	shots = [
		# name, girl (viewer) place, camera, look at, tiers tinted, sea drawn (map shots: no sea, relief-map shader)
		["1_top_tiers", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), true, false],
		["2_top_relief", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), false, false],
		["3_slope_east_40m", v3[0], v3[0], v3[1], false, true],
		["4_threequarter_above", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), false, false],
		["5_threequarter_above_tiers", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), true, false],
		["6_front_reef_wall", v6[0], v6[0], v6[1], false, true],
		["7_below_reef_wall", v7[0], v7[0], v7[1], false, true],
		["8_slope_north_40m", v8[0], v8[0], v8[1], false, true],
		["9_side_world_tiers", Vector3(1000, s - 1.0, 20), Vector3(2600, 300, 20), Vector3(0, -500, 20), true, false],
	]
	_next()

func _turn_shots(wh: WorldHeight) -> void:
	## fixed cameras, the same every round. The viewer (streaming eye) is put under an above-water camera at the surface, and at
	## an under-water camera itself.
	var sy := wh.surface_y
	var ctr := Vector2(-75, -100)                       # the island frame's centre in Godot x z
	var names := ["N", "E", "S", "W"]
	var dirs := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var c3 := Vector3(ctr.x, sy - 10.0, ctr.y)
	shots = []
	var top := Vector3(ctr.x, sy + 700.0, ctr.y + 1.0)
	shots.append(["t01_top_700m", Vector3(ctr.x, sy - 1.0, ctr.y), top, c3, false, true])
	for k in 4:
		var d: Vector2 = dirs[k]
		var cam := Vector3(ctr.x + d.x * 420.0, sy + 180.0, ctr.y + d.y * 420.0)
		shots.append(["t0%d_above_%s_180m" % [k + 2, names[k]], Vector3(cam.x, sy - 1.0, cam.z), cam, c3, false, true])
	var low := Vector3(ctr.x + 520.0, sy + 3.0, ctr.y + 300.0)
	shots.append(["t06_low_skyline_3m", Vector3(low.x, sy - 1.0, low.z), low, Vector3(ctr.x, sy + 2.0, ctr.y), false, true])
	var n := 7
	for k in 4:
		var d: Vector2 = dirs[k]
		var wall := ctr
		for r in range(120, 700, 2):
			var p := ctr + d * r
			if sy - wh.y_at(p.x, p.y) > 18.0: wall = p; break
		var cp := wall + d * 10.0
		var cam := Vector3(cp.x, wh.y_at(cp.x, cp.y) + 4.0, cp.y)
		var look := Vector3(wall.x - d.x * 14.0, wh.y_at(wall.x - d.x * 14.0, wall.y - d.y * 14.0) + 1.0, wall.y - d.y * 14.0)
		shots.append(["t%02d_wall_%s" % [n, names[k]], cam, cam, look, false, true]); n += 1
	for k in [0, 2]:
		var d: Vector2 = dirs[k]
		var wall := ctr
		for r in range(120, 700, 2):
			var p := ctr + d * r
			if sy - wh.y_at(p.x, p.y) > 18.0: wall = p; break
		var cp := wall + d * 24.0
		var cam := Vector3(cp.x, wh.y_at(cp.x, cp.y) + 2.0, cp.y)
		shots.append(["t%02d_below_%s" % [n, names[k]], cam, cam, Vector3(wall.x, sy - 1.0, wall.y), false, true]); n += 1
	var up := Vector3(ctr.x + 60.0, sy - 2.2, ctr.y + 40.0)    # in the lagoon, near the sand, looking up at the surface
	shots.append(["t%02d_lagoon_up" % n, up, up + Vector3(0, -0.0, 0), up + Vector3(0.3, 6.0, 4.0), false, true]); n += 1
	var lag := Vector3(ctr.x + 40.0, sy - 1.2, ctr.y + 70.0)  # lagoon eye level, looking along the floor
	shots.append(["t%02d_lagoon_level" % n, lag, lag, lag + Vector3(30.0, -1.0, 0.0), false, true]); n += 1
	var e: Vector2 = dirs[1] * 330.0 + ctr                             # mid-water over the fore-reef slope, looking down and out
	var mw := Vector3(e.x, sy - 25.0, e.y)
	shots.append(["t%02d_midwater_down_out" % n, mw, mw, mw + Vector3(40.0, -30.0, 0.0), false, true]); n += 1
	var sw := Vector3(ctr.x - 40.0, sy - 0.5, ctr.y + 30.0)   # just under the surface, looking level across the lagoon
	shots.append(["t%02d_just_under_level" % n, sw, sw, sw + Vector3(-30.0, -0.5, 30.0), false, true]); n += 1
	_place_shots(wh)
	# World Maker rock views (level design R4): the profile's own cameras for the grown rock, island frame (x east, y north, z up)
	var rk := 1
	for v in wh.rock.get("views", []):
		var ve: Array = v.eye; var vl: Array = v.look
		var ce := Vector3(ve[0] + wh.origin.x, wh.surface_y + ve[2], -ve[1] + wh.origin.y)
		var cl := Vector3(vl[0] + wh.origin.x, wh.surface_y + vl[2], -vl[1] + wh.origin.y)
		shots.append(["r%02d_%s" % [rk, v.name], ce, ce, cl, false, true]); rk += 1
	# World Maker heads views (level design R5): the profile's cameras for the Giant Heads forest (same frame)
	var hk := 1
	for v in wh.heads.get("views", []):
		var he: Array = v.eye; var hl: Array = v.look
		var ce := Vector3(he[0] + wh.origin.x, wh.surface_y + he[2], -he[1] + wh.origin.y)
		var cl := Vector3(hl[0] + wh.origin.x, wh.surface_y + hl[2], -hl[1] + wh.origin.y)
		shots.append(["h%02d_%s" % [hk, v.name], ce, ce, cl, false, true]); hk += 1
	# World Maker cave views (level design R19): the profile's cameras for the ported cave set (same frame)
	var ck := 1
	for v in wh.caves.get("views", []):
		var ke: Array = v.eye; var kl: Array = v.look
		var ce := Vector3(ke[0] + wh.origin.x, wh.surface_y + ke[2], -ke[1] + wh.origin.y)
		var cl := Vector3(kl[0] + wh.origin.x, wh.surface_y + kl[2], -kl[1] + wh.origin.y)
		shots.append(["c%02d_%s" % [ck, v.name], ce, ce, cl, false, true]); ck += 1
	# World Maker landform views (level design R9): the profile's own cameras, e.g. the Gate pass (same frame)
	var gk := 1
	for v in wh.views:
		var ge: Array = v.eye; var gl: Array = v.look
		var ce := Vector3(ge[0] + wh.origin.x, wh.surface_y + ge[2], -ge[1] + wh.origin.y)
		var cl := Vector3(gl[0] + wh.origin.x, wh.surface_y + gl[2], -gl[1] + wh.origin.y)
		shots.append(["g%02d_%s" % [gk, v.name], ce, ce, cl, false, true]); gk += 1
	# colour match probes (pale square from above, r3 critique): looking straight down at open lagoon sand from 3 m, on the
	# drawn lagoon tile (c1) and on the streamed ground just outside it (c2); AO_LIVE_PAINT=1 draws the streamed near ground
	# with the far tiers' paint instead of the ground material (A/B)
	for c in [["c1_tile_sand_down", Vector2(-30.0, -30.0)], ["c2_world_sand_down", Vector2(75.0, 0.0)], ["c3_tile_sand_down", Vector2(30.0, 30.0)]]:
		var q: Vector2 = c[1]
		var cp := Vector3(q.x, g.world_root.water.level - 0.8, q.y)   # both 0.8 m under the tide's surface (water thread: the first probe had c2 above the water)
		shots.append([c[0], cp, cp, cp + Vector3(0.01, -3.0, 0.0), false, true])

## The World Sketch's named places (world/erosion/places/hero_audit.json; World Sketch frame x east, y north, so island z = -y),
## which the eroded ground carries: the Wall's drop-off, Coral Canyons' spurs and grooves, the Gate, Deep Kelp, Giant Heads.
## Each place gets two under-water views: from its deeper side looking in (r + 12 m out, 6 m over the ground there), and
## along it (the same distance, turned 90 degrees). Names p<k>_<place>_in / _along. (all-angles look r3, 5 Dec)
const PLACES := [["wall", 250.0, 20.0, 60.0], ["canyons", 200.0, -110.0, 40.0], ["gate", -222.0, 48.0, 14.0],
		["deep_kelp", -250.0, -150.0, 22.0], ["heads", 40.0, 130.0, 16.0]]

func _place_shots(wh: WorldHeight) -> void:
	var sy := wh.surface_y
	var k := 1
	# the record's places when the world descriptor lists them (World Maker 0.1.1, level design R3), else the old copied list
	var list := PLACES
	if not wh.places.is_empty():
		list = []
		for p in wh.places: list.append([p.name, float(p.x), float(p.y), float(p.r)])
	for pl in list:
		var c := Vector2(pl[1], -pl[2]) + wh.origin
		var r: float = pl[3]
		# the deeper side: the direction (of 16) whose ground r + 12 m out is lowest
		var best := Vector2(1, 0); var lo := 1e9
		for i in 16:
			var d := Vector2(cos(i * TAU / 16.0), sin(i * TAU / 16.0))
			var q := c + d * (r + 12.0)
			var y := wh.y_at(q.x, q.y)
			if y < lo: lo = y; best = d
		var cy := wh.y_at(c.x, c.y)
		# viewing distance: the water's reach, not the place's size (R3: the Wall's r 60 put the camera 72 m out, all fog)
		var dv := minf(r + 12.0, 30.0)
		for j in 2:
			var d: Vector2 = best if j == 0 else Vector2(-best.y, best.x)
			var q := c + d * dv
			var cam := Vector3(q.x, minf(wh.y_at(q.x, q.y) + 6.0, sy - 1.5), q.y)
			var look := Vector3(c.x, minf(cy + 2.0, sy - 2.0), c.y)
			shots.append(["p%02d_%s_%s" % [k, pl[0], "in" if j == 0 else "along"], cam, cam, look, false, true])
		# three-quarter from above (turnaround rule): from the deeper side, high over the place, looking down into it, so its
		# relief (grooves, the Wall's break, the Gate's two masses) reads against the floor instead of only on the skyline
		var qa := c + best * minf(r * 0.9 + 8.0, 24.0)
		var ca := Vector3(qa.x, minf(cy + minf(r * 0.7 + 6.0, 22.0), sy - 1.5), qa.y)
		shots.append(["p%02d_%s_above" % [k, pl[0]], ca, ca, Vector3(c.x, cy, c.y), false, true])
		k += 1

func _next() -> void:
	si += 1
	if OS.get_environment("AO_NOSHADOW") == "1" and si == 0:   # probe: every directional light without shadows (is a probe spot in shadow?)
		for l in g.find_children("*", "DirectionalLight3D", true, false): (l as DirectionalLight3D).shadow_enabled = false
	if OS.get_environment("AO_PROBE_Y") == "1" and si >= 1:   # probe: the drawn ground (physics ray) against the record under the last shot
		var ps: Array = shots[si - 1]
		var q := PhysicsRayQueryParameters3D.create(Vector3(ps[2].x, 30.0, ps[2].z), Vector3(ps[2].x, -100.0, ps[2].z))
		var hit := g.get_world_3d().direct_space_state.intersect_ray(q)
		print("PROBEY ", ps[0], " ray ", hit.get("position", Vector3.INF).y, " ", hit.get("collider", null), " y_at ", g.world_height.y_at(ps[2].x, ps[2].z), " y_at2 ", g.world_height.y_at(ps[2].x, ps[2].z, 2.0))
	if OS.get_environment("AO_DIFF_MATS") == "1" and si == 1 and g.terrain and g._ground:   # probe: lagoon floor material vs the streamed live copy
		var a: ShaderMaterial = g._ground; var b: ShaderMaterial = g.terrain.mats.live
		for u in a.shader.get_shader_uniform_list():
			var va = a.get_shader_parameter(u.name); var vb = b.get_shader_parameter(u.name)
			if str(va) != str(vb): print("MATDIFF ", u.name, " lagoon=", va, " live=", vb)
	if si >= shots.size():
		print("SHOTS done -> ", out); quit(0); return
	var sh: Array = shots[si]
	var b = g.girl.body
	b.global_position = sh[1]; b.velocity = Vector3.ZERO
	b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
	cam.far = 4000.0 if sh[5] else 6000.0             # in water: the game camera's far plane (Camera3D default)
	cam.global_position = sh[2]
	cam.look_at(sh[3], Vector3.UP)
	# map shots (no sea): the relief-map shader with the same morph; in-water shots: the game's own seabed shader
	for t in (g.terrain.mats if g.terrain != null else {}):
		var m: ShaderMaterial = g.terrain.mats[t]
		if not game_shader.has(t): game_shader[t] = m.shader
		m.shader = game_shader[t] if sh[5] else MAP
		var tint := Vector3.ONE
		if sh[4] or OS.get_environment("AO_TINT") == "1": tint = {"live": Vector3(0.45, 1.3, 0.45), "far": Vector3(1.4, 1.05, 0.35), "horizon": Vector3(0.4, 0.6, 1.5)}[t]
		m.set_shader_parameter("tier_tint", tint)
	g.mounts.set_mount("sea", sh[5])
	cam.environment = game_env if sh[5] else map_env  # map shots: a plain background, no haze, no exposure (unshaded relief)
	cam.attributes = game_attr if sh[5] else map_attr
	wait = 0; settled = 0

func _tick() -> void:
	if si < 0 or si >= shots.size(): return
	wait += 1
	var quiet: bool = g.streamer == null or (g.streamer.pending.is_empty() and g.streamer.queue.is_empty())
	if quiet:   # reef cells too: each draws its colonies over frames and picks them on a worker (ReefCell.idle)
		for c in _reef_cells(root):
			if not c.idle(): quiet = false; break
	if quiet: settled += 1
	else: settled = 0
	if settled < settle_n or wait < 20: return
	var p: String = out.path_join(shots[si][0] + ".png")
	var img := root.get_texture().get_image()
	if img.get_size() != out_size: img.resize(out_size.x, out_size.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(p)
	var nl := 0; var nf := 0
	for id in (g.streamer.nodes if g.streamer != null else {}):
		if id.ends_with("|live"): nl += 1
		else: nf += 1
	print("SHOT %s (live %d, far %d, after %d frames)" % [p, nl, nf, wait])
	_next()

func _reef_cells(n: Node, out := []) -> Array:
	if n is ReefCell: out.append(n)
	for k in n.get_children(): _reef_cells(k, out)
	return out
