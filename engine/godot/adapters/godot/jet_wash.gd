## The wash behind ducted jets 0.3.0 (27 Dec 2026), one tube a jet: girl's backpack now, made for Atlas and the ships too (their jets are the same part, larger: set `wide` to the nozzle's radius).
## Clear stirred water that bends what lies behind it (look/jet_wash.gdshader). The water that leaves a jet is followed for LIFE seconds, so its wash bends behind a turn, trails long at
## speed and stands short and thick from a standstill, and is the same at any picture rate. Air and sand in it: Bubbles._jets.
## Use: add_child(wash); each tick wash.step([[where, which way], ..], how fast its owner goes (m/s, world), 0..1 how hard they push, dt)
class_name JetWash
extends Node3D
const ROWS := 16; const SIDES := 12
const LIFE := 0.55      # s: how long the water is followed
const SLOW := 4.0       # /s: how fast still water stops it
const OPEN := 0.20      # m wider a metre on (a round jet in still water opens by about a fifth of its way)
var wide := 0.019       # m, a nozzle's radius
var throw := 3.4        # m/s: how fast the water leaves at full push, past the water it is thrown into
var far := 14.0         # m: not drawn beyond
var tubes: Array = []   # [MeshInstance3D, thrown] each; thrown: [when, where, how fast, how hard], newest first
var _t := 0.0
var _seen := false
var _due := false      # something was thrown since the last picture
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
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8)); mi.visibility_range_end = far; mi.visible = false
		add_child(mi); tubes.append([mi, [], -1e9])      # (the last: when it last pushed)

## where a parcel is now, and how far through the water it has come
static func way_of(q: Array, now: float) -> Array:
	var s := (1.0 - exp(-SLOW * (now - float(q[0])))) / SLOW; return [(q[1] as Vector3) + (q[2] as Vector3) * s, (q[2] as Vector3).length() * s]

func step(jets: Array, vel: Vector3, push: float, dt: float) -> void:
	_grow(jets.size())      # before they are needed, so that the first push does not wait for their shader
	if push <= 0.01 and not _seen: return      # off, and the last of it gone
	_t += dt; _seen = false
	if _t > 600.0: for tb in tubes: tb[1].clear(); tb[2] = -1e9
	_t = fposmod(_t, 600.0)
	for i in tubes.size():
		var mi: MeshInstance3D = tubes[i][0]; var th: Array = tubes[i][1]
		if i >= jets.size(): mi.visible = false; th.clear(); continue
		var at: Vector3 = jets[i][0]
		if not th.is_empty() and (th[0][1] as Vector3).distance_to(at) > 1.5: th.clear()      # put somewhere else: it starts again
		th.push_front([_t, at, (jets[i][1] as Vector3) * throw * (0.35 + 0.65 * push) + vel * 0.10, push])
		while th.size() > 2 and _t - float(th[-2][0]) > LIFE: th.pop_back()
		if push > 0.01: tubes[i][2] = _t
		if _t - float(tubes[i][2]) <= LIFE: _seen = true; mi.global_position = at
		else: mi.visible = false; th.clear()
	_due = _seen

func _process(_dt: float) -> void:
	if _due: shape()

## the tubes as the water stands now. Once a picture, not at every tick: nobody sees the ones between
func shape() -> void:
	_due = false
	for tb in tubes:
		var mi: MeshInstance3D = tb[0]; var th: Array = tb[1]
		if th.is_empty(): continue
		var way := PackedVector4Array(); var fat := PackedVector4Array(); way.resize(ROWS); fat.resize(ROWS); var k := 0; var most := 0.0
		for r in ROWS:
			var age := minf(LIFE * pow(float(r) / (ROWS - 1), 1.3), _t - float(th[-1][0]))
			while k < th.size() - 2 and _t - float(th[k + 1][0]) < age: k += 1
			var a: Array = th[k]; var b: Array = th[mini(k + 1, th.size() - 1)]; var ga := _t - float(a[0]); var gb := _t - float(b[0]); var f := clampf((age - ga) / maxf(gb - ga, 1e-6), 0.0, 1.0)
			var va: Vector3 = a[2]; var vb: Vector3 = b[2]; var sa := (1.0 - exp(-SLOW * ga)) / SLOW; var sb := (1.0 - exp(-SLOW * gb)) / SLOW      # (way_of, written out: this runs 64 times a tick)
			var p := (a[1] as Vector3 + va * sa).lerp(b[1] as Vector3 + vb * sb, f); var hard := lerpf(float(a[3]), float(b[3]), f)
			way[r] = Vector4(p.x, p.y, p.z, _t - age); fat[r] = Vector4(wide + OPEN * lerpf(va.length() * sa, vb.length() * sb, f), hard, age / LIFE, 0.0); most = maxf(most, hard)
		mi.visible = most > 0.01
		if mi.visible: var m: ShaderMaterial = mi.material_override; m.set_shader_parameter("way", way); m.set_shader_parameter("fat", fat)
