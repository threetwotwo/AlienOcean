## Sand on a back 0.1.0 (28 Dec 2026, sand thread): sand that settles on an animal, lies there, and slides off as it moves (look/sand_load_step.gdshader works it out on the graphics card, look/sand_load.gdshaderinc
## shows it). One for each animal that carries any; nothing is worked out while it carries none, or lies still.
##   SandBack.new(form, side m, marks, fall)   form: the body from above, 96 x 96: R its height m, G 1 = body
##   rain(mm)            so much sand sinks onto it now         tick(dt, xf, speed, shake)     each tick, where it is       wear(material)     its program reads the map from then on
## What leaves it falls as grains (SandFall) and lies on the ground again (SandMarks.put). The card is never asked how much that was: the same rules are kept here as one number, so it is close, not exact.
class_name SandBack
extends RefCounted

const N := 96
var side: float; var marks: SandMarks; var fall: SandFall
var load := 0.0                # mm on it, on average (reckoned)
var flap := Vector4(0, 0, 1, 1)
var steps := 0
var fell := 0.0                # ml that left it since the start: whoever holds it hangs its haze by this
var _vp: Array[RID] = []; var _keep: Array[RID] = []; var _m: Array[RID] = []; var _res := []; var _due := 0.0; var _rain := 0.0; var _v := Vector3.ZERO; var _at := Vector3.INF; var _drop := 0.0; var _put := 0.0; var _still := 0.0; var _area := 0.0; var _rng := RandomNumberGenerator.new(); var _wear: Array[RID] = []; var _rim: PackedVector2Array

func _init(form: Image, side_m: float, m: SandMarks, f: SandFall) -> void:
	side = side_m; marks = m; fall = f; var rs := RenderingServer; var sh := load_shader(); var ft := ImageTexture.create_from_image(form); _res = [sh, ft]
	var tall := 0.0
	for j in N: for i in N:
		tall = maxf(tall, form.get_pixel(i, j).r)
		if form.get_pixel(i, j).g < 0.5: continue
		_area += pow(side / N, 2.0); var out := false
		for o in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]: var q: Vector2i = Vector2i(i, j) + o; if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N or form.get_pixelv(q).g < 0.5: out = true
		if out: _rim.append((Vector2(i, j) / N - Vector2.ONE * 0.5) * side)
	for k in 2:
		var vp := rs.viewport_create(); rs.viewport_set_size(vp, N, N); rs.viewport_set_disable_3d(vp, true); rs.viewport_set_use_hdr_2d(vp, true); rs.viewport_set_clear_mode(vp, RenderingServer.VIEWPORT_CLEAR_NEVER); rs.viewport_set_update_mode(vp, RenderingServer.VIEWPORT_UPDATE_DISABLED); rs.viewport_set_active(vp, true); rs.viewport_set_parent_viewport(vp, marks.get_viewport().get_viewport_rid()); _vp.append(vp)
	for k in 2:
		var c := rs.canvas_create(); rs.viewport_attach_canvas(_vp[k], c); var it := rs.canvas_item_create(); var mt := rs.material_create(); rs.canvas_item_set_parent(it, c); rs.material_set_shader(mt, sh.get_rid()); rs.canvas_item_set_material(it, mt); rs.canvas_item_add_rect(it, Rect2(0, 0, N, N), Color.WHITE)
		rs.material_set_param(mt, "was", rs.viewport_get_texture(_vp[1 - k])); rs.material_set_param(mt, "form", ft.get_rid()); rs.material_set_param(mt, "noise", marks._noise.get_rid()); rs.material_set_param(mt, "sand_load_m", side); rs.material_set_param(mt, "tall", tall); rs.material_set_param(mt, "bare", 1.0); rs.viewport_set_update_mode(_vp[k], RenderingServer.VIEWPORT_UPDATE_ONCE); _m.append(mt); _keep.append_array([it, mt, c])
	RenderingServer.frame_pre_draw.connect(_step)

static func load_shader() -> Shader: return ResourceLoader.load("res://look/sand_load_step.gdshader") as Shader
func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE: for r in _keep + _vp: RenderingServer.free_rid(r)
func wear(m: ShaderMaterial) -> void: _wear.append(m.get_rid()); m.set_shader_parameter("sand_load_m", side); RenderingServer.material_set_param(m.get_rid(), "sand_load", RenderingServer.viewport_get_texture(_vp[1]))
func rain(mm: float) -> void: _rain += mm; load += mm

func tick(dt: float, xf: Transform3D, speed: float, shake: float) -> void:
	if load <= 0.0: _at = Vector3.INF; return
	var v := (xf.origin - _at) / dt if _at != Vector3.INF else Vector3.ZERO; var push := ((v - _v) / dt).limit_length(8.0) if _at != Vector3.INF else Vector3.ZERO; _at = xf.origin; _v = v; var b := xf.basis.orthonormalized()
	var g := b.inverse() * (Vector3.DOWN * 6.0 - push); var down := maxf(-g.y, 1.5); var tilt := -Vector2(g.x, g.z) / down      # what pulls the sand: its weight in water, less the body's own push
	_due += dt; var off := smoothstep(0.35, 0.9, tilt.length()) * 2.0 + maxf(speed - 0.25, 0.0) * 4.6 + shake * 1.2; _still = 0.0 if off > 0.01 or _rain > 0.0 else _still + dt
	for m in _m: var rs := RenderingServer; rs.material_set_param(m, "tilt", tilt); rs.material_set_param(m, "loose", shake); rs.material_set_param(m, "flow", speed); rs.material_set_param(m, "flap", flap)
	var gone := load * (1.0 - exp(-off * dt)); load -= gone; var ml := gone * 0.001 * _area * 1e6
	if load < 0.02 and off > 0.0: load = 0.0
	_drop += ml; _put += ml; fell += ml
	while _drop > 1.0:      # a bunch of grains for every ml, off the edge that hangs lowest
		_drop -= 1.0; var best := Vector2.ZERO; var most := -INF
		for k in 4: var q := _rim[_rng.randi() % _rim.size()]; var s := -q.dot(tilt) + _rng.randf() * 0.12 + q.y * minf(speed, 1.0); if s > most: most = s; best = q
		var p := xf * Vector3(best.x, 0.004, best.y); fall.drop(p, v * 0.75 + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.03, 0.022)
	if _put > 12.0:      # and it lies on the ground again
		var f := marks.floor_at(xf.origin.x, xf.origin.z, xf.origin.y + 0.05)
		if not f.is_empty(): marks.put(Vector3(xf.origin.x, f[0], xf.origin.z) - v * 0.05, 0.14, _put * 1e-6)
		_put = 0.0

func _step() -> void:
	if _due <= 0.0 or (_still > 2.0 and load > 0.0): _due = 0.0; return
	var rs := RenderingServer
	for k in 2: rs.material_set_param(_m[k], "bare", 0.0); rs.material_set_param(_m[k], "dt", _due * 0.5); rs.material_set_param(_m[k], "rain", _rain / _due); rs.material_set_param(_m[k], "when", float((steps + k) % 1024)); rs.viewport_set_update_mode(_vp[k], RenderingServer.VIEWPORT_UPDATE_ONCE)
	steps += 2; _due = 0.0; _rain = 0.0
