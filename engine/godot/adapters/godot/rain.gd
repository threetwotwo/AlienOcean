## Rain 0.1.0 (1 Jan 2027, thread "Make rain and wet surfaces real"; Gary: "10/10 rain. Photo refs. And how rain interacts with surfaces."): the rain round the eye, from the lens out to about 35 m.
## The far curtains belong to the sky (look/sky_map.glsl rain()). Here: falling drops (look/rain_fall.gdshader), what they throw up on the sea (look/rain_splash.gdshader), and the two numbers every wet thing reads:
## rain_k (how hard, the clock, the wind's slant) also draws the rings on the sea (look/rain_sea.gdshaderinc).
## A sky mood says how hard it rains: "rain" in world_dress/sky/moods.json, mm an hour. Rain comes and goes over SOFT seconds. WorldRoot makes one and calls tick() each picture.
class_name Rain extends Node3D
const FULL := 50.0          # mm an hour = 1
const SOFT := 6.0           # s in which the rain changes
const LEAN := 1.25          # the most it leans: m sideways for each m fallen (the far curtains lean .6 to 1.5)
const FALL := [4000, 24000, 22000]; const HITS := [3600, 4232, 4500]      # 4 nets of 30 x 30 squares, 2 of 46 x 46 (look/rain_splash.gdshader), and the far ones
static var now: Rain = null
var mm_h := 0.0; var mm_now := 0.0; var wind := Vector2.ZERO; var clock := 0.0; var lean := Vector2.ZERO      # lean: m sideways for each m fallen; mm_h is what is asked for; wind: world x, z, m/s
var fall := MeshInstance3D.new(); var hits := MeshInstance3D.new(); var _eye := Vector3.INF; var _storm := false
static var _prog := {}

static func quads(n: Array) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var c := [Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]
	for b in n.size(): for i in n[b]:
		var k := v.size(); for q in 4: v.append(c[q]); uv.append(Vector2(i, b))
		for q in [0, 1, 2, 0, 2, 3]: ix.append(k + q)
	var m := []; m.resize(Mesh.ARRAY_MAX); m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_TEX_UV] = uv; m[Mesh.ARRAY_INDEX] = ix; var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m); return a

func _init() -> void:
	name = "Rain"; now = self; visible = false
	for q in [[fall, FALL, "rain_fall", 6], [hits, HITS, "rain_splash", 5]]:
		var m: MeshInstance3D = q[0]; m.mesh = quads(q[1]); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120)); m.layers = 1 << (SeaFloorMap.HERS_LAYER - 1)
		var mat := ShaderMaterial.new(); mat.shader = load("res://look/%s.gdshader" % q[2]); mat.render_priority = q[3]; m.material_override = mat; add_child(m)
func _exit_tree() -> void:
	if now == self: now = null

## 0 .. 1 for so many mm an hour: twice the rain looks a good deal less than twice as hard
static func hard_of(mm: float) -> float: return pow(clampf(mm / FULL, 0.0, 1.4), 0.6)
func hard() -> float: return hard_of(mm_now)
## at once, without the slow coming (a place loads, a tool)
func set_now(mm: float) -> void: mm_h = mm; mm_now = mm

## storm: the sea wears the storm's waves, which are pushed otherwise (SEA_SHORT_WAVES)
func tick(dt: float, cam: Camera3D, under: bool, storm: bool) -> void:
	mm_now = move_toward(lerpf(mm_now, mm_h, 1.0 - exp(-dt * 3.0 / SOFT)), mm_h, dt * 0.05); clock = fmod(clock + dt, 1024.0); var k := hard(); var s := wind / 8.0; s = s.limit_length(LEAN); lean = s
	RenderingServer.global_shader_parameter_set("rain_k", Vector4(k, clock, s.x, s.y)); visible = k > 0.0 and not under and cam != null; if not visible: _eye = Vector3.INF; return
	var p := cam.global_position; global_position = p; var v := (p - _eye) / dt if dt > 0.0 and _eye != Vector3.INF else Vector3.ZERO; _eye = p
	(fall.material_override as ShaderMaterial).set_shader_parameter("eye_v", v if v.length() < 40.0 else Vector3.ZERO)
	if storm != _storm:
		_storm = storm; var base: Shader = load("res://look/rain_splash.gdshader"); if not _prog.has(true): _prog[false] = base; var q := Shader.new(); q.code = base.code.replace("//! storm", "#define SEA_SHORT_WAVES"); _prog[true] = q
		(hits.material_override as ShaderMaterial).shader = _prog[storm]
