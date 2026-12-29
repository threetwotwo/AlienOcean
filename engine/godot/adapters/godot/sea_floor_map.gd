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
## water_open (vec3: how far the ground round the eye has fallen away under the level's floor, by direction: share = x + y dir.x + z dir.z),
## water_floor_org (vec4: centre x, centre z, size m, 1 = valid), water_floor_mean (vec4: the mean radiance, nits; 1 = valid),
## water_floor_now, water_floor_soft_now (vec3: how much light there is now for each part there was when the light map, and its soft copy, were drawn: a new map takes six
## pictures, and while the hours ran by the old light under the new eye flickered; sky thread, 29 Dec 2026).
class_name SeaFloorMap
extends Node3D

const SEA_LAYER := 2           # visual layer the sea mesh sits on (never captured)
const PASS_LAYER := 3          # the height pass quad (only the height capture sees it)
const EYE_LAYER := 4           # the eye's own full-screen quads (WorldRoot.attach_camera: the underwater view)
const MOVER_LAYER := 5         # things that move (mark_mover): never frozen into the map
const FINE_MOVER_LAYER := 17   # the finer levels of what moves (adapters/godot/school_node.gd), when a coarse copy stands in for them in the mirror and the shade map, and the reef's drawn levels (ReefCell): the eye's camera only
const HERS_LAYER := 13         # what only the game's own eye is given while another small picture is up (AtlasLens): corals chosen for her place, the whole sand, spray
const EYE_ONLY := 1 << (FINE_MOVER_LAYER - 1)      # `layers` of what no map and no mirror has any use for
const MAP_LAYER := 14          # coarse copies for the maps alone (ReefCell._map_draw): this one's cameras and RockShade's; every eye leaves it out (hide_from)
const FINE_PLANT_LAYER := 16   # the same leaves where the mirror has sets of its own (GrassField.set_mirror): seen by every camera but the mirror's and the reef light's
const PLANT_LAYER := 6         # seagrass (adapters/godot/grass_field.gd): seen by every camera, but no solid to the reef light, which works leaf by leaf (its shader's canopy)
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
var _env: Environment
var frozen := false            # no more captures (tools/perf_runner/teleport_stress.gd isolates the hang with it)
var _hurry := false            # after a jump: draw at once, also in the frames that draw the mirror
var _dirty := false            # the light changed (WorldRoot.apply): capture again where we are
## the lagoon's shape for the reef light (22 Dec): a third camera looks up and down from every layer of light points, one look a frame, and
## adapters/godot/reef_shape.gd makes the solid stretches of every column of them. The looks come first and the light and tops last, so that
## all the maps change to the new place together; after a jump the light and tops come first (the mirror needs them at once)
static var UNDER_ON := false   # WorldRoot.make_surface sets it (REEF_LIGHT)
static var floor_level := 0.0  # world y of the lagoon's floor (WorldRoot)
var shape: ReefShape = null
var _todo: Array = []          # what is left to do for the new map, one step a frame
var _shaped := Vector2(INF, INF)   # the centre the shape was taken at (the light alone may change: then no looks)
var _vp_u: SubViewport
var _vp_s: SubViewport         # the same reef in big soft shapes (look/sea_floor_soft.gdshader), for its image in the surface
var version := 0               # + 1 when a capture is ready (reef light draws again from it)
var light_now := Vector3.ZERO
var _light_drawn := Vector3.ZERO; var _drawn_in := -1      # and the frame it was asked for in: the picture is drawn with whatever light stands at that frame's end
var light_of := Vector3.ZERO   # the light the ready capture was drawn in
var org_now := Vector2.ZERO    # the centre of the capture that is ready (centre runs ahead while one is drawn)
var mean_nits := Vector3.ZERO  # the floor's mean radiance (water_floor_mean), 0 until the first read back
var mean_light := Vector3.ZERO # and the light that capture was drawn in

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
		vp.mesh_lod_threshold = 0.25   # a coarser level here is wrong in height, not only in outline: a quarter of a texel at most
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = size_m
		cam.near = 0.05; cam.far = ALTITUDE + 100.0
		cam.environment = env; cam.attributes = attr; cam.compositor = Compositor.new()
		cam.cull_mask = 0xFFFFF & ~(1 << (SEA_LAYER - 1)) & ~(1 << (AtlasLens.SUN_LAYER - 1)) & ~(1 << (HERS_LAYER - 1)) & ~(1 << (PASS_LAYER - 1)) & ~(1 << (EYE_LAYER - 1)) & ~(1 << (MOVER_LAYER - 1)) & ~(1 << (FINE_MOVER_LAYER - 1)) & ~(1 << (SeaMirror.MIRROR_LAYER - 1)) & ~(1 << (RockShade.LAYER - 1)) & ~(1 << (MoverShade.SHADE_LAYER - 1))      # (nor the quads of the two shade maps: MoverShade's painted nothing here but had its program built, RockShade's knows its camera by the sun's layer missing and wrote over the heights)
		if k >= 1: cam.cull_mask = cam.cull_mask & ~(1 << (SeaMirror.SUN_LAYER - 1)) | 1 << (PASS_LAYER - 1); DepthOnlyEffect.on(cam)      # (heights are read from the depths: nothing is painted, so nothing is lit: with the sun in sight Godot drew its shadow maps for every look, 2 to 6 M triangles in the calm garden)
		if k == 2: cam.near = 0.02; cam.far = 80.0; cam.cull_mask &= ~(1 << (PLANT_LAYER - 1)) & ~(1 << (FINE_PLANT_LAYER - 1))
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
	if UNDER_ON:   # the same height pass for the camera that looks up
		var q2 := q.duplicate() as MeshInstance3D; q2.name = "FloorUnderPass"; _cams[2].add_child(q2)

	_vp_s = SubViewport.new(); _vp_s.size = Vector2i(res / 4, res / 4); _vp_s.use_hdr_2d = true; _vp_s.transparent_bg = true; _vp_s.disable_3d = true
	_vp_s.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var cr := ColorRect.new(); cr.size = Vector2(_vp_s.size); var sm := ShaderMaterial.new(); sm.shader = load("res://look/sea_floor_soft.gdshader")
	cr.material = sm; _vp_s.add_child(cr); add_child(_vp_s)

	if UNDER_ON:
		shape = ReefShape.new(); RenderingServer.call_on_render_thread(shape.init_rd.bind(res))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and shape: RenderingServer.call_on_render_thread(shape.free_rd)

## an eye does not see the maps' own copies
static func hide_from(cam: Camera3D) -> void: cam.cull_mask &= ~(1 << (MAP_LAYER - 1))

static func declare_globals() -> void:
	if Engine.has_meta("floor_map_globals"): return
	var rs := RenderingServer
	rs.global_shader_parameter_add("water_floor_albedo", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_height", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_soft", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_floor_org", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 96, 0))
	rs.global_shader_parameter_add("water_floor_mean", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("water_floor_now", rs.GLOBAL_VAR_TYPE_VEC3, Vector3.ONE); rs.global_shader_parameter_add("water_floor_soft_now", rs.GLOBAL_VAR_TYPE_VEC3, Vector3.ONE)
	rs.global_shader_parameter_add("water_open", rs.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
	Engine.set_meta("floor_map_globals", true)

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("water_floor_albedo", _vp_alb.get_texture())
	RenderingServer.global_shader_parameter_set("water_floor_height", _vp_h.get_texture())
	RenderingServer.global_shader_parameter_set("water_floor_soft", _vp_s.get_texture())
	var sm: ShaderMaterial = _vp_s.get_child(0).material
	sm.set_shader_parameter("light_map", _vp_alb.get_texture()); sm.set_shader_parameter("top_map", _vp_h.get_texture())
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().get_nodes_in_group(MOVER_GROUP): _to_mover_layer(n)

## A thing that moves: it and every mesh under it (now, and added later while a map is in the tree) stay out of the map.
static func mark_mover(n: Node) -> void:
	n.add_to_group(MOVER_GROUP)
	_to_mover_layer(n)

static func _to_mover_layer(n: Node) -> void:
	if n is VisualInstance3D:
		var v := n as VisualInstance3D
		if v.layers & (1 << (FINE_MOVER_LAYER - 1) | 1 << (HERS_LAYER - 1) | 1 << (SeaMirror.MIRROR_LAYER - 1)): return      # it has said itself which cameras see it
		if v is Light3D and v.layers != 1: return      # so has a light on a layer of its own (Godot counts lights as things): moved, the sun of Atlas's lens shone in the eye's picture too
		var keep := v.layers & ((1 << (SEA_LAYER - 1)) | (1 << (EYE_LAYER - 1)))
		v.layers = keep | (1 << (MOVER_LAYER - 1))
	for c in n.get_children(): _to_mover_layer(c)

func _on_node_added(n: Node) -> void:
	if not (n is VisualInstance3D): return
	var p := n.get_parent()
	while p != null:
		if p.is_in_group(MOVER_GROUP): _to_mover_layer(n); return
		p = p.get_parent()

func set_ambient(nits: Vector3, light := Vector3.ZERO) -> void:
	## the ambient the floor's shaders expect (WorldRoot.apply: the water's fill reference, nits): the captures run at
	## exposure x 1, so nits go in as they are. Without it the floor here was lit by the sun alone (no fill), and the
	## mirror under the surface read navy where it should show the bright sand (0.1.2, 28 Nov)
	var mx := maxf(nits.x, maxf(nits.y, nits.z))
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var col := Color(nits.x / mx, nits.y / mx, nits.z / mx) if mx > 0.0 else Color.BLACK
	_env.ambient_light_color = col.linear_to_srgb() if UNDER_ON else col   # Godot takes a display colour and converts it (as WorldRoot._amb_col)
	_env.ambient_light_energy = mx
	light_now = light      # open sand's light (nits) at this moment: a capture is known by the light it was drawn in (reef_light.gd)
	if _drawn_in == Engine.get_process_frames(): _light_drawn = light_now
	_tell_mean(); _carry()

## how much light stands now for each part of l; 1 while one of them is not known
func _since(l: Vector3) -> Vector3: return light_now / l if minf(minf(l.x, l.y), l.z) > 0.0 and light_now != Vector3.ZERO else Vector3.ONE
## The same for the two maps the surface's underside mirrors (sky thread, 29 Dec 2026)
func _carry() -> void:
	RenderingServer.global_shader_parameter_set("water_floor_now", _since(_light_drawn)); RenderingServer.global_shader_parameter_set("water_floor_soft_now", _since(light_of))

## The floor's mean light as the shaders read it: as measured, times what the light has become since that capture. A new one is ready only some pictures later; until then the water, whose haze is
## lit from below by this number, kept noon's sand under an eye open for the dusk: five to seven white pictures after every jump of the hour (28 Dec 2026)
func _tell_mean() -> void:
	if not _mean_ok: RenderingServer.global_shader_parameter_set("water_floor_mean", Vector4.ZERO); return
	var m := mean_nits; if mean_light != Vector3.ZERO and light_now != Vector3.ZERO: m *= light_now / mean_light.max(Vector3.ONE * 1e-9)
	RenderingServer.global_shader_parameter_set("water_floor_mean", Vector4(m.x, m.y, m.z, 1.0))

func refresh() -> void:
	## the light changed (the hour, the eye going under or out): the radiance captured under the old light is stale,
	## so capture again on the next follow (28 Nov: at night the mirror still showed the day's floor, bright cyan)
	_dirty = true

func touch(rect: Rect2) -> void:
	## the world changed under this square (x, z; m; the streamer drew or freed ground there): capture again if the map holds it
	if centre.x == INF: return
	if rect.intersects(Rect2(centre - Vector2.ONE * size_m * 0.5, Vector2.ONE * size_m)): _dirty = true; _shaped = Vector2(INF, INF)

func follow(eye: Vector3) -> void:
	## call each frame (or when the eye moves) with the eye
	_open_water(eye)
	if frozen: return
	var c := Vector2(eye.x, eye.z)
	if _todo.is_empty():
		if c.distance_to(centre) < recentre_m and not _dirty: return
		var jump := c.distance_to(centre) > size_m * 0.25; _dirty = false
		centre = (c / snap_m).round() * snap_m
		var maps := ["draw", "tops", "wait", "wait", "show"]; var looks := []   # (two frames until the drawn maps can be read back)
		if shape and centre != _shaped:
			for k in shape.looks(): looks.append(k)
			looks.append("took"); _shaped = centre
		_hurry = jump; _todo = maps + looks + ["ready"] if jump else looks + maps + ["ready"]
	if Engine.get_frames_drawn() == _drawn_at: return      # (a tool that draws only the pictures it saves: steps taken in between asked for maps that nobody drew, and the map then counted as new)
	if not _hurry and SeaMirror.due() and (_todo[0] is int or _todo[0] in ["draw", "tops"]): return      # a picture of the reef from above beside the mirror's in one frame was the slowest frame of a swim (26 Dec 2026)
	_drawn_at = Engine.get_frames_drawn()
	while true:   # (what needs no frame of its own runs with the step before it)
		_step(_todo.pop_front())
		if _todo.is_empty() or not (_todo[0] is String and _todo[0] in ["show", "ready"]): return

func _step(st) -> void:
	if st is int:      # a look for the shape: first take in the one before
		if st > 0: RenderingServer.call_on_render_thread(shape.run.bind(0, st - 1, _vp_u.get_texture().get_rid()))
		var l := shape.look(st)
		_cams[2].global_transform = Transform3D(Basis.looking_at(Vector3.UP if l[1] else Vector3.DOWN, Vector3.FORWARD), Vector3(centre.x, floor_level + l[0], centre.y))
		_vp_u.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif st == "took": RenderingServer.call_on_render_thread(shape.run.bind(0, shape.looks() - 1, _vp_u.get_texture().get_rid()))
	elif st == "draw":
		for cam in _cams.slice(0, 2):
			cam.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(centre.x, ALTITUDE, centre.y))
		_vp_alb.render_target_update_mode = SubViewport.UPDATE_ONCE; _light_drawn = light_now; _drawn_in = Engine.get_process_frames(); _carry()
	elif st == "tops": _vp_h.render_target_update_mode = SubViewport.UPDATE_ONCE      # a frame later: both at once were more triangles than the whole view (24 Dec 2026)
	elif st == "show": RenderingServer.global_shader_parameter_set("water_floor_org", Vector4(centre.x, centre.y, size_m, 1.0))
	elif st == "ready":
		_vp_s.get_child(0).material.set_shader_parameter("floor_y", floor_level); _vp_s.render_target_update_mode = SubViewport.UPDATE_ONCE
		if shape: RenderingServer.call_on_render_thread(shape.run.bind(1, 0, _vp_h.get_texture().get_rid()))
		version += 1; org_now = centre; light_of = _light_drawn; _carry()
		_floor_mean(); _ask_tops()

## a new map is being drawn, and nobody jumped
func drawing() -> bool: return not _todo.is_empty() and not _hurry

## the maps of the old place are being overwritten (light and tops drawn, not yet "ready"): the reef light waits these frames
func changing() -> bool: return not _todo.is_empty() and _todo.find("draw") < 0

## the height capture as a RenderingDevice texture (the light shafts' pass)
func rd_height() -> RID: return RenderingServer.texture_get_rd_texture(_vp_h.get_texture().get_rid())

## the maps as RenderingDevice textures: light, tops, solid stretches (empty while one is missing)
func rd_maps() -> Array:
	if shape == null or not shape.solid.is_valid(): return []
	var o := []
	for vp in [_vp_alb, _vp_h]:
		var r := RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
		if not r.is_valid(): return []
		o.append(r)
	return o + [shape.solid]

var _drawn_at := -1
var _mean_pending := false; var _mean_ok := false
var _mean_of := Vector3.ZERO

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
	_mean_pending = true; _mean_of = light_of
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
	_mean_ok = n > 64 and _mean_of != Vector3.ZERO      # (no: hardly any ground in the map, or it was drawn before the world had its light)
	if _mean_ok: mean_nits = sum / float(n); mean_light = _mean_of
	_tell_mean()

# HOW OPEN THE WATER IS (24 Dec, water and light thread). The water's light knows one floor, the level's. Where a reef's ground falls away (the calm garden:
# 9 m on the reef, 21 m past it) the rays that met no drawn ground still ended on sand assumed at 9 m, and the ones beside them on the true ground: a
# pale strip and a dark edge at eye height. The heights of the map, read back once a capture, say how far the DRAWN ground has really fallen round the eye,
# smoothed over directions so that no rock's outline draws a seam into the water behind it
const OPEN_GRID := 24             # cells across the map
const OPEN_NEAR := 5.0            # m: the ground right under the eye says nothing of the water ahead
const OPEN_FAR := 26.0            # m: the water that lights a level ray lies within about this
const OPEN_FALL := 10.0           # m of fall from the reef's water to the open sea's (look/underwater_view kd)
var _tops := PackedFloat32Array() # how far each cell has fallen, 0 to 1
var _tops_org := Vector2.ZERO
var _tops_at := Vector2.ZERO
var _tops_pending := false
var _open_goal := Vector3.ZERO; var open_now := Vector3.ZERO; var _open_eye := Vector2(INF, INF)

func _ask_tops() -> void:
	if _tops_pending: return
	var tex := RenderingServer.texture_get_rd_texture(_vp_h.get_texture().get_rid())
	if not tex.is_valid(): return
	_tops_pending = true; _tops_at = centre
	RenderingServer.call_on_render_thread(_tops_request.bind(tex))      # (bound methods, no lambdas: see _floor_mean)

func _tops_request(tex: RID) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not rd.texture_is_valid(tex): _tops_pending = false; return
	rd.texture_get_data_async(tex, 0, _tops_arrived.bind(rd.texture_get_format(tex).format))

func _tops_arrived(data: PackedByteArray, f: int) -> void: _got_tops.call_deferred(data, f)

func _got_tops(data: PackedByteArray, f: int) -> void:
	_tops_pending = false
	var bpp := 8 if f == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT else 16 if f == RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT else 0
	if bpp == 0 or data.size() < res * res * bpp: return
	var t := PackedFloat32Array(); t.resize(OPEN_GRID * OPEN_GRID); var step := float(res) / OPEN_GRID
	for y in OPEN_GRID:
		for x in OPEN_GRID:
			var low := 0.0      # the lowest of four places in the cell: a rock standing on the ground is not the ground
			for k in 4:
				var i := (int((y + 0.25 + 0.5 * (k >> 1)) * step) * res + int((x + 0.25 + 0.5 * (k & 1)) * step)) * bpp
				var h := data.decode_half(i) if bpp == 8 else data.decode_float(i); var g := data.decode_half(i + 2) if bpp == 8 else data.decode_float(i + 4); var a := data.decode_half(i + 6) if bpp == 8 else data.decode_float(i + 12)
				low = maxf(low, clampf((floor_level - h / maxf(g, 1e-4) - 1.0) / OPEN_FALL, 0.0, 1.0) if a > 0.5 else 0.0)      # (nothing drawn there: the level's own word stands, its floor goes on)
			t[y * OPEN_GRID + x] = low
	_tops = t; _tops_org = _tops_at; _open_eye = Vector2(INF, INF)

func _open_water(eye: Vector3) -> void:
	if _tops.is_empty(): return
	var e := Vector2(eye.x, eye.z); var moved := e.distance_to(_open_eye)
	if moved > 1.0:
		var cell := size_m / OPEN_GRID; var sum := Vector3.ZERO; var n := 0.0
		for y in OPEN_GRID:
			for x in OPEN_GRID:
				var to := _tops_org + Vector2(x + 0.5 - OPEN_GRID * 0.5, y + 0.5 - OPEN_GRID * 0.5) * cell - e; var r := to.length()
				if r < OPEN_NEAR or r > OPEN_FAR: continue
				var w := 1.0 / r; var s := _tops[y * OPEN_GRID + x] * w; n += w      # (each direction counts the same at every distance)
				sum += Vector3(s, 2.0 * s * to.x / r, 2.0 * s * to.y / r)
		_open_goal = sum / maxf(n, 1e-4)
		if moved > 4.0: open_now = _open_goal      # a jump, or the first map
		_open_eye = e
	open_now = open_now.lerp(_open_goal, 1.0 - exp(-2.0 * get_process_delta_time()))
	RenderingServer.global_shader_parameter_set("water_open", open_now)
