## The ship and her, looked at and filmed (thread "Design and build the ships", 26 Dec 2026): she swims to the waiting sub, rests before it, swims round it and leaves, through the game's own input, while it does what core/m09_vessel/ship_mind.gd tells it.
## OUT=dir W=1280 HH=720 HOUR=11   AT="1.5:game,3:crown,6:back" single pictures at these seconds (nothing else is drawn, about a minute on sand), or CUTS="game:0:7,eye:7:10,..." a film: view, from, to; EVERY=frames
## views: game (the player's own), crown (the lid where Atlas lands), nose (its lamps, from before it), her (over her shoulder, on the sub), after (from behind it, as it looks after her), front, back, side: they stand still in the world and look at it.   PLACE=profile.json with SUB=x,y,z,degrees and FROM=x,y,z for a real place, else plain sand
## SEAT=0 she sits in it from the start, CALL="1,15" = she presses Atlas's key at these seconds, COME="2" = outside, she calls the ship to her, DRIVE="9,14,0.5;..." = from, to, how hard she turns (-1 .. 1), and up or down (1 .. -1, may be left out). Three more may follow: straight up or down (1 .. -1), boost (1), ahead (1 .. -1). Views then also: eyes (hers), screen (the left one, close), console, ride (behind and above it, going along), lid (his place, close)
## LANE="34.5,38,-5.5;40.5,40.2,-3.6" in a real place: instead of DRIVE she drives from place to place (x right, y away, z over the sea)
## REACH=sonar:1.0 (or lamps, call) = at that second her hand goes there and stays on it, to look at (views eyes, console); sonar:1.0:pass = there and back, as in play; several with ; between them
## NEAR=3,-1,5 she starts there: right, up, behind the ship (m)
## WARM=2 = so many seconds before a shot everything is drawn already (the map of what lies under the sea fills only while pictures are drawn)
## LEAVE=20 = she climbs out at that second
## BOARD=10 = outside, she climbs in at that second (WAY brings her there first), and drives by DRIVE as soon as she sits
## SCARS="x,y,z,into,ax,ay,az,times;..." = at these places of the hull it was knocked: m/s into it, m/s along it, how often (the rest may be left out); WASHED=1 the reef's lime is off again; SCARS=@file = what var_to_str(v.scars.told()) wrote; several sets with | between them = one for each picture of AT
## ROCKS="x,y,z,r,high;..." boulders on the plain sand, solid, from where it starts (right, up, behind; m; how tall for their width): something for the glass ball to show
## STRESS=2 from 2 s on it turns over in every way there is, whatever she steers (tools/tumbling_sub.gd; PLAN="4.5,0,0,0,-80,0,0;..." = until s, forward, right, up in m/s, dive, lean, turn in degrees a second). Views for that: ball (level, from outside, going along), wheels (close, on one wheel at the ball's back), rim (where the glass meets the arch, close)
## Single pictures go quickest at 10 frames a second (the sea is worked out anew in every frame, drawn or not: 0.7 s each on the cloud); a film goes at --fixed-fps 30: the game's 60 steps a second share out evenly over its pictures.
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 10 -s res://tools/ship_look.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var v: VesselRig; var t := 0.0; var n := 0; var frame := 0; var cam: Camera3D; var ready_ := false; var here := Vector3.ZERO; var ahead := Vector3.FORWARD; var eye: Node
const SAND := Vector3(110, 0, 110)
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var out := _env("OUT", "/tmp/ship"); var place := _env("PLACE", ""); var at_ := []; var views := []; var cuts := []; var every := int(_env("EVERY", "2")); 
## where she swims to, from the hull's first frame: until s, right, up, back; an entry without a place = she rests and looks at it. WAY=... changes it
var way := Array(_env("WAY", "12,-1,-0.2,6.8;14.5;60,4.5,0.3,-45").split(";")).map(func(q) -> Array: return Array(q.split_floats(",")))

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(out)
	for q in _env("AT", "").split(",", false): var p := q.split(":"); at_.append(float(p[0])); views.append(p[1] if p.size() > 1 else "game")
	for q in _env("CUTS", "").split(",", false): var p := q.split(":"); cuts.append([p[0], float(p[1]), float(p[2])])
	if place != "": g = preload("res://adapters/godot/kit_play.gd").make_game(place); g.input_source = _inp; root.add_child(g); return
	g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = SAND + Vector3(2.0, -1.6, 29.0); g.spawn_swim = true; g.start_hour = float(_env("HOUR", "11")); g.schools = []; g.tide_on = false; root.add_child(g)

var lane: Array = Array(_env("LANE", "").split(";", false)).map(func(q) -> Array: return Array(q.split_floats(","))); var leg_ := 0
func _inp(_t: float):
	var k = Packet.new(); var s = g.girl.body.motor.swimmer; var q := []
	for w in way: if t < w[0]: q = w; break
	if not ready_: return k
	if _env("BOARD", "") != "" and absf(t - float(_env("BOARD", ""))) < 0.009: k.board_pressed = true
	if _env("LEAVE", "") != "" and absf(t - float(_env("LEAVE", ""))) < 0.009: k.board_pressed = true
	if _env("SEAT", "") != "" or (_env("BOARD", "") != "" and t >= float(_env("BOARD", ""))):
		if leg_ < lane.size():      # she drives along these places one after the other
			var a_ := Vector3(lane[leg_][0], lane[leg_][2] + LagoonWaterField.SURFACE_Y, -lane[leg_][1]); if Vector2(a_.x - v.sub.pos.x, a_.z - v.sub.pos.z).length() < 4.0: leg_ += 1
			var on: Vector3 = a_ - v.sub.pos; var turn := wrapf(atan2(-on.x, -on.z) - s.target_yaw, -PI, PI); var up_: float = clampf(atan2(on.y, Vector2(on.x, on.z).length()), -0.7, 0.7) - s.target_pitch
			k.look = Vector2(clampf(-turn * 2.0, -1.2, 1.2), clampf(up_ * 2.0, -0.8, 0.8)); k.move = Vector2(0, 1) if absf(turn) < 0.8 else Vector2.ZERO; return k
		for leg in _env("DRIVE", "").split(";", false):
			var e := leg.split_floats(",")
			if t >= e[0] and t < e[1]:
				k.move = Vector2(0, e[6] if e.size() > 6 else 1.0); k.look = Vector2(e[2], e[3] if e.size() > 3 else 0.0); k.thrust = e[5] if e.size() > 5 else 0.0
				if e.size() > 4: k.ascend = e[4] > 0.5; k.descend = e[4] < -0.5; k.descend_amount = maxf(-e[4], 0.0)
		return k
	var goal: Vector3 = here + ahead.cross(Vector3.UP) * q[1] + Vector3.UP * q[2] - ahead * q[3] if q.size() == 4 else s.pos; var rests: bool = goal.distance_to(s.pos) < 0.7; var to: Vector3 = goal - s.pos if not rests else v.sub.pos - s.pos      # she rests: she looks at it
	var err := wrapf(atan2(-to.x, -to.z) - s.target_yaw, -PI, PI); var up: float = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.5) - s.target_pitch
	k.look = Vector2(clampf(-err * 1.6, -1.0, 1.0), clampf(up * 1.6, -0.6, 0.6)); k.move = Vector2(0, clampf(to.length() / 3.0, 0.45, 1.0)) if absf(err) < 0.9 and not rests else Vector2.ZERO; return k

func _physics_process(dt: float) -> bool:
	if not g.ready_done: return false
	if not ready_:
		ready_ = true
		if place == "":
			g.lagoon.find_child("StandInFloor", true, false).position.y = -4.6; g.world_root.floor_y = -4.6; v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), SAND + Vector3(0, -0.6, 0)); g.add_child(v); g.register_plug(v)
			if _env("AO_ATLAS", "") == "1": var mate = preload("res://adapters/godot/atlas_plug.gd").new(); g.add_child(mate); g.register_plug(mate)      # Atlas comes along on the plain sand too
		else:
			v = get_nodes_in_group("vessels")[0]; var q := _env("SUB", "").split_floats(",", false)
			if q.size() == 4: v.sub.set_pose(Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1]), preload("res://blockout/blockout_level.gd").yaw_of(q[3])); v._last = v.sub.pos; v._x0 = v.frame(); v._x1 = v._x0; v._place()
			var f := _env("FROM", "").split_floats(",", false); var p: Vector3 = Vector3(f[0], f[2] + LagoonWaterField.SURFACE_Y, -f[1]) if f.size() == 3 else v.frame() * Vector3(-3, 0, 19); var to: Vector3 = v.sub.pos - p; g.girl.body.motor.swimmer.set_pose(p, atan2(-to.x, -to.z), 0.0); g.girl.body.global_position = p - Vector3(0, 0.42, 0)
		for q in _env("ROCKS", "").split(";", false): _rock(q.split_floats(","))
		if _env("NEAR", "") != "": var e := _env("NEAR", "").split_floats(","); var at: Vector3 = v.sub.frame() * Vector3(e[0], e[1], e[2]); var on: Vector3 = v.sub.pos - at; g.girl.body.motor.swimmer.set_pose(at, atan2(-on.x, -on.z), 0.0); g.girl.body.global_position = at - Vector3(0, 0.42, 0)
		if _env("ATLAS", "") != "": _seat_atlas()
		here = v.sub.pos; ahead = -v.frame().basis.z; cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.make_current(); eye = preload("res://tools/film_eye.gd").new(g, _see); root.add_child(eye)
		if _env("STRESS", "") != "":      # it drives itself, all six ways and over the top
			var wild = preload("res://tools/tumbling_sub.gd").new(); wild.config = v.sub.config; wild.set_pose(v.sub.pos, v.sub.yaw); wild.t = -float(_env("STRESS", "0")); v.sub = wild
			if _env("PLAN", "") != "": wild.plan = Array(_env("PLAN", "").split(";")).map(func(q) -> Array: return Array(q.split_floats(",")))
		if _env("SEAT", "") != "": var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = int(_env("SEAT", "0")); ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated"); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw
	for one: String in _env("REACH", "").split(";", false):
		var ask := one.split(":"); if absf(t - float(ask[1])) < 0.5 * dt: print("REACH at %.2f s for %s: %s" % [t, ask[0], v.reach(ask[0])])
		if ask.size() < 3: for h in v._busy: if v._busy[h].done >= 0.0: v._busy[h].done = v._busy[h].t
	var sets := _env("SCARS", "").split("|", false)      # one for each picture of AT, or one for all
	for i in sets.size():
		if absf(t - (0.3 if i == 0 else float(at_[i - 1]) + 0.1)) >= 0.5 * dt: continue
		_knock(sets[i])
	for ask in _env("CALL", "").split_floats(",", false): if absf(t - ask) < 0.5 * dt: print("CALL at %.2f s: %s" % [t, v.reach("call")])
	for ask in _env("COME", "").split_floats(",", false): if absf(t - ask) < 0.5 * dt: print("COME at %.2f s: %s" % [t, v.come()])
	t += dt; return false

func _knock(set_: String) -> void:
	v.scars.clean()
	if set_.begins_with("@"): v.scars.retold(str_to_var(FileAccess.get_file_as_string(set_.substr(1))))
	else: for q in set_.split(";"):
		var k := q.split_floats(","); var at: Vector3 = v.on_skin(Vector3(k[0], k[1], k[2]), Vector3.ZERO); print("SCAR at ", at, " glass ", v.on_glass(Vector3(k[0], k[1], k[2])))
		var gl: Vector3 = v.on_glass(Vector3(k[0], k[1], k[2])); if at == Vector3.INF and gl == Vector3.INF: continue
		for o in int(k[7]) if k.size() > 7 else 1: v.scars._wait = 0.0; v.scars._calm = 0.0; v.scars.touch(at, k[3], Vector3(k[4], k[5], k[6]) if k.size() > 6 else Vector3.ZERO, v.skin_side, v.room_at(at, v.skin_side) if at != Vector3.INF else Vector3(0.1, 1.0, 0.0), gl, Vector3(k[4], k[5], k[6]) if k.size() > 6 else Vector3.ZERO)
	if _env("WASHED", "") != "": v.scars.fresh.clear()
	v._show_scars()

func _rock(q: PackedFloat64Array) -> void:
	var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0; m.radial_segments = 48; m.rings = 24; var a := m.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n := FastNoiseLite.new(); n.seed = int(q[0] * 7.0 + q[2] * 13.0); n.frequency = 0.9; n.fractal_octaves = 4
	for i in v.size(): v[i] = v[i] * Vector3(q[3], q[3] * (q[4] if q.size() > 4 else 1.0), q[3]) * (1.0 + 0.45 * n.get_noise_3dv(v[i]))
	a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var st := SurfaceTool.new(); st.create_from(am, 0); st.generate_normals(); am = st.commit()
	var i := MeshInstance3D.new(); i.mesh = am; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.45, 0.40, 0.33); mt.roughness = 0.9; i.material_override = mt; g.world_root.add_child(i); i.global_position = v_at(q); i.create_trimesh_collision()
func v_at(q: PackedFloat64Array) -> Vector3: return v.sub.pos + Vector3(q[0], q[1], q[2])

## ATLAS=degrees his wings are raised by: his body stands on the lid from ATLAS_FROM s on (a still figure, to see how the two look together)
var seated: Node3D = null
func _seat_atlas() -> void:
	var n: Node3D = (load("res://assets/atlas/atlas_0.glb") as PackedScene).instantiate(); var m := ShaderMaterial.new(); m.shader = load("res://look/painted_shell.gdshader"); m.set_shader_parameter("lamp_k", 1.0); m.set_shader_parameter("turn_k", 1.0); v.body.add_child(n); var low := INF
	var r = load("res://adapters/godot/atlas_rig.gd").new(n); for s in ["l", "r"]: r.blade(s, float(_env("ATLAS", "40")), 0.0)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m; var x: Transform3D = n.global_transform.affine_inverse() * mi.global_transform
		for k in mi.mesh.get_surface_count(): for p: Vector3 in mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]: var q := x * p; low = minf(low, q.y if Vector2(q.x, q.z).length() < 0.10 else INF)
	seated = n; n.position = Vector3(0, 1.303 - low, 0); print("ATLAS stands %.3f m over the ball's middle, his lowest point %.3f under his" % [n.position.y, -low])

func _aim(now: String) -> void:
	var f: Transform3D = eye.sub(v); var b := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)); var her: Vector3 = eye.her(); var fov := 50.0
	match now:
		"game": cam.global_transform = g.cam.global_transform; fov = g.cam.fov
		"eyes": cam.global_transform = g.cam.global_transform; fov = g.cam.fov
		"screen": var s: Vector3 = Vector3(v.rec.screens.at[0][0], v.rec.screens.at[0][1], v.rec.screens.at[0][2]); cam.look_at_from_position(f * (s + Vector3(0.10, 0.16, 0.42)), f * s); fov = 46.0
		"display": var c_: Vector3 = f * Vector3(0.515, -0.028, -0.700); cam.look_at_from_position(f * Vector3(0.18, 0.26, -0.26), c_); fov = 46.0      # the small sea, as her eye sees it, close
		"console": cam.look_at_from_position(f * Vector3(0.05, 0.24, -0.24), f * Vector3(0, -0.15, -0.62)); fov = 40.0
		"ride": cam.look_at_from_position(f * Vector3(2.6, 2.6, 5.2), f * Vector3(0, 0.9, -0.6)); fov = 52.0
		"beside": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(5.0, 0.7, -1.4), c + y * Vector3(0, 0.05, -0.1)); fov = 48.0      # goes along with it, but never tips with it
		"ahead": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(-2.6, 0.9, -5.2), c + y * Vector3(0, 0.05, 0)); fov = 46.0
		"dash": var y := v.cabin().basis; cam.look_at_from_position(f.origin + y * Vector3(0.0, 0.36, 0.16), f.origin + y * Vector3(0.0, -0.16, -1.0)); fov = 60.0      # both displays at once, from just before her face
		"within": var y := v.cabin().basis; cam.look_at_from_position(f.origin + y * Vector3(0.30, 0.52, 0.62), f.origin + y * Vector3(-0.05, 0.02, -1.0)); fov = 62.0      # from the sofa, over her shoulder
		"rim": cam.look_at_from_position(f * Vector3(2.3, 1.35, -1.5), f * Vector3(0.45, 0.72, 0.15)); fov = 34.0      # where the glass meets the arch, close
		"joint": cam.look_at_from_position(f * Vector3(-0.95, 0.10, -2.05), f * Vector3(-0.60, 0.0, -1.10)); fov = 36.0      # an arm from the glass, where its two halves meet
		"lid": cam.look_at_from_position(f * Vector3(-1.5, 1.9, -1.7), f * Vector3(0, 1.45, 0)); fov = 46.0
		"lands": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(2.7, 2.2, -3.3), c + y * Vector3(0.1, 1.15, 0.1)); fov = 50.0      # going along, level: the whole flight in and the docking in one shot
		"wheels": cam.look_at_from_position(f * Vector3(-0.05, 0.62, 2.35), f * Vector3(0.60, 0.0, 1.10)); fov = 26.0      # the right wheel at the ball's back, close; it tips with the hull
		"ball": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(-4.6, 0.9, -3.6), c + Vector3(0, 0.1, 0)); fov = 50.0      # from before it, level: the hull turns over, she does not
		"ball2": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(3.9, 1.3, 4.6), c + Vector3(0, 0.1, 0)); fov = 50.0
		"roller": cam.look_at_from_position(f * Vector3(-0.10, 0.62, 2.30), f * Vector3(-0.70, -0.04, 1.20)); fov = 25.0      # the left one of the two wheels that turn the ball
		"dock": cam.look_at_from_position(f * Vector3(-2.1, 2.15, 2.9), f * Vector3(0, 1.42, 0.62)); fov = 34.0      # what holds Atlas, from behind and above
		"arms": cam.look_at_from_position(f * Vector3(1.02, 1.80, -1.05), f * Vector3(0, 1.53, 0)); fov = 30.0      # the same from before him, close: his face, and the two arms that hold him
		"follow": var c := f.origin; var y := Basis(Vector3.UP, v.sub.yaw); cam.look_at_from_position(c + y * Vector3(-2.1, 1.7, 5.0), c + y * Vector3(0, 0.25, 0.1)); fov = 46.0      # behind it, level however the hull tips
		"q34": cam.look_at_from_position(f * Vector3(-3.1, 1.35, -3.9), f * Vector3(0, 0.02, -0.1)); fov = 46.0      # the whole ship from before and above
		"rear": cam.look_at_from_position(f * Vector3(2.3, 1.5, 3.9), f * Vector3(0, 0.05, 0.0)); fov = 48.0
		"below": cam.look_at_from_position(f * Vector3(-2.6, -1.25, -3.6), f * Vector3(0, -0.45, 0.0)); fov = 50.0
		"skin": cam.look_at_from_position(f * Vector3(-2.35, 0.35, -0.95), f * Vector3(-1.2, -0.35, 0.1)); fov = 46.0      # close to the arm: the paint
		"nose": cam.look_at_from_position(f * Vector3(-3.6, 0.7, -5.0), f * Vector3(0.1, -0.15, -1.2)); fov = 52.0      # from before it, a little to the side: the lamps and their beams
		"whole": cam.look_at_from_position(f * Vector3(5.0, 1.5, 3.3), f * Vector3(0, -0.1, 0.65)); fov = 46.0      # the whole ship from its flank, tail and all
		"ahead": cam.look_at_from_position(f * Vector3(4.2, 0.5, -4.9), f * Vector3(0, -0.1, 0.1)); fov = 46.0
		"hub": cam.look_at_from_position(f * Vector3(3.9, 0.35, -1.5), f * Vector3(1.55, -0.25, 0.15)); fov = 46.0      # close: lamp, axle and engine
		"stern": cam.look_at_from_position(f * Vector3(1.7, 0.75, 3.1), f * Vector3(0.1, -0.45, 1.65)); fov = 50.0      # close: lid, rams, the tail's root, gills
		"pod": cam.look_at_from_position(f * Vector3(4.0, 0.4, 2.9), f * Vector3(1.85, -0.3, 0.75)); fov = 30.0      # close: the engine from behind
		"fin": cam.look_at_from_position(f * Vector3(2.4, 0.5, 4.2), f * Vector3(0, -0.45, 2.3)); fov = 36.0      # close: the tail
		"near": cam.look_at_from_position(f * Vector3(3.3, 0.0, -1.9), f * Vector3(1.80, -0.38, -0.15)); fov = 30.0      # very close: the lamp
		"pane": cam.look_at_from_position(f * Vector3(-1.55, 0.85, -3.0), f * Vector3(-0.35, 0.05, -1.0)); fov = 38.0      # close: the glass at the nose
		"arch": cam.look_at_from_position(f * Vector3(2.3, 1.55, 2.1), f * Vector3(0.35, 0.95, 0.6)); fov = 46.0      # close: handholds, a wheel, Atlas's dock
		"under": cam.look_at_from_position(f * Vector3(3.1, -1.35, 3.3), f * Vector3(0.0, -0.75, 0.35)); fov = 58.0      # how she climbs in: the lid, the way, her seat
		"belly": cam.look_at_from_position(f * Vector3(1.5, -1.9, 3.2), f * Vector3(0.1, -0.95, 0.7)); fov = 56.0      # close, from below: tanks and the way in
		"crown": cam.look_at_from_position(f * Vector3(1.5, 2.15, -2.1), f * Vector3(0, 1.15, -0.1)); fov = 42.0
		"hold": cam.look_at_from_position(f * Vector3(1.75, 1.5, 1.35), f * Vector3(0.92, 0.88, 0.45)); fov = 40.0      # very close, for paint: a handhold on the arch
		"round": var w := lerpf(-1.25, 1.10, smoothstep(0.5, 6.5, t)); cam.look_at_from_position(f * Vector3(-sin(w) * 4.3, -0.55, -cos(w) * 4.3 + 0.3), f * Vector3(0, -0.40, 0.3)); fov = 46.0      # slowly from its right side past the nose to its left, low: what lamps, engines and tanks have been through
		"slots": cam.look_at_from_position(f * Vector3(1.95, -0.05, 2.0), f * Vector3(0.62, -0.52, 1.05)); fov = 40.0      # the three slots on the shoulder
		"door": cam.look_at_from_position(f * Vector3(0.95, -1.95, 1.75), f * Vector3(0.25, -1.1, 0.35)); fov = 44.0      # the rim of the way in
		"her": var d := (her - f.origin).normalized(); cam.look_at_from_position(her + d * 1.9 + Vector3(0, 0.75, 0) + d.cross(Vector3.UP) * 0.9, f.origin + Vector3(0, 0.3, 0)); fov = 55.0
		"waits": var d := (her - f.origin) * Vector3(1, 0, 1); d = d.normalized(); var aim := her * 0.72 + f.origin * 0.28; aim.y = her.y + clampf(aim.y - her.y, -0.4, 0.55); cam.look_at_from_position(her + d * 4.0 + Vector3(0, 0.95, 0) + d.cross(Vector3.UP) * 1.5, aim); fov = 58.0      # behind her: she waits, it comes
		"after": var d := (her - f.origin) * Vector3(1, 0, 1); d = d.normalized(); cam.look_at_from_position(f.origin - d * 5.2 + Vector3(0, 1.9, 0) + d.cross(Vector3.UP) * 1.6, f.origin + Vector3(0, 0.7, 0) + d * 2.0); fov = 55.0      # from behind it, as it looks after her
		"front": cam.look_at_from_position(here + b * Vector3(-3.6, 1.0, -6.4), here + Vector3(0, 0.1, 0))
		"back": cam.look_at_from_position(here + b * Vector3(-1.5, 0.9, 7.5), here + Vector3(0, 0.1, 0))
		"side": cam.look_at_from_position(here + b * Vector3(8.5, 0.6, 3.0), here + b * Vector3(-0.5, 0.0, 2.0)); fov = 58.0
	g.world_root.set_fov(fov)

## the camera, once the game has drawn her and the sub between its steps (tools/film_eye.gd)
var own := ""
func _see() -> void:
	if v == null: return
	var shot := ""
	for q in cuts: if t < q[2] and (t >= q[1] or t >= q[1] - 0.6 and shot == ""): shot = q[0]      # (made ready a little early, but never while another shot is running)
	for i in at_.size(): if t < at_[i] + 0.099: shot = views[i] if t > at_[i] - 1.0 else ""; break
	if (_env("SEAT", "") != "" or _env("BOARD", "") != "") and (shot == "eyes") != (own == "eyes"): own = shot; g.cam.request("first_person" if shot == "eyes" else "swim")
	for q in cuts: if t >= q[1] and t < q[2]: _aim(q[0])
	for i in at_.size(): if t < at_[i] + 0.099: _aim(views[i]); break

func _process(_d: float) -> bool:
	frame += 1
	if not ready_: RenderingServer.render_loop_enabled = false; return false      # what is not saved is not drawn
	var last: float = at_.max() if not at_.is_empty() else cuts[-1][2]; var now := ""; var near := false
	for q in at_: near = near or (q > t - 0.06 and q < t + (0.35 if n > 0 else 0.75))
	for q in cuts:
		if t >= q[1] + 0.05 and t < q[2]: now = q[0]      # (the picture read here was drawn a frame ago: the first of a shot is still the one before)
		near = near or (t > q[1] - float(_env("WARM", "0.5")) and t < q[2])
	RenderingServer.render_loop_enabled = near; if seated != null: seated.visible = t > float(_env("ATLAS_FROM", "0"))
	if not at_.is_empty():
		for q in at_: if t >= q - 0.001 and t < q + 0.099: root.get_texture().get_image().save_jpg("%s/%05.1f.jpg" % [out, q], 0.93); n += 1; print("%.1f s: state %d, looks at %s, nods %d, she is %.1f m away, turn %.2f, attends %s" % [t, v.mind.state, v.mind.what, v.mind.nods, g.girl.body.motor.swimmer.pos.distance_to(v.sub.pos), v.mind.turn, v.mind.heed]); _his(q)
	elif now != "" and frame % every == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.93); n += 1
	var l = v.cockpit.lens
	if l != null and l.k > 0.0 and frame % 6 == 0 and _env("TRACE", "") != "":      # what his picture costs beside the eye's own: triangles, calls, and the same for shadows
		var c := []; for q in [l._vp.get_viewport_rid(), root.get_viewport_rid()]: for ty in [0, 1]: for i in [1, 2]: c.append(RenderingServer.viewport_get_render_info(q, ty, i))
		print("LENS t %.2f k %.2f, his %s hers %s" % [t, l.k, c.slice(0, 4), c.slice(4)])
	if frame % 30 == 0 and _env("TRACE", "") != "": print("SEA LIGHT %.6f, %.2f stops, exposure %.6f, %.1f m deep, dark %.2f" % [g.world_root.sea_light(g.world_root.water.level - v.sub.pos.y), g.world_root._dark_stops, g.world_root.exposure, g.world_root.water.level - v.sub.pos.y, g.world_root.dark_eye])
	if frame % 30 == 0 and _env("TRACE", "") != "": print("t %.2f wall %d: state %d looks at %s, she is %.1f m away, bows %d, goodbyes %d, turn %.2f" % [t, Time.get_ticks_msec(), v.mind.state, v.mind.what, g.girl.body.motor.swimmer.pos.distance_to(v.sub.pos), v.mind.nods, v.mind.byes, v.mind.turn])
	for q in v.wake_did if v != null else []: print("WAKE %.2f %s" % [t, q])
	if t > last + 0.05: print("SHIP LOOK done, %d pictures, %d s" % [n, Time.get_ticks_msec() / 1000]); quit(); return true
	return false

## FEED=1: what Atlas's camera saw, alone, and what stands within 3 m before it
func _his(q: float) -> void:
	var L = v.cockpit.lens
	if _env("FEED", "") == "" or L == null: return
	L.picture().get_image().save_png("%s/feed_%05.1f.png" % [out, q]); var e: Transform3D = L._cam.global_transform
	print("HIS EYE %s near %.2f, nose %.0f degrees, feed %s" % [e.origin, L._own.frustum_near if L._own != null else -1.0, rad_to_deg(v.atlas.flight.get("pitch")) if v.atlas != null and v.atlas.flight.get("pitch") != null else 0.0, v.cockpit.feed])
	for m: VisualInstance3D in root.find_children("*", "VisualInstance3D", true, false):
		if m is Light3D or not m.is_visible_in_tree() or (m.layers & L._cam.cull_mask) == 0 or m.get_aabb().size.length() > 12.0: continue
		var c := e.affine_inverse() * (m.global_transform * m.get_aabb().get_center()); var r := (m.global_transform.basis * m.get_aabb().size).length() * 0.5
		if c.length() < 3.0 and c.z < r: print("BEFORE HIS EYE at %s, %.2f m large: %s layers %d" % [c, r, m.get_path(), m.layers])
