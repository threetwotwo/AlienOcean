## What the sound hears of the game 1.3.0 (2 Jan 2027, sound thread): once a tick it turns the game into plain numbers and happenings for core/m41_sound/sound_mind.gd.
## It only reads. Nothing here knows a decibel; how a thing sounds is in core/m41_sound/recipes.json.
class_name SoundEar
extends RefCounted

const NEAR_FISH := 4.0        # m: fish nearer than this are felt
static var NEW := OS.get_environment("AO_SOUND_NEW") in ["1", "touch"]      # with the sounds that wait for Gary's yes (recipes.json, "not_yet")
static var PULL := 0.62 if NEW else 0.85            # m/s a hand goes past her body when a stroke begins to be heard (0.85 is a fifth of a second after the arms have begun to close; 0.62 waits for his yes)
const KICK := 0.75
var numbers := {}
var said: Array = []           # what happened this tick: [cue, where, its numbers]
var eye := Transform3D()       # where the ears are: the lens
var her := {"head": Vector3.ZERO, "her": Vector3.ZERO, "hand": Vector3.ZERO, "atlas": Vector3.ZERO, "touch": Vector3.ZERO, "ship": Vector3.ZERO, "ship_l": Vector3.ZERO, "ship_r": Vector3.ZERO, "board": Vector3.ZERO, "ring": Vector3.ZERO, "door": Vector3.ZERO}      # (board: what her hands work in the ship; ring: the water in its floor)
const ShipEar := preload("res://adapters/godot/ship_ear.gd"); var ship := ShipEar.new()
var atlas_fn := func(): return null      # who the small robot is (Atlas), null = not here
var girl = null; var bubbles = null; var schools: Array = []; var kit = null      # kit: her hand camera (field_kit.gd)
var hour_fn := func() -> float: return 12.0
var force_fn := func() -> float: return 2.0
var wave_fn := func(_x: float, _z: float) -> float: return 0.0      # m: the drawn wave over (or under) the still sea there
var gale_fn := func() -> float: return 2.0      # Beaufort: the wind the sea is drawn by (force_fn was never given the game's wind: every storm was heard as a light breeze. What Gary approved was heard with it at 2, so it stays, and the storm's own share follows this one)
var beasts_fn := func() -> Array: return []      # the big animals of the place: [[where, how long (m)], ...], always in the same order
var roof_fn := func() -> float: return 0.0      # 0 to 1: how much of the sky over the ear is rock (SkyShare, in levels with a roof)
var rain_fn := func() -> float: return 0.0      # 0 to 1: how hard it rains round the lens (adapters/godot/rain.gd, hard())
var rng := RandomNumberGenerator.new()
var _k := 0; var _phase := -1.0; var _limb := {}; var _was_yaw := 0.0; var _entry := {}; var _over := false; var _have := false; var _top := []; var _reef := 0.6; var _rays := PackedFloat32Array([1, 1, 1, 1, 1])
var _fish := {}; var _heads := {}; var _calm_v := 0.0; var _nth := 0; var _up_v := 0.0; var _head_y := 0.0

func _init() -> void: rng.seed = 7
func say(cue: String, at := Vector3.INF, with := {}) -> void: said.append([cue, at, with])

func tick(dt: float, t: float, s) -> void:
	said = []; _k += 1; var e := eye.origin; var wy: float = s.water_y(e.x, e.z) + wave_fn.call(e.x, e.z); var N := numbers
	N.deep = clampf(wy - e.y, -20.0, 400.0); N.at_top = Vector3(e.x, wy, e.z); N.at_ear = e; _swell(wy, t)
	if _k % 60 == 1: N.gale = gale_fn.call()
	if _k % 6 == 1: _around(s, e); N.night = _night(hour_fn.call()); N.force = force_fn.call()
	N.reef = _reef; _cave(dt, s, e)
	if girl != null and not girl.pose.is_empty(): _her(dt, t, s); if NEW: _touch(dt, s)
	_atlas(dt, t); ship.tick(dt, t, self)
	_rain(s)
	look(dt); _camera(); _animal(e)
	_air(e)
	if _k % 6 == 3: _life(e)
	if _k % 4 == 1: _beasts(t, e)
	_goes_in(t)
	# what goes on for long without a change is heard less and less: 0 fresh, 1 when nothing has happened for half a minute. A change of pace, a leap or a jet wakes the ear again
	var stir := absf(float(N.get("speed", 0.0)) - _calm_v) > 0.8 or float(N.get("jet_want", 0.0)) > 0.0 or said.any(func(q): return q[0] in ["goes in", "comes out", "school turns"]); _calm_v = lerpf(_calm_v, float(N.get("speed", 0.0)), 1.0 - exp(-dt / 2.0))
	N.used = maxf(float(N.get("used", 0.0)) - dt / 1.5, 0.0) if stir else minf(float(N.get("used", 0.0)) + dt / 30.0, 1.0)

# ------------------------------------------------------------------ the picture leads (Gary, 29 Dec: "let the picture lead the sounds")
##   numbers   her_big (her height as a share of the picture's), atlas_seen (0 out of the picture or a speck, 1 when he fills a third of it), sky (share of the picture over the horizon: the bright skin
##             of the sea), atlas_leads (0 to 1: he is seen and moves, or shows her something: then the eye is on him and the rest steps back)
var fov := 74.0; var _spot := Vector2.INF
## 1 inside the picture, 0 out of it, with a soft edge
static func inside(cam: Transform3D, p: Vector3, fov_: float) -> float:
	var v := cam.affine_inverse() * p; if v.z > -0.05: return 0.0
	var k := tan(deg_to_rad(fov_) * 0.5) * -v.z; return 1.0 - smoothstep(0.85, 1.4, maxf(absf(v.x) / (k * 1.78), absf(v.y) / k))
func look(dt: float) -> void:
	var N := numbers; var half := tan(deg_to_rad(fov) * 0.5); var h := eye.affine_inverse() * (her.her as Vector3); var c := 1.0 - exp(-dt / 0.25)
	N.her_big = lerpf(float(N.get("her_big", 0.5)), 0.46 if eye.origin.distance_to(her.head) < 0.7 else clampf(1.1 / (2.0 * half * maxf(-h.z, 0.4)), 0.0, 1.5) if h.z < 0.0 else 0.2, c)      # (through her own eyes she is as near as can be)
	N.sky = clampf((asin(clampf(-eye.basis.z.y, -1.0, 1.0)) + deg_to_rad(fov) * 0.5) / deg_to_rad(fov), 0.0, 1.0)
	var a := eye.affine_inverse() * (her.atlas as Vector3); var deep := maxf(-a.z, 0.3); var seen := inside(eye, her.atlas, fov) * clampf(0.95 / (2.0 * half * deep) / 0.33, 0.0, 1.3) if float(N.get("atlas", 0.0)) > 0.0 else 0.0
	var spot := Vector2(a.x, a.y) / (half * deep); var sweep := (spot - _spot).length() / dt if _spot != Vector2.INF and dt > 0.0 else 0.0; _spot = spot
	N.atlas_seen = lerpf(float(N.get("atlas_seen", 0.0)), seen, c); var shows := float(N.get("atlas_scan", -1.0)) >= 0.0 or float(N.get("atlas_cast", -1.0)) >= 0.0
	N.atlas_leads = lerpf(float(N.get("atlas_leads", 0.0)), 1.0 if shows else clampf(seen, 0.0, 1.0) * clampf(minf(sweep, 4.0) * 0.8 + float(N.get("atlas_turn", 0.0)) * 0.12, 0.0, 1.0), c)

## her hand camera comes up to her eye, goes down again, and has what it wanted: filming (0 to 1)
var _filming := false
func _camera() -> void:
	if kit == null or not is_instance_valid(kit): return
	var c = kit.cam_core; numbers.filming = float(c.blend)
	if bool(c.up) != _filming: _filming = c.up; say("camera up" if _filming else "camera down", her.head)
	if not c.finished.is_empty(): say("clip done", her.head)
## The animal that fills most of the picture is heard to swim: each beat of its tail as it is drawn, as loud as it is large there. fish_big: its length as a share of the picture's height
var _star = null; var _star_i := -1; var _star_half := -1
func _animal(e: Vector3) -> void:
	var half := tan(deg_to_rad(fov) * 0.5)
	if _k % 6 == 5:
		var best := 0.1; _star = null
		for s in schools:
			if not is_instance_valid(s) or not s.is_visible_in_tree(): continue
			var X: Array = s._xf; var long := float(s.params.get("bl_m", 0.0))
			for i in mini(X.size(), 400):
				var p: Vector3 = X[i].origin; var d := p.distance_to(e); if d > 9.0 or long / (2.0 * half * d) < best: continue
				var big := inside(eye, p, fov) * long / (2.0 * half * maxf(d, 0.3)); if big > best: best = big; _star = s; _star_i = i
		numbers.fish_big = best if _star != null else 0.0
	if _star == null or not is_instance_valid(_star) or _star_i >= _star._swim_ph.size(): _star_half = -1; return
	var now := int(float(_star._swim_ph[_star_i]) / PI) + 2 * _star_i
	if _star_half >= 0 and now != _star_half: say("fish beats", _star._xf[_star_i].origin, {"big": float(numbers.fish_big), "hard": float(_star.look_amp[_star_i]) if _star_i < _star.look_amp.size() else 1.0})
	_star_half = now

# ------------------------------------------------------------------ the place
static func _night(h: float) -> float: h = fposmod(h, 24.0); return 1.0 - smoothstep(4.8, 6.5, h) if h < 12.0 else smoothstep(17.5, 19.2, h)
## the sea over the ear lifts and falls: its speed, taken over a quarter of a second (its height comes once a picture, not once a tick)
func _swell(wy: float, t: float) -> void:
	_top.append(Vector2(t, wy))
	while _top.size() > 2 and t - _top[0].x > 0.27: _top.pop_front()
	var v: float = (wy - _top[0].y) / maxf(t - _top[0].x, 0.02) if _top.size() > 3 and is_finite(wy) and is_finite(_top[0].y) else 0.0
	numbers.swell = clampf(v, -3.0, 3.0); numbers.lift = maxf(absf(v), float(numbers.get("lift", 0.0)) * 0.995)
## how close rock, coral and ground are about the ear: five short looks, one at a time
func _around(s, e: Vector3) -> void:
	if s.get("world") == null: return
	var i := (_k / 6) % 5; var to: Vector3 = [Vector3.DOWN, eye.basis.x, -eye.basis.x, -eye.basis.z, eye.basis.z][i] * 10.0; to.y = minf(to.y, -1.5)
	var h: Dictionary = s.world.ray(e, e + to); _rays[i] = e.distance_to(h.position) / 10.0 if not h.is_empty() else 1.0
	var a := Array(_rays); a.sort(); var near: float = 1.0 - (a[0] * 0.5 + a[1] * 0.3 + a[2] * 0.2); _reef += (near - _reef) * 0.12

## a room of rock: what she hears in it is the room's, and the sea outside comes in by its doors
##   numbers   cave (0 open sea, 1 rock overhead), hall (m from the ear to its walls, 0 in the open), door (m to the nearest open water it has found)
##   her.door  the way to that open water. A look a tick, in turn round the level, as far as it reaches; somewhere along it a second one straight up: where that meets no rock the sea is open
##   happens   air gathers {size} (a bubble of hers comes to a pool of air under the roof)
const ROOF := [0.55, 0.92]     # under canyon walls and big trees up to half of the sky is gone: no cave yet
const LEDGE := 6.0; const LOOKS := 12; const FAR := 40.0; const DOORS := 16
var _ring := PackedFloat32Array(); var _wide := 10.0; var _doors := PackedVector3Array(); var _pools := {}
func _cave(dt: float, s, e: Vector3) -> void:
	var N := numbers; var roof := smoothstep(ROOF[0], ROOF[1], roof_fn.call()); var c := 1.0 - exp(-dt / 0.6); if roof <= 0.0 and float(N.get("cave", 0.0)) < 0.01 or s.get("world") == null: N.cave = 0.0; N.hall = 0.0; N.door = 0.0; her.door = e; _ring.clear(); return
	if _ring.is_empty(): _ring.resize(LOOKS); _ring.fill(0.0); _wide = 10.0; _doors.clear()
	var i := _k % LOOKS; var a := TAU * (i + fposmod(_k / LOOKS * 0.382, 1.0)) / LOOKS; var d := Vector3(cos(a), 0.0, sin(a)); var h: Dictionary = s.world.ray(e, e + d * FAR); _ring[i] = e.distance_to(h.position) if not h.is_empty() else FAR
	var p := e + d * lerpf(minf(1.5, _ring[i] * 0.5), _ring[i] * 0.95, pow(fposmod(_k * 0.618, 1.0), 2.0)); var up: float = s.water_y(p.x, p.z) - p.y
	if up > 0.0 and s.world.ray(p, p + Vector3.UP * up).is_empty():
		_doors.append(p); if _doors.size() > DOORS: _doors.remove_at(0)
	var sum := 0.0; var way := Vector3.ZERO; var near := FAR
	for r in _ring: sum += minf(r, 15.0)
	for q in _doors: var l := maxf(e.distance_to(q), 1.0); way += (q - e) / (l * l * l); near = minf(near, l)
	N.cave = lerpf(float(N.get("cave", 0.0)), roof * smoothstep(1.5, LEDGE, near), c)      # (right beside open water a roof is only a ledge)
	_wide = lerpf(_wide, sum / LOOKS, 1.0 - exp(-dt / 0.8)); N.hall = _wide * N.cave; N.door = lerpf(float(N.door) if float(N.get("door", 0.0)) > 0.0 else near, near, 1.0 - exp(-dt / 0.8))
	var to := e + way.normalized() * 9.0 if not way.is_zero_approx() else e; her.door = (her.get("door", to) as Vector3).lerp(to, 1.0 - exp(-dt / 0.8))
	if bubbles == null or bubbles.get("roof") == null: return
	for q in bubbles.roof.pools:
		if q.hits.is_empty() or _pools.get(q.get_instance_id(), -1.0) == q.hits[0][1]: continue
		_pools[q.get_instance_id()] = q.hits[0][1]; say("air gathers", q.hits[0][0], {"size": float(q.hits[0][2])})
	if _pools.size() > 60: _pools.clear()

## rain: the number the picture draws it by. It falls on the sea (deep says on which side of it the ear is), on her head when that is out of the water, and on the ship's glass when that is
##   numbers   rain (0 to 1), her_up (m her crown is out of the water, 0 under it), ship_up (m the ship's middle stands over the water: the top of its glass comes out at -1.26)
const CROWN := 0.16      # m her crown lies over the middle of her head
func _rain(s) -> void:
	var N := numbers; N.rain = clampf(rain_fn.call(), 0.0, 1.2); N.at_head = her.head; N.her_up = maxf(CROWN - float(N.get("her_deep", 1.0)), 0.0) * (1.0 - float(N.get("aboard", 0.0)))
	var p: Vector3 = her.ship; N.ship_up = p.y - s.water_y(p.x, p.z) - wave_fn.call(p.x, p.z) if N.rain > 0.0 and float(N.get("ship", 0.0)) > 0.0 else -9.0

# ------------------------------------------------------------------ her
func _her(dt: float, _t: float, s) -> void:
	var o: Dictionary = girl.pose; var sw = girl.body.motor.swimmer; var v: Vector3 = sw.vel; var head: Vector3 = o.headMat.origin; var mid: Vector3 = o.pelvisMat.origin if o.has("pelvisMat") else head
	var bo: Dictionary = girl.brig.brain_out; var N := numbers; her.head = head; her.her = mid; N.at_her = mid
	var wy: float = s.water_y(head.x, head.z); N.her_deep = clampf(wy - head.y, -20.0, 400.0); var c := 1.0 - exp(-dt / 0.12)
	N.speed = lerpf(float(N.get("speed", 0.0)), v.length(), c); N.jet = float(sw.jet_n) if sw.jets else 0.0; N.jet_want = float(sw.jet_want) if sw.jets else 0.0
	var yaw := atan2(-v.x, -v.z); N.turn = lerpf(float(N.get("turn", 0.0)), absf(angle_difference(_was_yaw, yaw)) / dt if v.length() > 0.5 else 0.0, c * 0.4); _was_yaw = yaw
	# breath: in as its round begins, out from two fifths of it on
	var ph := float(bo.get("breathPhase", 0.0)); var long := TAU / maxf(float(bo.get("breathRate", 1.4)), 0.2); N.work = float(bo.get("exertion", 0.0)); var with := {"amp": float(bo.get("breathAmp", 1.0)), "work": N.work}
	if _phase >= 0.0:
		if ph < _phase - 0.4: with["long"] = long * 0.4; say("breath in", head, with)
		elif ph >= 0.4 and _phase < 0.4: _nth = 0; with["long"] = long * 0.55; say("breath out", head, with)
	_phase = ph
	# in the ship's cabin the sea is outside: aboard 0 to 1
	var act = girl.body.motor.act; var in_ship: bool = act.kind == "aboard" and act.holding(); N.aboard = move_toward(float(N.get("aboard", 0.0)), 1.0 if in_ship else 0.0, dt / 0.7)
	if in_ship: N.turn = 0.0; N.jet = 0.0; N.jet_want = 0.0; N.speed = minf(N.speed, 3.0); _limb.clear(); _over = N.her_deep < 0.0; _have = false; return
	N.pull = 0.0
	# arms and legs: each sounds as it starts to push the water, as loud as its last push was strong
	if o.has("armL") and o.has("legL"):
		var chest: Vector3 = o.chestMat.origin if o.has("chestMat") else mid
		numbers.pull = 0.0
		for k in 4: _push(["armL", "armR", "legL", "legR"][k], o.armL.eff if k == 0 else o.armR.eff if k == 1 else o.legL.ik.eff if k == 2 else o.legR.ik.eff, chest if k < 2 else mid, dt, s, float(N.jet))
	if sw.sprint_burst_cd > _burst + 0.01 and not sw.jets: say("burst away", mid)
	_burst = sw.sprint_burst_cd
	# out of the water
	_up_v = lerpf(_up_v, (head.y - _head_y) / dt if _have else 0.0, 0.3); _head_y = head.y
	var over: bool = N.her_deep < -0.05 if not _over else N.her_deep < 0.03
	if _have and over and not _over and _up_v > 0.35: say("comes out", Vector3(head.x, wy, head.z), {"size": clampf((_up_v - 0.2) / 4.5, 0.05, 1.0)})
	_over = over; _have = true
var _burst := 0.0
func _push(id: String, p: Vector3, from: Vector3, dt: float, s, jet: float) -> void:
	var L: Dictionary = _limb.get_or_add(id, {"p": p - from, "v": 0.0, "top": 1.0, "on": false}); var rel := p - from; var v := ((rel - (L.p as Vector3)) / dt).length(); L.p = rel
	if v > 12.0: return      # she was set down elsewhere
	L.v = lerpf(L.v, v, 0.35); var arm := id.begins_with("arm"); var mark := PULL if arm else KICK; if arm: numbers.pull = maxf(float(numbers.get("pull", 0.0)), L.v)
	if L.on:
		L.peak = maxf(L.peak, L.v)
		if L.v < mark * 0.6: L.on = false; L.top = lerpf(L.top, L.peak, 0.6)
	elif L.v > mark:
		L.on = true; L.peak = L.v; if p.y > s.water_y(p.x, p.z) - 0.05: return
		if arm: her.hand = p; say("stroke", p, {"pull": lerpf(L.top, L.v, 0.35)})
		elif jet < 0.4: say("kick", p, {"kick": lerpf(L.top, L.v, 0.35)})

# ------------------------------------------------------------------ what she touches, and what she wears (Gary, 29 Dec: "What makes a good foley")
## Read off the drawn pose, whoever moved the hand: a palm or a sole that comes to lie on something, slides along it, goes in among the leaves; the folds of her suit as an arm or a leg bends; her pack as it swings on its straps.
##   numbers   pull (m/s her faster arm goes past her body), rub_sand, rub_rock (m/s a hand or a foot slides along it), in_grass (0 to 1: how far she is in among the leaves), grass_go (m/s of her that goes through them)
##   happens   hand on sand, hand on rock, foot on sand, foot on rock {hard: m/s it comes down with}, hand in grass {fast}, suit moves {fold: how fast it bends, lengths a second; limb}, bag shifts {hard: rad/s}
const TIP := 0.022; const SOLE := 0.050; const FEEL := 0.16      # m: skin that near lies on it; from there on it is looked for
const LIFTED := 0.35           # s: so long off it, and it is a new touch
const FOLDS := 0.55            # of its own length a second a limb bends before the cloth is heard
const SWINGS := 0.24           # rad/s her pack swings before its straps are heard
var grass = null; var marks = null      # the meadow (GrassField), the sand that can be marked (SandMarks): GameSound finds them
var _skin := {}; var _folds := {}; var _bag := 0.0; var _bag_on := false; var _bag_top := 0.5; var _leaf := {}; var _nth_leaf := 0
## where a hand feels: the tip of its middle finger. (Asked at her palm, a hand that trails through the sand on its fingertips, her palm a hand's breadth over it, was silent.)
func _tip(id: String, o: Dictionary) -> Vector3:
	var f = girl.brig.fingers if girl.get("brig") != null else null; var d: Dictionary = f.dbg.get(id, {}) if f != null else {}
	return d.pts[1][3] if not d.is_empty() else (o["hand%sMat" % id] as Transform3D) * Vector3(0, 0.15, 0)
func _touch(dt: float, s) -> void:
	var o: Dictionary = girl.pose; var N := numbers; var rub := {"sand": 0.0, "rock": 0.0}; var c := 1.0 - exp(-dt / 0.06); N.in_grass = 0.0; var go := 0.0
	if float(N.get("aboard", 0.0)) > 0.0 or not o.has("handLMat") or not o.has("legL"): N.rub_sand = 0.0; N.rub_rock = 0.0; N.grass_go = 0.0; _skin.clear(); _folds.clear(); return
	var world = s.get("world"); var at := {"handL": _tip("L", o), "handR": _tip("R", o), "footL": o.legL.ik.eff + (o.legL.finDir as Vector3) * 0.07, "footR": o.legR.ik.eff + (o.legR.finDir as Vector3) * 0.07, "her": her.her}
	for id: String in at:
		var p: Vector3 = at[id]; var L: Dictionary = _skin.get_or_add(id, {"p": p, "v": Vector3.ZERO, "off": 0.0, "on": false, "of": "sand", "in": 0.0, "n": Vector3.UP}); var v := (p - (L.p as Vector3)) / dt; L.p = p
		if v.length() > 12.0: v = Vector3.ZERO; L.on = true      # (she was set down elsewhere: that is no touch)
		L.v = (L.v as Vector3).lerp(v, c); var u: float = (L.v as Vector3).length()
		if id != "her" and world != null:
			var h: Dictionary = world.nearest_surface(p, FEEL); var near: float = float(h.dist) if not h.is_empty() else INF; var skin := TIP if id.begins_with("hand") else SOLE
			if near < skin or (L.on and near < skin * 1.5):
				L.n = (h.normal as Vector3).normalized()
				if not L.on:
					L.of = _what(p, h, s)
					if L.off > LIFTED: say(("hand on " if id.begins_with("hand") else "foot on ") + String(L.of), h.point, {"hard": maxf(-(L.v as Vector3).dot(L.n), 0.0), "fast": u})
				L.on = true; L.off = 0.0; var along: float = ((L.v as Vector3) - (L.n as Vector3) * (L.v as Vector3).dot(L.n)).length()
				if along > float(rub[L.of]): rub[L.of] = along; her.touch = h.point
			else: L.on = false; L.off += dt
		# among the leaves: two of the five a tick, the meadow is asked where its tips are
		if grass != null and (_nth_leaf + (at.keys().find(id))) % 3 == 0:
			var top: Dictionary = grass.grass_top(p, 0.22); var room := 0.05 if id != "her" else 0.16; var deep: float = clampf((float(top.y) - p.y + room) / 0.18, 0.0, 1.0) * minf(float(top.share) * 1.6, 1.0) if not top.is_empty() else 0.0
			if id.begins_with("hand") and deep > 0.3 and u > 0.12 and (float(L["in"]) < 0.12 or (u > float(L.get("slow", 0.0)) * 1.3 + 0.12 and not L.get("sweeps", false))): say("hand in grass", p, {"fast": u}); L.sweeps = true      # as it goes in, and at every sweep among them
			elif u < float(L.get("slow", 0.0)): L.sweeps = false
			L["in"] = deep
		L.slow = lerpf(float(L.get("slow", u)), u, 1.0 - exp(-dt / 0.5))
		N.in_grass = maxf(N.in_grass, L["in"]); go = maxf(go, float(L["in"]) * u)
	_nth_leaf += 1; N.grass_go = lerpf(float(N.get("grass_go", 0.0)), go, c); N.rub_sand = lerpf(float(N.get("rub_sand", 0.0)), rub.sand, c); N.rub_rock = lerpf(float(N.get("rub_rock", 0.0)), rub.rock, c)
	_suit(dt, o)
func _sandy(p: Vector3, n: Vector3) -> bool: return n.y > 0.7 and (marks == null or not is_instance_valid(marks) or marks.grounds.is_empty() or not marks.floor_at(p.x, p.z, p.y + 0.1, 0.3).is_empty())
func _what(_p: Vector3, h: Dictionary, _s) -> String: return "sand" if _sandy(h.point, (h.normal as Vector3).normalized()) else "rock"
func _suit(dt: float, o: Dictionary) -> void:
	for id: String in ["armL", "armR", "legL", "legR"]:
		var ik: Dictionary = o[id] if id.begins_with("arm") else o[id].ik; var long: float = (ik.eff as Vector3).distance_to(ik.root) / maxf(float(ik.len1) + float(ik.len2), 0.05); var F: Dictionary = _folds.get_or_add(id, {"l": long, "v": 0.0, "on": false, "top": 0.8})
		var v := absf(long - float(F.l)) / dt; F.l = long; if v > 14.0: continue
		F.v = lerpf(F.v, v, 1.0 - exp(-dt / 0.05))
		if F.on:
			F.peak = maxf(F.peak, F.v); if F.v < FOLDS * 0.5: F.on = false; F.top = lerpf(F.top, F.peak, 0.6)
		elif F.v > FOLDS: F.on = true; F.peak = F.v; say("suit moves", ik.mid, {"fold": lerpf(F.top, F.v, 0.35), "leg": float(id.begins_with("leg"))})
	var body = girl.mq.skin_body if girl.get("mq") != null else null; var pack = body.pack if body != null and "pack" in body else null; if pack == null: return
	var w := Vector2(pack._swing_v, pack._sway_v).length()
	if not _bag_on and w > SWINGS: _bag_on = true; _bag = w; say("bag shifts", her.her, {"hard": lerpf(_bag_top, w, 0.35)})      # (as it starts to swing, as hard as it last swung)
	elif _bag_on: _bag = maxf(_bag, w); if w < SWINGS * 0.6: _bag_on = false; _bag_top = lerpf(_bag_top, _bag, 0.6)

# ------------------------------------------------------------------ Atlas
## The small robot: two rotors, small motors that turn eye and ears, and a language (its words: recipes.json). It is heard before it is seen.
##   numbers   atlas (1 = about), atlas_go (rotors, 0 to 1), atlas_push (0 to 1), atlas_v (m/s), atlas_near (m from the ear), atlas_by (0 to 1: he flies close by the ear, out of the picture), atlas_turn (rad/s), atlas_scan and atlas_cast (0 to 1 while the light runs, else -1)
##   happens   atlas ear {fast} (one of his ears strokes the water), atlas focuses {on} (his lens), atlas passes (so that its loudest moment falls on the nearest one), atlas pushes, atlas says {word}, atlas reads and atlas draws (one note at a time while the light runs over an animal, or forms one)
const PASS_AHEAD := 0.34       # s before the nearest point a pass begins to be heard
const PASS_NEAR := 3.4         # m: farther off nothing whizzes
const PASS_FAST := 0.5         # m/s past the ear, and fast enough to be seen crossing: PASS_TURN (a second, his way over his distance)
const PASS_TURN := 0.45
var _eye_was := Vector2.ZERO; var _ears_was := Vector2.ZERO; var _whirr := 0.0; var _at_was := Vector3.INF; var _ear_was := Vector3.INF; var _rel := Vector3.ZERO; var _passed := -9.0; var _shove := 0.0
var _beat := -1; var _note := 0.0; var _gaze := "ahead"; var _state := 0; var _chat := 14.0; var _called := false; var _told := -9.0; var _formed := false; var _home := false; var _perch := "away"
## how much he flies by: near, moving past the ear, and not in the picture (there he is heard for being seen)
static func by(near: float, v: float, seen: float) -> float: return (1.0 - smoothstep(2.8, 5.0, near)) * clampf(v / 1.5, 0.0, 1.0) * (1.0 - clampf(seen / 0.7, 0.0, 1.0))
func _atlas(dt: float, t: float) -> void:
	var a = atlas_fn.call(); var N := numbers; N.atlas = 0.0; N.atlas_by = 0.0; N.atlas_scan = -1.0; N.atlas_cast = -1.0
	if a == null or not is_instance_valid(a) or not a.is_visible_in_tree(): _at_was = Vector3.INF; return
	var p: Dictionary = a.pose1; var at: Vector3 = a.now_.origin; her.atlas = at; N.atlas = 1.0 if a.perch != "sits" else 0.0; N.atlas_go = clampf((absf(float(a.mind.spin)) - 4.0) / 38.0, 0.0, 1.0)
	var hard := clampf((a.flight.push as Vector3).length() / 7.0, 0.0, 1.0); N.atlas_push = hard; N.atlas_v = (a.flight.vel as Vector3).length(); var way := at - eye.origin; N.atlas_near = way.length(); N.at_atlas = at
	N.still = minf(float(N.get("still", 0.0)) + dt / 9.0, 1.0) if N.atlas_v < 0.35 and hard < 0.3 else maxf(float(N.get("still", 0.0)) - dt / 0.8, 0.0)
	if hard > 0.55 and _shove < 0.3 and N.atlas > 0.0: say("atlas pushes", at, {"hard": hard})
	_shove = hard if hard > _shove else maxf(_shove - dt / 0.4, hard)
	# past the ear: how it moves as the ear sees it
	if _at_was != Vector3.INF and _at_was.distance_to(at) < 1.0:
		_rel = _rel.lerp(((at - _at_was) - (eye.origin - _ear_was)) / dt, 1.0 - exp(-dt / 0.06)); var v := _rel.length(); var to := -way.dot(_rel) / maxf(v * v, 1e-4)
		if v > PASS_FAST and v > PASS_TURN * (way + _rel * to).length() and to > 0.0 and to < PASS_AHEAD and (way + _rel * to).length() < PASS_NEAR and t - _passed > 0.8: _passed = t; say("atlas passes", at, {"fast": v, "gap": (way + _rel * to).length()})
	_at_was = at; _ear_was = eye.origin; N.atlas_by = lerpf(float(N.get("atlas_by", 0.0)), by(way.length(), _rel.length(), float(N.get("atlas_seen", 0.0))), 1.0 - exp(-dt / 0.12))
	_atlas_says(a, dt, t, at)
	if not p.has("eye") or not p.has("blade"): return
	var eye_: Vector2 = p.eye; var ears := Vector2(p.blade[0].x, p.blade[1].x) * (PI / 180.0); var u := maxf(_eye_was.distance_to(eye_), _ears_was.distance_to(ears) * 0.7) / dt; _eye_was = eye_; _ears_was = ears
	if u < 30.0: _whirr = lerpf(_whirr, u, 0.25)
	N.atlas_turn = _whirr
	# each ear strokes the water by itself; his lens draws sharp on what he has found, and lets go of it
	var E = a.mind.get("ears"); if E == null: return
	for i in 2:
		var now: Vector2 = E.lean[i]; var w: Array = _strokes[i]; var v := (now - (w[0] as Vector2)).length() / maxf(dt, 1e-4); w[0] = now; if v > 900.0: continue
		w[1] = lerpf(w[1], v, 0.3)
		if w[2]: w[2] = w[1] > EAR * 0.45
		elif w[1] > EAR and N.atlas > 0.0: w[2] = true; say("atlas ear", a.now_ * Vector3(-0.3 if i == 0 else 0.3, 0.05, 0), {"fast": w[1] / EAR})
	var looks: bool = a.mind.gaze == "find" or a.mind.gaze == "her"
	if looks != _looks: _looks = looks; say("atlas focuses", at, {"on": float(looks)})
const EAR := 26.0      # degrees a second: slower than this an ear only drifts
var _strokes := [[Vector2.ZERO, 0.0, false], [Vector2.ZERO, 0.0, false]]; var _looks := false
func _atlas_says(a, dt: float, t: float, at: Vector3) -> void:
	var F = a.meets.find; var m = a.mind; var N := numbers; var word := ""
	if F != null:
		if F.beat != _beat:
			_beat = F.beat; _note = 0.0; word = {F.NOTICE: "found", F.TELL: "look", F.HOLD: "careful", F.JOY: "joy"}.get(F.beat, "")
			if F.beat == F.NOTICE: _formed = false; _home = false
		N.atlas_scan = clampf(F.scan, 0.0, 1.0) if F.beat == F.SCAN and F.scan >= 0.0 else -1.0; N.atlas_cast = F.cast if F.beat == F.SHOW and F.cast < 1.0 else -1.0; _note -= dt
		if N.atlas_scan >= 0.0 and _note <= 0.0: _note = 0.36; say("atlas reads", at, {"part": N.atlas_scan})
		elif N.atlas_cast >= 0.0 and _note <= 0.0: _note = 0.27; say("atlas draws", F.cast_at, {"part": N.atlas_cast})
		if F.beat == F.SHOW and F.cast >= 1.0 and not _formed: _formed = true; word = "here"
		if _formed and not _home and F.t > F.CAST_FROM + F.CAST_S + 5.2: _home = true; word = "mine"
		_chat = 9.0
	else:
		_beat = -1
		if m.pass_t < m.PASS_S and not _called: word = "calls"
		elif a.perch != _perch and a.perch in ["sits", "up"]: word = "settles" if a.perch == "sits" else "off"
		elif m.state != _state and m.state == m.SHOW: word = "look"
		elif m.gaze != _gaze and m.gaze == "find": word = "hm" if m.big < 0.5 else "found"
		elif m.gaze != _gaze and m.gaze == "her": word = "you"
		_chat -= dt
		if word == "" and _chat <= 0.0 and N.atlas > 0.0: word = "sings"
	_called = m.pass_t < m.PASS_S; _perch = a.perch; _state = m.state; _gaze = m.gaze
	if word == "" or (t - _told < 1.6 and F == null): return
	_told = t; _chat = rng.randf_range(16.0, 34.0); say("atlas says", at, {"word": word})

# ------------------------------------------------------------------ air and splash
## the bubbles that were born this tick (bubbles.gd tells): the first of a gulp speaks for all of it; of the rest one in some
var _room := 0.0; var _few := 0.0
func _air(e: Vector3) -> void:
	_few = minf(_few + 0.05, 3.0)      # (3 a second)
	_room = minf(_room + 0.4, 6.0)      # (24 single bubbles a second at most: more is a hiss, not bubbles)
	if bubbles == null: return
	for b: Array in bubbles.heard:
		var p: Vector3 = b[0]; var mm: float = b[1]; var from: String = b[2]
		if p.distance_squared_to(e) > (25.0 if from == "opens" else 144.0): continue
		if from == "opens": say("plip", p, {"mm": mm})
		elif from in ["exhale", "tank"] and mm > 7.0: say("gulp", p, {"mm": mm, "nth": float(_nth)}); _nth += 1
		elif from in ["exhale", "opened", "plunge", "surfacing"]: continue      # (told by the gulp, the splash)
		elif from.ends_with("_bubbles") or from in ["tank", "roof_edge", "roof_spill"]:      # (a machine's trail is a cloud, told by its wash: only a few of them speak)
			if _few >= 1.0 and rng.randf() < 0.12: _few -= 1.0; say("bubble", p, {"mm": minf(mm, 11.0) * 0.8})
		elif _room >= 1.0 and rng.randf() < clampf(mm / 9.0, 0.08, 0.9) * (0.35 if from == "sprint_trail" else 1.0): _room -= 1.0; say("bubble", p, {"mm": mm})
	bubbles.heard.clear()
## a body breaks the surface part by part: the first part begins the sound, all that comes in the next tenth of a second makes it as big as it is
func went_in(id: String, at: Vector3, v: Vector3, r: float, share: float) -> void:
	var q: Dictionary = _entry.get_or_add(id, {"at": at, "e": 0.0, "u": 0.0, "since": 0, "done": false}); q.e += 0.5 * v.length_squared() * r * r * share; q.u = maxf(q.u, v.length()); q.quiet = 0
	if not q.done: q.at = at
func _goes_in(_t: float) -> void:
	for id: String in _entry.keys():
		var q: Dictionary = _entry[id]; q.since += 1; q.quiet = int(q.get("quiet", 0)) + 1
		if q.since >= 3 and not q.done: q.done = true; say("goes in", q.at, {"size": clampf(pow(q.u / 6.0, 1.3) * (1.0 if id == "girl" else 1.25), 0.03, 1.0), "u": q.u})
		if q.quiet > 40: _entry.erase(id)

# ------------------------------------------------------------------ life
## a shark, a ray, a turtle that swims by, or comes to her side: the water it moves, once, so that it is fullest where it is nearest
##   happens   big one passes {long: m, fast: m/s it swims, gap: m it passes at, seen: 0 to 1, how far it is in the picture}
const BY_NEAR := 5.0; const BY_FAST := 0.22; const BY_AHEAD := 1.0; const BY_SIDE := 2.2      # m, m/s of its own, s before the nearest point, m from her: at her side
var _was_at := {}
func _beasts(t: float, e: Vector3) -> void:
	var B: Array = beasts_fn.call(); var she: Vector3 = her.her
	for i in B.size():
		var at: Vector3 = B[i][0]; var W: Dictionary = _was_at.get_or_add(i, {"at": at, "e": e, "t": t, "told": -99.0, "side": false}); var dt: float = t - float(W.t); var own: Vector3 = (at - (W.at as Vector3)) / maxf(dt, 1e-3); var rel: Vector3 = own - (e - (W.e as Vector3)) / maxf(dt, 1e-3); W.at = at; W.e = e; W.t = t
		if dt <= 0.0 or dt > 0.3 or own.length() < BY_FAST or own.length() > 12.0 or rel.length() > 15.0: continue
		var way := at - e; var to := -way.dot(rel) / maxf(rel.length_squared(), 1e-4); var gap := (way + rel * to).length(); var by_her := at.distance_to(she); var comes: bool = by_her < BY_SIDE and not W.side; W.side = by_her < BY_SIDE * (1.5 if W.side else 1.0)
		if t - float(W.told) > 4.0 and (comes or (to > 0.0 and to < BY_AHEAD and gap < BY_NEAR)): W.told = t; say("big one passes", at, {"long": float(B[i][1]), "fast": own.length(), "gap": minf(gap, by_her), "seen": inside(eye, at, fov)})
## the fish near the ear: how many, how fast, and the ones that dart or turn
func _life(e: Vector3) -> void:
	var near := 0.0; var rush := 0.0
	for s in schools:
		if not is_instance_valid(s) or s.sim == null or s._cur.size() < 1: continue
		var P: PackedVector3Array = s._cur; var Q: PackedVector3Array = s._prev; var id: int = s.get_instance_id(); var dt := maxf(float(s.sim.dt), 1e-3); var sum := Vector3.ZERO; var mid := Vector3.ZERO; var many := 0; var told := 0
		if Q.size() != P.size() or P[0].distance_squared_to(e) > 3600.0: continue
		for i in P.size():
			var d := P[i].distance_to(e); if d > 7.0: continue
			var v := (P[i] - Q[i]) / dt; sum += v; mid += P[i]; many += 1
			if d > NEAR_FISH: continue
			var w := 1.0 - d / NEAR_FISH; near += w; rush += w * v.length(); var key := id * 4096 + i; var was: float = _fish.get(key, v.length()); var u := v.length(); _fish[key] = u
			if told < 3 and ((u - was) > 0.35 or rng.randf() < 0.02 * u * w): told += 1; say("fish passes", P[i], {"flick": u + 2.0 * maxf(u - was, 0.0)})
		if many >= 5:
			var way := sum / many; var last: Vector3 = _heads.get(id, way); _heads[id] = way
			if way.length() > 0.15 and last.length() > 0.15 and way.angle_to(last) > 0.16: say("school turns", mid / many, {"many": float(many)})
	if _fish.size() > 4000: _fish.clear()
	numbers.fish = near; numbers.rush = rush / maxf(near, 1.0)
