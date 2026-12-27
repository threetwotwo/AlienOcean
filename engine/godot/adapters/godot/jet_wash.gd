## The wash behind ducted jets (27 Dec 2026), one tube a jet: girl's backpack now, made for Atlas and the ships too (their jets are the same part, larger: set `wide` to the nozzle's radius).
## The water that leaves a jet is followed for a quarter of a second, a row a tick, so its wash bends behind a turn, trails long at speed and stands short and thick from a standstill.
## Use: add_child(wash); each tick wash.step([[where, which way], ..], how fast its owner goes (m/s, world), 0..1 how hard they push, dt)
class_name JetWash
extends Node3D
const ROWS := 14; const SIDES := 12
var wide := 0.019       # m, a nozzle's radius
var throw := 3.4        # m/s: how fast the water leaves at full push, past the water it is thrown into
var far := 14.0         # m: not drawn beyond
var tubes: Array = []   # [MeshInstance3D, way, speed, fat] each
var _t := 0.0
var _seen := false
static var _mesh: ArrayMesh

static func _tube() -> ArrayMesh:
	if _mesh != null: return _mesh
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for r in ROWS: for s in SIDES + 1: v.append(Vector3(s, r, 0) * 0.01); nn.append(Vector3.UP); uv.append(Vector2(float(s) / SIDES, r))
	for r in ROWS - 1:
		for s in SIDES: var a := r * (SIDES + 1) + s; ix.append_array([a, a + SIDES + 1, a + 1, a + 1, a + SIDES + 1, a + SIDES + 2])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nn; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_INDEX] = ix
	_mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return _mesh

func _init() -> void: top_level = true; name = "JetWash"

func _grow(n: int) -> void:
	while tubes.size() < n:
		var mi := MeshInstance3D.new(); mi.mesh = _tube(); var m := ShaderMaterial.new(); m.shader = load("res://look/jet_wash.gdshader"); m.render_priority = 1; mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.custom_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5, 5, 5)); mi.visibility_range_end = far; mi.visible = false
		add_child(mi); var way := PackedVector4Array(); way.resize(ROWS); var fat := PackedVector4Array(); fat.resize(ROWS); var sp := PackedVector3Array(); sp.resize(ROWS); tubes.append([mi, way, sp, fat])

func step(jets: Array, vel: Vector3, push: float, dt: float) -> void:
	_grow(jets.size())      # before they are needed, so that the first push does not wait for their shader
	if push <= 0.01 and not _seen: return      # off, and the last of it gone
	_t = fposmod(_t + dt, 600.0); _seen = false
	for i in tubes.size():
		var way: PackedVector4Array = tubes[i][1]; var sp: PackedVector3Array = tubes[i][2]; var fat: PackedVector4Array = tubes[i][3]; var mi: MeshInstance3D = tubes[i][0]
		if i >= jets.size(): mi.visible = false; continue
		var at: Vector3 = jets[i][0]; var to: Vector3 = jets[i][1]
		if not mi.visible or Vector3(way[0].x, way[0].y, way[0].z).distance_to(at) > 1.5:      # off till now, or put somewhere else: it starts again
			for r in ROWS: way[r] = Vector4(at.x, at.y, at.z, _t); sp[r] = Vector3.ZERO; fat[r] = Vector4(wide, 0.0, 0.0, 0.0)
		for r in range(ROWS - 1, 0, -1):
			var p := way[r - 1]; var u := sp[r - 1] * exp(-4.0 * dt); way[r] = Vector4(p.x + u.x * dt, p.y + u.y * dt, p.z + u.z * dt, p.w); sp[r] = u
			fat[r] = Vector4(fat[r - 1].x + wide * (0.35 + 5.0 * dt), fat[r - 1].y, 0.0, 0.0)
		way[0] = Vector4(at.x, at.y, at.z, _t); sp[0] = to * throw * (0.35 + 0.65 * push) + vel * 0.10; fat[0] = Vector4(wide * 0.9, push * push, 0.0, 0.0)
		var d := 0.0; var most := 0.0
		for r in range(1, ROWS): d += Vector3(way[r].x - way[r - 1].x, way[r].y - way[r - 1].y, way[r].z - way[r - 1].z).length(); fat[r].z = d; most = maxf(most, fat[r].y)
		mi.visible = maxf(most, push) > 0.01; tubes[i][1] = way; tubes[i][2] = sp; tubes[i][3] = fat
		if mi.visible: _seen = true; mi.global_position = at; var m: ShaderMaterial = mi.material_override; m.set_shader_parameter("way", way); m.set_shader_parameter("fat", fat)
