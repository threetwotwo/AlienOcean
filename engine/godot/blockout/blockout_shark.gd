## Blockout shark 0.1.0 (stories thread, 25 Dec 2026): the key picture's tawny nurse shark as a living body, for the sharks of blockout_heap.gd: bent bone by bone along the way its nose came, lying soft
## on what is under it, breathing through its cheeks, with eyes that open and a yawn. Mesh: tools/blockout/nurse_shark.py + nurse_shark_bake.gd (1 m long, 14 bones, shapes lid, breath, yawn).
extends "res://blockout/blockout_shark_skin.gd"

const MID := [0.007, 0.0313, 0.035, 0.0339, 0.0309, 0.028, 0.0248, 0.0223, 0.0212, 0.0187, 0.0148, 0.0104, 0.008]      # how high its middle line is over its belly, x its length, nose to tail (nurse.py's _z)
var mi: MeshInstance3D; var lid := 0.0; var yawn := 0.0; var _br := 0.0; var _rate := 0.36

func bone_count() -> int: return BONES
func mid(u: float) -> float: var k := u * (MID.size() - 1); var i := mini(int(k), MID.size() - 2); return lerpf(MID[i], MID[i + 1], k - i)
func _dress(look: Dictionary) -> void:
	mi = MeshInstance3D.new(); mi.mesh = _painted(load(owner_.body), look) if look.has("belly") else load(owner_.body); bones.scale = Vector3.ONE * a.length; bones.add_child(mi); mi.skin = bones.create_skin_from_rest_transforms(); mi.skeleton = NodePath("..")
	var mat := ShaderMaterial.new(); mat.shader = preload("res://look/seabed_surface.gdshader"); mat.set_shader_parameter("roughness_base", 0.7); mat.set_shader_parameter("hide_k", 1.0); mat.set_shader_parameter("tier_tint", Vector3.ONE if look.has("belly") else _tint(look) * float(look.get("shade", 1.0))); ProgramFit.fit(mat); mi.material_override = mat; mi.custom_aabb = AABB(Vector3(-1.3, -1.3, -1.3), Vector3(2.6, 2.6, 2.6))
	_br = randf() * TAU; lid = 0.0 if owner_.heap.in_bed(a) else 1.0

func _tint(look: Dictionary) -> Vector3: var q: Array = look.get("tint", [1, 1, 1]); return Vector3(q[0], q[1], q[2])
## "shade" lights up a shark whole: at 1.3 to 1.5 a dark back reads in a cave, and the pale belly comes out as white as paper (.84) and shines there like a lamp (28 Dec). With "belly" the back alone takes it, and
## the belly is the paint's own times this (a tawny shark's is cream tan, about .35).
func _painted(from: ArrayMesh, look: Dictionary) -> ArrayMesh:
	var arr := from.surface_get_arrays(0); var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]; var tint := _tint(look); var back := float(look.get("shade", 1.0)); var low := float(look.belly)
	for i in c.size(): var k := lerpf(back, low, smoothstep(0.15, 0.45, c[i].g)); c[i] = Color(c[i].r * tint.x * k, c[i].g * tint.y * k, c[i].b * tint.z * k, c[i].a)
	arr[Mesh.ARRAY_COLOR] = c; var m := ArrayMesh.new(); m.blend_shape_mode = from.blend_shape_mode
	for k in from.get_blend_shape_count(): m.add_blend_shape(from.get_blend_shape_name(k))
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, from.surface_get_blend_shape_arrays(0), {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); return m

func draw(dt: float, eye: Vector3) -> void:
	super.draw(dt, eye)
	if not visible: return
	var H = owner_.heap; var asleep: bool = a.state == H.SLEEP
	var open: float = 1.0 if not asleep else 0.35 * smoothstep(0.1, 0.9, a.glare) + 0.25 * a.twitch      # the sun shines through its lids: they flutter before it wakes
	if asleep and a.glare > 0.1: open += 0.12 * maxf(0.0, sin(_ph * 0.0 + H.t * 3.1)) * a.glare
	if a.state == H.SETTLE: open = 1.0 - smoothstep(2.0, 6.0, a.t) * 0.7
	lid = lerpf(lid, open, 1.0 - exp(-(1.6 if open > lid else 0.7) * dt)); var gape: float = H.yawning(a); yawn = lerpf(yawn, gape, 1.0 - exp(-7.0 * dt))
	_rate = lerpf(_rate, 0.30 if asleep and a.glare < 0.1 else 0.55 if a.state != H.FLEE else 1.1, 1.0 - exp(-0.8 * dt)); _br += TAU * _rate * dt
	var puff := pow(0.5 + 0.5 * sin(_br), 1.4)
	mi.set_blend_shape_value(0, lid); mi.set_blend_shape_value(1, 0.75 * puff + 0.4 * yawn); mi.set_blend_shape_value(2, 0.62 * yawn + 0.05 * puff)
