## Wild swimmers for the glowing plankton's films (29 Dec 2026; Gary: "Test with wild motions, the smaller the animal, the faster and wilder it should be to get same brightness", "Test breaching too"). A stand-in, not the game's:
## a giant (fish/giant_swimmer.gd) that bursts, turns hard, rolls, or leaps out of the sea and falls back. Its clock runs with its size: a whale's turn takes seconds, a jack's a blink.
##   how = "wild" | "breach";  jack = true: a trevally's own mesh, 0.5 m, bent from side to side by the same law (its body lies on its side in the mesh, the swimmer is rolled back)
extends "res://fish/giant_swimmer.gd"
const JACK := "res://assets/creatures/caranx_melampygus_nemo/fish_LOD1.glb"
var how := "wild"; var jack := false; var late := 0.0; var swum := 0.0
var _at := Vector3.INF; var _v := Vector3.FORWARD; var _yaw := 0.0; var _pitch := 0.0; var _roll := 0.0; var _was_air := false; var _fell := -1.0; var _amp := 0.0
var U := 7.0; var T := 1.0      # its burst (m/s), its own second

func _ready() -> void:
	super._ready(); var long := LENGTH if not jack else 0.5; _amp = prof.amp
	U = {"humpback": 5.0, "manta": 4.2}.get(species, 7.5); T = {"humpback": 2.6, "manta": 1.5}.get(species, 1.0)
	if jack: U = 3.6; T = 0.36; _dress()
	if how == "breach": U = {"humpback": 8.0, "manta": 6.0}.get(species, 8.5) if not jack else 5.0
	prof = prof.duplicate(true); if species != "manta": prof.amp *= 1.35

func _dress() -> void:
	var from: Node = (load(JACK) as PackedScene).instantiate(); var mi: MeshInstance3D = from.find_children("*", "MeshInstance3D", true, false)[0]; var am := ArrayMesh.new(); var k := 2.6 / mi.mesh.get_aabb().size.x
	for i in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(i); var o := []; o.resize(Mesh.ARRAY_MAX); var v: PackedVector3Array = a[0]; var n: PackedVector3Array = a[1]; var c := PackedColorArray(); c.resize(v.size()); c.fill(Color(0, 0, 0, 0))
		for j in v.size(): v[j] = Vector3(v[j].y, -v[j].z, v[j].x) * k - Vector3(0, 0, 1.3); n[j] = Vector3(n[j].y, -n[j].z, n[j].x)      # x along, y up, z aside -> z along, x up, y aside
		o[0] = v; o[1] = n; o[Mesh.ARRAY_COLOR] = c; o[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]; o[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]; o[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	for i in 3: var q: MeshInstance3D = get_node("skin%d" % i); q.mesh = am; q.visible = i == 0; q.visibility_range_end = 0.0
	var m := mi.mesh.surface_get_material(0) as BaseMaterial3D; skin.set_shader_parameter("albedo_tex", m.albedo_texture); from.free()

func _sea() -> float: return SeaTouch.now.level_at(_at.x, _at.z) if SeaTouch.now != null else 0.0

func _physics_process(dt: float) -> void:
	if _at == Vector3.INF: _at = origin; _v = Vector3.FORWARD * U * 0.5; if how == "breach": _at.y -= minf(LENGTH * 1.5, 9.0) if not jack else 1.1
	t += dt; var s := maxf(t - late * T, 0.0) / T; var air: bool = how == "breach" and _at.y > _sea() - 0.1 * LENGTH; var want := U; var hard := 0.0
	if how == "wild":      # a burst, a hard turn, a roll at full speed, a turn the other way; and again
		var c := fposmod(s, 4.0); var turn := smoothstep(0.9, 1.1, c) * (1.0 - smoothstep(1.6, 1.8, c)) - smoothstep(2.9, 3.1, c) * (1.0 - smoothstep(3.6, 3.8, c)); hard = absf(turn)
		want = U * (0.45 + 0.75 * (smoothstep(0.0, 0.25, c) * (1.0 - smoothstep(0.7, 1.0, c)) + smoothstep(1.7, 1.95, c) * (1.0 - smoothstep(2.6, 2.95, c))))
		_yaw += turn * 2.9 * dt / T; _roll = turn * 1.25 + TAU * smoothstep(1.9, 2.75, c); _pitch = 0.45 * sin(s * PI * 0.5) - clampf((_at.y - origin.y) / LENGTH, -1.0, 1.0) * 0.5
	else:
		var up: float = {"humpback": 1.15, "manta": 1.05}.get(species, 0.95); var go := s - 0.7
		if _was_air and not air and _fell < 0.0 and _v.y < 0.0: _fell = t
		if air: _v.y -= 9.8 * dt; _was_air = true; _pitch = lerp_angle(_pitch, asin(clampf(_v.normalized().y, -1.0, 1.0)) if species != "humpback" else 0.55, dt * (3.5 if species != "humpback" else 0.9)); _roll += dt * {"humpback": 1.1, "manta": 1.5}.get(species, 0.0)
		elif _fell >= 0.0: _pitch = lerpf(_pitch, 0.35 if _at.y < origin.y - LENGTH else -0.1, dt * 1.6 / T); want = U * 0.6; _roll = lerp_angle(_roll, 0.0, dt * 1.5 / T)
		else: _pitch = up * smoothstep(0.0, 0.7, go); want = U * (0.5 + 0.55 * smoothstep(0.0, 0.8, go))
	var face := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	if not air: _v = _v.lerp(-face.z * want, 1.0 - exp(-dt * 5.0 / T))
	_at += _v * dt; velocity = _v
	var long := LENGTH if not jack else 0.5; var f := clampf(0.55 * _v.length() / long * (1.6 if species != "manta" else 1.0) * (0.35 if air else 1.0) + 0.6 * hard / T, 0.15, 9.0); swum += TAU * f * dt
	global_transform = Transform3D(face * Basis(Vector3.BACK, _roll + (-PI * 0.5 if jack else 0.0)), _at); _swim(0.0)
	if skin != null: skin.set_shader_parameter("amp", prof.amp)
	if SeaTouch.now != null and how == "breach": _touch(dt)

func _swim(_tt: float) -> void: super._swim(swum / maxf(omega, 0.01))
func _process(_d: float) -> void: pass

func _touch(dt: float) -> void:      # its trunk as a row of balls for the sea it breaks (adapters/godot/sea_touch.gd)
	var p := PackedVector3Array(); var r := PackedFloat32Array(); var v := PackedFloat32Array()
	for i in 5: var u := 0.1 + 0.2 * i; var rr := maxf(Species.radius(prof, u) * LENGTH, 0.03); p.append(global_transform * Vector3(0, 0, (u - 0.5) * LENGTH)); r.append(rr); v.append(PI * rr * rr * LENGTH * 0.2 * 0.8)
	SeaTouch.now.move(name + str(get_instance_id()), p, r, v, dt, t, SeaTouch.now.level_at)
