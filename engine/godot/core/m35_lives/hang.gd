## M35 Lives, the hanging cloud 0.2.0 (ecosystem thread, 28 Dec 2026): glassy sweepers, hundreds of small silver fish that hang in the shade under a roof by day. Nobody leads. Each fish knows:
##   its spot     somewhere in the shade, a body and more from the next one; the water rocks it to and fro, neighbours together, so slow waves go through the cloud and it glints
##   her          it gives way by as much as she needs and no more: the cloud opens round her and closes behind her (reach() of core/m08_wary); the longer she is gentle, the nearer they stay
##   a rush       it goes for the dark with those round it, and comes back one after another once it is quiet
## Real: sweepers (Parapriacanthus, Pempheris) hang in caves and under ledges by day and part round a diver (FishBase; plans/cave_life/CAVE_LIFE.md). Numbers marked DEFAULT are our estimate.
## Engine-free, seeded, fixed step. The place is an egg of free water: middle and half widths.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const DEF := {"n": 400, "core": 0.42, "gap": 0.17, "sway": 0.28, "sway_s": 13.0, "wave_m": 3.2, "part_m": 0.75, "calm": 0.4, "quick": 1.3, "burst": 2.4, "fid_m": 1.6, "still_k": 0.3, "rush_k": 2.2, "trust_s": 20.0, "hold_s": [2.5, 9.0], "dark": [0.0, 0.4, 0.0], "edge": 1.35, "looks": 0.3}      # (looks: rad each turns about where they all look, neighbours together)
var p := {}
var n := 0
var mid := Vector3.ZERO; var wide := Vector3.ONE
var pos := PackedVector3Array(); var vel := PackedVector3Array(); var home := PackedVector3Array(); var faces := PackedVector3Array()
var flees := PackedByteArray()
var t := 0.0
var trust := 0.0
var busy := true                        # she is near enough to matter, or some of them still hide: false = all only hang there and rock
var face := Vector3(1, 0, 0)            # they look out into the open water
var _turn := 0; var _aim := PackedVector3Array(); var _keen := PackedFloat32Array(); var _hold := PackedFloat32Array(); var _ph := PackedFloat32Array(); var _rng := RandomNumberGenerator.new()

func setup(mid_: Vector3, wide_: Vector3, face_: Vector3, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); mid = mid_; wide = wide_; face = Vector3(face_.x, 0, face_.z).normalized(); n = int(p.n); _rng.seed = seed_
	for i in n:
		var best := mid; var far := -1.0
		for k in 10:                                     # a free spot: the one of ten that is farthest from all others, so nobody hangs in anybody
			var d := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * pow(_rng.randf(), float(p.core)); var q := mid + d * wide; var near := INF
			for h in home: near = minf(near, h.distance_squared_to(q))
			if near > far: far = near; best = q
			if far > pow(float(p.gap) * 1.6, 2.0): break
		home.append(best); pos.append(best); vel.append(Vector3.ZERO); _aim.append(Vector3.ZERO); _keen.append(2.5); _hold.append(0.0); _ph.append(_rng.randf() * TAU); flees.append(0); faces.append(face)
	for i in n: pos[i] = rocked(i)      # they begin where the water has carried them, not in the middle of their sway: all set off at once to catch up with it

## Where the water carries a spot now: a slow wave that goes through the cloud, so that neighbours move together.
func rocked(i: int) -> Vector3:
	var h := home[i]; var w := TAU / float(p.sway_s); var a := (h.x + 0.6 * h.z) * TAU / float(p.wave_m) * 0.5
	return h + Vector3(sin(w * t + a), 0.45 * sin(w * 1.31 * t + a * 1.2 + 1.0), cos(w * 0.83 * t + a)) * float(p.sway) + Vector3(sin(t * 0.9 + _ph[i]), sin(t * 1.1 + _ph[i] * 2.0), cos(t * 0.8 + _ph[i])) * 0.03

func step(dt: float, her: Vector3, her_v: float) -> void:
	# they think in turns: every second one a tick while she is near, every fourth while she is not; all of them swim on every tick (420 at once cost 0.6 ms, more than all else that lives in the cave)
	t += dt; var reach := Wariness.reach(her_v, trust, p); var fast := her_v > float(p.calm_v); var near := INF; var gone := 0; var part := float(p.part_m) * lerpf(1.0, 0.7, trust); var d: Array = p.dark; var dark := mid + Vector3(float(d[0]), float(d[1]), float(d[2]))
	var close := her.distance_to(mid) < maxf(wide.x, wide.z) + reach + 2.0
	var slow := 1.0 - exp(-2.5 * dt); var soon := 1.0 - exp(-7.0 * dt)
	for i in n: vel[i] = vel[i].lerp(_aim[i], soon if _keen[i] > 3.0 else slow); pos[i] += vel[i] * dt; gone += int(_hold[i] > 0.0)
	busy = close or gone > 0
	var every := 2 if close else 4; var h := dt * every; _turn = (_turn + 1) % every
	# what is the same for all of them is worked out once a tick, not once a fish: two fifths of the time went into reading it (29 Dec)
	var calm: float = p.calm; var rim := wide * float(p.edge); var looks := float(p.looks); var sway := float(p.sway); var w := TAU / float(p.sway_s); var k := TAU / float(p.wave_m) * 0.5
	var w1 := w * t; var w2 := w * 1.31 * t; var w3 := w * 0.83 * t; var t1 := t * 0.9; var t2 := t * 1.1; var t3 := t * 0.8; var y1 := t * 0.35; var y2 := t * 0.6
	for i in range(_turn, n, every):
		var me := pos[i]; var top := calm; flees[i] = 0; var hm := home[i]; var a := (hm.x + 0.6 * hm.z) * k; var ph := _ph[i]
		var to := hm + Vector3(sin(w1 + a), 0.45 * sin(w2 + a * 1.2 + 1.0), cos(w3 + a)) * sway + Vector3(sin(t1 + ph), sin(t2 + ph * 2.0), cos(t3 + ph)) * 0.03      # rocked(i)
		if close:
			var off := me - her; var l := off.length(); near = minf(near, l)
			if fast and l < reach * (0.7 + 0.6 * fmod(_ph[i], 1.0)): _hold[i] = _rng.randf_range(p.hold_s[0], p.hold_s[1])
			var keep := part + 0.25 * fmod(_ph[i] * 3.0, 1.0)
			var spot := to - her; var sl := spot.length()
			if sl < keep: to = her + (spot / maxf(sl, 0.05) + off / maxf(l, 0.05)).normalized() * keep      # its own spot is where she is: the nearest one beside her
			if l < keep: to = to.lerp(her + off / maxf(l, 0.05) * keep * 1.3, 0.8); top = p.quick
		if _hold[i] > 0.0:
			_hold[i] -= h
			var tight := dark + (home[i] - mid) * 0.62; to = tight + (tight - her).normalized() * 0.8; top = lerpf(p.quick, p.burst, clampf(_hold[i] / float(p.hold_s[0]), 0.0, 1.0)) if me.distance_to(to) > 0.3 else float(p.calm); flees[i] = int(me.distance_to(to) > 0.5)
		var o := (to - mid) / rim; if o.length_squared() > 1.0: to = mid + o.normalized() * rim      # no farther out than the free water goes
		var go := (to - me).limit_length(1.0); _aim[i] = go * minf(top / maxf(go.length(), 1e-3), 2.2); _keen[i] = 7.0 if top > calm else 2.5
		faces[i] = face.rotated(Vector3.UP, looks * (sin(y1 + (hm.x + hm.z) * 0.9) + 0.4 * sin(y2 + ph)))
	trust = Wariness.company(trust, near, her_v, float(gone) / n, dt, p)

var middle: Vector3:                    # (as a colony of core/m08_wary says it)
	get: return mid
var out: PackedFloat32Array:            # 1 = hangs in the open, 0 = gone into the dark (as a colony says it)
	get:
		var o := PackedFloat32Array(); o.resize(n)
		for i in n: o[i] = 0.0 if _hold[i] > 0.0 else 1.0
		return o
## Share of them that hangs in the open: 1 undisturbed, 0 all gone into the dark (as a colony says it).
func out_share() -> float: return 1.0 - gone_share()
func gone_share() -> float:
	var g := 0
	for h in _hold: g += int(h > 0.0)
	return float(g) / n

## What a camera would film: the one nearest the middle of its view.
func focus(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best := INF; var at := -1
	for i in range(0, n, 5):
		var to := pos[i] - eye; var l := to.length(); if l < 0.3 or fwd.dot(to) / l < 0.5: continue
		var q := l * (1.0 + 3.0 * acos(clampf(fwd.dot(to) / l, -1.0, 1.0))); if q < best: best = q; at = i
	return {} if at < 0 else {"pos": pos[at], "vel": vel[at], "radius": 0.4, "calm": out_share(), "doing": "pouring into the dark" if gone_share() > 0.4 else "opening round her" if eye.distance_to(pos[at]) < 1.5 else "hanging in the shade"}
