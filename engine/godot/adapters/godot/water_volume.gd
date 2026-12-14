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
		RenderingServer.global_shader_parameter_set("water_box%d_light" % slot, Vector4(amb.x, amb.y, amb.z, 0.0) * ambient_k)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.cull_mask = 0   # ambient only: the probe draws nothing into its cubemap (the glass and lights reflect by their own paths)
	add_child(probe)
	volume_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(volume_mesh)

## The lit shaders' enclosed-water slots (look/water_physics.gdshaderinc water_box0/1): lamps over this water reach a point
## inside it through its surface (dimmed by Kd, with the light net). Three slots; a fourth volume draws but lamps ignore it.
static var _slots_used := 0
var slot := -1
func _register_box() -> void:
	WorldRoot.declare_globals()   # the slots are water globals: declared before the first shader reads them (idempotent)
	if _slots_used >= 3: push_warning("WaterVolume: only three enclosed waters light their contents; %s is drawn only" % name); return
	slot = _slots_used; _slots_used += 1
	var h := size * 0.5
	var lo := global_position - h; var hi := global_position + h   # axis-aligned: the slots ignore rotation
	RenderingServer.global_shader_parameter_set("water_box%d_min" % slot, Vector4(lo.x, lo.y, lo.z, 1.0))
	RenderingServer.global_shader_parameter_set("water_box%d_max" % slot, Vector4(hi.x, hi.y, hi.z, level))

func _exit_tree() -> void:
	if slot >= 0:
		RenderingServer.global_shader_parameter_set("water_box%d_min" % slot, Vector4.ZERO)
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
	if probe != null:
		probe.ambient_color_energy = _amb_nits * WorldRoot.live_exposure
