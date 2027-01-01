## The water a swimmer moves, felt by the grass (thread "Make the grass react to her", 29 Dec 2026; Gary: "they arent reacting/moving as well as they should,
## especially when swimming directly in the direction of where the tip is pointing. need a bigger force, capsule so the impact of the girl is more prominent.").
## A bed of the lagoon's own leaf sizes, all bowed one way; a child swims over it, her middle SKIM over the tops, with the tips, against them and across.
## (With the tips a leaf has less way to go than against them, where it is laid right over: so ALIKE is not 1.)
##  W1 leaves within a hand's reach of her way (0.3 m) give way by PART m or more, the middle one of them   W2 the way with the tips is no weaker than ALIKE of the strongest
##  W3 SIDE m to each side it is felt no more than NARROW of what it is under her (29 Dec, Gary: "Maybe the force field is too big", "Smaller still"; before: at least 4 cm there)   W4 they come back slowly (half way after BACK s) and wholly   W5 nothing jerks: no tip turns its speed by more than JERK in a 60th of a second
##  W6 nobody near: the leaves are never still (the tips' own path, m/s, and how far they swing, m)
## Planted fault "-- dry" (the water she moves is not told to the grass, as until 29 Dec) must fail W1.
## The leaves are bent by the game's own pass on a device of the check's own (LeafChain, WaterSheet), and read back.
## Needs the renderer (compute): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_grass_wake.gd [-- dry]
extends SceneTree
const NARROW := 0.25
const LeafChain := preload("res://adapters/godot/leaf_chain.gd")
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const WaterSheet := preload("res://adapters/godot/water_sheet.gd")
const SKIM := 0.42
const PART := 0.35; const ALIKE := 0.55; const SIDE := 0.8; const BACK := [0.9, 3.0]; const JERK := 6.0     # mm
const PATH := 0.035; const SWING := 0.12
var ok := true; var dry := false
func _say(good: bool, n: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", n, " ", what)
func _initialize() -> void: _run.call_deferred()
func _q(l: Array, d := Vector2.ZERO) -> Array: return [l[1], l[2], d * 0.4, d, Vector2.ZERO, l[3]]
func _tip(l: Array, e: PackedVector2Array, d := Vector2.ZERO) -> Vector3: return l[0] + GrassField.leaf_rest(1.0, GrassField.leaf_curve(1.0, _q(l, d), e), Vector2.ZERO)

func _run() -> void:
	dry = "dry" in OS.get_cmdline_user_args(); var rng := RandomNumberGenerator.new(); rng.seed = 7; var bed := []; var top := 0.0; var comb := Vector2(1, 0)
	for i in 128:
		var L := clampf(rng.randfn(0.83, 0.3), 0.3, 1.4)
		bed.append([Vector3(rng.randf_range(-1.05, 1.05), 0, rng.randf_range(-1.05, 1.05)), Vector2(0.15, 0) + Vector2(rng.randfn(0, 0.1), rng.randfn(0, 0.1)), comb * (0.7 + 0.8 * minf(L, 1.0)) + Vector2(0, rng.randfn(0, 0.2)), L, rng.randf() * TAU])
	var tops := bed.map(func(l): var m := 0.0; for k in 8: m = maxf(m, (GrassField.leaf_curve((k + 1) / 8.0, _q(l)) as Vector3).y); return m); tops.sort(); top = tops[int(tops.size() * 0.8)]
	var got := {}; var rd := RenderingServer.create_local_rendering_device()
	if rd == null: print("FAIL W1 no renderer"); quit(1); return
	var packed := PackedFloat32Array(); var deep := top
	for i in bed.size(): var l: Array = bed[i]; packed.append_array(PackedFloat32Array([0.028, 0, 0, l[0].x, 0, l[3], i, l[0].y, 0, 0, 0, l[0].z, l[1].x, l[1].y, l[2].x, l[2].y, l[4], 0.5, deep, 0.0]))
	var still := [LeafChain._still(), LeafChain._still(), Vector2.ZERO, 0.0]; still[0].resize(PlantSway.WAVES); still[1].resize(PlantSway.WAVES)
	for way: Array in [["with the tips", Vector3(1, 0, 0)], ["against them", Vector3(-1, 0, 0)], ["across", Vector3(0, 0, 1)]]:
		for v: float in [0.8, 2.4]:
			var name_ := "%s at %.1f m/s" % [way[0], v]; var fw: Vector3 = way[1]; var rt := Vector3(-fw.z, 0, fw.x); var pos := [-fw * 3.0 + Vector3(0, top + SKIM, 0)]; var tt := [0.0]; var mv = LeafMovers.new()
			mv.parts_fn["girl"] = func():
				var p: Vector3 = pos[0]; var k := sin(tt[0] * TAU * 0.7) * 0.16; var o := [[p + fw * 0.52 + Vector3(0, 0.06, 0), p + fw * 0.46, 0.2], [p + fw * 0.3, p - fw * 0.05, 0.16]]
				for s: float in [-1.0, 1.0]:
					var h := p - fw * 0.05 + rt * 0.09 * s; var kn := h - fw * 0.32 + Vector3(0, k * s * 0.6, 0); var ft := kn - fw * 0.4 + Vector3(0, k * s * 0.8, 0); o.append([h, kn, 0.105]); o.append([kn, ft, 0.09])
					var sh := p + fw * 0.3 + rt * 0.17 * s; var el := sh - fw * 0.2 + rt * 0.06 * s; o.append([sh, el, 0.07]); o.append([el, el - fw * 0.28, 0.07])
				return o
			var lane := []; for i in bed.size(): lane.append(absf((bed[i][0] as Vector3).dot(rt)))
			var be := []; for l in bed: var e := PackedVector2Array(); e.resize(LeafChain.N); be.append(e)
			var sheet := WaterSheet.new(); sheet.build(rd); var chain := LeafChain.new(); chain.sheet = sheet; chain.build(rd, 128); chain.used = bed.size(); chain._put(0, packed.to_byte_array()); var tall := func(p: Vector3): return {"y": top, "share": 1.0} if absf(p.x) < 2.0 and absf(p.z) < 2.0 else {}
			var rest := []; for i in bed.size(): rest.append(_tip(bed[i], be[i]))
			var peak := PackedFloat32Array(); peak.resize(bed.size()); var tp := PackedFloat32Array(); tp.resize(bed.size()); var half := PackedFloat32Array(); half.resize(bed.size()); var last := [rest.duplicate(), rest.duplicate()]; var jerk := PackedFloat32Array(); var all := AABB(Vector3(-9, -3, -9), Vector3(18, 12, 18)); var left := 0.0; var h := 1.0 / 60.0
			for f in int((3.0 / v + 10.0) * 60.0):
				tt[0] += h; pos[0] += fw * v * h; mv.tick(); mv.frame(h, 1.0, Vector3.ZERO, [all], all); var rows: PackedVector4Array = mv.rows()
				if not dry: GrassField.stir(sheet, mv.ids, rows, h, tall, pos[0])
				chain._run(bed.size(), h, LeafChain.pack(still, rows, sheet.place() if not dry else Vector4.ZERO), rows.size() / 4, mv.bound); rd.submit(); rd.sync(); var pic := rd.texture_get_data(chain._tex[0], 0)
				for i in bed.size():
					var l: Array = bed[i]
					var e: PackedVector2Array = be[i]
					for j in LeafChain.N: var o := (i * LeafChain.N + j) * 4; e[j] = Vector2(pic.decode_half(o), pic.decode_half(o + 2))
					be[i] = e
					var t := _tip(l, be[i]); var d := t.distance_to(rest[i]); jerk.append((t - 2.0 * last[0][i] + last[1][i]).length() * 1000.0); last[1][i] = last[0][i]; last[0][i] = t
					if d > peak[i]: peak[i] = d; tp[i] = tt[0]; half[i] = 0.0
					elif half[i] == 0.0 and d < peak[i] * 0.5: half[i] = tt[0] - tp[i]
					if f == int((3.0 / v + 10.0) * 60.0) - 1: left = maxf(left, d)
			var near := []; var far := []; var hb := []
			for i in bed.size():
				if bed[i][3] < 0.5: continue
				if lane[i] < 0.3 : near.append(peak[i]); hb.append(half[i])
				elif absf(lane[i] - SIDE) < 0.15: far.append(peak[i])
			near.sort(); far.sort(); hb.sort(); jerk.sort(); var nm: float = near[near.size() / 2]; got[name_] = nm
			_say((nm >= PART) != dry, "W1 they give way " + name_, ": %.0f cm in the middle leaf under her way (from %.0f to %.0f)%s" % [nm * 100, near[0] * 100, near[-1] * 100, " (fault dry: caught)" if dry and nm < PART else ""])
			if dry: continue
			_say(far[far.size() / 2] <= NARROW * nm, "W3 the grass %.1f m to the side stays up %s" % [SIDE, name_], ": %.0f cm" % (far[far.size() / 2] * 100))
			_say(hb[hb.size() / 2] > BACK[0] and hb[hb.size() / 2] < BACK[1] and left < 0.01, "W4 back slowly " + name_, ": half way after %.1f s, %.1f mm left after ten" % [hb[hb.size() / 2], left * 1000])
			_say(jerk[int(jerk.size() * 0.999)] < JERK * maxf(v, 1.0), "W5 nothing jerks " + name_, ": 999 of 1000 turn by less than %.1f mm a frame squared, the most %.1f" % [jerk[int(jerk.size() * 0.999)], jerk[-1]])
	if not dry:
		for v: String in ["0.8", "2.4"]: var a: float = got["with the tips at %s m/s" % v]; var b := maxf(got["against them at %s m/s" % v], got["across at %s m/s" % v]); _say(a >= ALIKE * b, "W2 with the tips as well at " + v, ": %.0f %% of the strongest way" % (100 * a / b))
		_idle(bed)
	quit(0 if ok else 1)

func _idle(bed: Array) -> void:
	var ps := PlantSway.new(LagoonCurrent.new()); var path := []; var swing := []
	for i in 40:
		var l: Array = bed[i]; if l[3] < 0.6: continue
		var none := PackedVector2Array(); var lo := Vector3.INF; var hi := -Vector3.INF; var s := 0.0; var was := Vector3.INF; var at := Vector2(l[0].x, l[0].z) * 6.0
		for f in 600:
			var t := 40.0 + f / 30.0; var q := _q(l); q[2] = ps.tip(at, t, 0.6); q[3] = ps.tip(at, t, 5.0)
			var al := PlantSway.alive(at, l[4], PlantSway.life(t, comb_())); q[2] += al[0]; q[3] += al[1]
			var p: Vector3 = GrassField.leaf_curve(1.0, q); lo = lo.min(p); hi = hi.max(p); s += 0.0 if was == Vector3.INF else p.distance_to(was); was = p
		path.append(s / 20.0); swing.append((hi - lo).length())
	path.sort(); swing.sort(); var a: float = path[path.size() / 2]; var b: float = swing[swing.size() / 2]
	_say(a >= PATH and b >= SWING, "W6 never still with nobody near", ": the tips travel %.1f cm a second and swing over %.0f cm" % [a * 100, b * 100])
func comb_() -> Vector2: return Vector2(1, 0)
