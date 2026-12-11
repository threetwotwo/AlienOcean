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
var clarity := 0.5                    # x the lagoon's scattering (filtered aquarium water is clearer)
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
	volume_mesh.material_override = material
	volume_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(volume_mesh)

## WaterQuery shape (core/README.md): the still surface (an enclosed water has no waves or tide of its own yet).
func water_y(_x: float, _z: float, _t: float = 0.0) -> float: return level
func current(_p: Vector3, _t: float = 0.0) -> Vector3: return Vector3.ZERO

func contains(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	var h := size * 0.5
	return absf(q.x) <= h.x and absf(q.z) <= h.z and q.y >= -h.y and p.y <= level
