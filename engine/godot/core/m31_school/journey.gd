## Journey 0.1.0 (fish movement thread, 28 Dec 2026): how a species spends its seconds. Until now every fish of the school rules swam on at one speed and wandered by the same noise, so a hawkfish
## travelled like a trevally. A species' record (gaits.json `goes`) is a handful of acts (a snapper: beat, glide, hang); each fish does one after another, by weight and by what follows what, and
## says at each step how fast it wants to go, how it turns, tips, leans and rises. The school's rules (school_sim.gd) still decide where: neighbours, rock, home, fright come first.
## Engine-free, seeded, fixed step. Speeds in body lengths a second.
extends RefCounted

const PATH := "res://core/m31_school/gaits.json"
static var on := OS.get_environment("AO_GAIT") != "0"      # 0 = as before 28 Dec: every species moves alike
static var _all := {}

## The movement record of an export (its style does not matter); {} = none: it moves as before.
static func record(asset: String) -> Dictionary:
	if not on or asset == "": return {}
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string(PATH)).species
	return _all.get(asset.trim_suffix("_nemo").trim_suffix("_abzu"), {})

class Act:
	extends RefCounted
	var name := ""; var w := 1.0; var s := Vector2.ONE; var v := Vector2.ZERO; var turn := Vector2.ZERO; var pitch := Vector2.ZERO; var roll := Vector2.ZERO; var lift := Vector2.ZERO
	var way := 0; var then := -1; var near := 0.0; var alt := false; var sits := false; var fade := 0.0; var up := -1.0; var nip := 0; var ground := -1.0; var spines := false
	func _init(n: String, d: Dictionary, names: Array) -> void:
		name = n; w = float(d.w); s = _v(d.s); v = _v(d.v); turn = _v(d.get("turn", [0, 0])) * (PI / 180.0); pitch = _v(d.get("pitch", [0, 0])) * (PI / 180.0); roll = _v(d.get("roll", [0, 0])) * (PI / 180.0); lift = _v(d.get("lift", [0, 0]))
		way = ["", "bob", "arc"].find(d.get("way", "")); then = names.find(d.get("then", "")); near = float(d.get("near", 0.0)); alt = d.has("alt"); sits = d.has("sits"); fade = float(d.get("fade", 0.0)); up = float(d.get("up", -1.0)); nip = int(d.get("nip", 0)); ground = float(d.get("ground", -1.0)); spines = d.has("spines")
	static func _v(q: Array) -> Vector2: return Vector2(q[0], q[1])

const MOUTH := 0.48         # its mouth is so far before its middle (BL)
const TAIL := 0.55          # DEFAULT: ... and its tail behind it: half its length, and what a fan is longer
const DOWN_S := 0.28       # DEFAULT (s): how fast a fish closes the rest of its way to the ground ...
const DOWN_V := 2.0        # DEFAULT, ESTIMATE (BL/s): ... and never faster than this
const GO_V := 1.3          # DEFAULT, ESTIMATE (BL/s): how fast it swims to food it has seen from further off
const WALL_NOSE := -0.12   # DEFAULT (rad): how it holds itself before a rock face
const DOWN_MOST := 6.0     # DEFAULT (s): after this long on its way down it gives up and does something else
const BELLY := 0.4          # DEFAULT, ESTIMATE (BL): so high over the ground is the middle of a fish that neither eats nor sits
const LOW := 0.28           # DEFAULT, ESTIMATE (BL): ... and of one that eats, whatever its mouth would like: its belly is not in the ground
const CLEAR := 0.1         # DEFAULT, ESTIMATE (BL): so far off rock a swimming fish keeps its snout
const SEES := 6.5          # DEFAULT, ESTIMATE (BL): so far down and so far ahead it sees ground worth going to
const AT_FOOD := 0.1       # DEFAULT, ESTIMATE: how much its school, its home and the current's wander still steer a fish that goes to its food
const LAG_S := 0.35       # DEFAULT (s): fish that do a thing together do it within this of each other

var acts: Array[Act] = []
var up := 0.4; var down := 0.8        # s: how fast it gains speed, how slowly it loses it
var rate := 2.0                       # rad/s: how sharply it turns at most
var together := 0.0                   # how much of the school does the same things at the same time
var sits_any := false; var rolls_any := false; var spines_any := false      # does this species ever do that
var mean_v := 1.0                     # how fast it gets on, all in all
var tip_s := 0.22                    # DEFAULT (s): how fast it tips and leans
var noise := 1.0                      # x the school's own turning noise
var keeps := 0.0                      # how much of the current it swims off of its own accord: 1 = it lives round one spot and stays there (a boxfish), 0 = it lets itself be carried
var snap := 1.0; var _full := 2.0 / PI      # how it turns: 1 = it swings into a turn and out of it, towards 0 = at full rate from its start to its end (a boxfish); its mean rate then (x the most)
var sit_h := 0.0; var sink := 0.0     # a fish that sits: its middle this high over its seat (BL), and how fast it sinks to it
# what each fish wants now
var v := PackedFloat64Array(); var tau := PackedFloat64Array(); var yaw := PackedFloat64Array(); var pitch := PackedFloat64Array(); var roll := PackedFloat64Array(); var lift := PackedFloat64Array()
var settled := 1.0                    # how near its food the fish last asked about is (1 = over it): so little does anything else steer it
var act := PackedInt32Array()
var sit := PackedByteArray()          # 1 = it wants to be seated
var seated := PackedFloat64Array()    # 0 .. 1: it is
var nip := PackedInt32Array()         # how many times it picks at something in this act
var down_v := PackedFloat64Array()    # an act with `ground` (BL its open mouth stands off it): how fast it swims down to it now ...
var _on_way := PackedFloat64Array()   # ... and for how long it has; below 0 = it is there
var deeper := PackedFloat64Array()    # ... how much nearer it must come than it thought (fish/eats.gd says so); INF = nothing there
var wall := PackedByteArray()         # 2 = its food is on the rock face before it, 1 = below it, 0 = not told yet
var _heard := PackedFloat64Array()
var _off := PackedFloat64Array()
var size := PackedFloat64Array()       # how long each is (BL of its kind's mean): a small one's mouth is nearer to its middle
var before := PackedFloat64Array()     # ... and how far off its food is that lies straight before its mouth (BL; below 0: too near; INF: nothing there): what it goes by once it has it
var behind := PackedFloat64Array()     # ... and how far behind its tail the next rock is, while it backs up (INF: none near)
var looked := PackedByteArray()        # ... and whether it has looked if there is ground where it is heading (school_sim.gd world_queries)
var _t := PackedFloat64Array(); var _len := PackedFloat64Array(); var _v := PackedFloat64Array(); var _turn := PackedFloat64Array(); var _turn_s := PackedFloat64Array(); var _pitch := PackedFloat64Array(); var _roll := PackedFloat64Array(); var _lift := PackedFloat64Array()
var _seed := PackedInt64Array(); var _side := PackedInt32Array(); var _shares := PackedByteArray()

func _init(goes: Dictionary, n: int, seed_: int) -> void:
	var names: Array = goes.acts.keys()
	for k in names: var a := Act.new(k, goes.acts[k], names); acts.append(a); sits_any = sits_any or a.sits; rolls_any = rolls_any or a.roll != Vector2.ZERO; spines_any = spines_any or a.spines
	var far := 0.0; var took := 0.0
	for a in acts:
		var b := a; var chain := 0
		while true:
			var q := a.w * (b.s.x + b.s.y) * 0.5; took += q; far += q * (b.v.x + b.v.y) * 0.5; chain += 1
			if b.then < 0 or chain > 4: break
			b = acts[b.then]
	mean_v = maxf(far / maxf(took, 1e-6), 0.1)
	tip_s = float(goes.get("tip_s", tip_s)); up = float(goes.up); down = float(goes.down); rate = deg_to_rad(float(goes.rate)); noise = float(goes.get("noise", 1.0)); keeps = float(goes.get("keeps", 0.0)); snap = float(goes.get("snap", 1.0)); sit_h = float(goes.get("sit", 0.0)); sink = float(goes.get("sink", 0.0))
	if snap != 1.0:
		_full = 0.0; for q in 64: _full += pow(sin(PI * (q + 0.5) / 64.0), snap) / 64.0
	for a in [v, tau, yaw, pitch, roll, lift, seated, _t, _len, _v, _turn, _turn_s, _pitch, _roll, _lift, down_v, _on_way, deeper]: a.resize(n)
	act.resize(n); sit.resize(n); nip.resize(n); wall.resize(n); looked.resize(n); before.resize(n); before.fill(INF); behind.resize(n); behind.fill(INF); _heard.resize(n); _off.resize(n); size.resize(n); size.fill(1.0); _seed.resize(n); _side.resize(n); _shares.resize(n); tau.fill(up)
	together = float(goes.get("together", 0.0)); var share := together
	for i in n:
		_seed[i] = (seed_ * 7919 + i * 104729 + 13) & 0x7fffffff; _side[i] = 1 if _r(i) < 0.5 else -1
		var lag := _r(i) * LAG_S
		if _r(i) < share: _shares[i] = 1; _seed[i] = (seed_ * 7919 + 77) & 0x7fffffff; _side[i] = 1      # (the same acts as its fellows, a moment sooner or later)
		else: lag = 0.0
		_r(i); _next(i, 0.0, 0.0); _t[i] = -lag if lag > 0.0 else _r(i) * _len[i]; v[i] = _v[i]

func _r(i: int) -> float: _seed[i] = (_seed[i] * 1103515245 + 12345) & 0x7fffffff; return float(_seed[i] >> 8) / 8388608.0
func _in(i: int, q: Vector2) -> float: return lerpf(q.x, q.y, _r(i))

func _next(i: int, near: float, pull: float) -> void:
	var k := acts[act[i]].then if _len[i] > 0.0 else -1
	if k < 0:
		var all := 0.0; for a in acts: if a.near == 0.0 or near < a.near: all += a.w
		var q := _r(i) * all; k = 0
		for j in acts.size():
			if acts[j].near > 0.0 and near >= acts[j].near: continue
			q -= acts[j].w; if q <= 0.0: k = j; break
	var a := acts[k]; act[i] = k; _t[i] = 0.0; _len[i] = _in(i, a.s); _v[i] = _in(i, a.v); _pitch[i] = _in(i, a.pitch); _lift[i] = _in(i, a.lift); nip[i] = a.nip; _on_way[i] = 0.0 if a.ground >= 0.0 else -1.0; wall[i] = 0; looked[i] = 0; before[i] = INF; deeper[i] = 0.0; _heard[i] = 0.0; _off[i] = 0.0; sit[i] = 1 if a.sits else 0
	_side[i] = -_side[i] if a.alt else (1 if _r(i) < 0.5 + (0.0 if _shares[i] else clampf(1.5 * pull, -0.5, 0.5)) else -1); _turn[i] = _in(i, a.turn) * _side[i]; _roll[i] = _in(i, a.roll) * (1.0 if _r(i) < 0.5 else -1.0)
	_turn_s[i] = clampf(absf(_turn[i]) / (rate * _full), 0.1, _len[i])

## Its back fin stands up (a foxface that takes a look round).
func spines(i: int) -> bool: return acts[act[i]].spines

## Fish i, `dt` further on. now_v: how fast it goes; near: how far floor or rock is (BL); pull: how hard its home, its school and the rocks would turn it, + to its left. How much it turns is
## its own; which way, they say: a wrasse that swerves near the end of its home swerves back, and a turn that would part a fish from its school is not swum out.
## homeward: past the end of its home and still leaving it, 0 .. 1 = how far, signed as pull: then it turns about, as sharply as its kind does.
func step(i: int, dt: float, now_v: float, near: float, pull := 0.0, homeward := 0.0) -> void:
	if _on_way[i] < 0.0: _t[i] += dt
	else:
		_on_way[i] += dt; _t[i] = minf(_t[i] + dt, 0.0)
		if _on_way[i] > DOWN_MOST: _on_way[i] = -1.0; _t[i] = _len[i]
	if _t[i] >= _len[i]: _next(i, near if homeward == 0.0 else INF, clampf(pull + homeward, -1.0, 1.0))      # (it looks for food at home, not on its way out of it)
	var a := acts[act[i]]; var t := maxf(_t[i], 0.0); var q := t / _len[i]
	v[i] = _v[i] * (1.0 - a.fade * q); tau[i] = (a.up if a.up > 0.0 else up) if v[i] > now_v else down
	yaw[i] = _turn[i] / _turn_s[i] * (0.5 * PI * sin(PI * t / _turn_s[i]) if snap == 1.0 else pow(sin(PI * t / _turn_s[i]), snap) / _full) if t < _turn_s[i] else 0.0      # (it swings into a turn and out of it)
	before[i] -= now_v * dt
	if eating(i): homeward = 0.0
	if yaw[i] * pull < 0.0: yaw[i] *= maxf(1.0 - 2.0 * absf(pull), 0.0)
	if homeward != 0.0: yaw[i] = lerpf(yaw[i], signf(homeward) * 0.6 * rate, minf(2.0 * absf(homeward), 1.0))
	if not eating(i) and before[i] < 0.3: v[i] = minf(v[i], clampf(before[i] / DOWN_S, -0.6, GO_V)); tau[i] = minf(tau[i], 0.15); if before[i] < 0.05: _lift[i] = maxf(_lift[i], 0.35)
	if not eating(i) and before[i] < 0.3: yaw[i] = _side[i] * 0.7 * rate if absf(yaw[i]) < 0.7 * rate else yaw[i]      # (and turns and rises until its way is free)
	if v[i] < 0.0 and behind[i] < 0.3: v[i] = maxf(v[i], -maxf(behind[i], 0.0) / DOWN_S); tau[i] = minf(tau[i], 0.12)
	var k := 1.0 - exp(-dt / tip_s); pitch[i] += (_pitch[i] - pitch[i]) * k; roll[i] += (_roll[i] - roll[i]) * k * 0.6
	var l := _lift[i] * (sin(TAU * q) if a.way == 1 else maxf(1.0 - 1.4 * q, -0.4) if a.way == 2 else 1.0); lift[i] += (l - lift[i]) * (1.0 - exp(-dt / 0.08))

## Fish i eats off the ground: how fast it must rise (BL/s) to bring its mouth there; gap: how high its middle is over it. NAN = it does not.
## From higher up it swims there, nose first, and only sinks the last of the way.
func to_ground(i: int, gap: float) -> float:
	var a := acts[act[i]]
	if a.ground < 0.0: down_v[i] = 0.0; return NAN
	if before[i] < INF:      # (a knob of coral stands between it and the ground: that is as good)
		var far := _told(i, before[i], deeper[i]); var go_ := clampf(far / DOWN_S, -0.8, GO_V); v[i] = go_ * cos(pitch[i]); tau[i] = 0.12; settled = 1.0; down_v[i] = absf(go_) if _on_way[i] >= 0.0 else 0.0
		if absf(far) < 0.05: _on_way[i] = -1.0
		var low := gap - (MOUTH * size[i] * sin(maxf(-pitch[i], 0.0)) + a.ground)
		return maxf(go_ * sin(pitch[i]), clampf(-low / DOWN_S, 0.0, 0.8)) if far < 0.05 or low < -0.05 else go_ * sin(pitch[i])      # (too low, near or not: before ground that climbs its mouth was there and its belly in the sand: it rises as well. Where the ground climbs behind it, backing off alone never got it clear: a small fish hung there for six seconds with its belly in the sand)
	var over := gap - (MOUTH * size[i] * sin(maxf(-pitch[i], 0.0)) + a.ground); over = _told(i, over, deeper[i] * sin(maxf(-pitch[i], 0.0))); var r := clampf(-over / DOWN_S, -DOWN_V, 0.8); down_v[i] = absf(r) if _on_way[i] >= 0.0 else 0.0
	if _on_way[i] >= 0.0:
		if over > 0.5: v[i] = maxf(v[i], minf(1.6 * (over - 0.5), GO_V)); tau[i] = up; r = maxf(r, -maxf(v[i], 0.4))
		if absf(over) < 0.05 and absf(pitch[i] - _pitch[i]) < 0.12: _on_way[i] = -1.0
	settled = 1.0 - clampf(over - 0.5, 0.0, 1.0)
	return r
## ... or off a rock face: far = how far its middle is from it (BL), facing = how squarely it points at it (1 = straight, below 0: away). It swims up to it and holds its mouth there.
func to_wall(i: int, far: float, facing: float) -> void:
	var over := far - (MOUTH * size[i] * maxf(facing, 0.0) + acts[act[i]].ground); over = _told(i, over, deeper[i]); _pitch[i] = WALL_NOSE; tau[i] = 0.12; down_v[i] = 0.0; settled = 1.0
	v[i] = clampf(over / DOWN_S, -0.8, GO_V) * clampf(2.0 * facing - 0.6, 0.0, 1.0) if over > 0.0 else clampf(over / DOWN_S, -0.8, 0.0)
	if _on_way[i] >= 0.0 and absf(over) < 0.05 and facing > 0.85: _on_way[i] = -1.0
## How far it still has to go. raw: as it reckons itself; need: as its mouth found when it last closed on nothing (fish/eats.gd). From then on it goes by the mouth.
func _told(i: int, raw: float, need: float) -> float:
	if deeper[i] != _heard[i]: _heard[i] = deeper[i]; _off[i] = need - raw if deeper[i] != 0.0 else 0.0
	return raw + _off[i]
func give_up(i: int) -> void: _on_way[i] = -1.0; _t[i] = _len[i]; nip[i] = 0
## How far before its food it holds its mouth (BL).
func stand(i: int) -> float: return acts[act[i]].ground if eating(i) else CLEAR
func eating(i: int) -> bool: return acts[act[i]].ground >= 0.0
## Who is at its food: how many bites this act has, which act it is, how long it is in it, whether it is there (below 0), how long the act is.
func meal() -> Array: return [nip.duplicate(), act.duplicate(), _t.duplicate(), _on_way.duplicate(), _len.duplicate()]
