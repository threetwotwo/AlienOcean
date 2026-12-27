## Drawn skin 0.1.0 (ecosystem thread, 27 Dec 2026; the ray is QxF5's, tools/shell_in_place.gd): the skin one SEES of trees and stones, where the one that stops bodies lies up to some centimetres off.
## Eggs, a sitting fish's belly and a walker's feet belong on the seen one. Its rays are slow, so the places are found once by a tool (tools/blockout/home_place.gd), and what must follow the skin in the game reads a Relief: heights over a small flat patch, a few hundred numbers.
extends RefCounted

const MAP := 8192                         # a coarse copy that only the shade map sees
var _of := {}
## Keeps what is drawn within `reach` m of `c` below `top`.
func _init(top: Node, c: Vector3, reach: float) -> void:
	for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_parent() is Skeleton3D or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or mi.layers == MAP or absf(mi.global_basis.determinant()) < 1e-9 or _alive(mi): continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		if box.grow(reach).has_point(c): _of[mi] = [box.grow(0.001), null, mi.global_transform, mi.global_transform.affine_inverse()]

## What moves by itself, an anemone or a fish, is no ground.
func _alive(n: Node) -> bool:
	while n != null:
		if n is SoftLife or n is FishSchool or n is ShellAnimal: return true
		n = n.get_parent()
	return false

func hit(a: Vector3, b: Vector3) -> Dictionary:
	var best := {}; var far := INF; var line := AABB(a, Vector3.ZERO).expand(b)
	for mi in _of:
		var m: Array = _of[mi]
		if not (m[0] as AABB).intersects(line): continue
		if m[1] == null: m[1] = mi.mesh.generate_triangle_mesh()
		if m[1] == null: continue
		var h: Dictionary = (m[1] as TriangleMesh).intersect_segment(m[3] * a, m[3] * b)
		if h.is_empty(): continue
		var at: Vector3 = m[2] * (h.position as Vector3)
		if at.distance_to(a) < far:
			far = at.distance_to(a); var n: Vector3 = (m[3].basis.transposed() * (h.normal as Vector3)).normalized(); best = {"position": at, "normal": n if n.dot(a - b) > 0.0 else -n, "of": mi}
	return best

## The same skin as a body of its own on `layer`, for a search that needs many thousand rays or a ball that must fit (a tool only: it costs as much memory as the skin). Only what is drawn when she is near.
func solid(parent: Node, layer: int) -> int:
	var n := 0
	for mi: MeshInstance3D in _of:
		if mi.visibility_range_begin > 0.0: continue
		var f := mi.mesh.get_faces(); if f.is_empty(): continue
		for i in f.size(): f[i] = mi.global_transform * f[i]
		var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(f); var cs := CollisionShape3D.new(); cs.shape = sh; var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; b.name = "Drawn_" + String(mi.name); b.add_child(cs); parent.add_child(b); n += f.size() / 3
	return n

## Heights over the flat patch round p that faces up: `half` m to each side along u and across it, a height every `step` m; looked for `deep` m over and under.
func relief(p: Vector3, up: Vector3, u: Vector3, half: Vector2, step := 0.0125, deep := 0.12) -> Dictionary:
	u = (u - up * u.dot(up)).normalized(); var w := up.cross(u); var nu := int(half.x / step) * 2 + 1; var nw := int(half.y / step) * 2 + 1; var hs := []; var miss := 0
	for j in nw:
		for i in nu:
			var q := p + u * (i - nu / 2) * step + w * (j - nw / 2) * step; var h := hit(q + up * deep, q - up * deep); hs.append(null if h.is_empty() else snappedf((h.position - p).dot(up), 0.0005)); miss += int(h.is_empty())
	for k in hs.size():                         # a gap takes what lies nearest to it
		if hs[k] != null: continue
		var best := INF; var v := 0.0
		for l in hs.size():
			if hs[l] is float: var d := Vector2(k % nu - l % nu, k / nu - l / nu).length_squared(); if d < best: best = d; v = hs[l]
		hs[k] = [v]
	return {"p": _a(p), "up": _a(up), "u": _a(u), "step": step, "nu": nu, "h": hs.map(func(x): return x[0] if x is Array else x), "gaps": miss}
static func _a(v: Vector3) -> Array: return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]

class Relief:
	extends RefCounted
	var p: Vector3; var up: Vector3; var u: Vector3; var w: Vector3; var step := 0.0125; var nu := 1; var nw := 1; var h := PackedFloat32Array()
	func _init(d: Dictionary) -> void: p = Vector3(d.p[0], d.p[1], d.p[2]); up = Vector3(d.up[0], d.up[1], d.up[2]).normalized(); u = Vector3(d.u[0], d.u[1], d.u[2]).normalized(); w = up.cross(u); step = d.step; nu = int(d.nu); h = PackedFloat32Array(d.h); nw = h.size() / nu
	func high(a: float, b: float) -> float:
		var x := clampf(a / step + nu / 2, 0.0, nu - 1.001); var y := clampf(b / step + nw / 2, 0.0, nw - 1.001); var i := int(x); var j := int(y); x -= i; y -= j
		return lerpf(lerpf(h[j * nu + i], h[j * nu + i + 1], x), lerpf(h[(j + 1) * nu + i], h[(j + 1) * nu + i + 1], x), y)
	func holds(q: Vector3) -> bool: var d := q - p; return absf(d.dot(u)) < step * (nu / 2) and absf(d.dot(w)) < step * (nw / 2)
	## The skin under q: the point {p} and which way it faces there {n}, over a foot of `wide` m.
	func at(q: Vector3, wide := 0.01) -> Dictionary:
		var d := q - p; var a := d.dot(u); var b := d.dot(w); var n := (up - u * (high(a + wide, b) - high(a - wide, b)) / (2.0 * wide) - w * (high(a, b + wide) - high(a, b - wide)) / (2.0 * wide)).normalized()
		return {"p": p + u * a + w * b + up * high(a, b), "n": n}
