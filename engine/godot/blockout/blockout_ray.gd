## Blockout ray 0.1.0 (28 Dec 2026, sand thread; Gary: "Test with burrowing creatures too. Can use stand ins"): the kit's grey ray that lands on sand, buries itself, lies still with its eyes out, bursts off, and carries
## sand on its back all the while. It is moved by whoever holds it: pose(xf, beat m, beat a second, dt); bury(dt, how hard) and burst() write the sand.
class_name BlockoutRay
extends Node3D
const L := 0.45; const SIDE := 0.56; const SKIN := Color(0.36, 0.33, 0.30)
var marks: SandMarks; var fall: SandFall; var bubbles: Bubbles; var back: SandBack; var mat := ShaderMaterial.new(); var body := MeshInstance3D.new()
var _ph := 0.0; var _amp := 0.0; var _tock := 0.0; var _was := Vector3.INF; var _rng := RandomNumberGenerator.new()

static func half(u: float) -> float: return 0.50 * L * (pow(sin(PI * pow(u, 0.85)), 0.8) if u > 0.0 and u < 1.0 else 0.0) + 0.012 * L
static func top(x: float, u: float) -> float: var e := pow(x / half(u), 2.0); return 0.060 * L * pow(maxf(1.0 - e, 0.0), 1.2) * (1.0 - 0.6 * u) * smoothstep(-0.02, 0.22, u)
static func z_of(u: float) -> float: return (u - 0.45) * L * 0.85

func _init(m: SandMarks, f: SandFall, b: Bubbles) -> void:
	name = "BlockoutRay"; marks = m; fall = f; bubbles = b
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var U := 56; var W := 28; var at := func(i: int, k: int, up: bool) -> Vector3: var u := float(i) / U; var x := float(k) / W * half(u); return Vector3(x, top(x, u) if up else -0.004, z_of(u))
	for up in [true, false]:
		for i in U: for k in range(-W, W):
			for q in ([[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]] if up else [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]): st.set_color(Color(1 if up else 0, 1, 0)); st.set_smooth_group(0 if up else 1); st.add_vertex(at.call(i + q[0], k + q[1], up))
	st.set_smooth_group(2); st.set_color(Color(0, 0, 0)); var T := 12
	for i in T: for k in 6:      # its tail
		for q in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]: var s := float(i + q[0]) / T; var a: float = TAU * (k + q[1]) / 6.0; var r := 0.012 * L * lerpf(2.2, 0.25, s); st.add_vertex(Vector3(cos(a) * r, sin(a) * r + 0.004, z_of(0.97) + s * 0.75 * L))
	st.generate_normals(); body.mesh = st.commit(); mat.shader = load("res://blockout/blockout_ray.gdshader"); mat.set_shader_parameter("base", SKIN); body.material_override = mat; add_child(body)
	for sx in [-1.0, 1.0]:      # eyes that stand up out of the sand
		var e := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.019 * L; s.height = 0.040 * L; s.radial_segments = 16; s.rings = 8; e.mesh = s; var em := ShaderMaterial.new(); em.shader = load("res://blockout/blockout_animal.gdshader"); em.set_shader_parameter("base", Color(0.13, 0.11, 0.09)); e.material_override = em; e.position = Vector3(sx * 0.075 * L, 0.066 * L, z_of(0.24)); add_child(e)

func _ready() -> void:
	SeaFloorMap.mark_mover(self); var im := Image.create_empty(SandBack.N, SandBack.N, false, Image.FORMAT_RGF)
	for j in SandBack.N: for i in SandBack.N: var p := (Vector2(i + 0.5, j + 0.5) / SandBack.N - Vector2.ONE * 0.5) * SIDE; var u := p.y / (L * 0.85) + 0.45; if u > 0.0 and u < 1.0 and absf(p.x) < half(u): im.set_pixel(i, j, Color(top(p.x, u), 1, 0))
	back = SandBack.new(im, SIDE, marks, fall); back.wear(mat)

func pose(xf: Transform3D, beat: float, pace: float, shake: float, dt: float) -> void:
	global_transform = xf; _ph += dt * TAU * pace; _amp = lerpf(_amp, beat, 1.0 - exp(-8.0 * dt)); back.flap = Vector4(_amp, _ph, 0.5 * L, 11.0); mat.set_shader_parameter("flap", back.flap)
	var v := (xf.origin - _was).length() / dt if _was != Vector3.INF else 0.0; _was = xf.origin; back.tick(dt, xf, v, shake)

## It lies on the sand and works itself in: its belly presses (wide and flat, as a piece of a ball of 2 m: a rounder one heaps sand up through its wings), its wings throw sand up at both sides, and a share of that comes down on its back
func lie(floor_y: float, sunk: float) -> void: marks.press("ray%d" % get_instance_id(), Vector3(global_position.x, floor_y + 2.0, global_position.z), 2.0, sunk, floor_y)
func rise() -> void: marks.lift("ray%d" % get_instance_id())
func bury(dt: float, hard: float, floor_y: float, t: float) -> void:
	back.rain(3.6 * hard * dt); _tock += dt
	if _tock < 0.1: return
	_tock = 0.0
	for s in [-1.0, 1.0]:
		var out: Vector3 = global_basis.x * float(s); out.y = 0.0; var u := _rng.randf_range(0.12, 0.85); var p := global_position + out * (half(u) + _rng.randf_range(0.01, 0.06)) + global_basis.z * z_of(u); p.y = floor_y
		marks.take(p, 0.05, back._area * 0.0036 * hard * 0.1 * 0.5); marks.blow(p, out, 0.045, 0.0010 * hard, 0.0022 * hard); _puff(p + Vector3(0, 0.02, 0), out * _rng.randf_range(-0.10, 0.12) + Vector3(0, _rng.randf_range(0.10, 0.22), 0), 0.032, 0.7, t)

func burst(floor_y: float, t: float) -> void:
	for i in 16:
		var a := TAU * (i + _rng.randf()) / 16.0; var d := Vector3(cos(a), 0, sin(a)); var p := global_position + d * _rng.randf_range(0.12, 0.24); p.y = floor_y
		if i % 2 == 0: marks.blow(p, d, 0.05, 0.004, 0.006)
		_puff(p + Vector3(0, 0.03, 0), d * _rng.randf_range(0.08, 0.30) + Vector3(0, _rng.randf_range(0.06, 0.24), 0), _rng.randf_range(0.035, 0.07), 0.85, t)
func _puff(p: Vector3, v: Vector3, r: float, thick: float, t: float) -> void: if bubbles: bubbles.froth(p, v, r * _rng.randf_range(0.8, 1.3), thick, _rng.randf_range(1.5, 2.8), t, "stir", 0.5, 3.5)
