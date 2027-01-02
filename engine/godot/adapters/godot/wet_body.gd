## Wet body 0.2.0 (1 Jan 2027, thread "Make rain and wet surfaces real"; Gary: "We need wet surfaces sim. For water/rain."): the water on one thing's skin: rain wets it, the sea soaks it, it runs off, drips and dries.
##   var w := WetBody.of(root, [materials], 0.10)      cells of 10 cm; root = the node whose axes the water goes with; its materials read the water (look/wet.gdshaderinc, in programs written for it: see coat())
##   w.tick(dt, sea_level_callable)                    each picture; costs nothing while the thing is dry and it does not rain, or while the eye is under water
## The sum is done on the graphics chip (look/wet_body.glsl), 5 to 20 thousand cells, TICKS times a second. The shape is read once from the thing's own mesh.
class_name WetBody extends RefCounted
const TICKS := 15.0; const WETS := 2.2      # cells' film a second in a downpour: a dry skin that looks up is wet in half a second
const DRIES := 1.0 / 75.0                     # of a film a second in still air
const DEFINE := "#define WET"
static var ON := OS.get_environment("AO_WET") != "0"
var root: Node3D; var mats: Array = []; var cell := 0.1; var org := Vector3.ZERO; var n := Vector3i.ONE; var level := 0.0; var wind := 4.0; var live := false      # live: it wears its wet programs
var _skin: ImageTexture3D; var _out := Texture3DRD.new(); var _was := Texture3DRD.new(); var _gap := 1.0 / TICKS; var _told := -1.0; var _due := 0.0; var _wet_until := -1.0; var _t := 0.0; var _start := true; var _soaked := false; var _dry := {}; var _rd := {}; var skin_points := PackedVector3Array(); var skin_ways := PackedVector3Array()
## 0.3.0 (2 Jan 2027, Gary: "Climbing surfaces", "White water solver"): water that runs over things above the sea's own level, worked out by a pool (adapters/godot/rock_wash.gd): id -> {"top", "flow": its two pictures on the graphics chip, "at": Vector4(middle x, middle -z, width m, 1), "still": the still sea's height}. What such water covers is wet, and it drains and dries from there
static var climbs := {}
static var _coats := {}; static var all: Array[WetBody] = []
var _from := []; var _reach := 0.0; var _mid := Vector3.ZERO; var _drops := Vector2i.ZERO; var wet := Vector2.ZERO      # what it is shaped from, when the sea first lets it go; wet: held, running, of a soft thing
var _hit := PackedByteArray(); var hits: MeshInstance3D = null; var _wash := Vector2(-9.0, 99.0); var _awash := -1e9      # what leaps off it and drips from it (look/wet_hits.gdshader); when the sea last reached it

## the same program with its wet part written in
static func coat(sh: Shader) -> Shader:
	if not _coats.has(sh): var q := Shader.new(); q.code = sh.code.replace("shader_type spatial;", "shader_type spatial;\n" + DEFINE); _coats[sh] = q
	return _coats[sh]

static func of(root_: Node3D, mats_: Array, cell_: float, meshes: Array = []) -> WetBody:
	var w := WetBody.new(); w.root = root_; w.mats = mats_; w.cell = cell_; w._from = meshes if not meshes.is_empty() else root_.find_children("*", "MeshInstance3D", true, false) + ([root_] if root_ is MeshInstance3D else []); all.append(w); return w
## a thing that bends as it moves (the girl): one number for all of it. reach: how far it reaches from root, m
static func soft(root_: Node3D, mats_: Array, reach: float, mid := Vector3.ZERO) -> WetBody: var w := WetBody.new(); w._mid = mid; w.root = root_; w.mats = mats_; w._reach = reach; all.append(w); return w
## all there is, each picture (adapters/godot/world_root.gd)
static func tick_all(dt: float, water_y: Callable, see: bool) -> void:
	var w := RockWash.now; if w != null and w.top_rd.is_valid() and w.flow_rd.is_valid(): climbs.rock = {"top": w.top_rd, "flow": w.flow_rd, "at": w.at, "still": w.still}
	else: climbs.erase("rock")
	for i in range(all.size() - 1, -1, -1):
		if not is_instance_valid(all[i].root): all.remove_at(i); continue
		if all[i].root.is_inside_tree(): all[i].tick(dt, water_y, see)
## m of skin for the whole width of a mesh's sheet of pictures: the middle one of some of its triangles
static func sheet_m(mesh: Mesh) -> float:
	var a := mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var o := []; var step := maxi(ix.size() / 3 / 400, 1) * 3
	for i in range(0, ix.size() - 2, step): var A := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length(); var B := absf((uv[ix[i + 1]] - uv[ix[i]]).cross(uv[ix[i + 2]] - uv[ix[i]])); if B > 1e-10: o.append(sqrt(A / B))
	o.sort(); return o[o.size() / 2] if not o.is_empty() else 0.0

## a bare ball, r m round: the ship's glass
static func ball(root_: Node3D, mats_: Array, cell_: float, r: float) -> WetBody: var b := SphereMesh.new(); b.radius = r; b.height = 2.0 * r; var mi := MeshInstance3D.new(); mi.mesh = b; var w := of(root_, mats_, cell_, [mi]); w._shape(); mi.free(); return w

## Where rain can strike it (it looks up and nothing is over it) and where water gathers to drip (nothing of it lies lower round about), at most so many of each
func drops(bursts := 900, drips := 70) -> WetBody: _drops = Vector2i(bursts, drips); return self
func _make_drops(bursts: int, drips: int) -> void:
	var at := [PackedInt32Array(), PackedInt32Array()]
	for i in skin_points.size():
		var c := Vector3i((skin_points[i] - org) / cell); var w := skin_ways[i]
		if w.y > 0.2:
			var open_ := true
			for y in range(c.y + 2, n.y): if _hit[c.x + n.x * (y + n.y * c.z)]: open_ = false; break
			if open_: at[0].append(i)
		elif w.y < 0.1 and c.y > 0:
			var low := true
			for x in range(maxi(c.x - 1, 0), mini(c.x + 2, n.x)): for z in range(maxi(c.z - 1, 0), mini(c.z + 2, n.z)): if _hit[x + n.x * (c.y - 1 + n.y * z)]: low = false
			if low: at[1].append(i)
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var uv := PackedVector2Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array(); var id := 0
	for kind in 2:
		var l: PackedInt32Array = at[kind]; if l.is_empty(): continue
		for j in [bursts, mini(drips, l.size())][kind]:      # (a place may be struck by several)
			var i := l[(j * 7919) % l.size()] if kind == 0 else l[j * l.size() / mini(drips, l.size())]; var k := v.size()
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(skin_points[i]); nr.append(skin_ways[i]); uv.append(q); u2.append(Vector2(id, kind))
			for q in [0, 1, 2, 0, 2, 3]: ix.append(k + q)
			id += 1
	if v.is_empty(): return
	var m := []; m.resize(Mesh.ARRAY_MAX); m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_NORMAL] = nr; m[Mesh.ARRAY_TEX_UV] = uv; m[Mesh.ARRAY_TEX_UV2] = u2; m[Mesh.ARRAY_INDEX] = ix; var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	hits = MeshInstance3D.new(); hits.name = "WetHits"; hits.mesh = a; hits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hits.layers = 1 << (SeaFloorMap.HERS_LAYER - 1); hits.extra_cull_margin = 3.0; hits.visible = false
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/wet_hits.gdshader"); mat.render_priority = 4; hits.material_override = mat; root.add_child(hits)

## which cells the skin runs through and which way it looks there. Every triangle is strewn with points half a cell apart.
func _shape() -> void:
	var meshes := _from; _from = []
	var lo := Vector3.INF; var hi := -Vector3.INF; var tris := []
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null: continue
		var x := Transform3D.IDENTITY; var up: Node3D = mi; while up != root and up != null: x = up.transform * x; up = up.get_parent() as Node3D
		if root.is_inside_tree(): x = Transform3D(Basis.from_scale(root.global_basis.get_scale())) * x      # (the cells are metres, however large the thing was made)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())); v = x * v; var box := x * mi.mesh.get_aabb(); lo = lo.min(box.position); hi = hi.max(box.end); tris.append([v, x.basis, nr, ix])
	cell = maxf(cell, maxf(hi.x - lo.x, maxf(hi.y - lo.y, hi.z - lo.z)) / 59.0)      # (64 cells a side is the most: a greater thing gets greater cells. Until 2 Jan what reached out of the box stayed dry)
	org = lo - Vector3.ONE * cell * 1.5; n = Vector3i(((hi - org) / cell).ceil()) + Vector3i.ONE * 2; n = n.clamp(Vector3i.ONE * 4, Vector3i.ONE * 64); var sum := PackedVector3Array(); sum.resize(n.x * n.y * n.z); var hit := PackedByteArray(); hit.resize(sum.size()); var first := PackedVector3Array(); first.resize(sum.size())
	for q in tris:
		var v: PackedVector3Array = q[0]; var nr: PackedVector3Array = q[2]; var ix: PackedInt32Array = q[3]; var b: Basis = q[1]
		for i in range(0, ix.size(), 3):
			var A := v[ix[i]]; var B := v[ix[i + 1]] - A; var C := v[ix[i + 2]] - A; var m := b * (nr[ix[i]] + nr[ix[i + 1]] + nr[ix[i + 2]]); var far := maxf(maxf(B.length(), C.length()), (B - C).length()); var k := clampi(ceili(far / (cell * 0.5)), 1, 40); var area := B.cross(C).length() / (k * k)
			for u in k: for w in k - u:
				var p := (A + B * ((u + 0.33) / k) + C * ((w + 0.33) / k) - org) / cell; var c := Vector3i(p); var at := c.x + n.x * (c.y + n.y * c.z); if at < 0 or at >= sum.size(): continue
				sum[at] += m.normalized() * area; if hit[at] == 0 or m.y > 0.6 * m.length(): first[at] = org + p * cell
				hit[at] = 1
	var im: Array[Image] = []
	for z in n.z:
		var d := PackedByteArray(); d.resize(n.x * n.y * 4)
		for i in n.x * n.y:
			var at := i + n.x * n.y * z; if hit[at] == 0: continue
			var s := sum[at].normalized(); d[i * 4] = roundi((s.x * 0.5 + 0.5) * 255); d[i * 4 + 1] = roundi((s.y * 0.5 + 0.5) * 255); d[i * 4 + 2] = roundi((s.z * 0.5 + 0.5) * 255); d[i * 4 + 3] = 255
			skin_points.append(first[at]); skin_ways.append(s)
		im.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGBA8, d))
	_hit = hit
	_skin = ImageTexture3D.new(); _skin.create(Image.FORMAT_RGBA8, n.x, n.y, n.z, false, im)
	for m: ShaderMaterial in mats: m.set_shader_parameter("wet_org", org); m.set_shader_parameter("wet_inv", Vector3.ONE / (Vector3(n) * cell))

## water_y: Callable(x, z) -> m; see: the eye is over the water
func tick(dt: float, water_y: Callable, see: bool) -> void:
	_t += dt; if not ON or not is_instance_valid(root): return
	var p := root.global_position + (_mid if _reach > 0.0 or n == Vector3i.ONE else root.global_basis.orthonormalized() * (org + Vector3(n) * cell * 0.5)); var y: float = water_y.call(p.x, p.z); var half := _reach if _reach > 0.0 else 3.5 if not _from.is_empty() else Vector3(n).length() * cell * 0.5; var rain := Rain.now.hard() if Rain.now else 0.0
	if p.y - half < y: _awash = _t if p.y + half * 0.3 < y or _awash < -1e8 and p.y < y else _awash
	var climb := {}; if _reach <= 0.0: for q: Dictionary in climbs.values(): if maxf(absf(p.x - q.at.x), absf(-p.z - q.at.y)) < half + q.at.z * 0.5: climb = q; break
	if rain > 0.0 or p.y - half < y or not climb.is_empty(): _wet_until = _t + 150.0
	if p.y + half * 0.5 < y: _soaked = true      # all of it is under: nothing is worked out down there, it comes up wet all over
	var want := see and p.y + half > y; if want != live:
		if want and not _from.is_empty(): _shape(); if _drops != Vector2i.ZERO: _make_drops(_drops.x, _drops.y)
		_wear(want)
	var e := clampf(half * 0.5, 0.2, 2.0); var sx := 0.0; var sz := 0.0
	if live:
		sx = (float(water_y.call(p.x + e, p.z)) - float(water_y.call(p.x - e, p.z))) / (2.0 * e); sz = (float(water_y.call(p.x, p.z + e)) - float(water_y.call(p.x, p.z - e))) / (2.0 * e)
		for m: ShaderMaterial in mats: m.set_shader_parameter("wet_sea", Vector3(sx, sz, y - sx * p.x - sz * p.z))
	if _reach > 0.0:
		var under := clampf((y - p.y) / _reach + 0.5, 0.0, 1.0); var way := minf(dt * 2.0, 1.0); wet.y = maxf(wet.y * exp(-dt / 7.0), maxf(under if under > 0.45 else 0.0, rain * 0.6)); wet.x = clampf(wet.x + dt * (0.5 * rain - (0.0 if rain > 0.05 else DRIES * 0.6)), 0.0, 1.0); if under > 0.45: wet.x = lerpf(wet.x, 1.0, way)
		var lv_ := y - p.y; _wash.y += dt; if lv_ >= _wash.x or sqrt(maxf(_wash.x - lv_, 0.0) / (1.26 * maxf(_wash.y, 0.02))) < 0.18: _wash = Vector2(lv_, 0.0)      # (a lower wave counts once the sheet of the higher one has run off there)
		if live: for m: ShaderMaterial in mats: m.set_shader_parameter("wet_own", wet); m.set_shader_parameter("wet_wash", Vector2(p.y + _wash.x, _wash.y))
		return
	if hits != null: var run := maxf(rain * 0.7, exp(-(_t - _awash) / 9.0)); hits.visible = live and run > 0.02; if hits.visible: (hits.material_override as ShaderMaterial).set_shader_parameter("drip", run)
	if not live or _t > _wet_until: _due = 0.0; return
	_due += dt; if _due < 1.0 / TICKS - 1e-4: _between(_due / _gap); return
	_gap = _due; _between(0.0)
	var b := root.global_basis.orthonormalized().inverse(); var d := b * Vector3.DOWN; var f := Vector3(Rain.now.lean.x, -1.0, Rain.now.lean.y).normalized() if Rain.now else Vector3.DOWN; f = b * f; var sl := Vector3(-sx, 1.0, -sz).normalized()
	var lv := b * sl; var at := lv.dot(b * (Vector3(p.x, y, p.z) - root.global_position) - org) / cell; var dry := DRIES * (1.0 + 0.12 * wind) * (0.0 if rain > 0.05 else 1.0)
	RenderingServer.call_on_render_thread(_step.bind(PackedFloat32Array([d.x, d.y, d.z, 0.0, f.x, f.y, f.z, rain * WETS, lv.x, lv.y, lv.z, at, minf(_due, 0.2), dry, cell, 2.0 if _soaked else 1.0 if _start else 0.0]) + _to_climb(climb), climb.get("top", RID()), climb.get("flow", RID()))); _due = 0.0; _start = false; _soaked = false
## from a place in cells to its place in the picture of climbing water, and to its height
func _to_climb(q: Dictionary) -> PackedFloat32Array:
	if q.is_empty(): var o := PackedFloat32Array(); o.resize(12); return o
	var b := root.global_basis.orthonormalized(); var o := root.global_position + b * org; var x := b.x * cell; var y := b.y * cell; var z := b.z * cell; var w: float = q.at.z
	return PackedFloat32Array([x.x / w, y.x / w, z.x / w, (o.x - q.at.x) / w + 0.5, -x.z / w, -y.z / w, -z.z / w, (-o.z - q.at.y) / w + 0.5, x.y, y.y, z.y, o.y - q.still])
## the water is worked out TICKS times a second and drawn in between: how far from the step before (0) to the last one (1)
func _between(k: float) -> void:
	k = clampf(k, 0.0, 1.0); if k == _told: return
	_told = k; for m: ShaderMaterial in mats: m.set_shader_parameter("wet_mix", k)
func _wear(yes: bool) -> void:
	live = yes
	for m: ShaderMaterial in mats:
		if not yes:
			if _dry.has(m): m.shader = _dry[m]
			continue
		_dry[m] = m.shader; m.shader = coat(m.shader); if _reach > 0.0: continue
		m.set_shader_parameter("wet_tex", _out); m.set_shader_parameter("wet_was", _was); m.set_shader_parameter("wet_org", org); m.set_shader_parameter("wet_inv", Vector3.ONE / (Vector3(n) * cell))

func _step(k: PackedFloat32Array, climb: RID, hang: RID) -> void:      # (render thread)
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
		var nf := RDTextureFormat.new(); nf.width = 1; nf.height = 1; nf.format = RenderingDevice.DATA_FORMAT_R32G32_SFLOAT; nf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT; _rd.none = rd.texture_create(nf, RDTextureView.new(), [PackedFloat32Array([0.0, 0.0]).to_byte_array()]); var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; _rd.cs = rd.sampler_create(ss); _rd.of = RID(); _rd.cset = RID()
	var ct: RID = climb if climb.is_valid() and rd.texture_is_valid(climb) and hang.is_valid() and rd.texture_is_valid(hang) else _rd.none; var ht: RID = hang if ct != _rd.none else _rd.none
	if ct != _rd.of or not rd.uniform_set_is_valid(_rd.cset):
		if _rd.cset.is_valid() and rd.uniform_set_is_valid(_rd.cset): rd.free_rid(_rd.cset)
		var cu := RDUniform.new(); cu.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; cu.binding = 0; cu.add_id(_rd.cs); cu.add_id(ct); var hu := RDUniform.new(); hu.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; hu.binding = 1; hu.add_id(_rd.cs); hu.add_id(ht); _rd.cset = rd.uniform_set_create([cu, hu], _rd.sh, 1); _rd.of = ct
	if ct == _rd.none: for j in range(16, 28): k[j] = 0.0
	var c := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(c, _rd.pipe)
	rd.compute_list_bind_uniform_set(c, _rd.sets[_rd.i], 0); rd.compute_list_bind_uniform_set(c, _rd.cset, 1); rd.compute_list_set_push_constant(c, k.to_byte_array(), 112); rd.compute_list_dispatch(c, ceili(n.x / 4.0), ceili(n.y / 4.0), ceili(n.z / 4.0)); rd.compute_list_end(); _rd.i = 1 - _rd.i; _out.texture_rd_rid = _rd.t[_rd.i]; _was.texture_rd_rid = _rd.t[1 - _rd.i]
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _rd.is_empty(): _out.texture_rd_rid = RID(); _was.texture_rd_rid = RID(); RenderingServer.call_on_render_thread(_drop.bind(_rd))
static func _drop(q: Dictionary) -> void:
	var rd := RenderingServer.get_rendering_device(); if q.cset.is_valid() and rd.uniform_set_is_valid(q.cset): rd.free_rid(q.cset)
	for r in q.sets + [q.pipe, q.sh] + q.t + [q.sm, q.none, q.cs]: if r.is_valid(): rd.free_rid(r)
