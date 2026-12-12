## GlassPane, Godot adapter 0.1.0 (sandbox thread, 11 Dec 2026): a flat pane of glass or acrylic: a box mesh drawn by
## look/glass_pane.gdshader (reflection + body colour by path length) and a box collider (collision before use, R11).
## Kinds carry measured-style values; numbers are estimates until the aquarium's AQ6 photo check measures them:
##   acrylic (cast PMMA, public aquarium windows): n 1.49, near-clear across the visible band
##   float (soda-lime float glass, ~0.1 % Fe2O3): n 1.52, ferrous iron absorbs red -> the green edge
## Reusable: tank windows, Haven windows, the sub viewport, a dive mask. No project names inside.
class_name GlassPane
extends StaticBody3D

const KINDS := {
	"acrylic": {"n": 1.49, "absorb": Vector3(0.10, 0.06, 0.08), "body": Vector3(0.85, 0.9, 0.9)},
	"float":   {"n": 1.52, "absorb": Vector3(4.5, 1.2, 3.0), "body": Vector3(0.45, 0.72, 0.55)},
}

var size := Vector3(1, 1, 0.02)
var kind := "acrylic"
var mesh_instance: MeshInstance3D

func _init(pane_size: Vector3 = Vector3(1, 1, 0.02), pane_kind := "acrylic") -> void:
	size = pane_size; kind = pane_kind; name = "GlassPane"

func _ready() -> void:
	var k: Dictionary = KINDS.get(kind, KINDS.acrylic)
	mesh_instance = MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; mesh_instance.mesh = bm
	var mat := ShaderMaterial.new(); mat.shader = preload("res://look/glass_pane.gdshader")
	mat.set_shader_parameter("half_size", size * 0.5)
	mat.set_shader_parameter("absorb", k.absorb)
	mat.set_shader_parameter("n_glass", k.n)
	mat.set_shader_parameter("body_colour", k.body)
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; add_child(cs)

func index_of_refraction() -> float: return float(KINDS.get(kind, KINDS.acrylic).n)
func absorption() -> Vector3: return KINDS.get(kind, KINDS.acrylic).absorb
