## M39 A new species in play 0.1.0 (companions thread, 28 Dec 2026): when Atlas scans one, where he stands for it, and what ends it. Engine-free; the motion itself is atlas_find.gd.
## Gary, 28 Dec 14:37Z: "Yes, in amber", "Exciting but still composed. Need to get a good scan."; 06:55Z: "Atlas remembers it" (no book, no line of text).
## met(species, id): she has just filmed a species he does not know. He begins as soon as he can do it well: the animal calm and near, she slow, clear water at every place he will stand and on the ways between. Until then it waits, as long as that species is about.
## step(dt, flight, mind, her, fish, world) -> true while he is busy with it (then he is not flown by companion_flight.gd). fish = the animal now: {id, species, pos, head (unit), long (m), calm} or {} when it is out of sight.
## It ends early without a sound when she leaves, the animal flees or is lost: before the scan is whole he doesn't know it yet and tries again later. And one that broke off before the fish of light stood before her is not known either: she has not had it yet. `known` lasts while the game is open (Gary, 29 Dec 2026: "Game still at its testing phase. No persistence").
extends RefCounted
const Find := preload("res://core/m39_companion/atlas_find.gd")
const AWAY := 0.70               # m from the animal's side to his middle while the light runs
const BODY := 0.50               # m of open water round his middle wherever he stops (widest blade 0.4)
const PASSES := 0.34             # and on the curve between two places
const SEES := 7.0                # m: farther off he lets it wait
const LEFT := 3.4                # m: she has gone on while he shows it: he comes after her
const LONG := 1.6                # m: longer animals he can't take in from so near; they wait for a way of their own
const PROUD := 6.1               # s he still shows it to her once it is formed: it swims a lap and then streams back into his eye (adapters/godot/atlas_light.gd LAP_AT, HOME_AT)
const TRY := 0.8; const AGAIN := 9.0      # s between two looks for a place; s after a broken one
const FOLLOWS := 0.9             # m he goes along when the animal drifts on during the scan

var known := {}                  # species -> true
var waits := {}                  # species -> id of the animal she filmed
var find: Find = null            # while it runs
var species := ""; var id := ""; var done := false      # done = he has seen all of it, from here on it counts
var events: Array = []           # [what, species]: began, known, shown, broken + why
var _turn := 0; var _wait := 0.0; var _lost := 0.0; var _gone := 0.0; var _at := Vector3.ZERO; var _ask := 0; var _fish := {}

func met(sp: String, animal: String, long := 0.2) -> bool:
	if known.has(sp) or long > LONG: return false
	waits[sp] = animal; _wait = 0.0; _turn = waits.keys().find(sp); return true

## for the save file
func as_dict() -> Dictionary: return {"v": 1, "known": known.keys()}
func from_dict(d: Dictionary) -> void:
	known = {}
	var L = d.get("known", [])
	if L is Array: for k in L: if k is String and k != "": known[k] = true

func busy() -> bool: return find != null
func fish() -> Dictionary: return _fish
## which animal he needs to know about now: {species, id, at (where it was last, INF = no idea)}; {} = none
func wants() -> Dictionary:
	if find != null: return {"species": species, "id": id, "at": _at}
	if waits.is_empty(): return {}
	var sp: String = waits.keys()[_turn % waits.size()]; return {"species": sp, "id": waits[sp], "at": Vector3.INF}

func step(dt: float, f, mind, her: Dictionary, fish: Dictionary, world = null) -> bool:
	_wait -= dt
	if find == null:
		if waits.is_empty() or _wait > 0.0: return false
		_wait = TRY; _turn += 1      # several may wait: they are tried in turn
		if fish.is_empty() or mind.perch != "away" or mind.pass_t < mind.PASS_S or her.has("hull") or her.vel.length() > mind.LEAVES or fish.calm < 0.5 or fish.long > LONG or f.pos.distance_to(fish.pos) > SEES or not _begin(f, mind, her, fish, world): return false
	var why := _breaks(dt, mind, her, fish)
	if why != "": _end(f, mind, why); return false
	if not fish.is_empty(): _drift = _drift.lerp((fish.pos - _at).limit_length(1.0 * dt) / dt, 1.0 - exp(-dt / 0.3)); _fish = fish; _at = fish.pos
	_ask += 1
	if _ask % 6 == 0: _follow(world)
	var b: int = find.beat; find.step(dt, _fish, her.pos)
	if b != find.beat and find.beat == Find.JOY: known[species] = true; waits.erase(species); done = true; events.append(["known", species]); _place_show(her, world)
	if find.beat == Find.SHOW and find.t > Find.CAST_FROM + Find.CAST_S + PROUD: _end(f, mind, "shown"); return false
	_give(f, mind); return true

func _breaks(dt: float, mind, her: Dictionary, fish: Dictionary) -> String:
	_gone = _gone + dt if her.vel.length() > mind.LEAVES * 1.3 or her.pos.distance_to(find.pos) > (LEFT if find.beat == Find.SHOW and find.t > 1.5 else SEES) else 0.0
	if mind.perch != "away" or her.has("hull") or mind.pass_t < mind.PASS_S: return "called"
	if _gone > 0.6: return "she left"
	if done: return ""
	_lost = _lost + dt if fish.is_empty() else 0.0
	if _lost > 0.5: return "lost"
	if not fish.is_empty() and (fish.calm < 0.3 or fish.pos.distance_to(_start) > FOLLOWS + 0.7): return "it fled"
	return ""

## Where he scans it from: beside it, a little above, clear of her view of it, and with clear water for the lift afterwards. The best of 32 places, the nearest to its flank.
var _start := Vector3.ZERO; var _drift := Vector3.ZERO
func _begin(f, mind, her: Dictionary, fish: Dictionary, world) -> bool:
	var far: float = AWAY + 0.25 * fish.long; var best := INF; var at := Vector3.INF; var up := Vector3.ZERO; var bow := Vector3.ZERO; var flat := Vector3(fish.head.x, 0, fish.head.z).normalized()
	var view := Vector3(fish.pos.x - her.pos.x, 0, fish.pos.z - her.pos.z).normalized()      # an animal that shows her its side: he stands before or behind it, so she sees them both from the side
	for i in 32:
		var a := TAU * (i / 16) * 0.03 + TAU * i / 16.0; var d := Vector3(sin(a), 0, cos(a)); var q: Vector3 = fish.pos + d * far + Vector3.UP * (0.12 if i < 16 else 0.42)
		var sight := Geometry3D.get_closest_point_to_segment(q, her.pos, fish.pos).distance_to(q)
		var cost: float = 0.6 * q.distance_to(f.pos) + 1.4 * absf(d.dot(view if fish.get("side", false) else flat)) + (8.0 * maxf(0.0, 0.75 - sight) if her.get("busy", false) else 3.0 * maxf(0.0, 0.60 - sight)) + 3.0 * maxf(0.0, 1.0 - q.distance_to(her.pos)) + (0.4 if i > 15 else 0.0)
		if cost >= best or not _open(q, BODY, world) or not _open(q.lerp(fish.pos, 0.35), 0.16, world): continue
		var j := q + d * 0.30 + Vector3.UP * 0.32
		if not _open(j, BODY, world): j = q + Vector3.UP * 0.30
		if not _open(j, BODY, world): j = q + d * 0.25
		if not _open(j, BODY, world): continue
		var w = _way(f.pos, q, fish.pos, world, her.pos)
		if w == null: continue
		if her.get("busy", false): cost += _across(f.pos, q, w, her.pos, fish.pos)
		if cost >= best: continue
		best = cost; at = q; up = j; bow = w
	if not at.is_finite(): return false
	species = fish.species; id = fish.id; done = false; _lost = 0.0; _gone = 0.0; _start = fish.pos; _at = fish.pos; _drift = Vector3.ZERO; _fish = fish
	find = Find.new(); find.joy_at = up; find.bow = bow; find.scan_s = clampf(3.4 + 2.0 * fish.long, 3.4, 5.5)
	find.start(f.pos, -f.basis().z, fish, her.pos, at, up, mind.blade.duplicate()); find.from(f, mind); mind._to(mind.WITH); f.errand = null; events.append(["began", species]); return true

## how far the way swings out so that it stays clear of rock, of the animal and of her; null = no such way
const PAST_HER := 0.85      # m (2 Jan 2027: with her between him and the animal he shot right through her)
func _way(a: Vector3, b: Vector3, fish: Vector3, world, her := Vector3.INF):
	var near := minf(PAST_HER, a.distance_to(her) - 0.05)
	var side := (b - a).cross(Vector3.UP).normalized() * clampf(a.distance_to(b) * 0.16, 0.05, 0.4)
	for o: Vector3 in [side + Vector3.UP * 0.18, -side + Vector3.UP * 0.18, Vector3.UP * 0.45, side * 2.5 + Vector3.UP * 0.2, -side * 2.5 + Vector3.UP * 0.2, Vector3.UP * 1.4, side * 5.0 + Vector3.UP * 0.3, -side * 5.0 + Vector3.UP * 0.3, Vector3.UP * 2.4, side * 7.0, -side * 7.0]:
		var mid := (a + b) * 0.5 + o; var free := true
		for i in range(1, 8):
			var k := i / 8.0; var q := a.lerp(mid, k).lerp(mid.lerp(b, k), k)
			if q.distance_to(fish) < 0.55 or q.distance_to(her) < near or i > 1 and not _open(q, PASSES, world): free = false; break
		if free: return o
	return null

## She films it while he comes: a way across her picture costs.
func _across(a: Vector3, b: Vector3, o: Vector3, eye: Vector3, fish: Vector3) -> float:
	var mid := (a + b) * 0.5 + o; var least := INF
	for i in range(1, 10): var k := i / 10.0; var q := a.lerp(mid, k).lerp(mid.lerp(b, k), k); least = minf(least, Geometry3D.get_closest_point_to_segment(q, eye, fish).distance_to(q))
	return 6.0 * maxf(0.0, 0.75 - least)

static func _open(p: Vector3, r: float, world) -> bool: return world == null or world.nearest_surface(p, r).is_empty()

## The animal drifts on: he goes along with it, slowly and not into rock.
func _follow(world) -> void:
	if done: return
	var to: Vector3 = (_at + _drift * 0.7 - _start).limit_length(FOLLOWS)      # (he comes a little late, so he looks ahead by that much)
	if to.distance_to(find.carry_to) > 0.02 and _open(find.place() + to - find.carry, BODY - 0.06, world): find.carry_to = to

## the places to try, the best first: how far from her, turned how far aside, on which side, and how far from the animal the way must stay (0 = no matter)
static func _shows(s: float) -> Array:
	var out := []
	for shy: float in [0.60, 0.0]:
		for far: float in [1.75, 2.0, 1.55, 1.3]:      # (nearer than 1.5 it comes behind her head, seen from over her shoulder)
			for turn: float in [0.55, 0.8, 0.35]:
				for k: float in [s, -s]: out.append(Vector4(far, turn, k, shy))
	return out

## Light shows before dark water or rock, not before sunlit sand: is that what lies behind the fish of light, seen from over her shoulder?
static func _pale_behind(her: Vector3, q: Vector3, world) -> bool:
	if world == null or not world.has_method("ray"): return false
	var to := q - her; to.y = 0.0; to = to.normalized(); var at := q - to * 0.46 + Vector3.DOWN * 0.13; var lens := her - to * 1.2 + Vector3.UP * 0.45
	var hit: Dictionary = world.ray(at, at + (at - lens).normalized() * 6.0); return not hit.is_empty() and (hit.get("normal", Vector3.ZERO) as Vector3).y > 0.75

## Where he shows it to her: before her, a little to one side of where she looks (her own back would hide it), at the height of her eyes, on the side he is on where that is free.
func _place_show(her: Dictionary, world) -> void:
	var l: Vector3 = _at - her.pos if _at.is_finite() else her.look; l.y = 0.0;      # (she is watching the animal: her body may still be turned elsewhere, and the view would have to swing round)
	l = l.normalized() if l.length() > 0.1 else Vector3(find.pos.x - her.pos.x, 0, find.pos.z - her.pos.z).normalized(); var from: Vector3 = find.joy(); var s := signf((from - her.pos).dot(l.cross(Vector3.UP))); s = s if s != 0.0 else 1.0
	var places := _shows(s); for w: Vector4 in places.duplicate(): places.append(w)
	for n in places.size():
		var w: Vector4 = places[n]; var far := w.x; var turn := w.y; var k := w.z; var shy := w.w
		var q: Vector3 = her.pos + l.rotated(Vector3.UP, -k * turn) * far + Vector3.UP * 0.40
		if n < places.size() / 2 and _pale_behind(her.pos, q, world): continue      # (only when there is nothing better)
		if _open(q, BODY, world) and _open(q.lerp(her.pos, 0.3), 0.2, world) and _open(from.lerp(q, 0.5), PASSES, world) and _open(from.lerp(q, 0.75), PASSES, world) and Geometry3D.get_closest_point_to_segment(her.pos, from, q).distance_to(her.pos) > 0.75 and (shy == 0.0 or Geometry3D.get_closest_point_to_segment(_at, from, q).distance_to(_at) > shy): find.show_at(q); return
	find.show_at(from)      # no room before her: he shows it where he is

## his flight and his mind are told what his body does, so that all who ask them (the ship's display, his jets, the water) hear the truth and he flies on from there
func _give(f, mind) -> void:
	f.push = find.push; f.pos = find.pos; f.vel = find.vel; f.yaw = find.yaw(); f.yaw_to = f.yaw; f.yaw_v = find.yaw_v(); f.pitch = find.pitch(); f.roll = wrapf(find.roll(), -PI, PI); f.pitch_v = find.pitch_v(); f.roll_v = find.roll_v(); f.lost = false
	for i in 2: mind.blade_v[i] = find.blade_v(i); mind.blade[i] = find.blade[i]; mind.bend[i] = find.bend[i]
	mind.lids = find.lids; mind.lid = find.lids; mind.eye = find.eye; mind.arms = find.arms; mind.show_ = find.show_; mind.work = 0.0; mind.spin = find.spin; mind.gaze = "find"; mind.gaze_t = 0.4; mind.find = {"id": id, "pos": _at}; mind.sees = _at if not done else null; mind.feels = "curious" if not done else "happy"

func _end(f, mind, why: String) -> void:
	if done and why != "shown" and (find.beat != Find.SHOW or find.t < Find.CAST_FROM + Find.CAST_S): known.erase(species); waits[species] = id      # she has not seen it: it comes again
	events.append([why if why == "shown" else "broken: " + why, species]); mind.sees = null; mind.gaze = "ahead"; mind.gaze_t = 1.5; mind.find = {"id": id, "pos": _at}; mind.state = mind.CLOSE; mind.t = 0.0
	f.errand = null; find = null; _wait = AGAIN
