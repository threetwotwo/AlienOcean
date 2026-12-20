## Sea floor map 0.2.0 (adapters/godot; water surface thread, 27 Nov 2026): what lies under the sea round the eye, seen
## straight down: its light (radiance, nits, as the world's own shaders light it at its depth: sun, net, sky, sand
## bounce) and its top height, for the mirror in the underside of the surface (where a reflected ray really lands:
## sand, grass, rock; lagoonwater v73/v87 read a baked floor map of the slice the same way, with stand-in colours).
## Godot version: two orthographic captures from above of everything except the sea (visual layer 2), the eye's quads
## (layer 4) and this map's own height pass (layer 3): radiance at exposure x 1, height from the depth buffer. Re-centred on the eye
## (snapped) whenever it moves far enough, so it follows the eye through an open world with nothing baked or streamed.
## 0.2.0 (28 Nov, Gary's playtest: bodies seen from above drawn flat, fish as teal cut-outs): the map is captured only when
## the eye moves 12 m, so anything that moves (the girl, fish, creatures, floating things) was frozen into it where it was
## then, and the water drew that stale copy as the floor. Movers now sit on MOVER_LAYER, which the captures skip: a mover
## calls SeaFloorMap.mark_mover(self) once, and every mesh under it, then or later, goes on that layer.
## Shader globals: water_floor_albedo (sampler2D: the floor's radiance in nits, linear; alpha 0 = nothing there),
## water_floor_height (sampler2D: world y = r / g, alpha 0 = nothing there),
## water_floor_org (vec4: centre x, centre z, size m, 1 = valid), water_floor_mean (vec4: the mean radiance, nits; 1 = valid).
class_name SeaFloorMap
extends Node3D

const SEA_LAYER := 2           # visual layer the sea mesh sits on (never captured)
const PASS_LAYER := 3          # the height pass quad (only the height capture sees it)
const EYE_LAYER := 4           # the eye's own full-screen quads (WorldRoot.attach_camera: the underwater view)
const MOVER_LAYER := 5         # things that move (mark_mover): never frozen into the map
const MOVER_GROUP := &"sea_mover"
const ALTITUDE := 60.0       # m: the captures look down from here (world y), to 100 m below sea level
@export var size_m := 96.0
@export var res := 512
@export var recentre_m := 12.0
@export var snap_m := 8.0
var centre := Vector2(INF, INF)
var _vp_alb: SubViewport
var _vp_h: SubViewport
var _cams := []
var _pending := 0
var _env: Environment
var frozen := false            # no more captures (tools/perf_runner/teleport_stress.gd isolates the hang with it)
var _dirty := false            # the light changed (WorldRoot.apply): capture again where we are
## lever AO_BOUNCE_SUNLIT=1: copy each height capture into water_floor_cover (one async read back per capture, as _floor_mean)
static var COVER_ON := OS.get_environment("AO_BOUNCE_SUNLIT") == "1" or OS.get_environment("AO_BOUNCE_SUNLIT") == "debug" or OS.get_environment("AO_FILL_ONE") == "1"   # AO_FILL_ONE: the rock-blocked fill (look/fill_one) reads it too
var _cover_pending := false
var _cover_tex: ImageTexture
var _under_tex: ImageTexture
var _vp_u: SubViewport            # AO_FILL_ONE: the undersides seen from just over the floor, looking up (look/fill_one: tunnels, ledges)
var _under_pending := false
static var floor_level := 0.0   # world y of the lagoon floor (WorldRoot._push_water)
static var UNDER_ON := OS.get_environment("AO_FILL_ONE") == "1"

func _init() -> void:
	name = "SeaFloorMap"
	declare_globals()
	var env := Environment.new(); _env = env
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# exposure x 1 (Godot scales lit and debug-drawn materials by 1 / (1.2 x 2^EV100)): EV100 = log2(N^2 x shutter) =
	# log2(1 / 1.2) with f/22 (deep focus) at ISO 100 (as WorldRoot sets it: shutter = 2^EV / 22^2)
	var attr := CameraAttributesPhysical.new(); attr.auto_exposure_enabled = false
	attr.exposure_aperture = 22.0; attr.exposure_shutter_speed = 1.0 / (1.2 * 22.0 * 22.0); attr.exposure_sensitivity = 100.0
	attr.exposure_multiplier = 1.0
	WorldRoot.no_dof(attr)   # deep focus: no depth-of-field pass in the captures either
	for k in (3 if UNDER_ON else 2):
		var vp := SubViewport.new()
		vp.size = Vector2i(res, res); vp.use_hdr_2d = true; vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_3d = Viewport.MSAA_DISABLED; vp.positional_shadow_atlas_size = 0
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = size_m
		cam.near = 0.05; cam.far = ALTITUDE + 100.0
		cam.environment = env; cam.attributes = attr; cam.compositor = Compositor.new()
		cam.cull_mask = 0xFFFFF & ~(1 << (SEA_LAYER - 1)) & ~(1 << (PASS_LAYER - 1)) & ~(1 << (EYE_LAYER - 1)) & ~(1 << (MOVER_LAYER - 1))
		if k >= 1: cam.cull_mask |= 1 << (PASS_LAYER - 1)
		if k == 2: cam.near = 0.02; cam.far = 80.0
		vp.add_child(cam); add_child(vp); _cams.append(cam)
		if k == 0: _vp_alb = vp
		elif k == 1: _vp_h = vp
		else: _vp_u = vp
	var q := MeshInstance3D.new(); q.name = "FloorHeightPass"
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/sea_floor_height.gdshader"); q.material_override = mat
	q.layers = 1 << (PASS_LAYER - 1); q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cams[1].add_child(q)
	if UNDER_ON:   # the same height pass for the camera looking up (it writes whatever that camera's depth sees)
		var q2 := q.duplicate() as MeshInstance3D; q2.name = "FloorUnderPass"; _cams[2].add_child(q2)

static func declare_globals() -> void:
	if Engine.has_meta("floor_map_globals"): return
	var rs := RenderingServer
	rs.global_shader_parameter_add("water_floor_albedo", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_height", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_org", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 96, 0))
	rs.global_shader_parameter_add("water_floor_mean", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	# lever AO_BOUNCE_SUNLIT=1 (look thread 19 Dec): a copy of the height map the world's own shaders may read (look/bounce_cover:
	# is the sand under a down-facing face in the sun?). A copy, not the capture: the rocks are drawn into the capture and a shader
	# can't bind the viewport it is drawn into. Same encoding (y = r / g, alpha 0 = nothing); org w 0 = no copy yet (bounce as before).
	rs.global_shader_parameter_add("water_floor_cover", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_cover_org", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 96, 0))
	# AO_FILL_ONE: the lowest underside over each point, seen from 0.15 m over the lagoon floor looking up (y = r / g; alpha 0 = nothing
	# above: open, or the inside of a rock that stands on the floor). Same square as the cover; u is mirrored (the camera looks up).
	rs.global_shader_parameter_add("water_floor_under", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	Engine.set_meta("floor_map_globals", true)

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("water_floor_albedo", _vp_alb.get_texture())
	RenderingServer.global_shader_parameter_set("water_floor_height", _vp_h.get_texture())
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().get_nodes_in_group(MOVER_GROUP): _to_mover_layer(n)

## A thing that moves: it and every mesh under it (now, and added later while a map is in the tree) stay out of the map.
static func mark_mover(n: Node) -> void:
	n.add_to_group(MOVER_GROUP)
	_to_mover_layer(n)

static func _to_mover_layer(n: Node) -> void:
	if n is VisualInstance3D:
		var v := n as VisualInstance3D
		var keep := v.layers & ((1 << (SEA_LAYER - 1)) | (1 << (EYE_LAYER - 1)))
		v.layers = keep | (1 << (MOVER_LAYER - 1))
	for c in n.get_children(): _to_mover_layer(c)

func _on_node_added(n: Node) -> void:
	if not (n is VisualInstance3D): return
	var p := n.get_parent()
	while p != null:
		if p.is_in_group(MOVER_GROUP): _to_mover_layer(n); return
		p = p.get_parent()

func set_ambient(nits: Vector3) -> void:
	## the ambient the floor's shaders expect (WorldRoot.apply: the water's fill reference, nits): the captures run at
	## exposure x 1, so nits go in as they are. Without it the floor here was lit by the sun alone (no fill), and the
	## mirror under the surface read navy where it should show the bright sand (0.1.2, 28 Nov)
	var mx := maxf(nits.x, maxf(nits.y, nits.z))
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(nits.x / mx, nits.y / mx, nits.z / mx) if mx > 0.0 else Color.BLACK
	_env.ambient_light_energy = mx

func refresh() -> void:
	## the light changed (the hour, the eye going under or out): the radiance captured under the old light is stale,
	## so capture again on the next follow (28 Nov: at night the mirror still showed the day's floor, bright cyan)
	_dirty = true

func touch(rect: Rect2) -> void:
	## the world changed under this square (x, z; m; the streamer drew or freed ground there): capture again if the map holds it
	if centre.x == INF: return
	if rect.intersects(Rect2(centre - Vector2.ONE * size_m * 0.5, Vector2.ONE * size_m)): _dirty = true

func follow(eye: Vector3) -> void:
	## call each frame (or when the eye moves) with the eye
	if frozen: return
	var c := Vector2(eye.x, eye.z)
	if c.distance_to(centre) < recentre_m and _pending == 0 and not _dirty: return
	if _pending == 0:
		_dirty = false
		centre = (c / snap_m).round() * snap_m
		for k in 2:
			_cams[k].global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(centre.x, ALTITUDE, centre.y))
		_vp_alb.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vp_h.render_target_update_mode = SubViewport.UPDATE_ONCE
		if _vp_u != null:
			var fy := floor_level
			_cams[2].global_transform = Transform3D(Basis.looking_at(Vector3.UP, Vector3.FORWARD), Vector3(centre.x, fy + 0.15, centre.y))
			_vp_u.render_target_update_mode = SubViewport.UPDATE_ONCE
		_pending = 2
		return
	_pending -= 1
	if _pending == 0:
		RenderingServer.global_shader_parameter_set("water_floor_org", Vector4(centre.x, centre.y, size_m, 1.0))
		_floor_mean()
		if COVER_ON: _cover_read()
		if _vp_u != null: _under_read()

var _mean_pending := false

func _floor_mean() -> void:
	## the floor's mean radiance in the map (nits; 32 x 32 samples, where something is drawn): the floor beyond the drawn
	## floor (look/sea_bathy.gdshaderinc) takes its brightness from it, so the drawn floor and the floor beyond meet without
	## a seam (0.1.3, 28 Nov). One read back per capture (the eye moving 12 m, or the light changing).
	## 0.1.4 (test level thread, 28 Nov): read back WITHOUT a stall (texture_get_data_async, one in flight; as fft_sea). The old
	## get_image() made the CPU wait for the GPU on every teleport and every light change, right where the Mac's Metal
	## "timeout waiting for fence" hangs came (4 of 11 bench runs, each just after a camera teleport).
	if _mean_pending: return
	var tex := RenderingServer.texture_get_rd_texture(_vp_alb.get_texture().get_rid())
	if not tex.is_valid(): return
	_mean_pending = true
	var w := _vp_alb.size.x; var h := _vp_alb.size.y
	# bound methods, not lambdas (perf thread, 28 Nov): a readback still in flight at quit is answered by the GPU flush that runs
	# while Godot closes the window, after the scene and the message queue are gone. A lambda ran anyway and its call_deferred
	# locked the freed queue's mutex: the "quit unexpectedly" abort on every Mac quit (plans/perf/quit_crash). A bound method
	# of a freed node is skipped.
	RenderingServer.call_on_render_thread(_mean_request.bind(tex, w, h))

func _mean_request(tex: RID, w: int, h: int) -> void:
	## render thread: start the read back
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not rd.texture_is_valid(tex): _mean_pending = false; return
	var fmt: RDTextureFormat = rd.texture_get_format(tex)
	rd.texture_get_data_async(tex, 0, _mean_arrived.bind(w, h, fmt.format))

func _mean_arrived(data: PackedByteArray, w: int, h: int, f: int) -> void:
	## render thread, when the GPU has the data: hand it to the main thread
	_got_mean.call_deferred(data, w, h, f)

func _got_mean(data: PackedByteArray, w: int, h: int, f: int) -> void:
	_mean_pending = false
	var half := f == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	var bpp := 8 if half else 16 if f == RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT else 4
	if data.size() < w * h * bpp: return
	var sum := Vector3.ZERO; var n := 0
	for y in range(w / 64, h, maxi(h / 32, 1)):
		for x in range(w / 64, w, maxi(w / 32, 1)):
			var i := (y * w + x) * bpp
			var c: Color
			if half: c = Color(data.decode_half(i), data.decode_half(i + 2), data.decode_half(i + 4), data.decode_half(i + 6))
			elif bpp == 16: c = Color(data.decode_float(i), data.decode_float(i + 4), data.decode_float(i + 8), data.decode_float(i + 12))
			else: c = Color(data[i] / 255.0, data[i + 1] / 255.0, data[i + 2] / 255.0, data[i + 3] / 255.0)
			if c.a > 0.5: sum += Vector3(c.r, c.g, c.b); n += 1
	var m := sum / maxf(float(n), 1.0)
	RenderingServer.global_shader_parameter_set("water_floor_mean", Vector4(m.x, m.y, m.z, 1.0 if n > 64 else 0.0))

func _cover_read() -> void:
	## lever AO_BOUNCE_SUNLIT: read the height capture back (async, one in flight) into a plain texture the world's shaders may bind
	if _cover_pending: return
	var tex := RenderingServer.texture_get_rd_texture(_vp_h.get_texture().get_rid())
	if not tex.is_valid(): return
	_cover_pending = true
	var dbg := 2.0 if OS.get_environment("AO_BOUNCE_SUNLIT") == "debug" else 1.0   # 2: rock and seabed paint the share (check)
	RenderingServer.call_on_render_thread(_cover_request.bind(tex, _vp_h.size.x, _vp_h.size.y, Vector4(centre.x, centre.y, size_m, dbg)))

func _cover_request(tex: RID, w: int, h: int, org: Vector4) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not rd.texture_is_valid(tex): _cover_pending = false; return
	var fmt: RDTextureFormat = rd.texture_get_format(tex)
	rd.texture_get_data_async(tex, 0, _cover_arrived.bind(w, h, fmt.format, org))

func _cover_arrived(data: PackedByteArray, w: int, h: int, f: int, org: Vector4) -> void:
	_got_cover.call_deferred(data, w, h, f, org)

func _got_cover(data: PackedByteArray, w: int, h: int, f: int, org: Vector4) -> void:
	_cover_pending = false
	var imf := -1
	if f == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT: imf = Image.FORMAT_RGBAH
	elif f == RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT: imf = Image.FORMAT_RGBAF
	if imf < 0 or data.size() < w * h * (8 if imf == Image.FORMAT_RGBAH else 16): return
	var img := Image.create_from_data(w, h, false, imf, data)
	if _cover_tex != null and _cover_tex.get_size() == Vector2(w, h) and _cover_tex.get_format() == imf: _cover_tex.update(img)
	else: _cover_tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("water_floor_cover", _cover_tex)
	RenderingServer.global_shader_parameter_set("water_floor_cover_org", org)

func _under_read() -> void:
	## AO_FILL_ONE: the undersides capture read back the same way (one in flight)
	if _under_pending: return
	var tex := RenderingServer.texture_get_rd_texture(_vp_u.get_texture().get_rid())
	if not tex.is_valid(): return
	_under_pending = true
	RenderingServer.call_on_render_thread(_under_request.bind(tex, _vp_u.size.x, _vp_u.size.y))

func _under_request(tex: RID, w: int, h: int) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not rd.texture_is_valid(tex): _under_pending = false; return
	var fmt: RDTextureFormat = rd.texture_get_format(tex)
	rd.texture_get_data_async(tex, 0, _under_arrived.bind(w, h, fmt.format))

func _under_arrived(data: PackedByteArray, w: int, h: int, f: int) -> void:
	_got_under.call_deferred(data, w, h, f)

func _got_under(data: PackedByteArray, w: int, h: int, f: int) -> void:
	_under_pending = false
	var imf := -1
	if f == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT: imf = Image.FORMAT_RGBAH
	elif f == RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT: imf = Image.FORMAT_RGBAF
	if imf < 0 or data.size() < w * h * (8 if imf == Image.FORMAT_RGBAH else 16): return
	var img := Image.create_from_data(w, h, false, imf, data)
	if _under_tex != null and _under_tex.get_size() == Vector2(w, h) and _under_tex.get_format() == imf: _under_tex.update(img)
	else: _under_tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("water_floor_under", _under_tex)
