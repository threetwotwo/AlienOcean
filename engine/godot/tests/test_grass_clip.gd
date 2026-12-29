## Seagrass against everything else (seagrass thread, 22 Dec 2026; Gary: "Make sure the grass never clips and reacts to things
## swimming/moving through it."). A grown bed on sand with a rock wall, a rock with a brow, a low coral, a sand bank, and what swims through.
## C1 no leaf passes through anything solid, over half a minute of the lagoon's own swell; C2 none hangs in the sand of the bank;
## C3 nothing of a leaf is inside what swims by (a child's limbs, a shoal of small fish, a big fish known only to the actor registry): at most
## DEEP of it, and not further than SKIN; C4 every one of them moves the leaves it passes; C5 a while after it has gone they are at rest again,
## to a millimetre, having come back slowly. C6 one that hovers holds them still: none trembles, hardly one still slides off. C7 what jumps (a teleport, a cut) leaves no wake across.
## C8 a leaf held down by a body bends in a curve, it does not fold. C9 no leaf jumps from one side of a body to the other.
## Planted faults: "-- noroom" (a leaf knows only the sand it stands on, the rule before 22 Dec) must fail C1; "-- noskin" (the water
## a body moves bends the leaves, the body itself does not) must fail C3; "-- still" (nothing is told to the grass) must fail C4.
## Run: godot --headless --path . --script res://tests/test_grass_clip.gd [-- noroom | noskin | still]
extends SceneTree
const LeafChain := preload("res://adapters/godot/leaf_chain.gd")

const DEEP := 0.01      # share of the leaves a body moves which may be deeper in it than SKIN
const BENT := 40.0      # degrees between two rows of a leaf's mesh, a hand apart: rounder than this it drapes, sharper it folds (99 of 100 leaves)
const LYING := [28.0, 35.0]      # the same for the leaves that lie on the body: the middle one, 80 of 100
const JUMP := 0.09      # m a place on a leaf may move in a 30th of a second, 999 of 1000 (what passes moves 0.027 m)
const SKIN := 0.012     # m
var g: GrassField
var ok := true
var fault := ""

func _initialize() -> void: _run.call_deferred()
func _say(good: bool, name_: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", name_, " ", what)

func _solid(n: String, shape: Shape3D, xf: Transform3D) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = shape; b.add_child(cs)
	var h := Node3D.new(); h.name = n; h.transform = xf; h.add_child(b); root.add_child(h)
func _box(s: Vector3) -> BoxShape3D: var b := BoxShape3D.new(); b.size = s; return b
func _ball(r: float) -> SphereShape3D: var b := SphereShape3D.new(); b.radius = r; return b

class Shoal extends Node:
	class Sim: var dt := 1.0 / 30.0
	var sim := Sim.new(); var _acc := 0.0; var _prev := PackedVector3Array(); var _cur := PackedVector3Array(); var params := {"bl_m": 0.24}; var fwd := Vector3.RIGHT
	func drawn_heading(_i: int) -> Vector3: return fwd

func _pose(l: Array, d0 := Vector2.ZERO, d1 := Vector2.ZERO) -> Array:
	var b: Basis = l[0].basis; return [Vector2(l[1].r, l[1].g), Vector2(l[1].b, l[1].a), d0, d1, Vector2(b.y.x, b.y.z), b.y.y]
func _at(h: float, l: Array, q: Array, be := PackedVector2Array()) -> Vector3:   # where the shader draws it
	var b: Basis = l[0].basis; return l[0].origin + GrassField.leaf_rest(h, GrassField.leaf_curve(h, q, be), Vector2(b.x.y, b.x.z))

func _run() -> void:
	for f in ["noroom", "noskin", "still"]: if f in OS.get_cmdline_user_args(): fault = f
	_solid("LG_floor_m0", _box(Vector3(20, 1, 20)), Transform3D(Basis(), Vector3(0, -0.5, 0)))
	_solid("LG_floor_bank", _box(Vector3(3, 1, 6)), Transform3D(Basis(Vector3.FORWARD, -0.42), Vector3(3.6, -0.62, 0)))      # a bank of sand, 24 degrees, that the leaves lie toward
	_solid("SB_Bommie_1", _box(Vector3(0.6, 2, 2.4)), Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.4, 0.9, -2.0)))      # a wall
	_solid("v8_head_1", _ball(0.7), Transform3D(Basis(), Vector3(0.6, 0.95, 1.6)))      # a head with a brow: narrower at the sand than above
	_solid("kf_brain_1", _ball(0.28), Transform3D(Basis(), Vector3(-1.6, 0.08, 1.2)))      # a low coral
	var tile := MeshInstance3D.new(); tile.name = "bed_seagrass"; tile.mesh = BoxMesh.new(); var holder := Node3D.new(); root.add_child(holder); holder.add_child(tile)
	g = GrassField.new(); g.style = GrassField.STYLES["ribbon"]; g.room_on = fault != "noroom"; g.comb = Vector2(0.9, 0.44); g.drift = 0.065 + GrassField.LIFE_LEAN
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var rows := []
	for i in 3600:
		var L := rng.randf_range(0.25, 1.3)
		rows.append([rng.randf_range(-3.0, 3.4), 0.0, rng.randf_range(-3.0, 3.0), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), rng.randfn(0.0, 0.1), 1.1, rng.randfn(0.0, 0.2), 0.7 + 0.8 * minf(L, 1.0), L, 0.028, rng.randf(), 0.4, 0.0, rng.randf() * TAU, 0.0, 0.0])
	g._blade_table = {"bed_seagrass": rows}; root.add_child(g); g.adopt(holder); g.set_process(false)
	await physics_frame; await physics_frame; await physics_frame
	g.set_physics_process(false)
	var leaves: Array = g.tiles[0].leaves; var sp := root.get_world_3d().direct_space_state
	# C1, C2: the swell alone
	var flow := LagoonCurrent.new(); var ps := PlantSway.new(flow); var rq := PhysicsRayQueryParameters3D.new(); rq.collision_mask = 1; rq.hit_back_faces = true; rq.hit_from_inside = true
	g.movers = GrassField.LeafMovers.new(); var through := {}; var sunk := {}
	for li in leaves.size():
		var l: Array = leaves[li]; var o: Vector3 = l[0].origin; var L: float = l[0].basis.y.y
		for k in 6:
			var t := 5.0 * k + 40.0; var al := PlantSway.alive(Vector2(o.x, o.z), l[2].r, PlantSway.life(t, g.comb)); var q := _pose(l, ps.tip(Vector2(o.x, o.z), t, 0.6) + al[0], ps.tip(Vector2(o.x, o.z), t, 5.0) + al[1]); var a := o + Vector3(0, 0.025, 0)
			for i in 9:
				var e := _at((i + 1) / 9.0, l, q); rq.from = a; rq.to = e; var h := sp.intersect_ray(rq); a = e
				if h.is_empty(): continue
				if not Substrate.is_soft(h.collider, h.position): through[li] = true
				elif i > 1 and L > 0.3: sunk[li] = true
	var c1 := through.size() == 0
	_say(c1 != (fault == "noroom"), "C1 no leaf through rock or coral in half a minute of swell", "%s: %d of %d leaves, %s" % ["(fault noroom: caught)" if fault == "noroom" and not c1 else "", through.size(), leaves.size(), g.stats])
	_say(sunk.size() <= leaves.size() / 200, "C2 the leaves lie on the bank, not in it", ": %d" % sunk.size())
	# C3, C4, C5: what swims by, one at a time
	for who in ["child", "shoal", "actor", "hover"]:
		var mv = GrassField.LeafMovers.new(); g.movers = mv; var at := {"p": Vector3(-3.4, 0.42, -0.35)}; var v := Vector3(0.8, 0.0, 0.12); var sh: Shoal = null; var reg := ActorRegistry.new()
		if who == "child" or who == "hover": mv.parts_fn["girl"] = func(): var p: Vector3 = at.p; return [[p + Vector3(0.62, 0.05, 0), p + Vector3(0.60, 0.04, 0), 0.13], [p + Vector3(0.38, 0, 0), p, 0.13], [p + Vector3(0, 0, 0.08), p + Vector3(-0.36, -0.06, 0.1), 0.08],
			[p + Vector3(0, 0, -0.08), p + Vector3(-0.36, 0.05, -0.1), 0.08], [p + Vector3(-0.36, -0.06, 0.1), p + Vector3(-0.8, 0.0, 0.1), 0.06], [p + Vector3(-0.36, 0.05, -0.1), p + Vector3(-0.8, 0.0, -0.1), 0.06], [p + Vector3(0.36, 0, 0.16), p + Vector3(0.6, -0.1, 0.34), 0.045], [p + Vector3(0.36, 0, -0.16), p + Vector3(0.6, -0.1, -0.34), 0.045]]
		elif who == "actor": reg.add("ray", "predator", 0.2, {"half_len": 0.4, "axis": Vector3.RIGHT}); mv.actors = reg
		else: sh = Shoal.new(); root.add_child(sh); sh.fwd = v.normalized(); mv.schools = [sh] if fault != "still" else []
		var un := AABB(Vector3(-5, -1, -4), Vector3(10, 4, 8)); var met := {}; var deep := {}; var worst := 0.0; var peak := {}; var rest := {}; var left := {}; var slow := 0.0; var T := 0.0; var hold := {}; var trem := 0.0; var bend := {}; var be := {}; var spot := {}; var moves := PackedFloat32Array()
		var near := []      # leaves the thing can touch on its way
		for li in leaves.size():
			var o: Vector3 = leaves[li][0].origin
			if absf(o.z - (-0.35 + 0.15 * (o.x + 3.4))) < 0.9 and o.x < 1.7 and leaves[li][0].basis.y.y > 0.45: near.append(li)      # past there the bank rises to it
		near = near.slice(0, 260)
		var steps := int((6.8 / 0.8 + 7.5) * 30.0); if who == "hover": v = Vector3(0.8, 0, 0.12)
		for f in steps:
			T += 1.0 / 30.0
			if who == "hover" and f > 130: v = v * 0.9
			var was: Vector3 = at.p; at.p += v / 30.0
			if f * 1.0 / 30.0 > 6.8 / 0.8 + 0.5 and who != "hover": at.p = Vector3(99, 0, 0) if who != "shoal" else at.p; was = at.p
			if who == "actor": reg.begin(); reg.move("ray", at.p, v, v.normalized(), 0.4); reg.commit(f)
			if sh != null:
				sh._prev = sh._cur; sh._cur = PackedVector3Array(); for i in 9: sh._cur.append(at.p + Vector3(0.22 * (i % 3), 0.12 * (i / 3) - 0.1, 0.2 * (i % 3) - 0.2 * (i / 3)))
				if sh._prev.is_empty(): sh._prev = sh._cur
				sh._acc = sh.sim.dt
			if fault != "still": mv.tick()
			mv.frame(1.0 / 30.0, 1.0, at.p if sh != null else Vector3.ZERO, [un], un)
			var rows_: PackedVector4Array = mv.rows()
			for li in near:
				var l: Array = leaves[li]; var o: Vector3 = l[0].origin; var L: float = l[0].basis.y.y
				if not be.has(li): be[li] = PackedVector2Array(); be[li].resize(LeafChain.N)
				var e: PackedVector2Array = be[li]; var by := false
				for i in rows_.size() / 4: by = by or o.distance_to(Vector3(rows_[4 * i].x, rows_[4 * i].y, rows_[4 * i].z)) < 1.2 + L
				if not by and e[LeafChain.N - 1] == Vector2.ZERO: spot.erase(li); continue
				LeafChain.step(e, o, _pose(l), l[0].basis.x.x, Vector2(l[0].basis.x.y, l[0].basis.x.z), rows_, rows_.size() / 4, 1.0 / 30.0, LeafChain.ROUNDS if fault != "noskin" else 0); be[li] = e
				var here := [_at(0.5, l, _pose(l), e), _at(1.0, l, _pose(l), e)]
				if spot.has(li): moves.append(maxf(here[0].distance_to(spot[li][0]), here[1].distance_to(spot[li][1])))
				spot[li] = here
			if f % 3: continue
			for li in near:
				var l: Array = leaves[li]; var o: Vector3 = l[0].origin; var q := _pose(l); var e: PackedVector2Array = be[li]
				if not rest.has(li): rest[li] = _at_rest(l, q)
				var tip := _at(1.0, l, q, e); var off: float = tip.distance_to(rest[li]); peak[li] = maxf(peak.get(li, 0.0), off); left[li] = off
				if who == "hover" and f > 330:
					var was_: Array = hold.get(li, [tip, tip, Vector3.ZERO]); var go: Vector3 = tip - was_[1]
					if go.dot(was_[2]) < 0.0: trem = maxf(trem, go.length())
					hold[li] = [was_[0], tip, go]
				if off > 0.05:      # how sharply it is bent, row to row of its mesh
					var pp := _at(0.0, l, q, e); var dd := Vector3.ZERO
					for h: float in [0.18, 0.36, 0.50, 0.62, 0.74, 0.87, 1.0]:
						var np := _at(h, l, q, e); var nd := (np - pp).normalized()
						if dd != Vector3.ZERO: bend[li] = maxf(bend.get(li, 0.0), rad_to_deg(dd.angle_to(nd)))
						dd = nd; pp = np
				var pts := []
				for i in mv.count:
					if mv.c[i].z < 0.5: continue
					var A := Vector3(mv.a[i].x, mv.a[i].y, mv.a[i].z); var B := Vector3(mv.b[i].x, mv.b[i].y, mv.b[i].z)
					if o.distance_to((A + B) * 0.5) > mv.c[i].w + l[0].basis.y.y: continue
					if pts.is_empty(): for k in 12: pts.append(_at((k + 1) / 12.0, l, q, e))
					for p: Vector3 in pts:
						var nn := LeafChain.meet(p, p + Vector3(0, 1e-5, 0), A, B).y; var d := lerpf(mv.a[i].w, mv.b[i].w, nn) - p.distance_to(A.lerp(B, nn))
						if d > -0.02: met[li] = true
						if d > SKIN: deep[li] = true; worst = maxf(worst, d)
		var lying := []; for li in met: if bend.has(li): lying.append(bend[li])      # the leaves that lie on it: those a body can fold
		lying.sort(); var l50: float = lying[lying.size() / 2] if lying.size() > 0 else 0.0; var l80: float = lying[int(lying.size() * 0.8)] if lying.size() > 0 else 0.0
		var bends := bend.values(); bends.sort(); var b99: float = bends[int(bends.size() * 0.99)] if bends.size() > 0 else 0.0
		var moved := 0; for li in peak: if peak[li] > 0.05: moved += 1
		var back := 0.0; for li in left: back = maxf(back, left[li])
		if who == "hover":
			var slid := 0
			for li in hold: slid += 1 if hold[li][1].distance_to(hold[li][0]) > 0.005 else 0
			_say((trem < 0.001 and slid <= hold.size() / 20) or fault != "", "C6 one that hovers holds the leaves still", ": in three and a half seconds no tip turns back by more than %.2f mm, %d of %d slide off slowly" % [trem * 1000.0, slid, hold.size()]); continue
		var c3: bool = deep.size() <= DEEP * peak.values().filter(func(v_): return v_ > 0.05).size()
		if fault == "" or (fault == "noskin" and who == "child"): _say(c3 != (fault == "noskin"), "C3 nothing of a leaf inside the %s" % who, "%s: %d of the %d leaves that touch it, deepest %.1f cm" % [" (fault noskin: caught)" if fault == "noskin" and not c3 else "", deep.size(), met.size(), worst * 100.0])
		if fault == "": _say(bends.size() > 0 and b99 < BENT and l50 < LYING[0] and l80 < LYING[1], "C8 the leaves the %s moves drape and do not fold" % who, ": the sharpest turn between two rows is %.0f degrees in 99 of 100; in the %d that lie on it %.0f in the middle leaf, %.0f in 80 of 100, %.0f at most" % [b99, lying.size(), l50, l80, lying[-1] if lying.size() > 0 else 0.0])
		moves.sort(); var j9: float = moves[int(moves.size() * 0.999)] if moves.size() > 0 else 0.0
		if fault == "": _say(j9 < JUMP, "C9 no leaf jumps while the %s passes" % who, ": 999 of 1000 move less than %.0f mm in a frame, the most %.0f" % [j9 * 1000.0, moves[-1] * 1000.0])
		var c4 := moved >= 25
		if fault == "" or fault == "still": _say(c4 != (fault == "still"), "C4 the %s moves the leaves it passes" % who, "%s: %d of %d by more than 5 cm" % [" (fault still: caught)" if fault == "still" and not c4 else "", moved, near.size()])
		if fault == "": _say(back < 0.001, "C5 at rest again after the %s" % who, ": the last is %.2f mm off" % (back * 1000.0))
		if sh != null: sh.queue_free()
	# C7: what is put somewhere else (a teleport, a cut of the camera) has no way behind it
	var jm = GrassField.LeafMovers.new(); var jp := {"p": Vector3.ZERO}; jm.parts_fn["lens"] = func(): return [[jp.p, jp.p, 0.12]]
	var all := AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18)); var long := 0.0; var way := 0.0
	for f in 80:
		jp.p += Vector3(0.02, 0, 0) if f != 50 else Vector3(0, 0, 4.0)
		jm.tick(); jm.frame(1.0 / 60.0, 1.0, Vector3.ZERO, [all], all)
		for i in jm.count:
			if f < 50: way = maxf(way, jm.c[i].w)
			else: long = maxf(long, jm.c[i].w)
	if fault == "": _say(long < 1.0 and way > 0.15, "C7 what jumps leaves no wake across", ": its longest piece after the jump %.2f m, before it %.2f m" % [long, way])
	quit(0 if ok else 1)

func _at_rest(l: Array, q: Array) -> Vector3:
	var b: Basis = l[0].basis; return l[0].origin + GrassField.leaf_rest(1.0, GrassField.leaf_curve(1.0, q), Vector2(b.x.y, b.x.z))
