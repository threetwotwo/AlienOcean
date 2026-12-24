## WaterVolume, Godot adapter 0.1.0 (sandbox thread, 11 Dec 2026): an enclosed body of water (an aquarium tank, a pool,
## a moon pool, a flooded room): a box with a still surface. Gives the WaterQuery shape for what lives in it
## (level, water_y(x, z, t), current(p, t): core/README.md) and draws the water between the eye and the scene with the
## same water model as the lagoon (look/water_volume.gdshader). Windows are faces of the box marked as glass; the
## matching GlassPane draws the pane's reflection and edges. Placement and walls belong to whoever composes the scene.
## Faces: "+x" "-x" "+y" "-y" "+z" "-z" in the node's own axes.
class_name WaterVolume
extends Node3D

const FACE_BITS := {"+x": 1, "-x": 2, "+y": 4, "-y": 8, "+z": 16, "-z": 32}

var size := Vector3(2, 1, 1)          # inside dimensions of the water's box (m); the surface is `fill` of the height
var fill := 1.0                       # share of the box height that is water (1 = brim full)
var windows: Array = []               # face names that are glass (the eye looks in through them)
var window_kind := "acrylic"          # GlassPane.KINDS key: its n and absorption feed the refraction and tint
var window_thick := 0.15              # m
var top_light := Vector3(400, 400, 380)   # radiance of the light over the water just under the surface (nits, linear)
var tube := Vector4.ZERO              # walk-through tunnel along local z: (x, y of the axis, outer radius, 1 = on), local metres; air inside
var ripple := 0.06                    # slope of the surface ripples (mirror break-up from below); 0 = a still mirror
var clarity := 0.5                    # x the lagoon's scattering (filtered aquarium water is clearer)
var ambient_k := 1.0                  # x the scattered light as ambient (1 = the single-scatter estimate as is)
var _amb_nits := 0.0                  # the scattered light's peak band, nits; x water_exposure each frame -> probe energy
var probe: ReflectionProbe
var level := 0.0                      # world y of the still surface (set in _ready)
var volume_mesh: MeshInstance3D
var material: ShaderMaterial
## Port view (18 Dec, look/port_view.gdshaderinc): what lies in this water is drawn where the light bent at the window shows it
## (the per-vertex apparent position in every lit shader), and the water shader keeps no screen-space refraction search or
## surface-mirror lookups (they broke into sheets, doubled edges and mirrored blobs). AO_PORT_GEOM=0 = the old screen path.
static var PORT_GEOM := OS.get_environment("AO_PORT_GEOM") != "0"
## Window light (18 Dec): a lit tank seen from a dark room IS the room's light: the window is a large emitter whose luminance is
## the water's own scattered light along a view through the tank. Godot has no area light, so the window is stood in for by a
## grid of spot lights just behind the pane, facing out, each carrying its share of L x A (a Lambertian rectangle of luminance
## L and area A gives E ~ L A cos / d^2 at distance, the same as a point of intensity L A). Labelled stand-in for an area light.
## window_light_k: 0 = off (the old room), 1 = the physical estimate. window_rect: the pane rectangle on the +z face, world
## (x0, y0, x1, y1), set by whoever places the pane.
var window_light_k := 0.0
var window_light_mask := 0xFFFFF        # render layers the window light reaches (the composer puts the room on its own layer)
var window_rect := Vector4.ZERO
## Window light net (18 Dec, AQ16): the light leaving a lit tank carries the net its rippled surface focuses (visitors and the floor
## in front of a show tank shimmer). window_light_net = the net's contrast on that light (0 = a plain wash); each spot projects one
## shared cellular net (Godot spot projector), drifting slowly (each spot rolls on its own slow cycle). window_light_step = spot
## spacing (m): 3 m drew separate pools on the floor in front of a 12 m pane, a real window is one continuous wash.
var window_light_net := 0.0
var window_light_step := 3.0
var _wl: Array = []
var _wl_t := 0.0

func _ready() -> void:
	name = "WaterVolume" if name == "" else name
	level = global_position.y - size.y * 0.5 + size.y * fill
	volume_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; volume_mesh.mesh = bm
	material = ShaderMaterial.new(); material.shader = preload("res://look/water_volume.gdshader")
	material.set_shader_parameter("half_size", size * 0.5)
	material.set_shader_parameter("level_local", -size.y * 0.5 + size.y * fill)
	var bits := 0
	for w in windows: bits |= int(FACE_BITS.get(w, 0))
	material.set_shader_parameter("glass_faces", bits)
	var k: Dictionary = GlassPane.KINDS.get(window_kind, GlassPane.KINDS.acrylic)
	material.set_shader_parameter("glass_n", k.n)
	material.set_shader_parameter("glass_absorb", k.absorb)
	material.set_shader_parameter("glass_thick", window_thick)
	material.set_shader_parameter("top_light", top_light)
	material.set_shader_parameter("clarity", clarity)
	material.set_shader_parameter("tube", tube)
	material.set_shader_parameter("ripple", ripple)
	material.set_shader_parameter("port_geom", PORT_GEOM)
	volume_mesh.material_override = material
	_register_box()
	# the water's own light as the ambient for everything inside it, on a reflection probe the size of the box (Godot's
	# local ambient): the radiance the water scatters toward a point over the tank's mean chord, the same single-scatter
	# term the water shader draws (top light x b/c x (1 - exp(-c Lm)) x 0.25), with Lm = 4V/S. Without it a fish in a lit
	# tank at night took the night sky's ambient and read black. Round 2-5 used the infinite-water radiance (top light x
	# b/c), ~10x too much for a 6-9 m tank: rocks read flat and pale (11 Dec critique).
	var wo := WaterOptics.optics(WaterOptics.LOOK_SET.cdom, WaterOptics.LOOK_SET.scat_k)
	var a: Vector3 = wo.a; var b: Vector3 = wo.b * clarity; var c := a + b
	var lm := 4.0 * size.x * size.y * size.z / (2.0 * (size.x * size.y + size.y * size.z + size.x * size.z))
	var amb := Vector3.ZERO
	for i in 3: amb[i] = top_light[i] * b[i] / c[i] * (1.0 - exp(-c[i] * lm)) * 0.25
	probe = ReflectionProbe.new(); probe.name = "WaterLight"
	probe.size = size; probe.interior = true; probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	var m := maxf(amb.x, maxf(amb.y, amb.z))
	probe.ambient_color = Color(amb.x / m, amb.y / m, amb.z / m) if m > 0.0 else Color.BLACK
	_amb_nits = m * ambient_k
	probe.ambient_color_energy = _amb_nits * WorldRoot.live_exposure
	if slot >= 0:   # the same light for what mirrors the water (look/water_physics.gdshaderinc w_box_radiance)
		# w = the light just under the surface over the ambient (the lit surface a mirror sees looking up: w_box_radiance)
		var ak := maxf(amb.y * ambient_k, 1e-6)
		RenderingServer.global_shader_parameter_set("water_box%d_light" % slot, Vector4(amb.x * ambient_k, amb.y * ambient_k, amb.z * ambient_k, top_light.y / ak))
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.cull_mask = 0   # ambient only: the probe draws nothing into its cubemap (the glass and lights reflect by their own paths)
	add_child(probe)
	if window_light_k > 0.0 and "+z" in windows and window_rect.z > window_rect.x: _window_lights(a, b, c)
	volume_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(volume_mesh)

func _window_lights(a: Vector3, b: Vector3, c: Vector3) -> void:
	# the window's luminance: the single-scatter glow of a horizontal view through the tank at mid water depth (the same term the
	# water shader draws: top light x exp(-Kd z) x b/c x (1 - exp(-c D)) x 0.25), x the two pane interfaces' transmission (~0.92)
	var wo := WaterOptics.optics(WaterOptics.LOOK_SET.cdom, WaterOptics.LOOK_SET.scat_k)
	var kd: Vector3 = (wo.a + wo.bb * clarity) / 0.8   # diffuse attenuation ~ (a + bb) / mu_d, mu_d ~0.8 (as WorldRoot's water_kd)
	var zmid := level - 0.5 * (window_rect.y + window_rect.w)   # the window centre's depth
	var Lw := Vector3.ZERO
	for i in 3: Lw[i] = top_light[i] * exp(-kd[i] * maxf(zmid, 0.0)) * b[i] / c[i] * (1.0 - exp(-c[i] * size.z)) * 0.25 * 0.92
	var area := (window_rect.z - window_rect.x) * (window_rect.w - window_rect.y)
	var peak := maxf(Lw.x, maxf(Lw.y, Lw.z))
	if peak <= 0.0: return
	var nx := maxi(int(round((window_rect.z - window_rect.x) / window_light_step)), 1); var ny := maxi(int(round((window_rect.w - window_rect.y) / window_light_step)), 1)
	var net_tex: Texture2D = null; var net_gain := 1.0
	if window_light_net > 0.0:
		var nt := _window_net(window_light_net); net_tex = nt[0]; net_gain = nt[1]
	# just outside the pane's outer face, in the room: inside the water box the shared shaders took them for tank lamps and lit
	# the fish blue from behind (round 1); out here the cone faces the room only
	var zf := global_position.z + size.z * 0.5 + window_thick + 0.05
	for ix in nx:
		for iy in ny:
			var sp := SpotLight3D.new(); sp.name = "WindowLight"
			sp.position = Vector3(lerpf(window_rect.x, window_rect.z, (ix + 0.5) / nx), lerpf(window_rect.y, window_rect.w, (iy + 0.5) / ny), zf) - global_position
			sp.rotation_degrees = Vector3(0, 180, 0)   # facing +z, out of the window into the room
			sp.spot_angle = 85.0; sp.spot_angle_attenuation = 1.0; sp.spot_range = 25.0; sp.shadow_enabled = false
			# diffuse only: a point's specular is a disc on a glossy floor (4 bright discs in round 1), where the window's real
			# reflection is one soft streak; the stand-in gives the light, not the reflection
			sp.light_specular = 0.0
			sp.light_cull_mask = window_light_mask   # the room only: the light leaves the tank, it never lights what is in it
			sp.light_color = Color(Lw.x / peak, Lw.y / peak, Lw.z / peak)
			# Godot spot lumens act as an omni's (I = lm / 4 pi): I = L A / N  ->  lm = 4 pi L A / N, art-scaled by window_light_k
			sp.light_intensity_lumens = 4.0 * PI * peak * area / float(nx * ny) * window_light_k * net_gain   # net_gain: the net's mean is 1
			if net_tex != null:
				sp.light_projector = net_tex
				_wl.append([sp, sp.rotation, float(ix * 7 + iy * 3)])
			add_child(sp)

## The surface's light net as a projector: a cellular pattern whose bright ridges are the cell borders (FastNoiseLite cellular,
## distance2 - distance), mixed with a flat share (1 - k). Returns [texture, gain]: the texture peaks at 1, gain lifts its mean to 1
## so the net moves light around without changing the room's total.
func _window_net(k: float) -> Array:
	var fn := FastNoiseLite.new(); fn.noise_type = FastNoiseLite.TYPE_CELLULAR; fn.seed = 7
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB; fn.frequency = 0.06
	var n := 256; var img := fn.get_image(n, n, false, false, true)
	var vals := PackedFloat32Array(); vals.resize(n * n); var sum := 0.0; var hi := 0.0
	for y in n:
		for x in n:
			var ridge := pow(clampf(1.0 - img.get_pixel(x, y).r, 0.0, 1.0), 6.0)   # thin bright lines on the borders
			var v := (1.0 - k) + k * 3.0 * ridge
			vals[y * n + x] = v; sum += v; hi = maxf(hi, v)
	var out := Image.create(n, n, false, Image.FORMAT_L8)
	for y in n:
		for x in n: var g := vals[y * n + x] / hi; out.set_pixel(x, y, Color(g, g, g))
	return [ImageTexture.create_from_image(out), hi / (sum / float(n * n))]

## The lit shaders' enclosed-water slots (look/water_physics.gdshaderinc water_box0/1): lamps over this water reach a point
## inside it through its surface (dimmed by Kd, with the light net). Three slots; a fourth volume draws but lamps ignore it.
static var _slots_used := 0
## The lit shaders carry the enclosed-water code only once a tank exists (look/water_box.gdshaderinc: the lagoon compiled
## it for nothing). Setting the include's text recompiles every shader that includes it. Kept in a static so the switched
## include stays the cached one; never switched back (a level with no tank just reads empty slots, as before).
static var _box_inc: ShaderInclude
static func enable_boxes() -> void:
	if _box_inc: return
	WorldRoot.declare_globals()   # the switched code reads the water_box* globals
	_box_inc = load("res://look/water_box.gdshaderinc")
	_box_inc.code = "#define AO_WATER_BOX\n"
var slot := -1
static var ports := {}      # the slots with a window that bends what is behind it (WorldRoot: the sun once a pixel is off then)
func _register_box() -> void:
	WorldRoot.declare_globals()   # the slots are water globals: declared before the first shader reads them (idempotent)
	if _slots_used >= 3: push_warning("WaterVolume: only three enclosed waters light their contents; %s is drawn only" % name); return
	slot = _slots_used; _slots_used += 1
	enable_boxes()
	var h := size * 0.5
	var lo := global_position - h; var hi := global_position + h   # axis-aligned: the slots ignore rotation
	RenderingServer.global_shader_parameter_set("water_box%d_min" % slot, Vector4(lo.x, lo.y, lo.z, 1.0))
	RenderingServer.global_shader_parameter_set("water_box%d_max" % slot, Vector4(hi.x, hi.y, hi.z, level))
	# the window (the +z face) for the lit shaders' port view: pane thickness, pane index, on
	var kk: Dictionary = GlassPane.KINDS.get(window_kind, GlassPane.KINDS.acrylic)
	var port_on := PORT_GEOM and "+z" in windows
	RenderingServer.global_shader_parameter_set("water_box%d_port" % slot, Vector4(window_thick, float(kk.n), 1.0 if port_on else 0.0, 0.0))
	if port_on: ports[slot] = true

func _exit_tree() -> void:
	if slot >= 0:
		RenderingServer.global_shader_parameter_set("water_box%d_min" % slot, Vector4.ZERO)
		RenderingServer.global_shader_parameter_set("water_box%d_port" % slot, Vector4.ZERO)
		ports.erase(slot)
		_slots_used = maxi(_slots_used - 1, 0); slot = -1

## WaterQuery shape (core/README.md): the still surface (an enclosed water has no waves or tide of its own yet).
func water_y(_x: float, _z: float, _t: float = 0.0) -> float: return level
func current(_p: Vector3, _t: float = 0.0) -> Vector3: return Vector3.ZERO

func contains(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	var h := size * 0.5
	if tube.w > 0.5 and Vector2(q.x - tube.x, q.y - tube.y).length() < tube.z: return false   # the tunnel is air
	return absf(q.x) <= h.x and absf(q.z) <= h.z and q.y >= -h.y and p.y <= level


# the ambient is light in nits like every other water term: Godot takes probe ambient in buffer units, so it goes through the
# same nits -> buffer factor as the water shader (water_exposure, set by WorldRoot.apply when the exposure moves).
# Round 4 fed nits straight in (energy ~45) and every rock inside the tank blew out white.
func _process(_dt: float) -> void:
	if not _wl.is_empty():     # the net drifts: each spot rolls and tips on its own slow cycle (s)
		_wl_t += _dt; var t := _wl_t     # the frame clock (as the shaders' TIME), so fixed-fps shots repeat
		for w in _wl:
			var r0: Vector3 = w[1]; var ph: float = w[2]
			(w[0] as SpotLight3D).rotation = r0 + Vector3(0.012 * sin(0.21 * t + ph), 0.0, 0.08 * sin(0.13 * t + 1.7 * ph))
	if probe != null:
		probe.ambient_color_energy = _amb_nits * WorldRoot.live_exposure
