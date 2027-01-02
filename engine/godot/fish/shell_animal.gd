## Shell animal 0.2.0: a creature in a jointed shell (creatures/shell/): shrimps now, crabs next. A mind owns the way, this body follows:
##   pose(pos, face, up, dt)          every tick: the point on the ground under its middle, the way it looks, the ground's up. The feet plant and step by themselves to keep up
##   feel(reason, strength, toward)   as fish/acting.gd: "her", "rival" (threat), "food", "fright", "calm"
## Each foot stands still in the world until its place under the body has moved too far off, then it lifts, swings and is set down where the ground is; never two neighbours at once.
## Reads: feet() and claws() in the world, top_speed(), turn_rate(): what its legs can keep up with. ground = how it finds the floor (world), a ray on layer 1 unless set.
class_name ShellAnimal
extends Node3D

const FILES := ["body.glb", "body_LOD1.glb", "body_LOD2.glb"]
var _inv := Transform3D.IDENTITY
var slow := 1                         # an animal that hardly moves (a sea star) is posed so many times less often from farther off
var seen_from := 0.0                  # m from the eye
const STILL_M := 5.0                  # m from the eye: farther off its small movements stop, it only stands or walks
const EVERY := [[1.2, 1], [2.5, 2], [5.0, 3], [12.0, 4], [INF, 8]]      # m from the eye, and every how many ticks it is posed there: between two poses it holds quite still, so no foot slides. A step of it at half speed is under a millimetre by then
const BUSY_M := 2.5                   # m: so near it is posed at every tick all the same while it walks, leaps or starts
const UNSEEN := 8                     # ... and where the camera does not look (look_at_it): every how many ticks. The moment it comes into the picture it is posed
var _wait := 0
var _owed := 0.0
var dir := ""
var lod_m := [0.9, 2.6]
var skel: Skeleton3D
var skin: ShaderMaterial
var unit := 0.028                     # m: one unit of the maker's
var size := 1.0
var ground := Callable()
var on_soft := false                   # it sits among the arms of a soft animal, whose own skin draws the shade under it (look/soft_life.gdshader)
var eye_at := func() -> Vector3: return get_viewport().get_camera_3d().global_position if is_inside_tree() and get_viewport().get_camera_3d() else Vector3(0, 1e6, 0)
var t := 0.0
var id := {}                          # bone name -> number
var rest := {}                        # bone name -> where it stands at rest, in the body's frame
var legs: Array = []                  # {bones, p: [hip, knee, ankle, wrist, toe] at rest, home, at, from, to, k, n, group}
var mood := {"calm": 1.0, "her": 0.0, "rival": 0.0, "food": 0.0, "fright": 0.0}
var reason := "calm"
var toward := Vector3.ZERO
var strength := 0.0
var gait := {"step_s": 0.16, "lift": 0.30, "reach": 0.29, "bob": 0.02}      # s a step takes, its height and the most a foot may lag behind (units)
var _rng := RandomNumberGenerator.new()
var _vel := Vector3.ZERO
var _was := Vector3.INF
var _set := false
var _reach_m := 0.0                    # m: how far the shade's net must reach where no foot tells it
var _belly := Vector3(0.018, 0.0, 0.035)      # m: half width, how far behind its middle, half length of what shades the ground
var _walk := 0.0                      # 0 stands .. 1 walks at full speed
var afloat := false                   # it swims a short way, from its ledge to a fish: the feet hang under it and look for no ground; when it is over they come down
var _flew := false
signal foot_landed(at: Vector3, up: Vector3, press: float, leg: int)      # a foot has come to stand (press 0 .. 1: how hard, by its speed), once for each step: sand marks, puffs, sound
signal foot_left(at: Vector3, leg: int)
var ways: ShellWays = null            # its movement record (fish/shell_ways.gd): set by move_as(); null = its own script's _act, as before 28 Dec 2026

## From now on it moves as this kind does (fish/shell_ways.json). of_body: which of the maker's bodies it wears, by itself the folder's name. Its own mind: ShellMind.new(body).
func move_as(kind: String, seed__ := 1, of_body := "") -> bool:
	if skel == null or not ShellWays.on: return false
	if of_body == "": of_body = dir.trim_suffix("/").get_file()
	if not ShellWays.file().bodies.has(of_body): var form := of_body; of_body = dir.trim_suffix("/").get_base_dir().get_file(); if ShellWays.file().kinds.has(kind + "_" + form): kind += "_" + form      # (a body of the same kind in a folder of its own, "cleaner_shrimp/eggs/": its own record if it has one)
	if not ShellWays.file().kinds.has(kind) or not ShellWays.file().bodies.has(of_body): return false
	ways = ShellWays.new(self, kind, of_body, seed__); gait.merge(ways.body.get("step", {}), true); return true

## What it stands on has moved, turned, not grown (a fish, a boat): it goes along with all that it remembers in the world, so that its feet stay where they stand on it. Every frame the host is drawn at a new place, however seldom it is posed; then pose() with places on the host as it is now.
func carry(by: Transform3D) -> void:
	if not _set: return
	global_transform = by * global_transform; _was = by * _was; _vel = by.basis * _vel
	if ways != null: ways.carried(by)
	for l in legs: l.at = by * (l.at as Vector3); l.from = by * (l.from as Vector3); l.to = by * (l.to as Vector3)
	if not _net_at.is_finite(): return      # (never drawn yet)
	_net_at = by * _net_at; _net_drawn = by * _net_drawn; _net_way = by.basis * _net_way; _net_seen = by.basis * _net_seen; _net_p = by * _net_p; _net.global_transform = by * _net.global_transform
	if _net.visible: _net_marks()

func wear(folder: String) -> bool:
	dir = folder
	if not ResourceLoader.exists(dir + FILES[0]): push_warning("ShellAnimal: no mesh in %s, run tools/fetch_assets.py" % dir); return false
	skin = ShaderMaterial.new(); skin.shader = preload("res://fish/shell.gdshader")
	for k in {"cl_own_fill": 1.0, "cl_veil_bounce": 1.0, "cl_shadow": 0.35, "cl_backlight": 1.0, "cl_f0": 0.02, "cl_sheen": 0.3, "cl_spec_rough_min": 0.13}: skin.set_shader_parameter(k, {"cl_own_fill": 1.0, "cl_veil_bounce": 1.0, "cl_shadow": 0.35, "cl_backlight": 1.0, "cl_f0": 0.02, "cl_sheen": 0.3, "cl_spec_rough_min": 0.13}[k])
	for i in FILES.size():
		var scene: Node = (load(dir + FILES[i]) as PackedScene).instantiate(); var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		if i == 0:
			skel = src.get_node(src.skeleton) as Skeleton3D; skel.owner = null; skel.get_parent().remove_child(skel); add_child(skel)
			for c in skel.get_children(): skel.remove_child(c); if c != src: c.free()
			var m := src.mesh.surface_get_material(0) as BaseMaterial3D; skin.set_shader_parameter("albedo_tex", m.albedo_texture); skin.set_shader_parameter("normal_tex", m.normal_texture)
			var says: Dictionary = (src.get_meta("extras") as Dictionary).alien_ocean if src.has_meta("extras") else {}; var box: Array = says.get("inside", []); var fl: Array = says.get("flesh", []); var eye: Dictionary = says.get("eye", {})
			var own := float(says.get("unit_m", unit)); _belly *= own / unit; unit = own      # a larger mother and a smaller male each take their own steps: the body says how big it was built
			if box.size() == 4 and m.emission_texture: skin.set_shader_parameter("inside_tex", m.emission_texture); skin.set_shader_parameter("inside_box", Vector4(box[0], box[1], box[2], box[3]))
			if fl.size() == 3: skin.set_shader_parameter("flesh", Color(fl[0], fl[1], fl[2])); skin.set_shader_parameter("flesh_k", float(says.get("flesh_k", 0.60)))      # how much flesh there is between the organs
			var st: Array = says.get("stain", []); if st.size() == 3: skin.set_shader_parameter("stain", Vector3(st[0], st[1], st[2]))      # what light keeps of each colour on its way through it
			if says.has("coat"): _coat = float(says.coat)      # the marks on its glass are shell, not light
			if says.has("dense"): _dense = float(says.dense)      # a clear body stands less in the light's way
			if says.has("rough"): skin.set_shader_parameter("roughness", float(says.rough))      # .14 = glazed like china, .35 = bare shell
			var open_: Dictionary = says.get("clearness", {}); for k in ["rod", "blade"]: if open_.has(k): skin.set_shader_parameter(k + "_k", float(open_[k]))
			if eye.has("iris"): skin.set_shader_parameter("iris", Vector4(eye.iris[0], eye.iris[1], eye.iris[2], eye.iris[3]))
			if eye.has("glow"): skin.set_shader_parameter("eye_glow", Color(eye.glow[0], eye.glow[1], eye.glow[2]))
			for k in ["pupil", "follow", "lash", "eye_deep", "eye_k", "glint", "glint_up", "glint_on", "eye_rough", "eye_rim"]: if eye.has(k): skin.set_shader_parameter(k, float(eye[k]))
		var mi := MeshInstance3D.new(); mi.name = "skin%d" % i; mi.mesh = src.mesh; mi.skin = src.skin; mi.set_surface_override_material(0, skin); mi.extra_cull_margin = 0.05; mi.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; skel.add_child(mi); mi.skeleton = NodePath("..")
		if mi.mesh.get_surface_count() > 1: mi.set_surface_override_material(1, _hair() if i == 0 or hair == null else hair)      # one for all its levels
		if i > 0: mi.visibility_range_begin = lod_m[i - 1]
		if i < FILES.size() - 1: mi.visibility_range_end = lod_m[i]
		if i == 0 and src.has_meta("extras"): _touch((src.get_meta("extras") as Dictionary).alien_ocean.get("solids", []))
		if i == 0 and src.get_parent() == null: src.free()
		scene.free()
	for b in skel.get_bone_count(): id[skel.get_bone_name(b)] = b; rest[skel.get_bone_name(b)] = skel.get_bone_global_rest(b).origin
	# The movers' soft shade map has a point every 3 cm and the sun's own one a dot every 5 mm: legs of half a millimetre came out as stairs. So the net under it works its shadow out from its limbs (_contact), and only the eye sees the mesh
	# (layer 17: no print on the floor map). Not in the movers' group: MoverShade takes the shadow from all that is.
	_legs(_tips()); _rod_list(); _make_net()
	for q in _rods: q[4] = float(q[4]) * _dense
	return true

## its hairs (creatures/shell/kit.py Hairs), a surface of their own and only in the finest file: each at least a pixel wide, so that a fan is a fan and not a row of dots. Drawn after the underwater view (0), which repaints the whole screen, and the marine snow (1)
var hair: ShaderMaterial
func _hair() -> ShaderMaterial:
	hair = ShaderMaterial.new(); hair.shader = preload("res://fish/shell_hair.gdshader"); hair.render_priority = 2; hair.set_shader_parameter("albedo_tex", skin.get_shader_parameter("albedo_tex")); hair.set_shader_parameter("unit", unit); hair.set_shader_parameter("normal_tex", skin.get_shader_parameter("normal_tex")); hair.set_shader_parameter("shell_coat", _coat); hair.set_shader_parameter("coat_rough", skin.get_shader_parameter("roughness") if skin.get_shader_parameter("roughness") != null else 0.30)
	for k in ["cl_own_fill", "cl_veil_bounce", "cl_shadow", "cl_backlight"]: hair.set_shader_parameter(k, skin.get_shader_parameter(k))
	return hair

## What can be touched: convex bodies from the finest file, each on its bone (layer 2, as every animal's; the feet's ray sees layer 1 alone, so it never stands on itself)
var solid: AnimatableBody3D
var _solids: Array = []               # [CollisionShape3D, bone]
func _touch(list: Array) -> void:
	solid = AnimatableBody3D.new(); solid.sync_to_physics = false; solid.collision_layer = 2; solid.collision_mask = 0; add_child(solid)
	for h: Dictionary in list:
		var pts := PackedVector3Array(); for k in range(0, h.points.size(), 3): pts.append(Vector3(h.points[k], h.points[k + 1], h.points[k + 2]))
		var sh := ConvexPolygonShape3D.new(); sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; solid.add_child(cs); _solids.append([cs, skel.find_bone(h.bone)])

## One entry a leg: its bones from hip to toe and where the toe stands at rest. An animal names them leg<n><a..d>_<l|r>.
## Where every bone's own skin comes lowest at rest: read from the coarsest mesh, whose tips are the finest one's. (A crab's last joint is bent: along the bone's straight line its foothold lay 7 mm beside the toe one sees.)
func _tips() -> Dictionary:
	var pts := _skin_of(); var o := {}
	for b: String in pts:
		var low := Vector3(0, INF, 0)
		for p: Vector3 in pts[b]: low = p if p.y < low.y else low
		o[b] = low + (rest[b] as Vector3)
	return o

func _legs(tips: Dictionary) -> void:
	legs.clear()
	for n in range(1, 6):
		for s in ["_l", "_r"]:
			var b := []; for x in ["a", "b", "c", "d"]: if id.has("leg%d%s%s" % [n, x, s]): b.append("leg%d%s%s" % [n, x, s])
			if b.size() < 4: continue
			var p := b.map(func(x): return rest[x]); var toe: Vector3 = tips[b[3]]; p.append(toe)
			legs.append({"bones": b, "p": p, "home": Vector3(toe.x, 0, toe.z), "at": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0, "group": (n + int(s == "_r")) % 2, "n": n, "ix": legs.size(), "left": s == "_l"})

func top_speed() -> float: return gait.reach * unit * size / gait.step_s * 0.8      # m/s
func turn_rate() -> float: return 2.0                                                  # rad/s
func feet() -> PackedVector3Array: return PackedVector3Array(legs.map(func(l): return l.at))
func claws() -> PackedVector3Array: return PackedVector3Array()
func feel(why: String, k := 1.0, at := Vector3.ZERO) -> void: reason = why if mood.has(why) else "calm"; strength = clampf(k, 0.0, 1.0); toward = at

## At its next pose all feet stand where they then belong, without a step: it has been put somewhere
var _mood_owed := 0.0
func again() -> void: _set = false

func _floor(p: Vector3, up: Vector3) -> Vector3:
	if ground.is_valid(): return ground.call(p, up)
	if not is_inside_tree(): return p
	var h := 1.6 * unit * size; var q := PhysicsRayQueryParameters3D.create(p + up * h, p - up * h, 1); var r := get_world_3d().direct_space_state.intersect_ray(q); return r.position if r else p

## It keeps the pose it has at this tick
func _holds(far: float) -> bool: return _set and _wait > 0 and (far >= (BUSY_M if afloat or _walk > 0.15 or reason == "fright" else EVERY[0][0]) or _blind)
## The same asked beforehand, by one whose place takes work to find: true = this tick is over for it, nobody would see what is found
func rests(pos: Vector3, dt: float) -> bool:
	if not _set or _wait < 2 or _in_picture(pos) == _blind: return false
	if not _holds(pos.distance_to(eye_at.call())): return false
	_wait -= 1; _owed += dt; return true

var turns := 1                         # how many near her share the work (blockout_shells.gd): each moves in full every so many ticks, in the others only what goes fast
var _act_owed := 0.0; var stands := false      # (stands: its last tick was such a small one, with nothing to do but sway)
func _all_stand() -> bool:
	for l in legs: if l.k < 1.0 or l.has("lent") and l.lent: return false
	return true
func pose(pos: Vector3, face: Vector3, up: Vector3, dt: float, light := false) -> void:
	if skel == null: return
	if light and _set and not _blind and ways != null and not afloat and ways.can_wait() and t > 0.2 and pos.distance_squared_to(_was) < 1e-10 and (face - up * face.dot(up)).normalized().dot(-global_basis.z.normalized()) > 0.9998 and _all_stand():      # it only stands and waves: no more than that is done
		_act_owed += dt; t += dt; ways.between(dt); _hip_of = -1
		for l in legs: _reach(l, up)
		stands = true
		return
	stands = false; var far := pos.distance_to(eye_at.call()); seen_from = far; _wait -= 1; _owed += dt; var seen := _in_picture(pos); if seen and _blind: _wait = 0
	_blind = not seen
	if _holds(far): return
	for e in EVERY: if far < e[0] or e[0] == INF: _wait = e[1] * slow if _set else 1 + get_instance_id() / 256 % int(e[1]); break
	if _blind and _set: _wait = maxi(_wait, UNSEEN)      # (the first wait is each animal's own, so that a pair never falls due on one tick)
	dt = _owed; _owed = 0.0
	t += dt; up = up.normalized(); var fw := (face - up * face.dot(up)).normalized(); var want := Basis(fw.cross(up), up, -fw).orthonormalized()
	if not _set: global_transform = Transform3D(want.scaled(Vector3.ONE * size), pos)
	var q := global_basis.orthonormalized().get_rotation_quaternion(); q = q.slerp(want.get_rotation_quaternion(), 1.0 - exp(-dt * 14.0)); global_transform = Transform3D(Basis(q).scaled(Vector3.ONE * size), pos)
	if _was != Vector3.INF and dt > 0.0: _vel = _vel.lerp((pos - _was) / dt, 1.0 - exp(-dt * 12.0))
	_was = pos; _walk = clampf(_vel.length() / top_speed(), 0.0, 1.0)
	_mood_owed += dt
	if _beat % 3 == 0 or reason == "fright" or not _set:      # (a mood takes a third of a second and more to come: three ticks at once are no step)
		for k in mood: mood[k] = lerpf(mood[k], (strength if k == reason else 0.0) if reason != "calm" else float(k == "calm"), 1.0 - exp(-_mood_owed * (9.0 if k == "fright" else 3.5)))
		_mood_owed = 0.0
	for l in legs: if not _set: l.at = _floor(global_transform * _home(l), up); l.from = l.at; l.to = l.at
	_set = true
	if afloat: _hang(up, dt)
	else:
		if _flew: for l in legs: l.from = l.at; l.k = 0.0
		_step(up, dt)
	_flew = afloat
	_act_owed += dt; light = light and ways != null and far < 1.8 and t > 0.2 and ways.can_wait()
	if light: ways.between(dt)
	elif far < STILL_M or t < 0.2:
		dt = _act_owed; _act_owed = 0.0
		if ways != null:
			for l in legs: if l.has("lent"): l["was"] = l.bones.map(func(n): return skel.get_bone_pose_rotation(id[n]))
			ways.act(dt)
		else: _act(dt)
	_inv = global_transform.affine_inverse(); _hip_of = -1      # (the piece all its legs hang on is asked once where it is, not once a leg: each asking after a turned leg works the whole skeleton through again)
	for l in legs:
		if not l.get("lent", false): _reach(l, up)
		if l.get("soft", 0.0) > 0.0 and l.has("was"):      # (a leg that has just become a hand, or a foot again, does not jump into its new bend)
			l.soft -= dt; for i in 4: skel.set_bone_pose_rotation(id[l.bones[i]], (l.was[i] as Quaternion).slerp(skel.get_bone_pose_rotation(id[l.bones[i]]), 1.0 - exp(-dt * 13.0) if l.soft > 0.0 else 1.0))
	if light: return
	_beat += 1
	if _beat % (4 if far >= 1.2 else 2 if _walk > 0.1 else 3) == 1 and far < STILL_M and not on_soft: _contact(up)      # every other tick when it goes, every third when it stands, every fourth from farther off: a soft shade
	if _beat == 1 or _beat % (2 if far < 1.2 else 4) == 0: for h in _solids: h[0].transform = skel.get_bone_global_pose(h[1])

## Is it anywhere near what the camera shows? Wide: 70 degrees off its middle, the corner of the widest picture lies 55 off. No camera (a test, a tool) = yes
var _blind := false
func _in_picture(pos: Vector3) -> bool:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null; if c == null: return true
	var d := pos - c.global_position; return d.length_squared() < 0.36 or -c.global_basis.z.dot(d) > 0.34 * d.length()

## The shade under it: a net of 11 x 11 points on the ground, dark under the belly and at each foot. The ground is looked for again only when it has moved on by a centimetre or has turned
const NET := 11
var _beat := 0
var _net: MeshInstance3D
var _net_at := Vector3.INF
var _net_way := Vector3.ZERO
var _net_seen := Vector3.ZERO
var _net_drawn := Vector3.ZERO
var _net_p := PackedVector3Array()
var _net_ix := PackedInt32Array()
## Made when the animal is, with one flat cell in it, so that the card's programs for it are built while the place loads. Made at the first step near her, they stopped the picture for 1.5 to 2.9 s as she swam up to
## the cleaner shrimp (Quality on the Mac, 28 Dec 2026). tests/test_shell_start.gd
func _make_net() -> void:
	_net = MeshInstance3D.new(); _net.mesh = ArrayMesh.new(); _net.top_level = true; _net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _net.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); var m := ShaderMaterial.new(); m.shader = preload("res://fish/shell_contact.gdshader"); m.render_priority = 1; _net.material_override = m; add_child(_net)
	for y in NET - 1: for x in NET - 1: var a := y * NET + x; _net_ix.append_array([a, a + 1, a + NET, a + 1, a + NET + 1, a + NET])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]); arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK]); arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	(_net.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _net.visible = false

func _contact(up: Vector3) -> void:
	if _net == null: _make_net()
	_net.visible = not afloat
	if afloat: return
	var far := _reach_m; for l in legs: far = maxf(far, Vector2(l.home.x, l.home.z).length())
	far = far * size * 1.6; var fw := -global_basis.z.normalized(); var sd := global_basis.x.normalized(); var step := far * 2.0 / (NET - 1)
	if global_position.distance_to(_net_at) > (0.01 if seen_from < 1.8 else 0.025) or fw.dot(_net_way) < (0.985 if seen_from < 1.8 else 0.94):
		_net_at = global_position; _net_way = fw; _net_p.clear()
		for y in NET: for x in NET: var g: Vector3 = global_position + sd * (x * step - far) + fw * (y * step - far); _net_p.append(_floor(g, up) + up * 0.0002)      # (the shader keeps it before the ground; higher up, a toe stood through its own shade)
	_net_marks()
	if _net_at.distance_to(_net_drawn) < 1e-4 and fw.dot(_net_seen) > 0.99995: return
	_net_drawn = _net_at; _net_seen = fw; _net.global_transform = Transform3D.IDENTITY
	var c := PackedColorArray(); for p in _net_p: c.append(Color(smoothstep(1.0, 0.7, maxf(absf((p - global_position).dot(sd)), absf((p - global_position).dot(fw))) / far), 0, 0))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = _net_p; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = _net_ix; var am := _net.mesh as ArrayMesh; am.clear_surfaces(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## ... and where its feet and limbs are now, for the shade's shader
func _net_marks() -> void:
	var fw := -global_basis.z.normalized(); var sd := global_basis.x.normalized(); var up := global_basis.y.normalized()
	var u := unit * size; var mat := _net.material_override as ShaderMaterial; var feet_: Array = legs.map(func(l): return Vector4(l.at.x, l.at.y, l.at.z, 1.0 - smoothstep(0.0, 0.25 * u, ((l.at as Vector3) - (l.to as Vector3)).dot(up)) if l.k < 1.0 else 1.0))      # (a lifted foot takes its shade away)
	while feet_.size() < 10: feet_.append(Vector4.ZERO)
	mat.set_shader_parameter("feet", feet_); mat.set_shader_parameter("unit", u); mat.set_shader_parameter("mid", global_transform * Vector3(0, 0, _belly.y)); mat.set_shader_parameter("side", sd / (_belly.x * size)); mat.set_shader_parameter("ahead", fw / (_belly.z * size))
	var from := PackedVector4Array(); var to := PackedVector4Array(); var at_ := skel.global_transform
	for q in _rods:
		var g := at_ * skel.get_bone_global_pose(q[0]); var p0: Vector3 = g * (q[1] as Vector3); var p1: Vector3 = g * (q[2] as Vector3); from.append(Vector4(p0.x, p0.y, p0.z, q[3] * size)); to.append(Vector4(p1.x, p1.y, p1.z, q[4]))
	mat.set_shader_parameter("rods", from.size()); mat.set_shader_parameter("from", from); mat.set_shader_parameter("to", to)

## Feet in open water: drawn in under the body, each a little behind it
func _hang(up: Vector3, dt: float) -> void:
	var u := unit * size
	for l in legs: l.k = 1.0; l.at = (l.at as Vector3).lerp(global_transform * ((l.home as Vector3) * 0.8) - up * 0.05 * u, 1.0 - exp(-dt * 22.0)); l.to = l.at; l.from = l.at

## Where a foot belongs: as the body was built, but the higher it stands on its legs the closer it draws its feet, so that no leg is stretched straight (`straight` of a kind's record: the most of its full length a standing leg may reach; a run keeps its wide stride)
func _home(l: Dictionary) -> Vector3:
	var h: Vector3 = l.home; var most: float = ways.body.get("straight", 0.0) if ways != null else 0.0; if most <= 0.0: return h
	var p: Array = l.p; var whole: float = p[0].distance_to(p[1]) + p[1].distance_to(p[3]); var d: Vector3 = p[3] - p[0]; d.y -= maxf(ways._stood.y, 0.0) * unit
	var flat := Vector2(d.x, d.z); most = lerpf(most, 0.92, _walk); var room := sqrt(maxf((most * whole) ** 2 - d.y * d.y, (0.25 * whole) ** 2)); if flat.length() <= room: return h
	var in_ := flat.normalized() * (flat.length() - room); return h - Vector3(in_.x, 0, in_.y)
## Feet: stand, or step to where the body will be when they land
func _step(up: Vector3, dt: float) -> void:
	var u := unit * size; var air := [0, 0]
	for l in legs: if l.k < 1.0 and not l.get("lent", false): air[l.group] += 1
	for l in legs:
		if l.get("lent", false): l.at = global_transform * (skel.get_bone_global_pose(id[l.bones[3]]) * ((l.p[4] as Vector3) - l.p[3])); l.from = l.at; l.k = 0.0; l["back"] = true; continue      # (this one is a hand just now, fish/shell_ways.gd; given back, it steps down from where it is)
		var home: Vector3 = global_transform * _home(l)
		if l.k >= 1.0:
			var off: Vector3 = l.at - home; off -= up * off.dot(up)
			if off.length() > float(gait.reach) * u * lerpf(0.45, 0.8, _walk) * (1.0 - 0.6 * smoothstep(2.7, 2.95, float(l.get("bend", 0.0)))) and air[1 - l.group] == 0: l.from = l.at; l.k = 0.0; air[l.group] += 1; foot_left.emit(l.at, int(l.ix))      # (a leg all but straight steps sooner: where the ground falls away it would hang over its foothold)
			elif off.length() > float(gait.reach) * u * 2.2: l.from = l.at; l.k = 0.0; foot_left.emit(l.at, int(l.ix))
		if l.k < 1.0:
			l.k = minf(l.k + dt / float(gait.step_s), 1.0); l.to = _floor(home + _vel * float(gait.step_s) * (1.0 - l.k) + _vel.limit_length(top_speed()).normalized() * float(gait.reach) * u * 0.55 * _walk ** 0.5, up)      # it lands ahead of its place, so that it stands as long before it as behind
			var s: float = l.k * l.k * (3.0 - 2.0 * l.k); l.at = (l.from as Vector3).lerp(l.to, s) + up * sin(PI * minf(l.k * 1.05, 1.0)) ** (1.0 if ways == null else 1.6) * float(gait.lift) * u
			var g := _floor(l.at, up); if (l.at - g).dot(up) < 0.0: l.at = g      # over a bump, not through it
			if l.k >= 1.0: foot_landed.emit(l.at, up, clampf(0.35 + 0.65 * _walk, 0.0, 1.0), int(l.ix))

var _hip_of := -1
var _hip_at := Transform3D.IDENTITY
## Two hinges, solved exactly: hip to knee, knee to wrist (the ankle keeps its bend), and the toe comes down as it does at rest
func _reach(l: Dictionary, _up: Vector3) -> void:
	var p: Array = l.p; if not l.has("ids"): l["ids"] = l.bones.map(func(n): return id[n]); l["par"] = skel.get_bone_parent(l.ids[0]); l["hip"] = p[0] - rest[skel.get_bone_name(l.par)]; l["out0"] = Vector3(p[4].x - p[0].x, 0, p[4].z - p[0].z).normalized(); l["sole"] = p[3] - p[4]; l["la"] = p[0].distance_to(p[1]); l["lb"] = p[1].distance_to(p[3]); l["f0"] = _frame(p[1] - p[0], (p[1] - p[0] as Vector3).cross(p[3] - p[0]).normalized()).inverse(); l["f1"] = _frame(p[3] - p[1], (p[1] - p[0] as Vector3).cross(p[3] - p[0]).normalized()).inverse(); l["f2"] = _frame(p[4] - p[3], (p[1] - p[0] as Vector3).cross(p[3] - p[0]).normalized()).inverse()
	if int(l.par) != _hip_of: _hip_of = l.par; _hip_at = skel.get_bone_global_pose(_hip_of)
	var body := _hip_at; var hip: Vector3 = body * (l.hip as Vector3); var toe: Vector3 = _inv * (l.at as Vector3)
	var out0: Vector3 = l.out0; var la: float = l.la; var lb: float = l.lb; var ids: Array = l.ids; var out: Vector3 = (Vector3(toe.x - hip.x, 0, toe.z - hip.z) + out0 * 0.15 * (la + lb)).normalized()      # (its own side weighs in: a foot that passes under its hip does not spin the leg round)
	var yaw := Basis(Quaternion(out0, out)) if out0.dot(out) > -0.95 else Basis.IDENTITY
	var wrist: Vector3 = toe + yaw * (l.sole as Vector3); var d := wrist - hip; var len := clampf(d.length(), absf(la - lb) * 1.02, (la + lb) * 0.998); d = d.normalized()
	var side := d.cross(Vector3.UP).normalized(); if side.dot(out.cross(Vector3.UP)) < 0.0: side = -side
	var high := side.cross(d).rotated(d, l.get("splay", 0.0) * (1.0 if (out0.z > 0.0) == l.left else -1.0))      # (splay: the knee swings out from the belly, the foot stays)
	var ca := clampf((la * la + len * len - lb * lb) / (2.0 * la * len), -1.0, 1.0)
	var bend := acos(clampf((la * la + lb * lb - len * len) / (2.0 * la * lb), -1.0, 1.0))      # (a leg pulled straight folds with a snap when its foot lifts: in the air its knee folds no faster than 29 degrees a picture)
	if float(l.k) < 1.0 and l.has("bend") and absf(bend - float(l.bend)) > 0.5: bend = l.bend + signf(bend - float(l.bend)) * 0.5; len = sqrt(la * la + lb * lb - 2.0 * la * lb * cos(bend)); ca = clampf((la * la + len * len - lb * lb) / (2.0 * la * len), -1.0, 1.0)
	l["bend"] = bend; var knee := hip + (d * ca + high * sqrt(1.0 - ca * ca)) * la; wrist = hip + d * len
	var n1 := (knee - hip).cross(wrist - hip).normalized()
	var qa := _frame(knee - hip, n1) * (l.f0 as Basis); var qb := _frame(wrist - knee, n1) * (l.f1 as Basis); var qd := _frame(toe - wrist, n1) * (l.f2 as Basis)
	skel.set_bone_pose_rotation(ids[0], (body.basis.inverse() * qa).get_rotation_quaternion()); skel.set_bone_pose_rotation(ids[1], (qa.inverse() * qb).get_rotation_quaternion())
	var end := (qb.inverse() * qd).get_rotation_quaternion()
	if float(l.k) < 1.0 and l.has("end"): var g := (l.end as Quaternion).angle_to(end); if g > 0.5: end = (l.end as Quaternion).slerp(end, 0.5 / g)      # (the last piece too: it points at where the foot will be, and a folding knee is not there yet)
	l["end"] = end; skel.set_bone_pose_rotation(ids[3], end)
## What throws its shadow: every limb's pieces and the solids of its body, each a rod with round ends, how thick its own skin says
var _dense := 1.0
var _coat := 0.0
var _rods: Array = []                 # [bone, its two ends in that bone's frame, their radius, how dense it is 0..1]
func _rod_list() -> void:
	_rods.clear()
	var pts := _skin_of(); var limb := RegEx.create_from_string("^((leg\\d+|claw|pick|jaw)[a-e]|fan(inner|outer))_[lr]$")
	for b: String in id:      # (hands and feelers are too thin to matter)
		if limb.search(b) == null or not pts.has(b): continue
		var own: PackedVector3Array = pts[b]; var end := Vector3.ZERO
		for p in own: if p.length_squared() > end.length_squared(): end = p      # its skin's farthest point is where it ends
		if end.length() < 0.002: continue
		var ax := end.normalized(); var wide := 0.0
		var tip := 0.0; var n_tip := 0
		for p in own:
			var off := (p - ax * p.dot(ax)).length(); wide += off
			if p.dot(ax) > 0.6 * end.length(): tip += off; n_tip += 1
		if b.begins_with("fan"):      # a blade is broad: two rods side by side that part toward its tip (as one, the tail's shade was a fork)
			var sd := Vector3.ZERO; for p in own: var off := p - ax * p.dot(ax); if off.length_squared() > sd.length_squared(): sd = off
			var half := sd.length(); sd = sd.normalized(); for k in [-1.0, 1.0]: _rods.append([id[b], sd * half * 0.12 * k + ax * half * 0.4, ax * (end.length() - half * 0.55) + sd * half * 0.46 * k, half * 0.50, 1.0])
			continue
		wide /= own.size(); _rods.append([id[b], Vector3.ZERO, end, lerpf(wide, minf(wide, tip / maxi(n_tip, 1)), 0.6) * 0.9, 1.0])      # (a claw runs out to a point: as thick as its root its shadow was a hard dash beside the toe)
	for h in _solids:
		if skel.get_bone_name(h[1]) == "tail": continue      # (its blades are rods of their own)
		if skel.get_bone_name(h[1]) == "thorax" and _slices(h[1], pts["thorax"]): continue
		var hull: PackedVector3Array = (h[0].shape as ConvexPolygonShape3D).points; var box := AABB(hull[0], Vector3.ZERO)
		for p in hull: box = box.expand(p)
		var k := box.get_longest_axis_index(); var half := box.size * 0.5; var rad := (half[(k + 1) % 3] + half[(k + 2) % 3]) * (0.44 if skel.get_bone_name(h[1]).begins_with("polyp") else 0.47); var way := Vector3.ZERO; way[k] = maxf(half[k] - rad * (1.6 if skel.get_bone_name(h[1]).begins_with("polyp") else 0.4), 0.0); _rods.append([h[1], box.get_center() - way, box.get_center() + way, rad, 0.55 if skel.get_bone_name(h[1]).begins_with("polyp") else 1.0])
	_rods.sort_custom(func(a, b): return a[3] > b[3]); if _rods.size() > 40: _rods.resize(40)
## The broad body is five short rods side by side, each as wide and as thick as its own skin there: as one rod its shade was a pill half as long again as the body
const SLICES := 5
func _slices(bone: int, own: PackedVector3Array) -> bool:
	var box := AABB(own[0], Vector3.ZERO); for p in own: box = box.expand(p)
	var k := box.get_longest_axis_index(); var a := (k + 1) % 3; var b := (k + 2) % 3; var long := box.size[k]; var at := box.position[k]; var found := []
	for i in SLICES:
		var lo := Vector2(INF, INF); var hi := -lo; var mid := at + long * (i + 0.5) / SLICES
		for p in own: if absf(p[k] - mid) < long * 0.6 / SLICES: lo = lo.min(Vector2(p[a], p[b])); hi = hi.max(Vector2(p[a], p[b]))
		if hi.x <= lo.x or hi.y <= lo.y: return false
		var half := (hi - lo) * 0.5; var broad := a if half.x > half.y else b; var rad := minf(half.x, half.y); var c := Vector3.ZERO; c[k] = clampf(mid, at + rad, at + long - rad); c[a] = (lo.x + hi.x) * 0.5; c[b] = (lo.y + hi.y) * 0.5
		var way := Vector3.ZERO; way[broad] = maxf(half.x, half.y) - rad; found.append([bone, c - way, c + way, rad, 1.0])
	_rods.append_array(found); return true
## every bone's own skin at rest, in that bone's frame, from the coarsest mesh: all it has there, a clear shell and the soft body in it too (they are a surface of their own: left out, the body threw a row of stripes for a shadow)
func _skin_of() -> Dictionary:
	var mi := skel.get_node("skin%d" % (FILES.size() - 1)) as MeshInstance3D; var o := {}
	for srf in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(srf); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var n := bones.size() / v.size()
		for i in v.size():
			var b := 0; for k in n: if w[i * n + k] > w[i * n + b]: b = k
			var j := mi.skin.get_bind_bone(bones[i * n + b]); var name_ := skel.get_bone_name(j) if j >= 0 else String(mi.skin.get_bind_name(bones[i * n + b]))
			if not o.has(name_): o[name_] = PackedVector3Array()
			o[name_].append(v[i] - (rest[name_] as Vector3))
	return o
static func _frame(d: Vector3, n: Vector3) -> Basis: d = d.normalized(); var m := (n - d * n.dot(d)).normalized(); return Basis(d, m, d.cross(m))

## What the rest of it does: an animal of its own fills this. turn() = a bone by an axis times an angle, in the body's axes
func _act(_dt: float) -> void: pass
func turn(bone: String, w: Vector3) -> void:
	var a := w.length(); skel.set_bone_pose_rotation(id[bone], Quaternion(w / a, a) if a > 1e-5 else Quaternion.IDENTITY)
func where(bone: String) -> Vector3: return skel.global_transform * skel.get_bone_global_pose(id[bone]).origin
## a soft random wander in -1 .. 1, its own for every k
func drift(k: float, f := 0.3) -> float: return 0.6 * sin(t * f * TAU + k * 12.9) + 0.4 * sin(t * f * 1.73 * TAU + k * 78.2)
