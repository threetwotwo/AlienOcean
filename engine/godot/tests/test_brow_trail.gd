## Her brows follow her eyes, a beat behind (29 Dec 2026, Gary: "Brows: should slightly trail behind where the pupils are going?"). core/m04_body/brow_trail.gd, shapes from tools/girl_light/suit_fine/brows.py.
##   W1 they trail: her eyes jump 24 degrees up, the brows have a tenth of their way after 40 ms or later, half between 80 and 200, nine tenths before 450; then, while she goes on looking up, they sink back to 60 to 75 of 100 of the most (3 s later); back down slower than up
##   W2 how far at the most: up 4 to 5.5 mm, down 1.8 to 2.8, aside both 1.6 to 2.6 to that side with the near brow the higher one by 1.2 to 2.4
##   W5 into a top corner the leading brow goes 2.5 to 5 mm higher than the other, and is half way 15 to 60 ms before it; the same to both sides (Gary, 29 Dec: "the leading brow should be lifter slightly higher yea?")
##   W3 no jump: at most 1.2 mm in a picture (1/60 s), and at 30 pictures a second they come to the same place
##   W4 her mesh: each brow rides as one piece (hairs and the skin they lie on within 0.3 mm of each other, all of it by at least a third), the edge of her lids and her eyes keep their place
## Run: AO_GIRL_BODY=girl godot --headless --path . -s res://tests/test_brow_trail.gd      planted fault: AO_BROWS=0 W1, W2 and W5 must fail
extends SceneTree
const Trail := preload("res://core/m04_body/brow_trail.gd")
var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _go(t: RefCounted, to: Vector2, s: float, dt := 1.0 / 240.0) -> Array:      # [ms, left mm, right mm, aside mm]
	var o := []
	for i in int(round(s / dt)): t.step(dt, to, 0.0); o.append([(i + 1) * dt * 1000.0, t.l * t.FULL, t.r * t.FULL, t.aside * t.FULL])
	return o
func _when(o: Array, a: float, b: float, share: float) -> float:
	for q in o: if absf(float(q[1]) - a) >= share * absf(b - a) and absf(b - a) > 0.01: return q[0]
	return -1.0

func _most(o: Array, k: int) -> float: return o.map(func(q: Array) -> float: return q[k]).max()

func _init() -> void:
	var t := Trail.new(); _go(t, Vector2.ZERO, 0.5); var up := _go(t, Vector2(0, deg_to_rad(24)), 3.0); var top := _most(up, 1); var most: float = up[-1][1]; var leap := 0.0
	for i in up.size(): leap = maxf(leap, absf(float(up[i][1]) - float(up[maxi(i - 4, 0)][1])))
	var back := _go(t, Vector2.ZERO, 3.0); var w := [_when(up, 0.0, top, 0.1), _when(up, 0.0, top, 0.5), _when(up, 0.0, top, 0.9), _when(back, most, 0.0, 0.5), 100.0 * most / top]
	_say(w[0] >= 40.0 and w[1] > 80.0 and w[1] < 200.0 and w[2] < 450.0 and w[4] > 60.0 and w[4] < 75.0 and w[3] > w[1], "W1 after her eyes the brows have a tenth of the way at %d ms, half at %d, nine tenths at %d; held there they sink back to %d of 100; back down half at %d" % [w[0], w[1], w[2], w[4], w[3]])
	var down: float = _go(t, Vector2(0, -deg_to_rad(25)), 1.5)[-1][1]; _go(t, Vector2.ZERO, 1.5); _go(t, Vector2.ZERO, 6.0); var a: Array = _go(t, Vector2(deg_to_rad(28), 0), 0.35)[-1]; _go(t, Vector2.ZERO, 6.0); var b: Array = _go(t, Vector2(-deg_to_rad(28), 0), 0.35)[-1]
	_say(top > 4.0 and top < 5.5 and down < -1.8 and down > -2.8 and a[3] > 1.6 and a[3] < 2.6 and is_equal_approx(a[3], -b[3]) and a[2] - a[1] > 1.2 and a[2] - a[1] < 2.4 and absf(a[2] - b[1]) < 0.01, "W2 up %.1f mm, down %.1f, aside %.1f with the near brow %.1f higher" % [top, -down, a[3], a[2] - a[1]])
	var slow := Trail.new(); _go(slow, Vector2.ZERO, 0.5, 1.0 / 30.0); var s30: float = _go(slow, Vector2(0, deg_to_rad(24)), 3.0, 1.0 / 30.0)[-1][1]
	_say(leap < 1.2 and absf(s30 - most) < 0.05, "W3 at most %.2f mm in a picture; at 30 pictures a second they end %.2f mm away" % [leap, absf(s30 - most)])
	var corner := []
	for way: float in [1.0, -1.0]:
		_go(t, Vector2.ZERO, 6.0); var o := _go(t, Vector2(way * deg_to_rad(24), deg_to_rad(18)), 0.35); var k := 2 if way > 0.0 else 1; var lead := []; var other := []
		for q in o: lead.append([q[0], q[k]]); other.append([q[0], q[3 - k]])
		corner.append([lead[-1][1], other[-1][1], _when(other, 0.0, other[-1][1], 0.5) - _when(lead, 0.0, lead[-1][1], 0.5)])
	var c: Array = corner[0]; var e: Array = corner[1]
	_say(c[0] - c[1] > 2.5 and c[0] - c[1] < 5.0 and c[2] > 15.0 and c[2] < 60.0 and absf(c[0] - e[0]) < 0.01 and absf(c[1] - e[1]) < 0.01, "W5 top corner: the leading brow %.1f mm up, the other %.1f, half way %d ms later" % c)
	_mesh(); quit(1 if bad > 0 else 0)

func _mesh() -> void:
	var inst: Node = (load("res://assets/girl/light/girl.glb") as PackedScene).instantiate(); var m: MeshInstance3D = null
	for q in inst.find_children("*", "MeshInstance3D", true, false): if String(q.name).contains("skin_LOD0"): m = q
	var am := m.mesh as ArrayMesh; var at := {}
	for k in am.get_blend_shape_count(): at[String(am.get_blend_shape_name(k))] = k
	if not (at.has("brow_l") and at.has("brow_r") and at.has("brow_aside")): _say(false, "W4 her body file has no shapes for this: %s" % str(at.keys())); inst.free(); return
	var A := am.surface_get_arrays(0); var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = A[Mesh.ARRAY_COLOR]; var S := am.surface_get_blend_shape_arrays(0); var rel := 1.0 if am.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE else 0.0
	var told := ""; var ok := true
	for sd: String in ["l", "r"]:
		var V: PackedVector3Array = S[at["brow_" + sd]][Mesh.ARRAY_VERTEX]; var shut: PackedVector3Array = S[at["eye_close_" + sd]][Mesh.ARRAY_VERTEX]; var side := -1.0 if sd == "l" else 1.0; var least := INF; var great := 0.0; var gap := 0.0; var lid := 0.0; var n := 0; var skin := []
		for i in P.size():
			var d := V[i] - P[i] * (1.0 - rel)
			if C[i].b < 0.2 and d.length() > 1e-4: skin.append(i)
			if C[i].b > 0.9 and C[i].g < 0.1 and P[i].y < 1.459 and P[i].x * side > 0.0: lid = maxf(lid, d.length())      # her lashes
		for i in P.size():
			if not (C[i].b > 0.2 and C[i].g < 0.1 and P[i].y > 1.462 and P[i].x * side > 0.0): continue      # her brows: 0.3 since shut_in.py, the skin round them 0
			n += 1; var d := V[i] - P[i] * (1.0 - rel); least = minf(least, d.length()); great = maxf(great, d.length())
			if n % 9 != 0: continue
			var near := INF; var j := -1
			for k: int in skin: var q := P[k].distance_squared_to(P[i]); if q < near: near = q; j = k
			gap = maxf(gap, (V[j] - P[j] * (1.0 - rel)).distance_to(d))
		ok = ok and n > 500 and least > great * 0.33 and great > 0.0045 and great < 0.0055 and gap < 0.0003 and lid < 0.0002; told += " %s %.1f to %.1f mm, off its skin by %.2f, her lashes moved %.2f;" % [sd, least * 1000.0, great * 1000.0, gap * 1000.0, lid * 1000.0]
	_say(ok, "W4 at full size:" + told); inst.free()
