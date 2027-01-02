## Soft life test 0.5.0 (adapters/godot/soft_life.gd, look/soft_life.gdshader, creatures/soft/soft_life.py).
## Pass checks (written first): close <= 90,000 (a great anemone, KINDS `crown`, 110,000: its long arms are each drawn round, and only the one within 1.6 m of the lens; a carpet anemone, KINDS `carpet`, is one animal as wide as four of those, with thousands of fingers: CARPET) and near <= 40,000 triangles, middle <= 6,000, far <= 1,000, one material a level; the arm numbers beside each vertex put it
## where the file's own still mesh has it (<= 1 mm), so shader and picture are one shape; an arm keeps its length however it is bent (<= 2 %); the arms a
## finer level keeps are the coarser level's arms (roots <= 1 mm); folding in is quick, opening slow, never past the end, the same at 30 and 120 ticks
## a second (<= 0.01); a touch folds only the one that was touched; each animal with a stalk has a firm shape;
## a cap too finely furred to model is furred on its upper skin at every level (>= 98 % of it) and bare below (none), so it does not change its coat as you come near;
## an anemone's wall is less open to the light at the foot than at the lip (by 0.08 and more; from afar within 0.10 of close by), lies in folds near by, and no arm at the margin leans in over the disc;
## a leather coral's cap closes round at its edge, stands in folds (over 0.38 of its radius from the lowest to the highest) and carries 300 polyps and more out to 7 m.
## Run: godot --headless --path . --script res://tests/test_soft_life.gd     (-- --fault rest: roots moved 5 mm, must FAIL)
extends SceneTree

const LIMIT := [40000, 6000, 1000, 90000]; const CROWN_CLOSE := 110000; const CARPET := [110000, 20000, 6000, 190000]      # the last: the one animal right before the lens (close)
const GP := [[0.069432, 0.173927], [0.330009, 0.326073], [0.669991, 0.326073], [0.930568, 0.173927]]
var bad := 0

func _initialize() -> void: _run.call_deferred()
func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])

# look/soft_life.gdshader, line for line
static func dir_of(b: Vector2) -> Vector3: var m := b.length(); var k := sin(m) / m if m > 1e-4 else 1.0; return Vector3(b.x * k, cos(m), b.y * k)
static func turn_to(t: Vector3, x: float, z: float) -> Vector3: var k := 1.0 / (1.0 + maxf(t.y, -0.98)); return Vector3(x * (1.0 - t.x * t.x * k) - z * t.x * t.z * k, -(x * t.x + z * t.z), z * (1.0 - t.z * t.z * k) - x * t.x * t.z * k)
static func lean(a: Vector2, b: Vector2, h: float, k: Vector2) -> Vector2: return a.lerp(b, h) + k * h * h * h
static func curve(a: Vector2, b: Vector2, L: float, h: float, k := Vector2.ZERO) -> Vector3:      # k: a crown's arms curl on at their ends (UV2)
	var s := Vector3.ZERO
	for g in GP: s += dir_of(lean(a, b, h * g[0], k)) * g[1]
	return s * h * L

## A carpet's fingers carry no normal of their own in the file but where the light comes to them from: theirs is worked out as the shader does.
static func _skin_of(ar: Array) -> PackedVector3Array:
	var n: PackedVector3Array = ar[Mesh.ARRAY_NORMAL].duplicate(); var a: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM0]; var b: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM1]; var c: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM2]; var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
	for q in n.size():
		if c[4 * q] <= 0.0: continue
		var t := dir_of(Vector2(b[4 * q], b[4 * q + 1]).lerp(Vector2(b[4 * q + 2], b[4 * q + 3]), a[4 * q + 3])); var w := Vector2(c[4 * q + 2], c[4 * q + 3]).normalized(); n[q] = (turn_to(t, w.x, w.y) - t * uv[q].y).normalized()
	return n
## A carpet anemone's sheet stands in folds over a hand deep, its hollows lie in the shade of them, and a finger on a back that is open to one side knows to which.
func _carpet(what: String, v: PackedVector3Array, nr: PackedVector3Array, cl: PackedColorArray, c2: PackedFloat32Array, uv2: PackedVector2Array) -> void:
	var back := 0.0; var bn := 0; var low := 0.0; var ln := 0; var steep := 0; var all := 0; var one := 0.0
	for q in v.size():
		if c2[4 * q] > 0.0: one = maxf(one, uv2[q].y); continue
		if uv2[q].y > 0.5: continue
		all += 1; steep += int(nr[q].y < 0.35)
		if uv2[q].x > 0.9: back += cl[q].a; bn += 1
		elif uv2[q].x < 0.15: low += cl[q].a; ln += 1
	_res(what + " hollows lie in shade", bn > 0 and ln > 0 and low / ln < 0.6 * back / bn, "%.2f open in them, %.2f on the backs" % [low / maxi(ln, 1), back / maxi(bn, 1)])
	_res(what + " lies in folds", steep > all * (0.05 if what.ends_with("2") else 0.2),      # (its far level has too few points to stand on edge)
		 "%.0f %% of it stands steep" % (100.0 * steep / maxi(all, 1)))
	_res(what + " knows where its light comes from", one > 0.5, "%.2f" % one)

func _run() -> void:
	var fault := "rest" in OS.get_cmdline_user_args()
	var inside := "inside" in OS.get_cmdline_user_args()
	for kind in SoftLife.KINDS:
		if not SoftLife.available(kind): _res(kind, false, "not in the files: run tools/fetch_assets.py"); continue
		SoftLife._load(kind); var roots := []; var near_foot := 0.0
		for i in SoftLife._meshes[kind].size():
			var me: ArrayMesh = SoftLife._meshes[kind][i]; var ar := me.surface_get_arrays(0); var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var tris: int = ar[Mesh.ARRAY_INDEX].size() / 3
			var most_: int = CROWN_CLOSE if i == 3 and SoftLife.KINDS[kind].has("crown") else LIMIT[i]; if SoftLife.KINDS[kind].has("carpet"): most_ = CARPET[i]
			_res("%s level %d triangles" % [kind, i], tris <= most_ and me.get_surface_count() == 1, "%d of %d" % [tris, most_])
			var nr: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]; if SoftLife.KINDS[kind].has("carpet"): nr = _skin_of(ar)
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]; var good := 0.0; var all := 0.0      # Godot draws a triangle only from the side it turns clockwise
			for t in range(0, ix.size(), 3):
				var f := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]) * (-1.0 if inside else 1.0); all += f.length(); good += f.length() if f.dot(nr[ix[t]] + nr[ix[t + 1]] + nr[ix[t + 2]]) > 0.0 else 0.0
			_res("%s level %d skin faces outward" % [kind, i], good > 0.97 * all, "%.3f of its area" % (good / all))
			var c0: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM0]; var c1: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM1]; var c2: PackedFloat32Array = ar[Mesh.ARRAY_CUSTOM2]; var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]; var hook: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV2] if SoftLife.KINDS[kind].has("crown") else PackedVector2Array()
			if SoftLife.KINDS[kind].has("carpet"): _carpet("%s level %d" % [kind, i], v, nr, ar[Mesh.ARRAY_COLOR], c2, hook)
			if kind == "leather_toadstool":
				var top := [0, 0]; var low := [0, 0]
				for q in v.size():
					if c2[4 * q] > 0.0: continue
					if nr[q].y > 0.5: top[0] += 1; top[1] += int(c1[4 * q + 3] > 0.9)
					elif nr[q].y < -0.2: low[0] += 1; low[1] += int(c1[4 * q + 3] > 0.5)
				_res("%s level %d furred above, bare below" % [kind, i], top[1] >= 0.98 * top[0] and low[1] == 0, "%d of %d above, %d of %d below" % [top[1], top[0], low[1], low[0]])
			if kind == "leather_toadstool":      # its cap has a thick edge that closes round and stands in folds, at every distance; polyps stand on it as far as an eye can part them
				var wide := 0.0; var top_ := -9.0; var low_ := 9.0; var side := 0.0; var edge := 0.0; var arms := {}
				for q in v.size():
					if c2[4 * q] > 0.0: arms[snappedf(uv[q].x, 1e-5)] = true
					else: wide = maxf(wide, Vector2(v[q].x, v[q].z).length())
				for q in v.size():
					if c2[4 * q] > 0.0 or Vector2(v[q].x, v[q].z).length() < 0.80 * wide: continue
					edge += 1.0; side += float(absf(nr[q].y) < 0.6)
					if nr[q].y > 0.0: top_ = maxf(top_, v[q].y); low_ = minf(low_, v[q].y)
				_res("%s level %d edge closes round" % [kind, i], side > 0.12 * edge, "%.0f %% of the rim's points face outward" % (100.0 * side / edge))
				_res("%s level %d edge stands in folds" % [kind, i], top_ - low_ > (0.0 if fault else 0.38) * wide + (9.0 if fault else 0.0), "%.0f mm from its lowest to its highest, cap %.0f mm wide" % [(top_ - low_) * 1000.0, wide * 2000.0])
				if i < 2: _res("%s level %d polyps" % [kind, i], arms.size() >= 300, "%d" % arms.size())
			if SoftLife.KINDS[kind].has("wall") and not SoftLife.KINDS[kind].has("carpet"):      # an anemone's wall stands in the shade of its crown, lies in folds, and is hung over by the arms at its margin
				var cl: PackedColorArray = ar[Mesh.ARRAY_COLOR]; var foot_ := 0.0; var fn := 0; var lip := 0.0; var ln := 0; var wide := 0.0; var rr := []; var hang := 9.0
				for q in v.size(): if c2[4 * q] <= 0.0: wide = maxf(wide, Vector2(v[q].x, v[q].z).length())
				for q in v.size():
					var flat := Vector2(v[q].x, v[q].z)
					if c2[4 * q] <= 0.0:
						if v[q].y < 0.022 and nr[q].y < 0.6: foot_ += cl[q].a; fn += 1; rr.append(flat.length())
						elif flat.length() > 0.93 * wide: lip += cl[q].a; ln += 1
					elif Vector2(c0[4 * q], c0[4 * q + 2]).length() > 0.93 * wide: hang = minf(hang, Vector2(c1[4 * q + 2], c1[4 * q + 3]).dot(Vector2(c0[4 * q], c0[4 * q + 2]).normalized()))
				foot_ /= maxi(fn, 1); lip /= maxi(ln, 1); var dev := 0.0; var mean := 0.0
				for x in rr: mean += x / rr.size()
				for x in rr: dev = maxf(dev, absf(x / mean - 1.0))
				if fault: foot_ = lip
				if i == 0: near_foot = foot_
				if i == 2: _res("%s level 2 foot as dark as close by" % kind, absf(foot_ - near_foot) <= 0.10, "%.2f open, %.2f close by" % [foot_, near_foot])      # three or four rings of points in all: no lip of its own to compare with
				elif SoftLife.KINDS[kind].has("crown"):      # a goblet: its crown hangs far over the lip and shades that, the stone it grips shades its foot, and the wall between them stands in the light
					var mid_ := 0.0; var mn := 0
					for q in v.size(): if c2[4 * q] <= 0.0 and hook[q].y > 0.5 and absf(hook[q].x - 0.5) < 0.16: mid_ += cl[q].a; mn += 1
					mid_ /= maxi(mn, 1); _res("%s level %d wall lit between the shade of its crown and of the stone" % [kind, i], fn > 0 and ln > 0 and mn > 0 and foot_ < mid_ - 0.08 and lip < mid_ - 0.08, "%.2f open at the foot, %.2f half way up, %.2f at the lip" % [foot_, mid_, lip])
				else: _res("%s level %d foot in the shade of its crown" % [kind, i], fn > 0 and ln > 0 and foot_ < 0.70 and foot_ < lip - 0.08, "%.2f open at the foot, %.2f at the lip" % [foot_, lip])
				if i == 0 or i == 3: _res("%s level %d wall lies in folds" % [kind, i], dev > 0.03, "%.0f %% off a plain drum" % (dev * 100.0))
				if hang < 9.0: _res("%s level %d arms hang out over the margin" % [kind, i], hang > 0.6, "%.2f rad at the least" % hang)
			var far := 0.0; var set_ := {}
			for q in v.size():
				var L := c2[4 * q]; if L <= 0.0: continue
				var root := Vector3(c0[4 * q], c0[4 * q + 1], c0[4 * q + 2]); var h := c0[4 * q + 3]; var a := Vector2(c1[4 * q], c1[4 * q + 1]); var b := Vector2(c1[4 * q + 2], c1[4 * q + 3])
				set_[snappedf(uv[q].x, 1e-5)] = root
				var p := root + (Vector3(0.005, 0, 0) if fault else Vector3.ZERO) + curve(a, b, L, h, hook[q] if hook.size() > 0 and not SoftLife.KINDS[kind].has("carpet") else Vector2.ZERO) + turn_to(dir_of(lean(a, b, h, hook[q] if hook.size() > 0 and not SoftLife.KINDS[kind].has("carpet") else Vector2.ZERO)), c2[4 * q + 2], c2[4 * q + 3]); far = maxf(far, p.distance_to(v[q]))
			_res("%s level %d arms stand where the file has them" % [kind, i], far < 0.001, "%.2f mm" % (far * 1000.0)); roots.append(set_)
			var side := PackedInt32Array(); side.resize(8)
			var own := Vector3.ZERO      # (a carpet lies as its rock lets it: round its own middle, not its foot's)
			if SoftLife.KINDS[kind].has("carpet"): for r in set_: own += set_[r] / set_.size()
			for r in set_: side[int(fposmod(atan2(set_[r].z - own.z, set_[r].x - own.x), TAU) / TAU * 7.999)] += 1
			var few: int = Array(side).min(); _res("%s level %d arms all round" % [kind, i], set_.size() < 60 or few > set_.size() / 16.0, "%d arms, %d in the emptiest eighth" % [set_.size(), few])
		if roots.size() > 3:
			var off := 0.0
			for r in roots[3]: off = maxf(off, (roots[3][r] as Vector3).distance_to(roots[0].get(r, Vector3(9, 9, 9))))
			_res("%s close level is the near one, rounder" % kind, off < 0.001 and roots[3].size() == roots[0].size(), "%d arms each, %.2f mm apart" % [roots[3].size(), off * 1000.0])
		for i in 2:
			var worst := 0.0; var share: float = SoftLife.KINDS[kind].share[i]; var n := 0
			for r in roots[i]: if r < share - 1e-4:
				n += 1; worst = maxf(worst, (roots[i][r] as Vector3).distance_to(roots[i + 1].get(r, Vector3(9, 9, 9))))
			_res("%s level %d becomes level %d" % [kind, i, i + 1], worst < 0.001 and n == roots[i + 1].size(), "%d of %d arms stay, %.2f mm" % [n, roots[i].size(), worst * 1000.0])
	var most := 0.0
	for k in 200:
		var a := Vector2.from_angle(k * 2.4) * 1.2; var b := Vector2.from_angle(k * 1.3) * 2.0; var s := 0.0; var p := Vector3.ZERO
		for i in range(1, 41): var q := curve(a, b, 0.1, i / 40.0, Vector2.from_angle(k * 0.7) * 0.5); s += q.distance_to(p); p = q
		most = maxf(most, absf(s / 0.1 - 1.0))
	_res("an arm keeps its length", most < 0.02, "%.2f %%" % (most * 100.0))
	var ends := []
	for hz in [30, 120]:
		var l := SoftLife.new(); root.add_child(l); l.add("anemone_magnifica", Transform3D()); l.add("anemone_magnifica", Transform3D(Basis(), Vector3(2, 0, 0)))
		var on := [true]; l.touch_fn = func(): return [[Vector3(0.1, 0.2, 0), Vector3(0.3, 0.3, 0), 0.05]] if on[0] else []
		var tr := []; var top := 0.0; var other := 0.0
		for i in 12 * hz:
			on[0] = i < hz; l.tick(1.0 / hz); top = maxf(top, l.animals[0].shut); other = maxf(other, l.animals[1].shut)
			if (i + 1) % (hz / 2) == 0: tr.append(l.animals[0].shut)
		ends.append(tr)
		if hz == 120:
			_res("folds in quickly, opens slowly", tr[1] > 0.9 and tr[8] > 0.35 and tr[-1] < 0.1 and top <= 1.0, "%.2f after 1 s, %.2f after 4.5 s, %.2f after 12 s" % [tr[1], tr[8], tr[-1]])
			_res("only the one that was touched", other == 0.0, "the other %.2f" % other)
			_res("a firm foot to bump into", l.find_children("*", "CollisionShape3D", true, false).size() == 2, "2 shapes")
		l.free()
	var d := 0.0
	for i in ends[0].size(): d = maxf(d, absf(ends[0][i] - ends[1][i]))
	_res("the same at 30 and 120 ticks", d < 0.01, "%.4f" % d)
	var small := SoftLife.new(); root.add_child(small); small.add("pulse_xenia", Transform3D(Basis().scaled(Vector3.ONE * 0.25), Vector3.ZERO)); var ps: Array = small.animals[0].parts
	_res("a small one hands over nearer, with no gap", is_equal_approx(ps[0].visibility_range_end, SoftLife.KINDS.pulse_xenia.lod[0] * 0.25) and ps[0].visibility_range_end == ps[1].visibility_range_begin and ps[1].visibility_range_end == ps[2].visibility_range_begin, "%.3f m, %.3f m" % [ps[0].visibility_range_end, ps[1].visibility_range_end])
	small.free()
	var red := SoftLife.dye_of("leather_toadstool", Color("#ff8080")); var dyed := SoftLife.new(); root.add_child(dyed); dyed.add("leather_toadstool", Transform3D(), 0.0, Color("#ff8080")); var worn: Variant = dyed.animals[0].parts[0].get_instance_shader_parameter("dye")
	_res("a colour reaches the shader once made linear, not twice", worn is Vector4 and (worn as Vector4).is_equal_approx(red) and absf(red.y - 0.2159) < 0.001 and red.w > 0.0, str(worn))
	_res("no colour, or a kind that cannot be dyed: its own paint", SoftLife.dye_of("leather_toadstool", Color(0, 0, 0, 0)) == Vector4.ZERO and SoftLife.dye_of("sun_coral", Color("#ff8080")) == Vector4.ZERO, "")
	dyed.free()
	print("SOFT LIFE ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0)
