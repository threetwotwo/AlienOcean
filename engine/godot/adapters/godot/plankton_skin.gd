## Plankton at the skin 1.0.0 (29 Dec 2026): points on a swimmer's own mesh that shine where the water shears at them (look/plankton_skin.gdshader), so its outline is told by its fins, edges and tail.
## A modifier as Atlas's hologram is (adapters/godot/atlas_light.gd sample(), Gary: "Reuse the modifier that atlas uses for fish hologram ? Modify for shear points"): any MeshInstance3D takes it.
##   var s := PlanktonSkin.put(mesh_instance, plankton, points)     s.bend = Callable() -> phase, with the numbers of fish/giant_lift.gdshaderinc in `law`, for a body bent on the GPU
## It hangs on the mesh, moves with it, and is asleep whenever the plankton is.
class_name PlanktonSkin
extends MeshInstance3D
const AtlasLight := preload("res://adapters/godot/atlas_light.gd")
var sea: Plankton; var m := ShaderMaterial.new(); var bend := Callable(); var _was := Transform3D(); var _ph := 0.0; var _new := true
static var _kept := {}      # mesh -> its points: a school shares them

static func put(on: MeshInstance3D, plankton: Plankton, points: int, law := {}, phase := Callable()) -> PlanktonSkin:
	var s := PlanktonSkin.new(); s.sea = plankton; s.bend = phase; s.mesh = points_of(on.mesh, points); s.m.set_shader_parameter("bends", phase.is_valid())
	for k in law: s.m.set_shader_parameter(k, law[k])
	on.add_child(s); return s

func _init() -> void:
	name = "PlanktonSkin"; m.shader = load("res://look/plankton_skin.gdshader"); m.render_priority = 3; material_override = m; cast_shadow = SHADOW_CASTING_SETTING_OFF; gi_mode = GI_MODE_DISABLED; layers = Plankton.LAYER; extra_cull_margin = 3.0; visible = false; process_priority = 60

static func points_of(from: Mesh, points: int) -> Mesh:
	if _kept.has(from): return _kept[from]
	var parts := []; for i in from.get_surface_count(): var a := from.surface_get_arrays(i); a[Mesh.ARRAY_TEX_UV2] = edges(a); parts.append(a)
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, AtlasLight.sample(parts, points, 1).arrays); _kept[from] = am; return am

## how sharply the skin turns at each corner of the mesh: 0 flat .. 1 a fin's edge or tip
static func edges(a: Array) -> PackedVector2Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var sum := {}; var n := {}; var o := PackedVector2Array(); o.resize(v.size())
	for i in range(0, ix.size(), 3):
		var c := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]); if c.length() < 1e-12: continue
		c = c.normalized()
		for j in 3: var k := Vector3i((v[ix[i + j]] * 2000.0).round()); sum[k] = sum.get(k, Vector3.ZERO) + c; n[k] = n.get(k, 0) + 1
	for i in v.size(): var k := Vector3i((v[i] * 2000.0).round()); if n.has(k): o[i].x = smoothstep(0.03, 0.4, 1.0 - (sum[k] as Vector3).length() / float(n[k]))
	return o

func _process(dt: float) -> void:
	visible = sea != null and is_instance_valid(sea) and sea.awake > 0.0 and sea.fx != null and sea.fx.active
	var x := get_parent_node_3d().global_transform; var ph: float = bend.call() if bend.is_valid() else 0.0
	if _new: _was = x; _ph = ph; _new = false
	if visible and dt > 0.0:
		m.set_shader_parameter("was", Projection(_was)); m.set_shader_parameter("phase", ph); m.set_shader_parameter("phase_was", ph + wrapf(_ph - ph, -TAU, TAU)); m.set_shader_parameter("step_s", dt)
		m.set_shader_parameter("water", sea.water_tex); m.set_shader_parameter("sea_y", sea.water_y); m.set_shader_parameter("box_mid", sea.middle); m.set_shader_parameter("box", Vector3(Plankton.WATER) * Plankton.CELL); m.set_shader_parameter("level", sea.see_ * sea.skin_gain)
	_was = x; _ph = ph
