## Grass beside rock while the water is stirred (thread "Make the grass react to her", 29 Dec 2026; Gary: "also no clipping please."): the solids of tests/test_grass_clip.gd with a bed round them. A child
## swims close by each, once just over the tops and once low among the leaves, and the water she moves (WaterSheet) lays the leaves over beside the rock.
##  R1 leaves that go more than IN into rock or coral at any moment: none over PART of the leaves that stand within reach of one
##  R2 nothing of a leaf inside her: not more than DEEP of the leaves she touches, SKIN deep
## Planted fault "-- norock": the leaves beside rock are not told of it and get all of the water; R1 must catch it.
## Needs the renderer (compute): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_grass_rocks.gd [-- norock | low]
## "-- low": the same with paddle and noodle grass (10 to 50 cm), and she swims lower.
extends SceneTree
const LeafChain := preload("res://adapters/godot/leaf_chain.gd")
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const WaterSheet := preload("res://adapters/godot/water_sheet.gd")
const IN := 0.02; const PART := 0.01; const DEEP := 0.01; const SKIN := 0.012
var g: GrassField; var ok := true; var fault := ""; var low := false
func _initialize() -> void: _run.call_deferred()
func _say(good: bool, n: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", n, " ", what)
func _solid(n: String, shape: Shape3D, xf: Transform3D) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = shape; b.add_child(cs)
	var h := Node3D.new(); h.name = n; h.transform = xf; h.add_child(b); root.add_child(h)
func _box(s: Vector3) -> BoxShape3D: var b := BoxShape3D.new(); b.size = s; return b
func _ball(r: float) -> SphereShape3D: var b := SphereShape3D.new(); b.radius = r; return b

func _pose(l: Array, d0 := Vector2.ZERO, d1 := Vector2.ZERO) -> Array:
	var b: Basis = l[0].basis; return [Vector2(l[1].r, l[1].g), Vector2(l[1].b, l[1].a), d0, d1, Vector2(b.y.x, b.y.z), b.y.y]
func _at(h: float, l: Array, q: Array, be := PackedVector2Array()) -> Vector3:   # where the shader draws it
	var b: Basis = l[0].basis; return l[0].origin + GrassField.leaf_rest(h, GrassField.leaf_curve(h, q, be), Vector2(b.x.y, b.x.z))

func _run() -> void:
	if "norock" in OS.get_cmdline_user_args(): fault = "norock"
	low = "low" in OS.get_cmdline_user_args()
	_solid("LG_floor_m0", _box(Vector3(20, 1, 20)), Transform3D(Basis(), Vector3(0, -0.5, 0)))
	_solid("LG_floor_bank", _box(Vector3(3, 1, 6)), Transform3D(Basis(Vector3.FORWARD, -0.42), Vector3(3.6, -0.62, 0)))      # a bank of sand, 24 degrees, that the leaves lie toward
	_solid("SB_Bommie_1", _box(Vector3(0.6, 2, 2.4)), Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.4, 0.9, -2.0)))      # a wall
	_solid("v8_head_1", _ball(0.7), Transform3D(Basis(), Vector3(0.6, 0.95, 1.6)))      # a head with a brow: narrower at the sand than above
	_solid("kf_brain_1", _ball(0.28), Transform3D(Basis(), Vector3(-1.6, 0.08, 1.2)))      # a low coral
	var tile := MeshInstance3D.new(); tile.name = "bed_seagrass"; tile.mesh = BoxMesh.new(); var holder := Node3D.new(); root.add_child(holder); holder.add_child(tile)
	g = GrassField.new(); g.style = GrassField.STYLES["ribbon"]; g.room_on = true; g.comb = Vector2(0.9, 0.44); g.drift = 0.065 + GrassField.LIFE_LEAN
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var rows := []
	for i in 2400:
		var L := rng.randf_range(0.25, 1.3) if not low else (rng.randf_range(0.10, 0.18) if i % 2 else rng.randf_range(0.24, 0.56))
		rows.append([rng.randf_range(-3.0, 3.4), 0.0, rng.randf_range(-3.0, 3.0), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), 1.1, rng.randfn(0.0, 0.2), 0.7 + 0.8 * minf(L, 1.0), L, 0.028 if not low else (L * 0.28 if i % 2 else 0.0055), rng.randf(), 0.4 if not low else 0.2, 0.0, rng.randf() * TAU, 0.0, 0.0])
	g.bends = false; g._blade_table = {"bed_seagrass": rows}; root.add_child(g); g.adopt(holder); g.set_process(false)
	await physics_frame; await physics_frame; await physics_frame
	g.set_physics_process(false)
	var leaves: Array = g.tiles[0].leaves; var sp := root.get_world_3d().direct_space_state
	var rd := RenderingServer.create_local_rendering_device(); var set_ := []; var packed := PackedFloat32Array(); var top := {}
	var ways := [[Vector3(-2.6, 0, -0.45), Vector3(2.4, 0, -0.45)], [Vector3(2.0, 0, 0.45), Vector3(-2.6, 0, 0.7)], [Vector3(-1.05, 0, -2.6), Vector3(-0.9, 0, 2.4)]]
	for l: Array in leaves:
		var o: Vector3 = l[0].origin; var b: Basis = l[0].basis; var w := Vector2(b.y.x, b.y.z)
		if b.y.y < (0.06 if low else 0.3): continue
		if fault == "norock": w = Vector2.ZERO
		packed.append_array(PackedFloat32Array([b.x.x, w.x, 0, o.x, b.x.y, b.y.y, set_.size(), o.y, b.x.z, w.y, 0, o.z, l[1].r, l[1].g, l[1].b, l[1].a, l[2].r, l[2].g, l[2].b, l[2].a])); set_.append(l)
	var n := set_.size(); var cap := 128 * ceili(n / 128.0); var by := {}; var into := {}; var worst := 0.0; var met := {}; var deep := {}; var sq := PhysicsShapeQueryParameters3D.new(); sq.collision_mask = 1; var ball := SphereShape3D.new(); ball.radius = 0.005; sq.shape = ball
	var still := [LeafChain._still(), LeafChain._still(), Vector2.ZERO, 0.0]; still[0].resize(PlantSway.WAVES); still[1].resize(PlantSway.WAVES)
	for i in n: if (set_[i][0].basis.y as Vector3).x != 0.0 or (set_[i][0].basis.y as Vector3).z != 0.0: by[i] = true
	for go: Array in ways: for skim: float in ([0.55, 0.3] if low else [0.95, 0.5]):
		var sheet := WaterSheet.new(); sheet.build(rd); var chain := LeafChain.new(); chain.sheet = sheet; chain.build(rd, cap); chain.used = n; chain._put(0, packed.to_byte_array())
		var fw: Vector3 = (go[1] - go[0]).normalized(); var rt := Vector3(-fw.z, 0, fw.x); var pos := [go[0] + Vector3(0, skim, 0)]; var mv := LeafMovers.new(); var h := 1.0 / 30.0; var un := AABB(Vector3(-9, -3, -9), Vector3(18, 12, 18))
		mv.parts_fn["girl"] = func():
			var p: Vector3 = pos[0]; var o := [[p + fw * 0.52 + Vector3(0, 0.06, 0), p + fw * 0.46, 0.2], [p + fw * 0.3, p - fw * 0.05, 0.16]]
			for s: float in [-1.0, 1.0]: var a := p - fw * 0.05 + rt * 0.09 * s; o.append([a, a - fw * 0.32, 0.105]); o.append([a - fw * 0.32, a - fw * 0.72, 0.09])
			return o
		for f in int((go[1] - go[0]).length() / 1.4 / h) + 25:
			pos[0] += fw * 1.4 * h; mv.tick(); mv.frame(h, 1.0, Vector3.ZERO, [un], un); var bods: PackedVector4Array = mv.rows(); GrassField.stir(sheet, mv.ids, bods, h, func(_p): return {"y": 0.22 if low else 0.62, "share": 1.0}, pos[0])
			chain._run(n, h, LeafChain.pack(still, bods, sheet.place()), bods.size() / 4, mv.bound); rd.submit(); rd.sync()
			if f % 6 or f < 18: continue      # (she is put among the leaves in the first frame: they need a moment)
			var pic := rd.texture_get_data(chain._tex[0], 0)
			for i in n:
				var o0 := i * LeafChain.N * 4
				if pic.decode_u32(o0 + 36) == 0: continue
				var l: Array = set_[i]; var o: Vector3 = l[0].origin; var near := o.distance_to(pos[0]) < 1.9
				if not by.has(i) and not near: continue
				var e := PackedVector2Array(); for j in LeafChain.N: e.append(Vector2(pic.decode_half(o0 + 4 * j), pic.decode_half(o0 + 4 * j + 2)))
				var q := _pose(l); if fault == "norock": q[4] = Vector2.ZERO
				var pts := []; for k in 8: pts.append(_at((k + 1) / 8.0, l, q, e))
				if by.has(i):
					for p: Vector3 in pts:
						sq.transform = Transform3D(Basis(), p)
						for hit in sp.intersect_shape(sq, 2):
							if Substrate.is_soft(hit.collider, p): continue
							var d := _depth(p); worst = maxf(worst, d); if d > IN: into[i] = true
				if near: for b in bods.size() / 4:
					var A := LeafChain._v(bods[4 * b]); var B := LeafChain._v(bods[4 * b + 1])
					for p: Vector3 in pts:
						var t := LeafChain.meet(p, p + Vector3(0, 1e-5, 0), A, B).y; var d := lerpf(bods[4 * b].w, bods[4 * b + 1].w, t) - p.distance_to(A.lerp(B, t))
						if d > -0.02: met[i] = true
						if d > SKIN: deep[i] = true
	var r1 := into.size() <= by.size() * PART; _say(r1 != (fault != ""), "R1 no leaf goes into rock or coral beside it", "%s: %d of the %d leaves within reach of one, the furthest %.1f cm" % [" (fault norock: caught)" if fault != "" and not r1 else "", into.size(), by.size(), worst * 100])
	if fault == "": _say(deep.size() <= met.size() * DEEP, "R2 nothing of a leaf inside her", ": %d of the %d that touch her" % [deep.size(), met.size()])
	quit(0 if ok else 1)

## how far a place is inside the solids above (m)
func _depth(p: Vector3) -> float:
	var d := maxf(0.7 - p.distance_to(Vector3(0.6, 0.95, 1.6)), 0.28 - p.distance_to(Vector3(-1.6, 0.08, 1.2))); var q := Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.4, 0.9, -2.0)).affine_inverse() * p
	return maxf(d, minf(minf(0.3 - absf(q.x), 1.0 - absf(q.y)), 1.2 - absf(q.z)))
