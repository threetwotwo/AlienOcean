## Soft perch 0.3.0: the seat of a small animal on a soft one (adapters/godot/soft_life.gd): a crab on its anemone. The arms lie against it (SoftLife.sit), its feet hold on to the arms they have pressed down, and it rocks with them in the current.
##   var p := SoftPerch.new(); p.seat(life, number, crab, round, rise, turned)      `round`, `rise`: degrees round (0 = +z) and up from level, as seen from the soft animal's middle; `turned`: how far it looks away from straight out
##   every tick: var by := p.ride()      (it has carried the animal along already; who keeps its place by himself, as ShellMind does, adds `by`)
## Small steps on its seat: floor_at(p) for the body, ground(p) for each foot. When the soft animal folds in it sinks with the arms.
## The arms' curve and how they give way are look/soft_life.gdshader's own, worked out here for the few arms beside it (tests/test_soft_perch.gd holds the two together).
class_name SoftPerch
extends RefCounted

const N := 25; const WIDE := 3.2      # the skin under it is read once, on so many by so many places, so many units to each side
const WATER_TURN := 5.5; const TURN_MAX := 1.05
const PASSES := 6
const PROUD := 0.9      # how much it likes to sit high, where it can be seen
const SHELL := 0.32; const CLAW := 0.24      # units: how thick its shell and a big claw are, half
const REACH := 0.78      # units: how far down a leg reaches to the flesh on the lip of a great anemone
const LOW := [0.06, 0.12, 0.18, 0.24, 0.30, 0.38]      # ... where a foot finds no flesh there it holds on to one of the long arms, low down
const HOLDS := [0.35, 0.45, 0.55, 0.65, 0.75, 0.85, 0.95]      # where along an arm a foot may stand
var at := Vector3.ZERO; var up := Vector3.UP; var look := Vector3(0, 0, 1)      # its seat with the water at rest
var who: Node3D; var high := 0.0      # m from the skin up to its feet
var held := 0; var clear := 0.0       # how many of its feet stand on an arm; m the nearest arm stays off its body and claws (less than 0: one goes through)
var moved := Vector3.ZERO             # how far the current has carried it now
var duck := 0.0                       # m it has let itself down between the arms, its feet still on them
var _to := Transform3D.IDENTITY; var _h := PackedFloat32Array(); var _step := 0.01; var _life: SoftLife; var _o: Dictionary; var _X := Transform3D.IDENTITY; var _k := 1.0; var _tau := 0.8; var _root := 0.0
var _arms: Array = []                 # {root (m, world), foot, tip, len, r, ph}: every arm near enough to matter
var _lip := false                     # it stands on the lip of a great anemone, not on its arms
var _crown: Array = []                # (how a great anemone closes: SoftLife.KINDS crown)
var _tube := 0.008                    # m half as thick as its arms are
var _tops := PackedVector4Array()     # places on the pressed arms' upper side: x, z along the seat, y up, which arm + how far along
var _sight: Array = []
var _told := Vector3.INF
var _sat := {}                        # its place in SoftLife.sitters
var _solid: Array = []                # [a, b, r] in the seat's frame, feet at y = 0
var _asked: Array = []                # the last places asked for, and what was found
var _rode: Array = []                 # the arms its feet stand on
var _rests_w: Array = []; var _sight_w: Array = []      # _solid and _sight in the world, before it is lifted or carried
var _lean: Array = []                 # how far the water's lean carries the mean of its feet: a square law through six leans worked out arm by arm (no more than .1 mm off, SP2), for an open anemone
static var _skins := {}; static var _all := {}

## ... the arms and the bare skin of a kind, read off its near mesh once
static func _read(kind: String) -> void:
	if _skins.has(kind): return
	var m: ArrayMesh = SoftLife._meshes[kind][0]; var q := m.surface_get_arrays(0); var v: PackedVector3Array = q[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = q[Mesh.ARRAY_INDEX]; var c0: PackedFloat32Array = q[Mesh.ARRAY_CUSTOM0]; var c1: PackedFloat32Array = q[Mesh.ARRAY_CUSTOM1]; var c2: PackedFloat32Array = q[Mesh.ARRAY_CUSTOM2]; var hooks: PackedVector2Array = q[Mesh.ARRAY_TEX_UV2] if SoftLife.KINDS[kind].has("crown") else PackedVector2Array()
	var f := PackedVector3Array(); var arms := {}
	for i in range(0, ix.size(), 3): if c2[ix[i] * 4] == 0.0 and c2[ix[i + 1] * 4] == 0.0 and c2[ix[i + 2] * 4] == 0.0: f.append_array([v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]])
	for i in v.size():
		if c2[i * 4] == 0.0: continue
		var root := Vector3(c0[i * 4], c0[i * 4 + 1], c0[i * 4 + 2]); var r := Vector2(c2[i * 4 + 2], c2[i * 4 + 3]).length()
		if not arms.has(root): arms[root] = {"root": root, "foot": Vector2(c1[i * 4], c1[i * 4 + 1]), "tip": Vector2(c1[i * 4 + 2], c1[i * 4 + 3]), "len": c2[i * 4], "ph": c2[i * 4 + 1], "r": r, "hook": hooks[i] if not hooks.is_empty() else Vector2.ZERO}
		else: arms[root].r = maxf(arms[root].r, r)
	var t := TriangleMesh.new(); t.create_from_faces(f); _skins[kind] = t; _all[kind] = arms.values()

static func _dir(b: Vector2) -> Vector3: var m := b.length(); var k := sin(m) / m if m > 1e-4 else 1.0; return Vector3(b.x * k, cos(m), b.y * k)
static func _leant(a: Vector2, b: Vector2, h: float, k: Vector2) -> Vector2: return a.lerp(b, h) + k * (h * h * h)
static func _curve(a: Vector2, b: Vector2, l: float, h: float, k := Vector2.ZERO) -> Vector3: return h * l * (0.173927 * (_dir(_leant(a, b, h * 0.069432, k)) + _dir(_leant(a, b, h * 0.930568, k))) + 0.326073 * (_dir(_leant(a, b, h * 0.330009, k)) + _dir(_leant(a, b, h * 0.669991, k))))
## where an arm's foot goes when a great anemone draws shut like a purse (the shader's to_purse, for the disc)
static func _purse(p: Vector3, c: Array) -> Vector3: var rho := Vector2(p.x, p.z).length(); var q: float = minf(rho / c[3], 1.15); var r: float = c[5] * c[3] * q / maxf(rho, 1e-5); return Vector3(p.x * r, c[6] - c[7] * (1.0 - q * q), p.z * r)
static func _cap(b: Vector2, c: float) -> Vector2: var m := b.length(); return b * (c * tanh(m / c) / m) if m > 1e-5 else b
## how the water leans the arms at this place now (the shader's `bend` before the movers); one sum for all under its feet: they stand a few centimetres apart
func _swayed(root: Vector3) -> Vector2:
	if WaterSway.now.is_empty(): return Vector2.ZERO
	var tau := _tau; var w: Vector3 = _X * root; var d: Vector2 = WaterSway.now[2] * tau; var k: PackedVector4Array = WaterSway.now[0]; var u: PackedVector4Array = WaterSway.now[1]; var s := 1.0 / tau
	for i in k.size(): var e := k[i]; var th := e.x * w.x + e.y * w.z + e.w; var g := (cos(th) * s - e.z * sin(th)) / (s * s + e.z * e.z); d.x += u[i].x * g; d.y += u[i].y * g
	var o := (_X.basis.orthonormalized().inverse() * Vector3(d.x, 0, d.y)); return _cap(Vector2(o.x, o.z) * WATER_TURN, TURN_MAX)
## ... and how it gives way to these bodies [a, b, r] in the world
func _given(q: Dictionary, bend: Vector2, bodies: Array) -> Vector2:
	var b := _X.basis.orthonormalized().inverse(); var o := b * (_X * (q.root as Vector3) - (_to.origin + moved)); var way := Vector2(o.x, o.z) / (Vector2(o.x, o.z).length() + 0.002)
	for k in PASSES:
		var h: float = ([0.55, 0.95, 0.75] if _crown.is_empty() else [0.30, 0.95, 0.60])[k % 3]; var lever: float = h * (0.3 + 0.35 * h) * float(q.len) * _k; var most := 0.0; var go := Vector2.ZERO
		var p: Vector3 = _X * ((q.root as Vector3) + _curve((q.foot as Vector2) + 0.3 * bend, (q.tip as Vector2) + bend, q.len, h, q.hook))
		for g in bodies:
			var v := p - Geometry3D.get_closest_point_to_segment(p, g[0], g[1]); var need: float = float(g[2]) + _tube + 0.0030 - v.length()
			if need > most: most = need; var d := b * v; go = (Vector2.ZERO if g.size() > 3 else Vector2(d.x, d.z) / (Vector2(d.x, d.z).length() + 0.002)) + 1.5 * way; go /= go.length() + 0.01
		bend += go * minf(most / lever, 0.9)
	return bend
## how much is left of an arm that grows under who stands there (the shader's pressed)
func _pressed(root: Vector3) -> float:
	var n_ := up; var least := 1.0
	for g in _bodies():
		var a: Vector3 = g[0]; var ab: Vector3 = (g[1] as Vector3) - a; var v := root - a; v -= n_ * v.dot(n_); ab -= n_ * ab.dot(n_)
		least = minf(least, lerpf(0.02, 1.0, smoothstep(1.15, 2.1, (v - ab * clampf(v.dot(ab) / (ab.dot(ab) + 1e-7), 0.0, 1.0)).length() / (float(g[2]) * (0.55 if g.size() > 3 else 1.0)))))
	return least
func _on(q: Dictionary, bend: Vector2, h: float, f := 0.0) -> Vector3:
	var root: Vector3 = q.root; var foot: Vector2 = (q.foot as Vector2) + 0.3 * bend; var tip: Vector2 = (q.tip as Vector2) + bend; var l: float = q.len
	if f > 0.0:
		if _crown.is_empty(): root *= Vector3(1.0 - 0.30 * f, 1.0 - 0.12 * f, 1.0 - 0.30 * f); foot *= 1.0 - (0.75 - 0.6 * _root) * f; tip *= 1.0 - (1.15 + 0.35 * _root) * f; l *= 1.0 - 0.55 * f
		else: root = root.lerp(_purse(root, _crown), f); foot *= 1.0 - 0.75 * f; tip *= 1.0 - 0.45 * f; l *= 1.0 - 0.38 * f
	return _X * (root + _curve(foot, tip, l, h, q.hook))

func seat(life: SoftLife, which: int, who_: Node3D, round_: float, rise: float, turned := 0.0) -> bool:
	_life = life; _o = life.animals[which]; who = who_; _read(_o.kind); var tm: TriangleMesh = _skins[_o.kind]; _X = life.global_transform * (_o.at as Transform3D); _k = _X.basis.y.length(); _tau = SoftLife.KINDS[_o.kind].tau; _root = float(SoftLife.KINDS[_o.kind].get("rooted", 0.0)); _crown = SoftLife.KINDS[_o.kind].get("crown", []); var unit: float = who.unit * who.size
	var d := Vector3(sin(deg_to_rad(round_)), 0, cos(deg_to_rad(round_))); var way := d * cos(deg_to_rad(rise)) + Vector3.UP * sin(deg_to_rad(rise)); var mid := Vector3(0, 0.09, 0)
	# the skin's lie over the whole of its stand, not of the one fold it touches
	var n := Vector3.ZERO; var p := Vector3.ZERO; var got := 0; var side := d.cross(Vector3.UP); var over := side.cross(way).normalized(); var r := 1.1 * unit / _k
	for i in 12:
		var g := deg_to_rad(30.0 * i); var off := (side * cos(g) + over * sin(g)) * r; var h := tm.intersect_segment(mid + off + way, mid + off - way * 0.05)
		if not h.is_empty(): p += h.position; n += h.normal * signf((h.normal as Vector3).dot(way)); got += 1
	if got < 6: return false
	up = (_X.basis * n.normalized()).normalized(); at = _X * (p / got); look = (_X.basis * d).normalized().rotated(up, deg_to_rad(turned)); look = (look - up * look.dot(up)).normalized()
	_to = Transform3D(Basis(up.cross(look).normalized(), up, look), at); _step = 2.0 * WIDE * unit / (N - 1); _h.resize(N * N); var back := _X.affine_inverse()
	for j in N: for i in N:
		var q := _to * Vector3((i - (N - 1) * 0.5) * _step, 0, (j - (N - 1) * 0.5) * _step); var h := tm.intersect_segment(back * (q + up * unit * 2.0), back * (q - up * unit * 2.5)); _h[j * N + i] = (_X * (h.position as Vector3) - q).dot(up) if not h.is_empty() else -unit * 0.8
	_arms.clear(); _lip = not _crown.is_empty(); for q in _all[_o.kind]: if (_X * (q.root as Vector3)).distance_to(at) < 3.4 * unit + float(q.len) * _k: _arms.append(q.duplicate()); _tube = float(q.r) * _k
	# its own solids, as it stands at rest: the shell, and each big claw
	high = 0.0; _tops.clear(); _solid = [[Vector3(-0.2 * unit, 0.45 * unit, -0.30 * unit), Vector3(-0.2 * unit, 0.50 * unit, 0.25 * unit), SHELL * unit], [Vector3(0.2 * unit, 0.45 * unit, -0.30 * unit), Vector3(0.2 * unit, 0.50 * unit, 0.25 * unit), SHELL * unit]]; who.ground = ground; who.on_soft = true; who.pose(at, look, up, 0.0); var home := _to.affine_inverse()
	for c in who.claws(): var e: Vector3 = home * (c as Vector3); _solid.append([Vector3(e.x * 1.40, maxf(e.y, 0.25 * unit), e.z * 0.60), Vector3(e.x * 0.75, maxf(e.y, 0.2 * unit), e.z + 0.65 * unit), CLAW * unit])      # (from its elbow to the claw's point)
	_sight = [[Vector3(0, 0.55 * unit, 0.60 * unit), Vector3(0, 0.50 * unit, 2.10 * unit), 0.55 * unit]]; for q in _solid.slice(2): _sight.append([(q[0] as Vector3) + Vector3(0, 0.35 * unit, 0), (q[1] as Vector3) + Vector3(0, 0.35 * unit, 0.15 * unit), 0.32 * unit])      # ... and nothing stands before its face
	_rests_w = _solid.map(func(q): return [_to * (q[0] as Vector3), _to * (q[1] as Vector3), q[2]]); _sight_w = _sight.map(func(q): return [_to * (q[0] as Vector3), _to * (q[1] as Vector3), q[2], true])
	if _lip:      # on the lip of a great anemone it stands on the flesh itself, the long arms at its back; those that grow under it are pressed short
		high = 0.0      # the lip is round: as high as its shell and the roots of its claws need to clear it, its feet reach down to the flesh on either side
		for i in 7: for j in 7: high = maxf(high, _height((i - 3) * 0.17 * unit, (j - 3) * 0.20 * unit + 0.15 * unit) - 0.10 * unit)
		for q in _arms: q["whole"] = q.len; q.len = float(q.len) * _pressed(_X * (q.root as Vector3))
		_press(); at += up * high; held = 0; _rode.clear()
		for l in who.legs:
			var h := _hold(Vector3(-float(l.home.x) * who.size, high, -float(l.home.z) * who.size)); var arm: Dictionary = {"foot": Vector2.ZERO, "tip": Vector2.ZERO, "hook": Vector2.ZERO, "len": 0.0, "ph": 0.0, "r": 0.0, "root": back * (_to * (h[1] as Vector3))}; var bend := Vector2.ZERO
			held += int(h[0] >= 0 or float(h[1].y) > high - REACH * unit); if h[0] >= 0: arm = _arms[h[0]]; bend = _given(arm, Vector2.ZERO, _bodies())
			_rode.append([arm, h[2], bend, _on(arm, bend, h[2])])
		_learn(); who.again(); who.pose(at, look, up, 0.0); _sat = life.sit(which); tell(); return true
	# it sinks in until most of its feet find an arm to stand on
	var best := -1e9; var took := 0.0; var feet: Array = who.legs.map(func(l): return Vector3(l.home.x, 0, -l.home.z) * who.size)
	for s in 8:
		high = (0.7 + 0.1 * s) * unit; _press(); var on := 0.0; var gap := 0.0
		for f in feet: var h := _hold(Vector3(-f.x, high, f.z)); on += float(h[0] >= 0); gap += absf(float(h[1].y) - high)
		var mark := on * 1.0 - gap / unit * 1.2 + minf(clear / unit, 0.0) * 6.0 + PROUD * high / unit
		if OS.get_environment("PERCH_LOG") != "": print("high %.1f mm: %d feet hold, mean gap %.1f mm, clear %.1f mm, mark %.2f" % [high * 1000.0, on, gap / feet.size() * 1000.0, clear * 1000.0, mark])
		if mark > best: best = mark; took = high
	high = took; _press(); at += up * high; held = 0; _rode.clear()
	for f in feet: var h := _hold(Vector3(-f.x, high, f.z)); if h[0] >= 0: held += 1; var arm: Dictionary = _arms[h[0]]; var bend := _given(arm, Vector2.ZERO, _bodies()); _rode.append([arm, h[2], bend, _on(arm, bend, h[2])])
	_learn(); who.again(); who.pose(at, look, up, 0.0); _sat = life.sit(which); tell(); return true

## the arms as they lie under it at this height, and what comes too near
func _press() -> void:
	_asked.clear()
	var b := _bodies(); var u: float = who.unit * who.size; _tops.clear(); clear = 1.0
	for i in _arms.size():
		var q: Dictionary = _arms[i]; var bend := _given(q, Vector2.ZERO, b)
		for h in (LOW if _lip else HOLDS):
			var w := _on(q, bend, h); var l := _to.affine_inverse() * w; var r: float = float(q.r) * _k; if maxf(absf(l.x), absf(l.z)) < 2.4 * u and absf(l.y + r - high) < 1.1 * u: _tops.append(Vector4(l.x, l.y + r, l.z, i + h * 0.999))
			if _lip and float(q.len) * _k < 0.04: continue      # (one that is pressed down under it)
			for s in _solid: var o := Vector3(0, high, 0); clear = minf(clear, Geometry3D.get_closest_point_to_segment(l, s[0] + o, s[1] + o).distance_to(l) - float(s[2]) - r)
## [which arm, the place (seat's frame), how far along]: where a foot finds its hold near this place; arm -1 = none, the skin itself
func _hold(p: Vector3) -> Array:
	var u: float = who.unit * who.size; if _lip and _height(p.x, p.z) > high - REACH * u: return [-1, Vector3(p.x, _height(p.x, p.z), p.z), 0.0]      # (the flesh itself, where a leg is long enough)
	var best := 1e9; var r := [-1, Vector3(p.x, _height(p.x, p.z), p.z), 0.0]
	for q in _tops: var s := Vector2(q.x - p.x, q.z - p.z).length() + 0.7 * absf(q.y - high) + 0.8 * maxf(q.y - high - 0.25 * u, 0.0); if s < best: best = s; r = [int(q.w), Vector3(q.x, q.y, q.z), fposmod(q.w, 1.0)]
	return r if best < 0.75 * u else [-1, Vector3(p.x, maxf(_height(p.x, p.z), high - 0.5 * u), p.z), 0.0]
func _height(x: float, z: float) -> float:
	var i := clampf(x / _step + (N - 1) * 0.5, 0.0, N - 1.001); var j := clampf(z / _step + (N - 1) * 0.5, 0.0, N - 1.001); var i0 := int(i); var j0 := int(j); var u := i - i0; var v := j - j0
	return lerpf(lerpf(_h[j0 * N + i0], _h[j0 * N + i0 + 1], u), lerpf(_h[(j0 + 1) * N + i0], _h[(j0 + 1) * N + i0 + 1], u), v)
## what ShellAnimal.ground asks: where a foot comes down
func ground(p: Vector3, _up: Vector3) -> Vector3:
	var q := _to.affine_inverse() * (p - moved); if _tops.is_empty(): return _to * Vector3(q.x, _height(q.x, q.z) + high, q.z) + moved
	for c in _asked: if q.distance_squared_to(c[0]) < 1e-6: return _to * (c[1] as Vector3) + moved      # (a standing foot asks the same thing every time)
	var r: Vector3 = _hold(q)[1]; _asked.push_front([q, r]); if _asked.size() > 12: _asked.pop_back()
	return _to * r + moved

## What the arms give way to: its shell and its claws (LeafMovers.parts_fn)
func parts() -> Array: var o := up * (high - duck) + moved; return _rests_w.map(func(s): return [s[0] + o, s[1] + o, s[2]])

func _bodies() -> Array: var o := up * (high - duck) + moved; return parts() + _sight_w.map(func(s): return [s[0] + o, s[1] + o, s[2], true])
## It has moved: the arms are told where it is now. seen(false): nobody is near enough to see it, so they stand as if it were not there
func tell() -> void:
	var a := at + moved - up * duck; if a.distance_squared_to(_told) > 1e-10: _told = a; _sat.said = rests()
func seen(yes: bool) -> void: _told = Vector3.INF; _life.sit_on(_sat, yes)
## What the soft animal's skin is told (SoftLife.sit): who the arms lie against, and what shades them, its feet too
func rests() -> Dictionary:
	var a := PackedVector4Array(); var b := PackedVector4Array(); var m := _to.origin + moved; var far := 0.0; var o := up * (high - duck) + moved      # (its middle on the skin: the arms lean away from there)
	for q in _rests_w: var u: Vector3 = q[0] + o; var v: Vector3 = q[1] + o; a.append(Vector4(u.x, u.y, u.z, q[2])); b.append(Vector4(v.x, v.y, v.z, 1.0)); far = maxf(far, maxf(u.distance_to(m), v.distance_to(m)) + float(q[2]))
	for q in _sight_w: var u: Vector3 = q[0] + o; var v: Vector3 = q[1] + o; a.append(Vector4(u.x, u.y, u.z, q[2])); b.append(Vector4(v.x, v.y, v.z, 2.0))
	for f: Vector3 in who.feet(): if a.size() < 14: a.append(Vector4(f.x, f.y, f.z, 0.002)); b.append(Vector4(f.x, f.y, f.z, 0.0)); far = maxf(far, f.distance_to(m))
	return {"a": a, "b": b, "bound": Vector4(m.x, m.y, m.z, far + 0.03), "tube": _tube / _k, "up": up}

## The arms under its feet have moved, with the water or because the soft animal folds in: it goes along. Returns how far since the last time
func ride() -> Vector3:
	if _rode.is_empty(): return Vector3.ZERO
	var w := _swayed(_rode[0][0].root); var x: float = _o.shut; var to: Vector3
	if x > 0.0 or _lean.is_empty(): to = carried(w, x * x * (3.0 - 2.0 * x))
	else: to = _lean[0] + _lean[1] * w.x + _lean[2] * w.y + _lean[3] * (w.x * w.x) + _lean[4] * (w.y * w.y) + _lean[5] * (w.x * w.y)
	var by := to - moved; moved = to; who.carry(Transform3D(Basis.IDENTITY, by)); return by
## the mean of its feet, arm by arm: how far from where they stand in still water when it leans by w and is shut by f
func carried(w: Vector2, f: float) -> Vector3:
	var sum := Vector3.ZERO; for q in _rode: sum += _on(q[0], (q[2] as Vector2) + w, q[1], f) - (q[3] as Vector3)
	return sum / _rode.size()
func _learn() -> void:
	var e := TURN_MAX * 0.5; var o := carried(Vector2.ZERO, 0.0); var a := carried(Vector2(e, 0), 0.0); var b := carried(Vector2(-e, 0), 0.0); var c := carried(Vector2(0, e), 0.0); var d := carried(Vector2(0, -e), 0.0); var g := carried(Vector2(e, e), 0.0)
	var xx := ((a + b) * 0.5 - o) / (e * e); var yy := ((c + d) * 0.5 - o) / (e * e); _lean = [o, (a - b) / (2.0 * e), (c - d) / (2.0 * e), xx, yy, (g - a - c + o) / (e * e)]
## for a body that shuffles about on its seat
func floor_at(p: Vector3) -> Vector3: var q := _to.affine_inverse() * (p - moved); return _to * Vector3(q.x, high - duck, q.z) + moved
## does the soft animal draw in just now
func folding() -> bool: return float(_o.shut) > 0.25
func on_lip() -> bool: return _lip
func pose(dt: float) -> void: who.pose(at + moved, look, up, dt)
