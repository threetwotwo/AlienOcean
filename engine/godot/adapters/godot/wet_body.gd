## Wet body 0.1.0 (1 Jan 2027, thread "Make rain and wet surfaces real"; Gary: "We need wet surfaces sim. For water/rain."): the water on one thing's skin: rain wets it, the sea soaks it, it runs off, drips and dries.
##   var w := WetBody.of(root, [materials], 0.10)      cells of 10 cm; root = the node whose axes the water goes with; its materials read the water (look/wet.gdshaderinc, in programs written for it: see coat())
##   w.tick(dt, sea_level_callable)                    each picture; costs nothing while the thing is dry and it does not rain, or while the eye is under water
## The sum is done on the graphics chip (look/wet_body.glsl), 5 to 20 thousand cells, TICKS times a second. The shape is read once from the thing's own mesh.
class_name WetBody extends RefCounted
const TICKS := 15.0; const WETS := 2.2      # cells' film a second in a downpour: a dry skin that looks up is wet in half a second
const DRIES := 1.0 / 75.0                     # of a film a second in still air
const DEFINE := "#define WET"
static var ON := OS.get_environment("AO_WET") != "0"
var root: Node3D; var mats: Array = []; var cell := 0.1; var org := Vector3.ZERO; var n := Vector3i.ONE; var level := 0.0; var wind := 4.0; var live := false      # live: it wears its wet programs
var _skin: ImageTexture3D; var _out := Texture3DRD.new(); var _due := 0.0; var _wet_until := -1.0; var _t := 0.0; var _start := true; var _dry := {}; var _rd := {}; var skin_points := PackedVector3Array(); var skin_ways := PackedVector3Array()
static var _coats := {}

## the same program with its wet part written in
static func coat(sh: Shader) -> Shader:
	if not _coats.has(sh): var q := Shader.new(); q.code = sh.code.replace("shader_type spatial;", "shader_type spatial;\n" + DEFINE); _coats[sh] = q
	return _coats[sh]

static func of(root_: Node3D, mats_: Array, cell_: float, meshes: Array = []) -> WetBody:
	var w := WetBody.new(); w.root = root_; w.mats = mats_; w.cell = cell_; if meshes.is_empty(): meshes = root_.find_children("*", "MeshInstance3D", true, false)
	w._shape(meshes); return w

## a bare ball, r m round: the ship's glass
static func ball(root_: Node3D, mats_: Array, cell_: float, r: float) -> WetBody: var b := SphereMesh.new(); b.radius = r; b.height = 2.0 * r; var mi := MeshInstance3D.new(); mi.mesh = b; var w := of(root_, mats_, cell_, [mi]); mi.free(); return w

## which cells the skin runs through and which way it looks there. Every triangle is strewn with points half a cell apart.
func _shape(meshes: Array) -> void:
	var lo := Vector3.INF; var hi := -Vector3.INF; var tris := []
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null: continue
		var x := Transform3D.IDENTITY; var up: Node3D = mi; while up != root and up != null: x = up.transform * x; up = up.get_parent() as Node3D
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())); v = x * v; var box := x * mi.mesh.get_aabb(); lo = lo.min(box.position); hi = hi.max(box.end); tris.append([v, x.basis, nr, ix])
	org = lo - Vector3.ONE * cell * 1.5; n = Vector3i(((hi - org) / cell).ceil()) + Vector3i.ONE * 2; n = n.clamp(Vector3i.ONE * 4, Vector3i.ONE * 64); var sum := PackedVector3Array(); sum.resize(n.x * n.y * n.z); var hit := PackedByteArray(); hit.resize(sum.size())
	for q in tris:
		var v: PackedVector3Array = q[0]; var nr: PackedVector3Array = q[2]; var ix: PackedInt32Array = q[3]; var b: Basis = q[1]
		for i in range(0, ix.size(), 3):
			var A := v[ix[i]]; var B := v[ix[i + 1]] - A; var C := v[ix[i + 2]] - A; var m := b * (nr[ix[i]] + nr[ix[i + 1]] + nr[ix[i + 2]]); var far := maxf(maxf(B.length(), C.length()), (B - C).length()); var k := clampi(ceili(far / (cell * 0.5)), 1, 40); var area := B.cross(C).length() / (k * k)
			for u in k: for w in k - u:
				var p := (A + B * ((u + 0.33) / k) + C * ((w + 0.33) / k) - org) / cell; var c := Vector3i(p); var at := c.x + n.x * (c.y + n.y * c.z); if at < 0 or at >= sum.size(): continue
				sum[at] += m.normalized() * area; hit[at] = 1
	var im: Array[Image] = []
	for z in n.z:
		var d := PackedByteArray(); d.resize(n.x * n.y * 4)
		for i in n.x * n.y:
			var at := i + n.x * n.y * z; if hit[at] == 0: continue
			var s := sum[at].normalized(); d[i * 4] = roundi((s.x * 0.5 + 0.5) * 255); d[i * 4 + 1] = roundi((s.y * 0.5 + 0.5) * 255); d[i * 4 + 2] = roundi((s.z * 0.5 + 0.5) * 255); d[i * 4 + 3] = 255
			skin_points.append(org + (Vector3(i % n.x, i / n.x, z) + Vector3.ONE * 0.5) * cell); skin_ways.append(s)
		im.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGBA8, d))
	_skin = ImageTexture3D.new(); _skin.create(Image.FORMAT_RGBA8, n.x, n.y, n.z, false, im)
	for m: ShaderMaterial in mats: m.set_shader_parameter("wet_org", org); m.set_shader_parameter("wet_inv", Vector3.ONE / (Vector3(n) * cell))

## water_y: Callable(x, z) -> m; see: the eye is over the water
func tick(dt: float, water_y: Callable, see: bool) -> void:
	_t += dt; if not ON or not is_instance_valid(root): return
	var p := root.global_position; var y: float = water_y.call(p.x, p.z); var half := Vector3(n).length() * cell * 0.5; var rain := Rain.now.hard() if Rain.now else 0.0
	if rain > 0.0 or p.y - half < y: _wet_until = _t + 150.0
	var want := see and p.y + half > y; if want != live: _wear(want)
	if not live or _t > _wet_until: _due = 0.0; return
	_due += dt; if _due < 1.0 / TICKS: return
	var b := root.global_basis.orthonormalized().inverse(); var d := b * Vector3.DOWN; var f := Vector3(Rain.now.lean.x, -1.0, Rain.now.lean.y).normalized() if Rain.now else Vector3.DOWN; f = b * f; var e := 0.5; var sl := Vector3(float(water_y.call(p.x - e, p.z)) - float(water_y.call(p.x + e, p.z)), 2.0 * e, float(water_y.call(p.x, p.z - e)) - float(water_y.call(p.x, p.z + e))).normalized()
	var lv := b * sl; var at := lv.dot(b * (Vector3(p.x, y, p.z) - p) - org) / cell; var dry := DRIES * (1.0 + 0.12 * wind) * (0.0 if rain > 0.05 else 1.0)
	RenderingServer.call_on_render_thread(_step.bind(PackedFloat32Array([d.x, d.y, d.z, 0.0, f.x, f.y, f.z, rain * WETS, lv.x, lv.y, lv.z, at, minf(_due, 0.2), dry, cell, 1.0 if _start else 0.0]))); _due = 0.0; _start = false
func _wear(yes: bool) -> void:
	live = yes
	for m: ShaderMaterial in mats:
		if yes: _dry[m] = m.shader; m.shader = coat(m.shader); m.set_shader_parameter("wet_tex", _out); m.set_shader_parameter("wet_org", org); m.set_shader_parameter("wet_inv", Vector3.ONE / (Vector3(n) * cell))
		elif _dry.has(m): m.shader = _dry[m]

func _step(k: PackedFloat32Array) -> void:      # (render thread)
	var rd := RenderingServer.get_rendering_device(); if rd == null: return
	if _rd.is_empty():
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/wet_body.glsl"); var sp := rd.shader_compile_spirv_from_source(src); if sp.compile_error_compute != "": push_error("wet_body: " + sp.compile_error_compute); ON = false; return
		var sh := rd.shader_create_from_spirv(sp); var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_3D; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.width = n.x; f.height = n.y; f.depth = n.z; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		var t := [rd.texture_create(f, RDTextureView.new()), rd.texture_create(f, RDTextureView.new())]; for q in t: rd.texture_clear(q, Color(0, 0, 0, 0), 0, 1, 0, 1)
		var sm := rd.sampler_create(RDSamplerState.new()); var sets := []
		for i in 2:
			var u := []; for j in 2: var v := RDUniform.new(); v.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; v.binding = j; v.add_id(t[i if j == 0 else 1 - i]); u.append(v)
			var s := RDUniform.new(); s.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; s.binding = 2; s.add_id(sm); s.add_id(RenderingServer.texture_get_rd_texture(_skin.get_rid())); u.append(s); sets.append(rd.uniform_set_create(u, sh, 0))
		_rd = {"sh": sh, "pipe": rd.compute_pipeline_create(sh), "t": t, "sets": sets, "sm": sm, "i": 0}
	var c := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(c, _rd.pipe)
	rd.compute_list_bind_uniform_set(c, _rd.sets[_rd.i], 0); rd.compute_list_set_push_constant(c, k.to_byte_array(), 64); rd.compute_list_dispatch(c, ceili(n.x / 4.0), ceili(n.y / 4.0), ceili(n.z / 4.0)); rd.compute_list_end(); _rd.i = 1 - _rd.i; _out.texture_rd_rid = _rd.t[_rd.i]
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _rd.is_empty(): _out.texture_rd_rid = RID(); RenderingServer.call_on_render_thread(_drop.bind(_rd))
static func _drop(q: Dictionary) -> void:
	var rd := RenderingServer.get_rendering_device(); for r in q.sets + [q.pipe, q.sh] + q.t + [q.sm]: if r.is_valid(): rd.free_rid(r)
