## Atlas's light for a new species 0.2.0 (garden thread, 28 Dec 2026): the scan on the animal, and the fish of light his rays build for her.
## Gary, 28 Dec: "the scanning laser could be of a different color and add a little bit more complexity, like lines or something."; card "Yes, in amber"; "Exciting but still composed. Need to get a good scan. Holographic fish should be formed by rays coming out atlas."
## On the third film (22:32, 22:34): "Rays are ok."; "Make sure it’s softer so that the hologram stands out. Also for scanning instead of one continuous horizontal motion, perhaps also add a bit more life into how the fish is scanned?" = core/m39_companion/atlas_scan_path.gd: a flick along it, a climb from belly to back, then from the tail to its face, where the line rests at the eye.
## Prior work: Thalassa's scan of KORA (style/shaders.js: a wide turquoise fan, one bright line, grid ticks on whatever is in the cone); kept: fan, line, net. Not kept: names and brackets on the screen.
## A modifier, not a model: the animal's own mesh is sampled into points (sample()), so every animal of a FishSchool has its fish of light.
## What it is made of, all of it real light or light in the water, no overlay:
##   skin    on the animal itself, drawn over its own mesh: the bright line, three fine ones ahead of it, and the net that stays behind       lamp  one soft spot from his eye, without shadow and without a picture:
##           a picture in a lamp (light_projector) makes the engine build every rock's and coral's shader anew the moment it shines on them (28 Dec 2026: ten minutes in the cloud), so the lines are not thrown by the lamp
##   sheet   the fan of light in the water, with drifting specks       points  what the line has passed stays lit on the body, later the fish of light       rays  from his eye to each part he is building, and as long as he shows it
## begin(school, i): the animal; once, when he notices it (the work is done by the time he scans).   step(dt, find, eye, fish, her): every drawn frame from begin() on, also after stop() until level is 0; find = core/m39_companion/atlas_find.gd, fish = its {pos, head, long}, her = her eyes.   stop(): she left, or it fled: the light goes out in STOP_S.
extends Node3D
const Way := preload("res://core/m39_companion/atlas_scan_path.gd")
const AMBER := Color("ffb340")
const POINTS := 24000             # DEFAULT: of one animal; drawn as single points, one draw call
const RAYS := 60
const LONG := 0.38                # m: the fish of light, whatever the animal's size
const LUMENS := 45.0             # at 1 m, over the sea's exposure: a warm breath of light on it, the lines stay the brightest
const LAP_AT := 0.85; const LAP_S := 2.8      # s after the fish is formed until it swims its lap, and how long that takes
const HOME_AT := 4.0; const HOME_S := 1.9     # then it streams back into his eye: he remembers it now
const STOP_S := 0.35
const TALL := 0.52                # path()'s belly to back, in the animal's lengths
const POINT := """shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 c : source_color; uniform float k = .6; uniform float size = 2.; uniform float front = 0.; uniform float fly = 1.; uniform float beat = 0.; uniform float clock = 0.; uniform vec3 eye = vec3(0.); uniform vec3 way = vec3(-1.,0.,0.); uniform float at = -9.; uniform float got = 1.; varying float w;
void vertex(){      // UV = two random numbers; x = 0 at the nose, 1 at the tail
	float h = UV.x; float x = .5 - VERTEX.x; float p = mix(step(x, front), clamp((front - x - .12*UV.y)*3., 0., 1.), fly);
	float near = exp(-20.*abs(dot(VERTEX, way) - at))*(1.-fly);
	VERTEX.z += beat*.085*(.12+x*x)*sin(6.*x-clock*13.); VERTEX += vec3(sin(h*91.+TIME*.6),sin(h*57.+TIME*.5),sin(h*33.+TIME*.7))*.002;
	vec3 n = normalize((MODELVIEW_MATRIX*vec4(NORMAL,0.)).xyz); float ring = abs(fract(x*15.)-.5)*2.; float there = mix(.035,1.,pow(1.-abs(n.z),2.2)) + .55*pow(ring,14.)*step(-.1,n.z);
	VERTEX = mix(eye, VERTEX, .5 - .5*cos(p*3.14159)); w = step(.001, p)*mix(.2*step(.6,UV.y), there*(1. + 1.4*exp(-6.*max(front-x-.46*fly,0.))), step(1., p))*got + there*near*2.6; POINT_SIZE = size*mix(.6,1.5,UV.y*UV.y); }
void fragment(){ vec2 p = POINT_COORD*2.-1.; ALBEDO = c*k*w*smoothstep(1.,.2,length(p)); }"""
const RAY := """shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled; uniform vec3 c : source_color; uniform float k = .7;
void fragment(){ ALBEDO = c*k*COLOR.r*(1.-UV.y*UV.y)*smoothstep(0.,.06,UV.x)*mix(1.,.12,UV.x*UV.x); }"""
const SKIN := """shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled; uniform vec3 c : source_color; uniform float k = 1.; uniform float seen = 0.; uniform vec3 way = vec3(-1.,0.,0.); uniform float at = -9.; uniform float front = 0.; varying vec3 p; varying float face;
void vertex(){ p = VERTEX; vec3 v = (MODELVIEW_MATRIX*vec4(VERTEX, 1.)).xyz; vec3 n = normalize((MODELVIEW_MATRIX*vec4(NORMAL, 0.)).xyz); face = dot(n, -normalize(v)); POSITION = PROJECTION_MATRIX*vec4(v*.975 + n*.002, 1.); }      // a little nearer to whoever looks: it bends as it swims
float hair(float d, float w){ float f = max(w, fwidth(d)*.7); return exp(-d*d/(f*f))*w/f; }
void fragment(){
	float d = dot(p, way) - at; float back = max(-d, 0.); float line = hair(d, .010) + .22*exp(-d*d*500.); float ahead = .5*hair(d - .045, .004) + .38*hair(d - .085, .004) + .26*hair(d - .125, .004);
	float net = hair(abs(fract(p.x*13.) - .5)/13., .0028) + .8*hair(abs(fract(p.y*17.) - .5)/17., .0028); float held = step(d, 0.)*exp(-back*5.) + seen*step(.5 - p.x, front);
	ALBEDO = (mix(c, vec3(1.), .45)*line + c*(ahead + net*held))*k*smoothstep(0., .35, face); ALPHA = 1.; }"""
const SHEET := """shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled; uniform vec3 c : source_color; uniform float k = .5;
void fragment(){ float ray = .55+1.6*pow(.5+.5*cos(UV.x*44.),10.); float e = smoothstep(0.,.3,UV.x)*smoothstep(1.,.7,UV.x); ALBEDO = c*k*ray*e*(.25+.75*exp(-2.2*UV.y))*smoothstep(0.,.04,UV.y)*smoothstep(1.,.86,UV.y); }"""
const SPECK := """shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled; uniform vec3 c : source_color; uniform float k = 1.; varying float w;
void vertex(){ float h = UV.x; VERTEX += vec3(sin(h*91.+TIME*.5),sin(h*57.+TIME*.4),sin(h*33.+TIME*.6))*.012; w = mix(.25,1.,pow(h,4.)); POINT_SIZE = mix(1.2,3.4,pow(h,6.)); }
void fragment(){ vec2 p = POINT_COORD*2.-1.; ALBEDO = c*k*w*smoothstep(1.,.1,length(p)); }"""

var lamp := SpotLight3D.new(); var skin := MeshInstance3D.new(); var sheet := MeshInstance3D.new(); var specks := MeshInstance3D.new(); var points := MeshInstance3D.new(); var rays := MeshInstance3D.new()
var level := 0.0                  # 1 = on, falls to 0 after stop()
var _task := -1; var _made := {}; var _ends := PackedVector3Array(); var _going := false; var _t := 0.0

func _init() -> void:
	name = "AtlasLight"; top_level = true
	for q in [[skin, SKIN, null], [sheet, SHEET, _fan()], [specks, SPECK, _dust()], [points, POINT, null], [rays, RAY, ImmediateMesh.new()]]:
		var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = q[1]; m.set_shader_parameter("c", AMBER); m.render_priority = 3; var mi: MeshInstance3D = q[0]; mi.material_override = m; mi.mesh = q[2]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 1.0; mi.top_level = true; mi.visible = false; add_child(mi)
	lamp.shadow_enabled = false; lamp.light_color = AMBER; lamp.light_specular = 0.2; lamp.spot_attenuation = 1.0; lamp.top_level = true; lamp.visible = false; lamp.light_cull_mask = 0xFFFFF; add_child(lamp)

func begin(school, i: int) -> void:
	_wait(); _going = true; level = 1.0; _t = 0.0; _made = {}; points.mesh = null; var parts := []; var msh: Mesh = school._mm[0].multimesh.mesh; skin.mesh = msh
	for s in msh.get_surface_count(): parts.append(msh.surface_get_arrays(s))
	_task = WorkerThreadPool.add_task(_make.bind(parts, i), false, "AtlasLight")

## the same for a body that is not a school's: turn = from its own form to 1 long, nose to +X
func begin_body(msh: Mesh, turn: Transform3D, i: int) -> void:
	_wait(); _going = true; level = 1.0; _t = 0.0; _made = {}; points.mesh = null; var parts := []; var am := ArrayMesh.new(); skin.mesh = am; var nb := turn.basis.orthonormalized()
	for s in msh.get_surface_count():
		var A := msh.surface_get_arrays(s); var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = turn * (A[Mesh.ARRAY_VERTEX] as PackedVector3Array); o[Mesh.ARRAY_NORMAL] = Transform3D(nb, Vector3.ZERO) * (A[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var ix = A[Mesh.ARRAY_INDEX]
		if ix == null or ix.is_empty(): ix = PackedInt32Array(range(o[Mesh.ARRAY_VERTEX].size()))
		o[Mesh.ARRAY_INDEX] = ix; parts.append(o); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	_task = WorkerThreadPool.add_task(_make.bind(parts, i), false, "AtlasLight")

func stop() -> void: _going = false

func _exit_tree() -> void: _wait()
func _wait() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _make(parts: Array, seed_: int) -> void:
	_made = sample(parts, POINTS, seed_)

## The animal's skin as points, spread evenly over its area: {arrays, ends (one for each ray, spread evenly from nose to tail)}
static func sample(parts: Array, most: int, seed_: int, edges := 0.0) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = 5 + seed_; var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var W := PackedVector2Array(); var B := PackedInt32Array(); var BW := PackedFloat32Array(); var cum := []; var all := 0.0      # C, W: the mesh's own colours and second UV, if it has them (adapters/godot/plankton_skin.gd)
	for A in parts:
		var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]; var c := PackedFloat32Array(); var tot := 0.0; c.resize(ix.size() / 3)
		var w = A[Mesh.ARRAY_TEX_UV2] if edges > 0.0 else null      # edges > 0 (adapters/godot/plankton_skin.gd): a mesh that says where its edges are gets more of the points there: a fin's edge has hardly any area
		for i in c.size():
			var o := V[ix[i * 3]]; var ar := (V[ix[i * 3 + 1]] - o).cross(V[ix[i * 3 + 2]] - o).length()
			if w != null: ar *= 1.0 + edges * maxf(w[ix[i * 3]].x, maxf(w[ix[i * 3 + 1]].x, w[ix[i * 3 + 2]].x))
			tot += ar; c[i] = tot
		cum.append(c); all += tot
	for s in parts.size():
		var A: Array = parts[s]; var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var Nn: PackedVector3Array = A[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]; var c: PackedFloat32Array = cum[s]
		if c.is_empty(): continue
		var tot := c[c.size() - 1]
		for q in int(most * tot / maxf(all, 1e-9)):
			var k := mini(c.bsearch(r.randf() * tot), c.size() - 1) * 3; var a := r.randf(); var b := r.randf()
			if a + b > 1.0: a = 1.0 - a; b = 1.0 - b
			var o := V[ix[k]]; var n := Nn[ix[k]]; P.append(o + (V[ix[k + 1]] - o) * a + (V[ix[k + 2]] - o) * b); N.append((n + (Nn[ix[k + 1]] - n) * a + (Nn[ix[k + 2]] - n) * b).normalized()); U.append(Vector2(r.randf(), r.randf()))
			if A[Mesh.ARRAY_COLOR] != null: var cc: PackedColorArray = A[Mesh.ARRAY_COLOR]; C.append(cc[ix[k]] + (cc[ix[k + 1]] - cc[ix[k]]) * a + (cc[ix[k + 2]] - cc[ix[k]]) * b)
			if A[Mesh.ARRAY_TEX_UV2] != null: var ww: PackedVector2Array = A[Mesh.ARRAY_TEX_UV2]; W.append(ww[ix[k]] + (ww[ix[k + 1]] - ww[ix[k]]) * a + (ww[ix[k + 2]] - ww[ix[k]]) * b)
			if edges > 0.0 and A[Mesh.ARRAY_BONES] != null:      # a body on a skeleton: the point goes with the corner it lies nearest to
				var near: int = ix[k + 1] if a > 0.5 else (ix[k + 2] if b > 0.5 or b > 1.0 - a - b else ix[k]); var each: int = A[Mesh.ARRAY_BONES].size() / V.size()
				B.append_array(A[Mesh.ARRAY_BONES].slice(near * each, (near + 1) * each)); BW.append_array(A[Mesh.ARRAY_WEIGHTS].slice(near * each, (near + 1) * each))
	var ends := PackedVector3Array()
	for i in RAYS if P.size() > 0 else 0:
		var t := P[r.randi() % P.size()]; var want := 0.5 - (i + 0.5) / RAYS
		for q in 60:
			var y := P[r.randi() % P.size()]
			if absf(y.x - want) < absf(t.x - want) - 0.01: t = y
		ends.append(t)
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = P; o[Mesh.ARRAY_NORMAL] = N; o[Mesh.ARRAY_TEX_UV] = U
	if C.size() == P.size() and not C.is_empty(): o[Mesh.ARRAY_COLOR] = C
	if W.size() == P.size() and not W.is_empty(): o[Mesh.ARRAY_TEX_UV2] = W
	if not B.is_empty(): o[Mesh.ARRAY_BONES] = B; o[Mesh.ARRAY_WEIGHTS] = BW
	return {"area": all, "arrays": o, "ends": ends}

static func _fan() -> ArrayMesh:      # apex at 0, one long along z, UV.y = way from the eye
	var P := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array(); const N := 12
	for k in N + 1: for q in 5: var t := float(k) / N; P.append(Vector3((q / 2.0 - 1.0) * t, 0, t)); U.append(Vector2(q / 4.0, t))
	for k in N: for q in 4: var a := k * 5 + q; I.append_array([a, a + 5, a + 1, a + 1, a + 5, a + 6])
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); return m
static func _dust() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 3; var P := PackedVector3Array(); var U := PackedVector2Array()
	for i in 420: var t := sqrt(r.randf_range(0.01, 0.8)); P.append(Vector3(r.randf_range(-1, 1) * 0.85 * t, r.randfn() * 0.012, t)); U.append(Vector2(r.randf(), 1.0))
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_TEX_UV] = U; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, A); return m

func _ready_made() -> bool:
	if points.mesh != null: return true
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task): return false
	_wait(); var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, _made.arrays); points.mesh = am; _ends = _made.ends
	_made = {}; return true

func step(dt: float, find, eye: Transform3D, fish: Dictionary, her: Vector3) -> void:
	_t += dt; level = clampf(level + (dt if _going else -dt) / STOP_S, 0.0, 1.0)
	var on := _ready_made() and level > 0.0; var scans: bool = on and find.scan >= 0.0; var shows: bool = on and find.cast >= 0.0; var glows: bool = on and find.beat == find.JOY and find.t < 0.9
	lamp.visible = scans; skin.visible = scans or glows; sheet.visible = scans; specks.visible = scans; rays.visible = shows; points.visible = scans or shows or glows
	if not points.visible: return
	var pm: ShaderMaterial = points.material_override; pm.set_shader_parameter("clock", _t)
	if shows: _show(pm, find, eye.origin, her)
	else: _scan(pm, find, eye.origin, fish)

func _scan(pm: ShaderMaterial, find, e: Vector3, fish: Dictionary) -> void:
	var s: float = find.scan if find.scan >= 0.0 else 1.2; var on := smoothstep(0.0, 0.03, s) * smoothstep(1.0, 0.97, s) * level; var F: Vector3 = fish.pos; var head: Vector3 = fish.head; var long: float = fish.long; var far := maxf(e.distance_to(F), 0.05)
	points.global_transform = Transform3D(Basis(head, Vector3.UP, head.cross(Vector3.UP)).orthonormalized().scaled(Vector3.ONE * long * 1.015), F)
	var q := Way.path(s); var lies := Way.line(s); var co := cos(lies); var si := sin(lies); var run := (q.x - 0.5) * co + 0.5 * q.y * TALL * si; on *= 1.0 - 0.75 * absf(sin(2.0 * lies))      # run = where the line is on its way, -0.5 .. 0.5; while it turns it is dim
	pm.set_shader_parameter("fly", 0.0); pm.set_shader_parameter("front", q.x if s < Way.FLICK else 2.0); pm.set_shader_parameter("beat", 0.0); pm.set_shader_parameter("size", 2.2); pm.set_shader_parameter("way", Vector3(-co, si, 0)); pm.set_shader_parameter("at", run if find.scan >= 0.0 else -9.0)
	pm.set_shader_parameter("got", lerpf(0.35, 1.0, clampf(s, 0.0, 1.0)) if find.scan >= 0.0 else 1.0 + 1.8 * exp(-find.t * 7.0)); pm.set_shader_parameter("k", 0.5 * level * (1.0 if find.scan >= 0.0 else smoothstep(0.9, 0.2, find.t)))      # all of it lights up once: he has it
	var sm: ShaderMaterial = skin.material_override; skin.global_transform = points.global_transform; sm.set_shader_parameter("way", Vector3(-co, si, 0)); sm.set_shader_parameter("at", run if find.scan >= 0.0 else -9.0); sm.set_shader_parameter("front", q.x if s < Way.FLICK else 9.0)
	sm.set_shader_parameter("seen", 0.10 + 0.16 * clampf(s, 0.0, 1.0) if find.scan >= 0.0 else 0.26 + 0.9 * exp(-find.t * 7.0)); sm.set_shader_parameter("k", (0.4 + 0.6 * on if find.scan >= 0.0 else smoothstep(0.9, 0.2, find.t)) * level)
	if not lamp.visible: return
	var z := (e - F).normalized(); var h := (head - z * head.dot(z)); var wide := h.length(); h = h.normalized() if wide > 0.05 else Vector3.UP.cross(z).normalized(); var up := z.cross(h); up = up if up.y > 0.0 else -up      # the animal as his eye sees it: h to its nose, up to its back
	lamp.spot_angle = clampf(rad_to_deg(atan(long * 0.52 * maxf(wide, 0.45) / far)), 4.0, 60.0); var x := -h * co + up * si; var B := Basis(x, z.cross(x), z)      # its picture begins (left) where the line comes from
	lamp.global_transform = Transform3D(B, e); lamp.spot_range = far + long + 0.3; lamp.light_intensity_lumens = on * LUMENS * far * far / maxf(WorldRoot.live_exposure, 1e-12)
	var to := F + head * long * (0.5 - q.x) + Vector3.UP * q.y * 0.5 * TALL * long - e; to -= to.normalized() * 0.03; var span := B.y * to.length() * tan(deg_to_rad(lamp.spot_angle)) * 0.55
	for m in [sheet, specks]: m.global_transform = Transform3D(Basis(span, to.cross(span).normalized(), to), e)
	sheet.material_override.set_shader_parameter("k", on * 0.3); specks.material_override.set_shader_parameter("k", on)

## His rays build it from nose to tail, hold it while it swims one lap before her, and take it home.
func _show(pm: ShaderMaterial, find, e: Vector3, her: Vector3) -> void:
	var since: float = find.t - find.CAST_FROM - find.CAST_S; var u := clampf((since - LAP_AT) / LAP_S, 0.0, 1.0); var a := TAU * u * u * (3.0 - 2.0 * u); var home := clampf((since - HOME_AT) / HOME_S, 0.0, 1.0)
	var R: Vector3 = find.cast_at; var to := her - R; to.y = 0.0; to = to.normalized() if to.length() > 0.05 else Vector3.RIGHT; var side := to.cross(Vector3.UP); var way := (to * 0.2 * sin(a) + side * 0.25 * cos(a)).normalized()
	var tr := Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)).scaled(Vector3.ONE * LONG), R + to * 0.2 * (1.0 - cos(a)) + side * 0.25 * sin(a) + Vector3.UP * 0.05 * sin(2.0 * a)); points.global_transform = tr
	var front: float = 1.5 * find.cast * (1.0 - home); var beat := (0.25 + 0.75 * sin(PI * u)) * smoothstep(0.0, 0.5, since)
	pm.set_shader_parameter("fly", 1.0); pm.set_shader_parameter("front", front); pm.set_shader_parameter("beat", beat); pm.set_shader_parameter("size", 2.2); pm.set_shader_parameter("k", 0.85 * level); pm.set_shader_parameter("at", -9.0); pm.set_shader_parameter("got", 1.0); pm.set_shader_parameter("eye", tr.affine_inverse() * e)
	var im: ImmediateMesh = rays.mesh; im.clear_surfaces(); var cam := get_viewport().get_camera_3d()
	if front <= 0.02 or cam == null: rays.visible = false; return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES); rays.global_transform = Transform3D.IDENTITY; var eye_v := cam.global_position
	for i in _ends.size():
		var t := _ends[i]; var x := 0.5 - t.x; var v := front - x - 0.2; var h := fmod(i * 0.618, 1.0); var w := level * clampf((v + 0.2) * 5.0, 0.0, 1.0) * (0.16 * (0.7 + 0.3 * sin(_t * 2.1 + h * 40.0)) + 0.65 * exp(-maxf(v, 0.0) * 4.5))
		t.z += beat * 0.085 * (0.12 + x * x) * sin(6.0 * x - _t * 13.0); var b := tr * t; var p := e + Vector3(sin(h * 61.0), cos(h * 61.0), 0.0) * 0.012; var sd := (b - p).cross((b + p) * 0.5 - eye_v).normalized() * 0.0014; im.surface_set_color(Color(w, w, w))
		for q in [[p, 0.0, -1.0], [p, 0.0, 1.0], [b, 1.0, -1.0], [p, 0.0, 1.0], [b, 1.0, 1.0], [b, 1.0, -1.0]]: im.surface_set_uv(Vector2(q[1], q[2])); im.surface_add_vertex(q[0] + sd * q[2] * lerpf(0.5, 1.0, q[1]))
	im.surface_end()
