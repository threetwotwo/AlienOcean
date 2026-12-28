## Sand touch 0.1.0 (28 Dec 2026, sand thread): who touches the sand, and how. Reads where bodies are and tells the marks (adapters/godot/sand_marks.gd) and the puffs (adapters/godot/bubbles.gd, "stir").
## The body is never moved: a hand that rests on the floor sinks in by letting the sand give way under it. A touch looks its floor up once a limb, not once a finger.
##   girl(rig, dt, t)         her palms, fingers, feet, shins and knees, and the water of her backpack's jets
##   animal(shell, dt, t)     the feet of a creature on legs (fish/shell_animal.gd)
##   landed / dragged         what the puffs are made of: a touch faster than SOFT m/s stirs sand up, a slow hand does not
class_name SandTouch
extends RefCounted

## limb -> its points: [bone, toward bone, how far, radius m, how deep it sinks at rest m]. The first one finds the floor
const HAND := [["hand", "middle_01", 0.62, 0.034, 0.020], ["hand", "pinky_01", 0.75, 0.026, 0.016], ["thumb_02", "thumb_03", 0.3, 0.013, 0.018], ["thumb_02", "thumb_03", 1.5, 0.012, 0.018], ["index_02", "index_03", 0.0, 0.011, 0.022], ["index_02", "index_03", 0.95, 0.011, 0.022], ["index_02", "index_03", 1.9, 0.011, 0.018], ["middle_02", "middle_03", 0.0, 0.011, 0.022], ["middle_02", "middle_03", 0.95, 0.011, 0.022], ["middle_02", "middle_03", 1.9, 0.011, 0.018],
	["ring_02", "ring_03", 0.0, 0.011, 0.022], ["ring_02", "ring_03", 0.95, 0.011, 0.022], ["ring_02", "ring_03", 1.9, 0.011, 0.018], ["pinky_02", "pinky_03", 0.3, 0.010, 0.022], ["pinky_02", "pinky_03", 1.7, 0.010, 0.018]]
const FOOT := [["foot", "ball", 0.0, 0.055, 0.012], ["foot", "ball", 0.55, 0.045, 0.012], ["foot", "ball", 1.15, 0.042, 0.012]]
const SHIN := [["calf", "foot", 0.0, 0.080, 0.018], ["calf", "foot", 0.45, 0.070, 0.012]]
const TOE_R := 0.0055; const TOE_SINK := 0.0048      # m: a crab's toe pricks, a little larger than life
const DOWN_M := 0.004        # m: nearer than this it truly lies on the sand
const GRIP_M := 0.025        # m: skin holds the sand it lies on; it slides once it has gone this far, and then drags behind
const SOFT := 0.10           # m/s
const JET_M := 1.3           # m a jet is felt; the puffs' own reach is 1.1

var marks: SandMarks
var bubbles: Bubbles = null
var _was := {}               # limb -> [where it was, how surely it lay there]
var _held := {}; var _loose := {}; var _dust := {}; var _jet := 0.0; var _rng := RandomNumberGenerator.new()

func _init(m: SandMarks, b: Bubbles = null) -> void: marks = m; bubbles = b

func girl(rig: ActorRig, dt: float, t: float) -> void:
	if rig.mq == null or rig.mq.skin_body == null or not rig.visible or not rig.mq.skin_body.has_method("_pose"): return      # (the grey swimmer leaves no marks)
	var g = rig.mq.skin_body; var xf: Transform3D = g.skel.global_transform
	for s in ["_l", "_r"]:
		_limb("hand" + s, HAND, g, xf, s, dt, t); _limb("foot" + s, FOOT, g, xf, s, dt, t); _limb("shin" + s, SHIN, g, xf, s, dt, t)
	if "pack" in g and g.pack != null and g.pack.jet > 0.15: _jets(g.pack.nozzles(), g.pack.jet, dt)

## A limb with no sand under it looks again a few ticks later, not at every one: from over .65 m up it needs .07 s to come down to .30 m even at 5 m/s
const NAP := 4
var _nap := {}               # limb -> ticks until it looks again
func _limb(limb: String, points: Array, g, xf: Transform3D, s: String, dt: float, t: float) -> void:
	var rest: int = _nap.get(limb, 0)
	if rest > 0: _nap[limb] = rest - 1; return
	var hand := points == HAND; var flat := false; var f := []; var most := 0.0; var where := Vector3.ZERO; var last := []
	for i in points.size():
		var q: Array = points[i]; var a: Vector3 = (xf * g._pose(q[0] + s)).origin; var p := a.lerp((xf * g._pose(q[1] + s)).origin, q[2])
		if i == 0:
			f = marks.floor_at(p.x, p.z, p.y + 0.25, 0.9); where = p
			if not f.is_empty() and p.y - f[0] < 0.45: marks.near(p, f[0], 0.05)
			if f.is_empty() or p.y - f[0] > 0.30: _off(limb, points.size()); _nap[limb] = NAP - 1 if f.is_empty() else mini(int((p.y - f[0] - 0.30) * 12.0), NAP - 1); return
		var n: Vector3 = f[1]; var y: float = f[0] - ((p.x - where.x) * n.x + (p.z - where.z) * n.z) / maxf(n.y, 0.3)      # the floor's slope carries to its fingers
		var who := limb + str(i); var gap: float = p.y - q[3] - y; var reach := 0.014; var sink: float = q[4]
		if hand:      # it lands as one: its palm says whether it lies there, and then all its fingers lie there; a hand that hovers off lets go with all of them
			if i == 0:
				var on := gap < sink * smoothstep(reach, 0.0, gap); var h: Vector2 = _held.get(who, Vector2(p.x, p.z)); if gap > 0.034 or gap < -DOWN_M: _loose.erase(limb)
				if on and gap > -DOWN_M and h.distance_to(Vector2(p.x, p.z)) > GRIP_M: _loose[limb] = true
				flat = on and not _loose.has(limb)
			if i > 1: reach = 0.034 if flat else 0.005; sink = q[4] if flat else 0.004      # only its tips graze the sand
			elif not flat: _let(who); continue
		var k := smoothstep(reach, 0.0, gap); most = maxf(most, k if flat or not hand else k * 0.15)
		if hand and i > 1:      # its fingers are pressed as they are, long and round, from joint to joint
			var here := _grip(who, p) if flat and gap < sink * k else p; var now := [q[0].left(5), here, (here.y - sink * k if gap < sink * k else maxf(p.y, y + q[3])) - y, y]
			if not last.is_empty() and last[0] == now[0]: marks.bar(who, Vector3(last[1].x, 0, last[1].z), Vector3(here.x, 0, here.z), q[3], last[2], now[2], y)
			if gap >= sink * k: _held.erase(who)
			last = now; continue
		if gap >= sink * k: _let(who); continue
		marks.press(who, _grip(who, p) if flat or not hand else p, q[3], sink * k, y)
	where.y = f[0]; _puff(limb, where, most, 1.0 if limb.begins_with("hand") else 1.5, dt, t)

## where the sand feels it: it stays put while the body over it sways a little
func _grip(who: String, p: Vector3) -> Vector3:
	var h: Vector2 = _held.get(who, Vector2(p.x, p.z)); var go := Vector2(p.x, p.z) - h; h += go.normalized() * maxf(go.length() - GRIP_M, 0.0); _held[who] = h
	return Vector3(h.x, p.y, h.y)

func _let(who: String) -> void: _held.erase(who); marks.lift(who)

func _off(limb: String, n: int) -> void:
	if not _was.has(limb): return
	_was.erase(limb); for i in n: _let(limb + str(i))

## a touch that comes fast throws up a ring of sand, a limb drawn through it leaves a trail of it
func _puff(limb: String, p: Vector3, k: float, big: float, dt: float, t: float) -> void:
	var was: Array = _was.get(limb, [p, 0.0, 0.0]); var v := (p - (was[0] as Vector3)) / maxf(dt, 1e-4); var speed := Vector2(v.x, v.z).length()
	_was[limb] = [p, k, lerpf(was[2], speed, 0.3)]
	if bubbles == null or k < 0.2: return
	if was[1] < 0.2 and k >= 0.2 and _dust.get(limb + "!", -9.0) < t - 0.6:
		_dust[limb + "!"] = t
		for i in 8: var a := TAU * (i + _rng.randf()) / 8.0; var d := Vector3(cos(a), 0, sin(a)); _grains(p + d * 0.06 * big, d * _rng.randf_range(0.10, 0.26) * big + v * 0.15 + Vector3(0, _rng.randf_range(0.05, 0.16), 0), 0.055 * big, 0.95, t)
	var go: float = _dust.get(limb, 0.0) + dt * 14.0 * clampf((float(was[2]) - SOFT) / 0.5, 0.0, 1.0)
	if go >= 1.0: go -= 1.0; _grains(p + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.02, v * 0.3 + Vector3(0, _rng.randf_range(0.03, 0.12), 0), 0.055 * big, 0.85, t)
	_dust[limb] = go

func _grains(p: Vector3, v: Vector3, r: float, thick: float, t: float) -> void: bubbles.froth(p + Vector3(0, 0.045, 0), v, r * _rng.randf_range(0.8, 1.3), thick, _rng.randf_range(1.4, 2.8), t, "stir", 0.5, 3.5)

## the water of a jet digs where it strikes: ten small blows a second (the puff over it is the bubbles' own, _stir)
func _jets(nz: Array, push: float, dt: float) -> void:
	_jet += dt
	if _jet < 0.1: return
	_jet = 0.0
	for q in nz:
		var from: Vector3 = q[0]; var to := ((q[1] as Vector3) + Vector3(0, -0.25, 0)).normalized()
		marks._q.from = from + to * 0.05; marks._q.to = from + to * JET_M; marks._q.collision_mask = 1; var h := marks.get_world_3d().direct_space_state.intersect_ray(marks._q)
		if h.is_empty() or not marks.grounds.has(h.collider_id): continue
		var near := 1.0 - from.distance_to(h.position) / JET_M; marks.blow(h.position, to, 0.05 + 0.06 * (1.0 - near), 0.004 * near * push, 0.0035 * near * push)

func animal(a: ShellAnimal, dt: float, t: float) -> void:
	var feet := a.feet(); var id := a.get_instance_id()
	for i in feet.size():
		var l: Dictionary = a.legs[i]; var who := "%d.%d" % [id, i]
		if float(l.k) < 1.0: marks.lift(who); continue      # it swings
		if marks.touching.has(who): continue                 # it stands where it stood: nothing to tell
		var f := marks.floor_at(feet[i].x, feet[i].z, feet[i].y + 0.05, 0.2)
		if not f.is_empty(): marks.press(who, Vector3(feet[i].x, f[0] + TOE_R, feet[i].z), TOE_R, TOE_SINK, f[0])
