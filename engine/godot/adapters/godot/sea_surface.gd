## Sea surface 0.5.0 (0.5.0, 24 Dec, 60 fps thread: the underside has two programs, one that mirrors the mirror camera's picture and one for the floor map alone, see under_program; 0.4.0, 22 Dec, 60 fps thread: not drawn at all when no ray of the picture can reach it, see out_of_view; 0.3.0, 4 Dec, sea speed thread: only the side the eye can see is drawn when the eye is clear of the
## waves, see _pick_sides; 0.2.0, 28 Nov: the underside in the transparent pass, globals()) (adapters/godot; water surface thread, 27 Nov 2026): the drawn sea. One FFT sea (FftSea, the
## Unreal lagoon's) and one mesh of nested square rings that the vertex shader re-centres on the camera every frame
## (lagoonwater v98 sea_obj / LW_VS_HLSL: ring 0 a 2nq x 2nq grid of 6.25 cm, ring l the annulus between nq/2 and nq
## quads of 6.25 cm x 2^l; 15 rings reach 32 km), so the sea goes wherever the eye goes: open world, no level loads,
## nothing to stream. Materials: look/sea_under.gdshader (opaque, seen from below) with look/sea_top.gdshader as its
## next pass (transparent, seen from above). SeaFloorMap gives the mirror the floor where its rays land.
## Use: var sea := SeaSurface.new(); world.add_child(sea)   (WorldRoot.make_surface() returns one.)
class_name SeaSurface
extends Node3D

const NQ := 32
const LEVELS := 15
const D0 := 0.0625
var fft: FftSea
var mesh_instance: MeshInstance3D
var under_mat: ShaderMaterial          # the underside while the mirror camera draws (SeaMirror.shown)
var under_map_mat: ShaderMaterial      # the underside without it: from 20 m down, from the air at the waterline, or AO_MIRROR_PLANAR=0
var top_mat: ShaderMaterial
var floor_map: SeaFloorMap
var mirror: SeaMirror
static var _globals_done := false
## the still level (m, Godot y) the sea is drawn at, set with the water_y global (GameRoot); NAN = not known, both sides drawn
static var level := NAN
## the eye's clearance past the highest crest before the far side is dropped: SIDE_HS x Hs + SIDE_PAD (m). A crest rarely
## reaches 1.25 Hs above the still level (rogue waves); 2 Hs + 1 m also covers the lens and the waterline band
const SIDE_HS := 2.0
const SIDE_PAD := 1.0
## In a storm that clearance is 19 m, so an eye 12 m down had both sides drawn, each with its 1.3 million triangles (1 Jan 2027, the Mac's 61 ms). What counts is the water right over or under the eye: the sea is a height field, so a ray from an eye under it meets an
## underside first, whatever the crests round it do, and from over it a top side. BY_M (m) is for the water line at the lens and for the heights the processor knows, which are some pictures old
const BY_M := 4.0
var net: SeaNet                    # a storm's finer net, in blocks (WhiteWater.finer); null = the calm sea's one mesh
## out_of_view's slab: no wave leaves the still level by more than OUT_HS x Hs + OUT_PAD (m); the pad covers the lens's near plane
const OUT_HS := 2.0
const OUT_PAD := 0.25
static var cull_out := OS.get_environment("AO_SEA_CULL") != "0"   # 0 = always drawn, as before 0.4.0
static var WARM := 6                    # so many frames both undersides are drawn, one over the other, half of them in the whole program and half in the short one (_wear): all are built while the level loads, not in the middle of a swim (the first frame's lights are not yet the later ones', so one each is too few)
var _drawn := 0
var _under: ShaderMaterial         # the underside drawn now
var _side := 9                     # 9 not picked yet, 0 both, 1 top side only (eye high above), -1 underside only (eye deep below)

func _init() -> void:
	name = "SeaSurface"
	globals()
	fft = FftSea.new(); add_child(fft)
	mesh_instance = MeshInstance3D.new(); mesh_instance.name = "SeaMesh"
	mesh_instance.mesh = ring_mesh(NQ, LEVELS, D0)
	under_mat = ShaderMaterial.new(); under_mat.shader = under_program(1)
	under_map_mat = ShaderMaterial.new(); under_map_mat.shader = under_program(2)
	top_mat = ShaderMaterial.new(); top_mat.shader = load("res://look/sea_top.gdshader")
	for m in [under_mat, under_map_mat, top_mat]: SeaTouch.join(m)      # each has a second program, worn while a body breaks the surface
	if WARM > 0: SeaTouch.wear(true)
	# after the underwater view's full-screen quad (it copies the opaque screen back when the eye is above the water).
	# The underside too (0.2.0): it reads the scene behind it (a body above the water, seen through Snell's window), so it
	# is drawn in the transparent pass and adds the eye's own water path itself, over the quad's
	top_mat.render_priority = 1
	under_mat.render_priority = 1; under_map_mat.render_priority = 1
	under_mat.next_pass = top_mat; under_map_mat.next_pass = under_mat; _under = under_mat
	mesh_instance.material_override = under_map_mat if WARM > 0 else under_mat      # (both, until WARM)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # the sea is a light boundary, not a solid: never in SDFGI
	# the vertex shader moves the rings to the camera: the engine must never cull them (_pick_sides does, by out_of_view)
	mesh_instance.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	mesh_instance.layers = 1 << (SeaFloorMap.SEA_LAYER - 1)   # never in the floor map's captures
	add_child(mesh_instance)
	floor_map = SeaFloorMap.new(); add_child(floor_map)
	if SeaMirror.ON: mirror = SeaMirror.new(floor_map); add_child(mirror)   # AO_MIRROR_PLANAR: the underside mirrors what a camera at the eye mirrored in the level sees
	# the tank's spray and spume off the breaking crests (SeaSpray: the sprite kit; drawn after the sea's top side)
	add_child(SeaSpray.new())

func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_pick_sides): RenderingServer.frame_pre_draw.connect(_pick_sides)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pick_sides): RenderingServer.frame_pre_draw.disconnect(_pick_sides)
	WaterlineEffect.sea_on = false        # no sea drawn: no waterline, and the underwater view draws every pixel itself

## The sea this place or this mood has: its waves, and with them its dress. A sea whose waves break by the rule ("breakers": SeaSpectrum.tank_storm) wears the storm's programs, a finer net and flown spray
## (WhiteWater.join, SprayParcels); any other sea wears the everyday ones and pays for none of that. The first change to a storm builds its programs: it belongs behind a dark screen (a mood changes while she sleeps).
var white: WhiteWater; var parcels: SprayParcels
func take(p: Dictionary) -> void:
	fft.set_params(p); var storm: bool = p.get("breakers", false)
	if storm == (white != null): return
	_fine(false)
	if storm:
		white = WhiteWater.new(); white.fft = fft; add_child(white); parcels = SprayParcels.new(fft); add_child(parcels); white.join(self)
	else:
		white.leave(self); white.queue_free(); white = null; parcels.queue_free(); parcels = null
	_side = 9      # (which side is drawn is picked anew)

## Near a rock in the surf (adapters/godot/rock_wash.gd) a fair sea too has the storm's fine net: squares of half a metre stood up against the stone as white splinters
var _is_fine := false; static var plain := false      # plain: a lab keeps the everyday net in the pictures nobody sees
func _fine(want: bool) -> void:
	if want == _is_fine or white != null: return
	_is_fine = want; _side = 9
	if want: WhiteWater.finer(self)
	else: WhiteWater.coarser(self)

static func globals() -> void:
	## the eye's values the underside needs for its own water path (WorldRoot sets them, as on the underwater view):
	## sea_eye_wave = the wave over the still level at the eye (m), sea_god = (god rays on 0/1, frame mod 8, frames averaged 0/1, a sea is drawn 0/1)
	if _globals_done: return
	_globals_done = true
	RenderingServer.global_shader_parameter_add(&"sea_eye_wave", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	SeaTouch.declare_globals()
	RenderingServer.global_shader_parameter_add(&"sea_god", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 0.0, 0.0, 0.0))

func _process(_dt: float) -> void:
	_fine(RockWash.now != null and not plain)
	# the per-pixel waterline at the lens (WaterlineEffect) reads this sea's waves
	WaterlineEffect.sea_on = visible and is_visible_in_tree()
	if fft.disp_tex: WaterlineEffect.disp_rid = fft.disp_tex.texture_rd_rid
	WaterlineEffect.patch = fft.patch; WaterlineEffect.ring = fft.ring_hi
	WaterlineEffect.hs = float(fft.moments.get("mom_r", Vector4.ZERO).w) if fft.moments is Dictionary else 0.0
	var cam := get_viewport().get_camera_3d()
	if cam: floor_map.follow(cam.global_position)

func _pick_sides() -> void:
	## 0.3.0 (60 fps thread's census, 4 Dec: the sea was ~188k triangles at every view, the ring mesh drawn twice): one
	## mesh, the underside's material with the top side's as its next pass, so both draw every vertex. The top side is
	## culled from below (cull_back) and the underside from above (cull_front), and the surface is a height field with
	## sideways chop: from an eye higher than every crest, a ray meets a top-side face first (an underside face behind a
	## crest is hidden by that crest's near face), and the same from deep below. So past the crests by a margin only one
	## side is drawn; near the surface, where folds and the waterline band show both, both are. Checked before each frame
	## is drawn (after every script moved the camera), in the order the passes always had (underside, then top side)
	var want := 0
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var out := false
	if cam and is_finite(level) and fft:
		var hs := float(fft.moments.get("mom_r", Vector4.ZERO).w) if fft.moments is Dictionary else 0.0
		out = cull_out and hs > 0.0 and out_of_view(cam, level, OUT_HS * hs + OUT_PAD)
		var clear := SIDE_HS * hs + SIDE_PAD
		var dy := cam.global_position.y - level
		if white != null and hs > 0.0 and fft._hb_t >= 0.0: dy -= fft.height_at(cam.global_position.x, cam.global_position.z); clear = BY_M      # (a storm's waves: see BY_M)
		if dy > clear: want = 1
		elif dy < -clear: want = -1
		if net != null and not out: net.see(cam, level, OUT_HS * hs + OUT_PAD, fft.lift_at(Vector2(cam.global_position.x, -cam.global_position.z)))
	if mesh_instance.visible == out: mesh_instance.visible = not out
	if net != null and net.visible == out: net.visible = not out
	var early := FirstPicture.resting and WARM > 0 and _drawn == 0      # (a picture of the loading: it builds a program, but only the eye's own give it its last touch, so they go through all of them again)
	if early or _drawn < 2 * WARM:      # first with touched water (SeaTouch), then as the game wears them; each time the whole program, then the short one
		var step := FirstPicture.rests % (2 * WARM) if early else _drawn
		if not early: _drawn += 1
		SeaTouch.wear(step < WARM); _wear(step % WARM >= WARM / 2)
		if early or _drawn < 2 * WARM: _dress_net(); return
	_wear(HazeProgram.open_water(level, cam, _open))
	var under := under_mat if mirror != null and SeaMirror.shown else under_map_mat
	if want == _side and under == _under: return
	_side = want; _under = under
	for m: ShaderMaterial in [under_mat, under_map_mat]: m.next_pass = top_mat if want == 0 else null
	mesh_instance.material_override = top_mat if want == 1 else under
	_dress_net()
func _dress_net() -> void:
	if net: net.material_override = mesh_instance.material_override; net.layers = mesh_instance.layers

## the underside's program: 1 = mirrors the mirror camera's picture, 2 = the floor map alone
## 28 Dec 2026: each of the two also without the deep's unified water and without a place's light grid, where neither is needed (HazeProgram.open_water: the garden, the lagoon)
var _open := false
func _wear(open: bool) -> void:
	if open == _open or under_mat.shader != SeaTouch.coat(under_program(1, _open)): return      # (a test's own shader stays)
	_open = open; under_mat.shader = SeaTouch.coat(under_program(1, open)); under_map_mat.shader = SeaTouch.coat(under_program(2, open))

static func under_program(from: int, open := false) -> Shader:
	var key := from + (10 if open else 0)
	if not _programs.has(key):
		var sh := Shader.new(); sh.code = (load("res://look/sea_under.gdshader") as Shader).code.replace("shader_type spatial;", "shader_type spatial;\n#define SEA_FROM %d" % from + ("\n#define HAZE_SHALLOW\n#define PLACE_OPEN" if open else ""))
		sh.set_meta("made_from", "res://look/sea_under.gdshader"); _programs[key] = sh
	return _programs[key]
static var _programs := {}

## Can no ray of the camera's picture reach the sea? True when the eye and everything it frames out to the far plane lie on one side of
## the slab still +- half that holds every wave (looking down at the sand from below, or up at the sky from above). The frame's
## corners are taken 2 % wide, past the TAA jitter.
static func out_of_view(cam: Camera3D, still: float, half: float) -> bool:
	var e := cam.global_position.y - still
	if absf(e) <= half: return false
	var s := cam.get_viewport().get_visible_rect().size
	for c in [Vector2(-0.02, -0.02), Vector2(1.02, -0.02), Vector2(-0.02, 1.02), Vector2(1.02, 1.02)]:
		var y := cam.project_position(c * s, cam.far).y - still
		if (y > -half) if e < 0.0 else (y < half): return false
	return true

static func ring_mesh(nq: int, levels: int, d0: float) -> ArrayMesh:
	## v98 sea_obj(): ring 0 = 2nq x 2nq quads of d0; ring l = the annulus nq/2 .. nq quads of d0 2^l.
	## Godot (x, 0, z) with island y = -z; triangles alternate their diagonal (v98's (i + j) & 1).
	var verts := PackedVector3Array(); var idx := PackedInt32Array()
	for level in levels:
		var d := d0 * pow(2.0, level)
		var inner := 0 if level == 0 else nq / 2
		var index := {}
		var vid := func(i: int, j: int) -> int:
			var k := Vector2i(i, j)
			if not index.has(k):
				index[k] = verts.size()
				verts.append(Vector3(i * d, 0.0, -j * d))
			return index[k]
		for j in range(-nq, nq):
			for i in range(-nq, nq):
				if inner > 0 and i >= -inner and i < inner and j >= -inner and j < inner: continue
				var a: int = vid.call(i, j); var b: int = vid.call(i + 1, j)
				var c: int = vid.call(i + 1, j + 1); var e: int = vid.call(i, j + 1)
				# wound so the face looks up (+y) in Godot
				if (i + j) & 1: idx.append_array([a, c, b, a, e, c])
				else: idx.append_array([a, e, b, b, e, c])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_INDEX] = CornerOrder.of(idx, verts)
	var nrm := PackedVector3Array(); nrm.resize(verts.size()); nrm.fill(Vector3.UP); arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
