## Sea mirror 0.1.0 (adapters/godot; look thread, 14 Dec 2026): the underside's mirror as a planar reflection.
## Past the critical angle the underside of the surface is a mirror of the water below it. The floor map's mirror
## (SeaFloorMap + look/sea_under: a 6-step march over a top-down height map, coloured with the floor seen from above) gives
## the rock's mirror a yes/no silhouette on a ~19 cm grid and the TOP's colour on a flank: the hard dark "shelf" over every
## rock top and the "second rock" the blind critics named in six rounds (papers/process/coherence/style_a1/a26-a30). A planar
## reflection is how the real thing is built: a camera at the eye mirrored in the still level sees the underwater world
## from above the plane; a point ON the plane projects to where the reflected ray goes on, so look/sea_under samples this
## picture at its own surface point (plus a ripple offset that is 0 at the contact): the rock and its image meet at the
## waterline by construction, flanks show their own light.
## Two captures per frame at a fraction of the screen (RES_K): radiance (exposure x 1, the world's shaders, as SeaFloorMap)
## and the water path from the plane to what the mirror sees (look/sea_mirror_path: alpha = exp(-path / PATH_M), 0 = none).
## Geometry above the still level is clipped in the world shaders by MIRROR_LAYER (MIRROR_CLIP in look/water_physics.gdshaderinc).
## Lever AO_MIRROR_PLANAR=1 (off by default; WorldRoot / SeaSurface build it only then).
## Shader globals: water_mirror_tex, water_mirror_path (sampler2D), water_mirror_vp (mat4: world -> mirror clip), water_mirror_on.
class_name SeaMirror
extends Node3D

const MIRROR_LAYER := 20        # only the mirror cameras see this layer: the world shaders clip above the level when it is visible
static var RES_K := float(OS.get_environment("AO_MIRROR_RES")) if OS.get_environment("AO_MIRROR_RES") != "" else 0.25   # capture size / main viewport size (per axis); AO_MIRROR_RES test switch (r3b: 0.125, the rough mirror needs no more and costs a quarter)
const PATH_M := 8.0
static var ON := OS.get_environment("AO_MIRROR_PLANAR") in ["1", "2", "3", "4", "5", "6", "7"]
static var R2 := OS.get_environment("AO_MIRROR_PLANAR") in ["2", "3", "4", "5", "6", "7"]
static var R7 := OS.get_environment("AO_MIRROR_PLANAR") == "7"   # r7: r6 + the image spread by the pixel's un-drawn slope variance (sea_slope S.z)
static var R6 := OS.get_environment("AO_MIRROR_PLANAR") in ["6", "7"]   # r6: r5 with the object reflection at full weight + softer capture reading
static var R5 := OS.get_environment("AO_MIRROR_PLANAR") == "5"   # r5: r4 + the energy-correct style A fade (look/sea_under)
static var R4 := OS.get_environment("AO_MIRROR_PLANAR") == "4"   # r4: the r2 reading, style A's mirror dials (x0.4, hue pull) kept: only the method changes
static var R3 := OS.get_environment("AO_MIRROR_PLANAR") == "3"   # r3: + the rough-mirror spread of the short waves (look/sea_under)   # r2 (look thread 20 Dec): see look/sea_under
var _vps := []
var _cams := []
var floor_map: SeaFloorMap
var _dump_n := 0
static var DUMP := OS.get_environment("AO_MIRROR_DUMP")
## Cost levers (look thread 20 Dec, Mac cost line before any pair): AO_MIRROR_CHEAP=1 draws the path pass unshaded (it only needs
## where the mirror sees water-world and how far: no lights, shadows or GI there) and updates the two captures on alternate frames
## (the picture is blurred by its own spread and moves with the slow swell, so a 30 Hz reflection at 60 fps is not seen as lag).
static var CHEAP := OS.get_environment("AO_MIRROR_CHEAP") == "1"
var _frame := 0

static func declare_globals() -> void:
	if Engine.has_meta("sea_mirror_globals"): return
	var rs := RenderingServer
	rs.global_shader_parameter_add("water_mirror_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_mirror_path", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_mirror_vp", rs.GLOBAL_VAR_TYPE_MAT4, Projection.IDENTITY)
	rs.global_shader_parameter_add("water_mirror_on", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	rs.global_shader_parameter_add("water_mirror_r2", rs.GLOBAL_VAR_TYPE_FLOAT, 6.0 if R7 else (5.0 if R6 else (4.0 if R5 else (3.0 if R4 else (2.0 if R3 else (1.0 if R2 else 0.0))))))
	Engine.set_meta("sea_mirror_globals", true)

func _init(fm: SeaFloorMap = null) -> void:
	name = "SeaMirror"
	# the mirror follows the camera even while the tree is paused (look thread 20 Dec): coherence_shots pauses the game for each
	# view, so _process froze the mirror cameras and water_mirror_vp at the girl's eye and every fixed view read a stale capture
	# (blind gmir4/gmir5 gate verdicts judged it); a pause menu over the water would show the same mismatch
	process_mode = Node.PROCESS_MODE_ALWAYS
	floor_map = fm
	declare_globals()
	for k in 2:
		var vp := SubViewport.new()
		vp.size = Vector2i(64, 64); vp.use_hdr_2d = true; vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_DISABLED; vp.positional_shadow_atlas_size = 0
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; vp.use_taa = false
		var cam := Camera3D.new()
		cam.near = 0.05; cam.far = 400.0
		if fm: cam.environment = fm._env; cam.attributes = fm._cams[0].attributes
		cam.compositor = Compositor.new()
		cam.cull_mask = 0xFFFFF & ~(1 << (SeaFloorMap.SEA_LAYER - 1)) & ~(1 << (SeaFloorMap.PASS_LAYER - 1)) & ~(1 << (SeaFloorMap.EYE_LAYER - 1)) & ~(1 << (SeaFloorMap.MOVER_LAYER - 1))
		cam.cull_mask |= 1 << (MIRROR_LAYER - 1)
		if k == 1: cam.cull_mask |= 1 << (SeaFloorMap.PASS_LAYER - 1)
		if k == 1 and CHEAP: vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
		vp.add_child(cam); add_child(vp); _vps.append(vp); _cams.append(cam)
	var q := MeshInstance3D.new(); q.name = "MirrorPathPass"
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/sea_mirror_path.gdshader"); q.material_override = mat
	q.layers = 1 << (SeaFloorMap.PASS_LAYER - 1); q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cams[1].add_child(q)

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("water_mirror_tex", _vps[0].get_texture())
	RenderingServer.global_shader_parameter_set("water_mirror_path", _vps[1].get_texture())

func _process(_dt: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var lvl := SeaSurface.level
	if cam == null or not is_finite(lvl) or cam.global_position.y > lvl:
		RenderingServer.global_shader_parameter_set("water_mirror_on", 0.0)
		for v in _vps: v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# the main camera must not see MIRROR_LAYER, so the clip in the world shaders fires only in the mirror cameras
	cam.cull_mask &= ~(1 << (MIRROR_LAYER - 1))
	var sz := Vector2i(maxi(int(vp.get_visible_rect().size.x * RES_K), 32), maxi(int(vp.get_visible_rect().size.y * RES_K), 32))
	var t := cam.global_transform
	var p := t.origin; p.y = 2.0 * lvl - p.y
	var f := -t.basis.z; f.y = -f.y
	var u := t.basis.y; u.y = -u.y
	var mt := Transform3D(Basis.looking_at(f, u), p)
	for i in 2:
		var v: SubViewport = _vps[i]; var c: Camera3D = _cams[i]
		if v.size != sz: v.size = sz
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if not CHEAP else (SubViewport.UPDATE_ONCE if _frame % 2 == 0 else SubViewport.UPDATE_DISABLED)
		c.global_transform = mt; c.fov = cam.fov; c.keep_aspect = cam.keep_aspect
	var proj: Projection = _cams[0].get_camera_projection()
	var view := Projection(mt.affine_inverse())
	RenderingServer.global_shader_parameter_set("water_mirror_vp", proj * view)
	RenderingServer.global_shader_parameter_set("water_mirror_on", 1.0)
	_dump_n += 1
	_frame += 1
	if DUMP != "" and _dump_n % 60 == 0:   # debug: AO_MIRROR_DUMP=<dir> saves both captures every 60 frames
		var im: Image = _vps[0].get_texture().get_image(); im.convert(Image.FORMAT_RGBAF)
		var mx := 1e-6
		for y in im.get_height():
			for x in im.get_width():
				var c0: Color = im.get_pixel(x, y); mx += (c0.r + c0.g + c0.b) / 3.0
		mx = 2.0 * mx / float(im.get_width() * im.get_height())
		for y in im.get_height():
			for x in im.get_width():
				var c: Color = im.get_pixel(x, y); im.set_pixel(x, y, Color(sqrt(c.r / mx), sqrt(c.g / mx), sqrt(c.b / mx), c.a))
		im.save_png(DUMP.path_join("mirror_%d.png" % _dump_n))
		_vps[1].get_texture().get_image().save_png(DUMP.path_join("mirror_path_%d.png" % _dump_n))
