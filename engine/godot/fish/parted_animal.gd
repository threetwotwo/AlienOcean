## Parted animal 0.1.0: what every animal with parts on joints shares (coelacanth, nautilus): it loads the detail levels, reads joints and hulls from the finest file and
## puts one pose on skin and hulls, so what you see is what you touch. An animal of its own extends this, fills _turn and _tip (a turn per part, axis times angle) and calls put_on().
## Files: creatures/cave/cave_life.py. Skin: fish/parted.gdshader.
class_name PartedAnimal
extends AnimatableBody3D

const FILES := ["body.glb", "body_LOD1.glb", "body_LOD2.glb"]
var skin: ShaderMaterial
var joints: Dictionary = {}          # part number -> {name, root, out, back, twist}
var _hulls: Array = []               # [CollisionShape3D, part number, u where it rides the body]
var _turn := PackedVector3Array()
var _tip := PackedVector3Array()
var _len := 1.0
var _sway := Vector2.ZERO            # m the tail's end is bent to the side now, and a quarter beat ago

static func files_in(dir: String) -> bool: return ResourceLoader.exists(dir + FILES[0])

func wear(dir: String, lod_m: Array) -> bool:
	SeaFloorMap.mark_mover(self)      # it moves: no roof over the reef and none over itself (RockShade), no stale print on the floor map
	_turn.resize(16); _tip.resize(16)
	if not files_in(dir): return false
	skin = ShaderMaterial.new(); skin.shader = preload("res://fish/parted.gdshader")
	skin.set_shader_parameter("cl_own_fill", 1.0); skin.set_shader_parameter("cl_veil_bounce", 1.0); skin.set_shader_parameter("cl_shadow", 0.6)
	for i in FILES.size():
		var scene: Node = (load(dir + FILES[i]) as PackedScene).instantiate()
		var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mi := MeshInstance3D.new(); mi.name = "skin%d" % i; mi.mesh = src.mesh; mi.material_override = skin; mi.extra_cull_margin = 0.25
		if i > 0: mi.visibility_range_begin = lod_m[i - 1]
		if i < FILES.size() - 1: mi.visibility_range_end = lod_m[i]
		add_child(mi)
		if i == 0:
			var m := src.mesh.surface_get_material(0) as BaseMaterial3D; skin.set_shader_parameter("albedo_tex", m.albedo_texture); skin.set_shader_parameter("normal_tex", m.normal_texture)
			_read(src.get_meta("extras").alien_ocean)
		scene.free()
	return true

func _read(x: Dictionary) -> void:
	_len = x.length_m; skin.set_shader_parameter("len_m", _len); var roots := PackedVector3Array(); roots.resize(16)
	for k in x.joints:
		var j: Dictionary = x.joints[k]; var o := _v(j.out); var b := _v(j.back); var up := Vector3.BACK.cross(o)      # the way the fin's end moves when it swings
		joints[int(k)] = {"name": String(j.name), "root": _v(j.root), "out": o, "back": b, "twist": -signf(up.dot(o.cross(b)))}
		roots[int(k)] = _v(j.root)
	skin.set_shader_parameter("part_root", roots)
	for h in x.hulls:
		var pts := PackedVector3Array(); var mid := 0.0
		for p in h.points: pts.append(_v(p)); mid += p[2] / h.points.size()
		var sh := ConvexPolygonShape3D.new(); sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; add_child(cs)
		_hulls.append([cs, int(h.part), (joints[int(h.part)].root.z if int(h.part) > 0 else mid) / _len + 0.5])

static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

## How far the body is bent sideways at u (m): fish/parted.gdshader bent(), line for line
func bent(u: float) -> float: var s := clampf((u - 0.42) / 0.58, 0.0, 1.0); return s * s * lerpf(_sway.y, _sway.x, s)

## The present _turn, _tip and _sway, to the skin and to the hulls.
func put_on() -> void:
	skin.set_shader_parameter("part_turn", _turn); skin.set_shader_parameter("part_tip", _tip); skin.set_shader_parameter("sway", _sway.x); skin.set_shader_parameter("sway_lag", _sway.y)
	for h in _hulls:
		var id: int = h[1]; var b := Basis.IDENTITY; var r := Vector3.ZERO
		if id > 0: var w := _turn[id].lerp(_tip[id], 0.5); r = joints[id].root; b = Basis(w.normalized(), w.length()) if w.length() > 1e-5 else b
		h[0].transform = Transform3D(b, r - b * r + Vector3(bent(h[2]), 0, 0))

## The turn that points an eye at `look` (its own frame), as far as the eye can turn (rad).
static func eye_turn(j: Dictionary, look: Vector3, most: float) -> Vector3:
	var ax := (j.out as Vector3).cross(look); return ax.normalized() * minf((j.out as Vector3).angle_to(look), most) if ax.length() > 1e-4 else Vector3.ZERO
