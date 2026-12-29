## What the sound hears of a ship 1.0.0 (29 Dec 2026, sound thread; Gary: "Atlas/ship need more foley/effects. And thrusters", "Start up sounds. Engines. Displays."). A part of the ear (sound_ear.gd): it reads vessel_rig.gd and turns
## what moves on the ship into numbers and happenings; how a thing sounds is in core/m41_sound/recipes.json. It changes nothing on the ship.
##   numbers   ship (1 = one is near), ship_near (m), ship_l and ship_r (0 to 1: how fast each screw turns), ship_go (the faster of the two), ship_push (0 to 1.3: what is asked of them), ship_boost (0 to 1), ship_v (m/s), ship_beat (blades a
##             second), ship_servo (rad/s: the wheels that hold the glass ball level, the engines as they tip, the tail's rams), ship_seen (0 to 1: how much of the picture it takes), inside (0 to 1: the ear is in the glass ball, seeing through
##             her eyes), aboard (0 to 1: she is), watch (0 to 1: the quiet watch), power (0 to 1: the ship is switched on), wet (1 as she comes up into the cabin, 0 when she has dripped dry), dock_go (rad/s: ring and tilt of Atlas's dock)
##   happens   ship relay, ship engine {side, all}, ship screen {side}, ship lines, ship bar {nth}, ship ready, ship off, ship engines off (the start-up, told by the ship's own clock: vessel_rig.gd wake_did); ship boosts, ship eases;
##             ship turns back (a screw goes over into reverse); ship vents {full}; ship knocks {hard}; ship answers, ship bows; lever notch {home}, lever gate, lever moves {fast}, stick moves {fast}; key lamps {on}, key call {on}, key watch {on},
##             key sonar, sonar meets {far}; lid opens, lid shuts; she comes in, she goes out; sits down; dock rail, dock arm, dock pin, dock lets go
extends RefCounted

const HEARD := 70.0        # m: beyond it a ship is not heard
const BLADES := 5.0        # of each screw (tools/small_sub/gear.py)
const TURNS := 9.0         # rad/s at full thrust (vessel_rig.gd PROP_TURN)
const PULLS := 0.9         # rad/s of the lever, or the stick, that is heard to move
const FULL_AGAIN := 9.0    # s until the tanks are full of air again (craft_air.gd VENT_FILL_S)
var ships: Array = []       # GameSound finds them
var _of = null; var _w := {}

func tick(dt: float, t: float, ear) -> void:
	var N: Dictionary = ear.numbers; var v = null; var near := HEARD
	for q in ships:
		if is_instance_valid(q) and q.is_inside_tree() and q.visible: var d: float = q.frame().origin.distance_to(ear.eye.origin); if d < near: near = d; v = q
	if v == null:
		for k: String in ["ship", "ship_l", "ship_r", "ship_go", "ship_push", "ship_boost", "ship_v", "ship_beat", "ship_servo", "ship_seen", "inside", "watch", "dock_go", "power"]: N[k] = 0.0
		N.wet = maxf(float(N.get("wet", 0.0)) - dt / 16.0, 0.0); _of = null; return
	if v != _of: _of = v; _w = {}
	var f: Transform3D = v.frame(); var j: Dictionary = v.jets_now(); var H: Dictionary = ear.her; var s = v.sub; var m = v.moves; var c := 1.0 - exp(-dt / 0.08); var a = v.act(); var seated: bool = v.girl_aboard()
	H.ship = f.origin; H.ship_l = _apart(f, j.jets[0][0] if not j.is_empty() else f * Vector3(-1.2, 0, 1)); H.ship_r = _apart(f, j.jets[1][0] if not j.is_empty() else f * Vector3(1.2, 0, 1)); H.board = f.origin + v.cabin().basis * Vector3(0, -0.15, -0.72); H.ring = v.cabin() * Vector3(0, -0.9, 0.2)
	N.ship = 1.0; N.ship_near = near; N.at_ship = f.origin; N.ship_l = absf(m.spin[0]); N.ship_r = absf(m.spin[1]); N.ship_go = maxf(N.ship_l, N.ship_r); N.ship_beat = N.ship_go * TURNS * BLADES / TAU
	N.ship_push = lerpf(float(N.get("ship_push", 0.0)), (s.throttle as Vector3).length(), c); N.ship_boost = lerpf(float(N.get("ship_boost", 0.0)), 1.0 if s.is_boosting else 0.0, 1.0 - exp(-dt / 0.25)); N.ship_v = v.velocity.length(); N.watch = v.watch
	var tips := absf(m.engine[0] - float(_was("el", m.engine[0]))) + absf(m.engine[1] - float(_was("er", m.engine[1]))) + 0.7 * absf(m.tail - float(_was("tail", m.tail))); var ball: float = absf(v.cradle.dive.mv) + absf(v.cradle.lean.mv)
	N.ship_servo = lerpf(float(N.get("ship_servo", 0.0)), minf(maxf(tips * 0.5 / maxf(dt, 1e-4), ball), 4.0), c)
	var half := tan(deg_to_rad(ear.fov) * 0.5); N.ship_seen = lerpf(float(N.get("ship_seen", 0.0)), 1.0 if near < 1.3 else ear.inside(ear.eye, f.origin, ear.fov) * clampf(2.6 / (2.0 * half * near), 0.0, 1.0), 1.0 - exp(-dt / 0.25))
	var on = v.get("wake_t"); N.power = move_toward(float(N.get("power", 0.0)), 1.0 if (seated and a.phase == "seated" if on == null else float(on) >= 0.0) else 0.0, dt / 1.2)
	N.inside = move_toward(float(N.get("inside", 0.0)), 1.0 if near < v.WINDOW else 0.0, dt / 0.09)

	# the start-up, by the ship's own clock
	var whole: float = 1.0 if v.get("wake_all") == null else float(v.get("wake_all"))
	for what: String in _woke(v):
		match what:
			"relay": ear.say("ship relay", H.board)
			"engine_l": ear.say("ship engine", H.ship_l, {"side": 0.0, "all": whole})
			"engine_r": ear.say("ship engine", H.ship_r, {"side": 1.0, "all": whole})
			"screen_l": ear.say("ship screen", H.board, {"side": 0.0})
			"screen_r": ear.say("ship screen", H.board, {"side": 1.0})
			"lines": ear.say("ship lines", H.board)
			"bar": _w.bars = int(_w.get("bars", 0)) + 1; ear.say("ship bar", H.board, {"nth": float(_w.bars)})
			"ready": ear.say("ship ready", H.board); _w.bars = 0
			"off": ear.say("ship off", H.board); _w.bars = 0
			"engines_off": ear.say("ship engines off", f.origin)
	# thrust
	if _turned("boost", s.is_boosting): ear.say("ship boosts" if s.is_boosting else "ship eases", f.origin)
	for i in 2:
		if absf(m.spin[i]) > 0.15 and _turned("back%d" % i, m.spin[i] < 0.0): ear.say("ship turns back", H.ship_l if i == 0 else H.ship_r)
	_w.tank = minf(float(_w.get("tank", 1.0)) + dt / FULL_AGAIN, 1.0); var open: bool = v.vents_now().open
	if _turned("vent", open) and open and _w.tank > 0.3: ear.say("ship vents", f * Vector3(0, 0.55, 1.25), {"full": _w.tank}); _w.tank = 0.0
	if s.bumped and s.last_impact > 0.35 and t - float(_w.get("hit", -9.0)) > 0.25: _w.hit = t; ear.say("ship knocks", f.origin, {"hard": s.last_impact})
	# how it greets her
	var bows: int = v.mind.nods + v.mind.byes; if _w.has("bows") and bows > int(_w.bows): ear.say("ship bows", f.origin)
	_w.bows = bows
	if v.mind._answer < float(_was("answer", v.mind._answer)): ear.say("ship answers", f * Vector3(0, -0.6, -1.4))
	# what her hands work
	var h = v.handles
	if seated and a.phase == "seated":
		if h._was != int(_was("notch", h._was)): ear.say("lever notch", H.board, {"home": float(h._was == 0)})
		if _turned("gate", h._past): ear.say("lever gate", H.board)
		if _starts("lever", (h._lv as Vector3).length(), PULLS): ear.say("lever moves", H.board, {"fast": (h._lv as Vector3).length()})
		if _starts("stick", (h._sv as Vector2).length(), PULLS): ear.say("stick moves", H.board, {"fast": (h._sv as Vector2).length()})
	if _turned("lamps", v.lamps_on) and seated: ear.say("key lamps", H.board, {"on": float(v.lamps_on)})
	if _turned("call", v.calls) and seated: ear.say("key call", H.board, {"on": float(v.calls)})
	if _turned("watch", s.silent) and seated: ear.say("key watch", H.board, {"on": float(s.silent)})
	var k = v.cockpit
	if k != null:
		if _turned("ping", k.sonar >= 0.0) and k.sonar >= 0.0: ear.say("key sonar", H.board); _w.met = 0
		if k.sonar >= 0.0 and k.found.size() > int(_w.get("met", 0)): _w.met = k.found.size(); var q: Dictionary = k.found[-1]; ear.say("sonar meets", q.pos, {"far": f.origin.distance_to(q.pos)})
	# in and out
	var lid: float = v._flap; var was: float = _was("lid", lid)
	if lid > 0.0 and was <= 0.0: ear.say("lid opens", H.ring)
	elif lid <= 0.0 and was > 0.0: ear.say("lid shuts", H.ring)
	var air: bool = v.air_at(H.head) > 0.5
	if _turned("air", air) and a.kind == "aboard": ear.say("she comes in" if air else "she goes out", H.ring, {"size": 0.35}); N.wet = 1.0 if air else 0.0
	if _turned("seat", a.kind == "aboard" and a.phase == "seated") and a.phase == "seated": ear.say("sits down", H.head)
	N.wet = maxf(float(N.get("wet", 0.0)) - dt / 16.0, 0.0)
	# Atlas's dock on the lid
	var his = v.atlas; N.dock_go = 0.0
	if is_instance_valid(his) and his.get("seat_") != null and his.seat_.docked:
		var d = his.seat_.dock; N.dock_go = minf(maxf(absf(d.ring.mv), absf(d.tilt.mv)) + 9.0 * absf(d.lift.mv) + 0.5 * maxf(absf(d.arms[0].mv), absf(d.arms[1].mv)), 4.0)
		for q: String in d.knocks: if t - float(_w.get("k" + q, -9.0)) > 0.12: _w["k" + q] = t; ear.say("dock " + q, H.atlas)
		if _turned("clear", d.clear) and d.clear: ear.say("dock lets go", H.atlas)

## the two engines are heard twice as far apart as they are, so that an ear can tell them from each other
static func _apart(f: Transform3D, p: Vector3) -> Vector3: return p + f.basis.x * f.basis.x.dot(p - f.origin)
## the names of what has just happened in the start-up
func _woke(v) -> Array: var w = v.get("wake_did"); return w if w != null else []
func _was(k: String, now): var w = _w.get(k, now); _w[k] = now; return w
func _turned(k: String, now: bool) -> bool: var w = _w.get(k, now); _w[k] = now; return w != now      # not at the first look
func _starts(k: String, v: float, mark: float) -> bool:
	if _w.get(k, false): _w[k] = v > mark * 0.35; return false
	_w[k] = v > mark; return _w[k]
