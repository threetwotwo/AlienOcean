## Her blink is a lid with a clean row of lashes, and the seam of her jacket holds (28 Dec 2026, Gary: "Check close ups of face again perhaps").
##   L1 every shape of her face brings its own light: where skin moves the way it faces moves too (without it a closed lid was lit as if it stood open: a ridge across it)
##   L2 the lashes stay in one piece while they roll with the lid (blink, half way, squint): no edge between two of their points grows or shrinks by more than 7 mm (torn into shards: 21.7 mm, 286 edges over 7; now 5.6 at the inner corner, where the lid turns less)
##   L3 the blue tape between jacket and knitted band is no looser than the band it is sewn to (at 2.5 times that the padding rolled over it)
## Run: AO_GIRL_BODY=girl godot --headless --path . -s res://tests/test_girl_lids.gd      planted faults: FLAT=1 (no light of their own) L1, TORN=1 (one lash point left behind) L2, LOOSE=1 L3 must fail
extends SceneTree
var bad := 0; var g
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1
func _env(k: String) -> bool: return OS.get_environment(k) == "1"
func _initialize() -> void: g = load("res://adapters/godot/girl_model.gd").new(); root.add_child(g)
func _process(_d: float) -> bool:
	var mesh: ArrayMesh = (g.skel.get_node("girl_skin_LOD0") as MeshInstance3D).mesh; var a: Array = mesh.surface_get_arrays(0); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var shapes := mesh.surface_get_blend_shape_arrays(0); var at := {}; var rel := 1.0 if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE else 0.0; var flat := []
	for k in shapes.size():
		at[String(mesh.get_blend_shape_name(k))] = shapes[k][Mesh.ARRAY_VERTEX]; var V: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]; var M: PackedVector3Array = shapes[k][Mesh.ARRAY_NORMAL]; var most := 0.0
		if not _env("FLAT"): for i in range(0, P.size(), 3): most = maxf(most, (M[i] - N[i] * (1.0 - rel)).length() if (V[i] - P[i] * (1.0 - rel)).length() > 0.0005 else 0.0)
		if most < 0.05: flat.append(mesh.get_blend_shape_name(k))
	_say(shapes.size() >= 11 and flat.is_empty(), "L1 %d shapes of her face, each with its own light; without: %s" % [shapes.size(), flat])
	var worst := 0.0; var where := ""; var seen := 0
	for sd: String in ["l", "r"]:
		var sd_x := signf((g.rest["eye_" + sd] as Transform3D).origin.x); var c: PackedVector3Array = at["eye_close_" + sd]; var h: PackedVector3Array = at["eye_half_" + sd]; var q: PackedVector3Array = at["squint"]
		var lash := func(i: int) -> bool: return C[i].b > 0.9 and C[i].g < 0.1 and signf(P[i].x) == sd_x and P[i].y > 1.43 and P[i].y < 1.4585 and P[i].z < -0.14
		for t in range(0, I.size(), 3):
			if not (lash.call(I[t]) and lash.call(I[t + 1]) and lash.call(I[t + 2])): continue
			seen += 1
			for m in [[1.0, 0.0, 0.0, "shut"], [0.5, 1.0, 0.0, "half"], [0.0, 0.0, 1.0, "squint"]]:
				var way := func(i: int) -> Vector3: return (c[i] - P[i] * (1.0 - rel)) * m[0] + (h[i] - P[i] * (1.0 - rel)) * m[1] + (q[i] - P[i] * (1.0 - rel)) * m[2] + (Vector3.UP * 0.01 if _env("TORN") and i == I[t] and seen == 50 else Vector3.ZERO)
				for k in 3: var i0 := I[t + k]; var i1 := I[t + (k + 1) % 3]; var d := absf((P[i0] - P[i1] + (way.call(i0) as Vector3) - (way.call(i1) as Vector3)).length() - P[i0].distance_to(P[i1])); where = "%s %s %s" % [m[3], sd, P[I[t]]] if d > worst else where; worst = maxf(worst, d)
	_say(seen > 200 and worst < 0.007, "L2 lashes in one piece: an edge changes by %.1f mm at most (%s), %d faces" % [worst * 1000.0, where, seen])
	var s: Array = (g.skel.get_node("girl_suit_LOD0") as MeshInstance3D).mesh.surface_get_arrays(0); var band := 0.0; var tape := 0.0; var n := 0
	for i in (s[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var p: Vector3 = s[Mesh.ARRAY_VERTEX][i]
		if p.z > -0.12 or p.y < 0.675 or p.y > 0.7238 or (p.y > 0.70 and p.y < 0.7165): continue
		var l: float = s[Mesh.ARRAY_COLOR][i].a
		if p.y < 0.70: band = maxf(band, l)
		else: tape = maxf(tape, l * (2.5 if _env("LOOSE") else 1.0)); n += 1
	_say(n > 60 and band > 0.1 and tape < band + 0.03, "L3 the seam under her jacket: loose by %.2f, the band there %.2f (%d points)" % [tape, band, n])
	quit(1 if bad else 0); return true
