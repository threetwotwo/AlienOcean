## Blockout cleaner 0.1.0 (blockout kit, ecosystem thread, 28 Dec 2026): the shrimp of core/m35_lives/clean.gd, in its body, on its ledge and on its guests. Made by blockout_dwell.gd for a record {mind: "clean", ...}.
## The ledge stands still; a guest does not: each frame, once the fish are drawn, the shrimp is carried along with the slice of the fish it stands on (ShellAnimal.carry), and its feet look for their ground on that fish's skin (FishSkin).
extends Node3D

const Drawn := preload("res://blockout/drawn_skin.gd")
var mind; var school: FishSchool; var body: ShellAnimal; var skin: FishSkin; var relief: Drawn.Relief; var ledge := Vector3.ZERO; var up := Vector3.UP; var face := Vector3.RIGHT; var eye := Vector3(0, 1e6, 0); var her_v := 0.0
var held := Transform3D(); var host := -1; var hx := 0.3; var pos := Vector3.ZERO; var n := Vector3.UP; var dir := Vector3.RIGHT; var _from := {}; var _was := -1; var slip := 0.0; var tick_ms := 0.0
const NEAR := 9.0; const LET := 11.0                         # m from her eye: under ten pixels: not drawn, and its body does not work (once near it goes on out to LET, so that it does not flicker at the edge)
var always := false                       # for tests: its body works whoever is near
var off := OS.get_environment("AO_CLEANER") == "0"      # a speed test's switch: no shrimp, the fish go on

func setup(mind_, school_: FishSchool, d: Dictionary, size := 0.68, kind := "glass_shrimp") -> void:
	mind = mind_; school = school_; name = "Cleaner"; relief = Drawn.Relief.new(d.perch.relief); ledge = relief.at(_v(d.perch.p)).p; up = _v(d.perch.up).normalized(); face = _v(d.perch.face); face = (face - up * face.dot(up)).normalized(); pos = ledge; n = up; dir = face
	body = load("res://fish/%s.gd" % kind).new(); add_child(body); body.top_level = true; if not body.dress("", 3, size): push_warning("Cleaner: no body")
	body.eye_at = func() -> Vector3: return eye
	body.ground = _ground
	if not school.asset.is_empty(): skin = FishSkin.new(school)
static func _v(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])

func _ground(p: Vector3, _up: Vector3) -> Vector3:
	if host < 0: return relief.at(p).p
	var l := held.affine_inverse() * p; return held * skin.point(host, skin.find(host, l))

## Where the mind's place on the guest is now: {p, n, dir}
func _spot(i: int, q: Vector2, head: float) -> Dictionary:
	var o := skin.on(i, q, 0.035); return {"p": held * (o.p as Vector3), "n": (held.basis * (o.n as Vector3)).normalized(), "dir": (held.basis * ((o.x as Vector3) * cos(head) + (o.a as Vector3) * sin(head))).normalized()}

func tick(dt: float) -> void:
	if body.skel == null or skin == null: return
	var t0 := Time.get_ticks_usec(); body.visible = not off and eye.distance_to(ledge) < (LET if body.visible else NEAR)
	var S = mind.Shrimp; var s: int = mind.s; var g: int = mind.guest; school.held.clear(); if g >= 0: school.held[g] = 0.12 if mind.fish[g].state == mind.State.POSE else 0.5
	if not body.visible and not always:      # the story goes on, its hop takes the time a hop takes; body and feet are found again where the story has them when she comes
		if mind.hop_s <= 0.0: mind.hop_s = 1.2
		_from = {"p": ledge, "n": up, "dir": face}; _was = s; host = -1; pos = ledge; n = up; dir = face; body.afloat = false; _stands.clear(); tick_ms += (Time.get_ticks_usec() - t0) / 1000.0; return
	if s in [S.HOP, S.WALK, S.PICK] and g >= 0:
		host = g; hx = mind.q.x; held = skin.frame(host, hx)
	if s != _was and s in [S.HOP, S.HOME, S.LET_GO]: _from = {"p": pos, "n": n, "dir": dir}; if s != S.HOP: host = -1
	_was = s; if "call_" in body: body.call_ = mind.called
	var why := "calm"; var at := Vector3.ZERO; var k := 1.0
	match s:
		S.HOP, S.HOME, S.LET_GO:
			var to := _spot(g, mind.q, mind.head) if s == S.HOP else {"p": ledge, "n": up, "dir": face}; var far: float = (to.p - _from.p).length(); if mind.hop_s <= 0.0: mind.hop_s = clampf(1.15 * far / float(mind.p2.hop_v), 0.85, 1.9)
			var h: float = clampf(mind.hop, 0.0, 1.0); var e := h * h * (3.0 - 2.0 * h); pos = (_from.p as Vector3).lerp(to.p, e) + (_from.n + to.n as Vector3).normalized() * sin(PI * e) * minf(0.5 * far, 0.09); n = (_from.n as Vector3).slerp(to.n, smoothstep(0.25, 0.95, h)).normalized()
			var ahead: Vector3 = to.p - _from.p; dir = (_from.dir as Vector3).lerp(ahead.normalized(), smoothstep(0.0, 0.25, h)).lerp(to.dir, smoothstep(0.55, 1.0, h)); if s == S.LET_GO: dir = _from.dir.lerp(to.dir, h); why = "fright"      # (a frightened shrimp shoots off backwards)
			body.afloat = (h > 0.06 or s != S.HOP) and h < 0.94
		S.WALK, S.PICK:
			var o := _spot(g, mind.q, mind.head); pos = o.p; n = o.n; dir = o.dir; body.afloat = false; why = "food" if s == S.PICK else "calm"; at = pos + dir * 0.03
		_:
			host = -1; pos = ledge; n = up; dir = face; body.afloat = false
			if s == S.HIDE: why = "fright"; at = eye; k = 0.7
			elif s == S.GO and mind.st > mind.pick - 0.35: why = "fright"; at = mind.fish[g].pos; dir = _toward(at); k = 0.55      # it gathers itself before it leaps
			elif g >= 0: why = "her"; at = mind.fish[g].pos; dir = _toward(at); k = 0.8
			elif eye.distance_to(ledge) < 2.2: why = "her"; at = eye; k = 0.6
	if g >= 0 and school.head != null and mind.fish[g].state == mind.State.POSE: _watched(g, s == S.CALL or s == S.GO)
	_cling(); body.feel(why, k, at); body.pose(pos, dir, n, dt); tick_ms += (Time.get_ticks_usec() - t0) / 1000.0
## Its guest's eye goes with it: down to the ledge while it waits, then after the shrimp round its own face, a little late (head_motion.gd eases it).
const EYE := Vector2(0.31, 75.0)      # where a fish's eye is: lengths ahead of its middle, degrees round
func _watched(g: int, waits: bool) -> void:
	var to := Vector3((mind.q.x - EYE.x) * 1.6, (EYE.y - rad_to_deg(absf(mind.q.y))) / 90.0 * 0.28, 0.16 * mind.side)
	if waits: to = Vector3(-0.1, -0.5, 0.6 * mind.side)
	school.head.look(g, to)
func _toward(p: Vector3) -> Vector3: var d := p - ledge; d -= up * d.dot(up); return face.slerp(d.normalized(), 0.6) if d.length() > 0.02 and d.normalized().dot(face) > -0.9 else face

## Once the fish are drawn: along with the one it stands on.
func ride() -> void:
	if host < 0 or skin == null: return
	var now := skin.frame(host, hx); if body.afloat: held = now; return
	var by := now * held.affine_inverse(); body.carry(by); pos = by * pos; held = now; _cling()

## A foot stands on flesh: where a gill cover opens under it, it goes out with it.
var _stands := {}      # leg -> the place on the skin it was set down on
func _cling() -> void:
	if host < 0 or body.afloat: _stands.clear(); return
	var back := held.affine_inverse()
	for i in body.legs.size():
		var l: Dictionary = body.legs[i]
		if l.k < 1.0: _stands.erase(i)
		else:
			if not _stands.has(i): _stands[i] = skin.find(host, back * (l.at as Vector3))
			l.at = held * skin.point(host, _stands[i])
