## M35 Lives, the bloom 0.2.0 (ecosystem thread, 23 Dec 2026): the night the coral trees let go of their eggs, and who comes for them. Nobody plans the night. Each one knows:
##   a tree        how long it has been dark tonight before the moon came up (moonlight right after dusk holds it back), how ripe it is, and what it tastes in the water: eggs or milk of a tree up the current, and it hurries
##   a soldierfish that it is hungry, the eggs it can see near it, her
##   the giant     (a whale shark) the smell of eggs on the current, which it follows up the stream; the eggs before its mouth; her
## The eggs rise, slowly at first between the trees, where the water hardly moves, then away on the current over the crowns (egg_at: one rule for the core and for the shader that draws them).
## How ready a tree is can be seen from outside: glow(i), which the forest shows as its night light. It climbs as the eggs ripen, is brightest while they swell, and goes out with them.
## Real and ours: sandboxes/grey_bloom/PASS.md. Engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Scent := preload("res://core/m35_lives/scent.gd")
enum {SHUT, SWELL, GIVE, SPENT}
enum {ROUND, COME, FEED, LEAVE}
const TREE_DOING := ["asleep", "holding its eggs", "letting go of its eggs", "spent"]
const GIANT_DOING := ["passing by", "following the smell", "swimming through the eggs, mouth open", "leaving"]
const DEF := {"dark_h": 1.0, "ripe_s": 420.0, "sooner": [3.6, 2.2], "look_m": 45.0, "taste_k": 14.0, "eddy": 0.5, "swell_s": 16.0, "give_s": 70.0, "clumps": 48, "eggs": 90, "rise": [0.11, 0.17], "egg_s": 120.0,
	"faint": 0.004, "cruise": 1.0, "feed_v": 0.85, "gape": 1.0, "gone_s": 40.0, "calm_s": 70.0, "fish_see": 16.0, "bites": 7, "digest_s": 60.0}
const BIG := {"fid_m": 6.0, "still_k": 0.25, "rush_k": 3.2, "trust_s": 25.0, "notice_m": 25.0}
const SMALL := {"fid_m": 2.6, "still_k": 0.4, "rush_k": 3.0, "trust_s": 25.0}

class Coral:
	extends RefCounted
	var foot := Vector3.ZERO; var tips := PackedVector3Array(); var milk := false
	var ripe := 0.0; var state := 0; var t := 0.0; var taste := 0.0; var at := -1.0; var gave := -1.0; var clumps: Array = []
class Fish:
	extends RefCounted
	var pos := Vector3.ZERO; var vel := Vector3.ZERO; var home := Vector3.ZERO; var bites := 0; var out := false; var rest := 0.0; var clump = null; var k := 1.0; var scared := 0.0

var p := {}
var trees: Array = []
var clumps: Array = []                   # {p0, rise, birth, left, eggs, tree}: eggs that let go together
var fish: Array = []
var giant = Body.new(); var g_state := ROUND; var g_t := 0.0; var g_trust := 0.0; var g_goal := Vector3.ZERO; var g_way: Array = []; var g_i := 0; var g_smell := 0.0; var g_none := 0.0; var passes := 0; var g_clump = null; var g_met := false; var g_look := 0.0; var g_eaten := 0; var g_calm := 0.0; var g_p := {}; var f_p := {}
var scent = Scent.new()
var current := Vector3(-0.25, 0, 0.02); var crown_y := -7.0; var top_y := 2.2
var ready_tonight := false; var dark_h := 0.0
var events: Array = []
var t := 0.0
var her := Vector3(0, 1e6, 0); var her_v := 0.0
var nose := true; var taste := true      # for tests: what if they could not
var floor_y := Callable()
var last_egg := -1.0
var _rng := RandomNumberGenerator.new(); var _tick := 0.0; var _look := 0; var _none := func(_x: float, _z: float) -> float: return -1e6

## place: {trees: [{foot, tips: PackedVector3Array}], current, crown_y (above it the current runs free), top_y (just under the surface), way: [Vector3] (the giant's round), homes: [Vector3], dark_h}
func setup(place: Dictionary, seed_: int, params := {}) -> void:
	p = DEF.duplicate(); p.merge(params, true); _rng.seed = seed_; current = place.current; crown_y = place.crown_y; top_y = place.top_y; dark_h = place.dark_h; ready_tonight = dark_h >= float(p.dark_h); floor_y = place.get("floor", _none)
	var i := 0
	for q in place.trees:
		var a := Coral.new(); a.foot = q.foot; a.tips = q.tips; a.milk = q.get("milk", i % 2 == 1); a.ripe = _rng.randf_range(0.30, 0.82); trees.append(a); i += 1
	g_way = place.way; giant.half = 0.9; giant.dash = 0.4; giant.turn = 0.32; giant.trail_len = 9.5; giant.over = false; g_i = _rng.randi_range(0, g_way.size() - 1); giant.place(g_way[g_i], g_way[(g_i + 1) % g_way.size()] - g_way[g_i]); g_i = (g_i + 1) % g_way.size()
	g_p = Wariness.DEFAULTS.duplicate(); g_p.merge(BIG, true); f_p = Wariness.DEFAULTS.duplicate(); f_p.merge(SMALL, true)
	for h in place.homes: var f := Fish.new(); f.home = h; f.pos = h; f.k = Nature.pace_k(_rng.randf()); fish.append(f)
	scent.current = current; scent.life = 230.0; scent.every = 5.0; scent.k = 0.05; scent.s0 = 2.0

## Where an egg is at a time after it let go (before that it sits on its branch).
func egg_at(p0: Vector3, rise: float, age: float) -> Vector3:
	var a := maxf(age, 0.0); var below := minf(a, maxf(crown_y - p0.y, 0.0) / rise); return Vector3(p0.x, minf(p0.y + rise * a, top_y), p0.z) + current * (0.12 * below + (a - below))
## How brightly a tree shines, 0 to 1 (0.3: any night that is not its own).
func glow(i: int) -> float:
	var a: Coral = trees[i]
	if not ready_tonight: return 0.3
	match a.state:
		SHUT: return lerpf(0.3, 0.8, smoothstep(0.3, 1.0, a.ripe))
		SWELL: return lerpf(0.8, 1.0, smoothstep(0.0, float(p.swell_s), a.t))
		GIVE: return lerpf(1.0, 0.1, smoothstep(0.0, float(p.give_s), a.t))
	return 0.1
func _say(who: String, what: String) -> void: events.append([snappedf(t, 0.01), who, what])

func step(dt: float, her_: Vector3, her_v_: float) -> void:
	t += dt; her = her_; her_v = her_v_; _tick += dt
	if _tick >= 0.0999: _trees(_tick); _giant_think(_tick); _fish_think(_tick); _tick = 0.0
	var v := float(p.cruise); var hurry := false
	if g_state == FEED: v = float(p.feed_v)
	elif g_state == LEAVE: hurry = g_t < 14.0 and g_calm > 0.0; v = 3.3 if hurry else 1.1
	var goal := g_goal; var q: Vector3 = giant.pos; var h := her - q
	if h.length() < 6.5 and h.dot(giant.fwd()) > -1.0 and g_state != LEAVE:                      # round her, not through her: when she lies nearer than two and a half metres to its line it steers past on the side it is on
		var f: Vector3 = giant.fwd(); var side: Vector3 = f.cross(Vector3.UP).normalized(); var by := h.dot(side); var over_: float = q.y - her.y; var off := Vector2(by, over_).length()
		if off < 2.6: goal = q + f * 5.0 - side * (1.0 if by >= 0.0 else -1.0) * (2.6 - off) * 5.0 + Vector3.UP * signf(over_ + 0.01) * (2.6 - off) * 1.2
	giant.step(dt, goal, v, floor_y, [], Vector3.ZERO, 0.0, hurry)
	for f in fish: _fish_move(f, dt)

## ---- the trees ----
func _trees(dt: float) -> void:
	scent.step(dt); var near := her_v < 1.2
	for i in trees.size():
		var a: Coral = trees[i]; a.t += dt
		match a.state:
			SHUT:
				if not ready_tonight: continue
				a.taste = scent.at(Vector3(a.foot.x, crown_y + 1.0, a.foot.z)) if taste else 0.0
				if taste:                                              # between the trees the water hardly runs: there the taste spreads every way, slowly
					for b in trees:
						if b.state >= GIVE and b.gave >= 0.0: var d: float = a.foot.distance_to(b.foot); if d < float(p.eddy) * (t - b.gave): a.taste = maxf(a.taste, 0.09 * exp(-d / 25.0))
				var k := lerpf(p.sooner[0], p.sooner[1], a.foot.distance_to(her) / float(p.look_m)) if near and a.foot.distance_to(her) < float(p.look_m) else 1.0      # the stage manager's rule: with her resting there it ripens faster, the nearest most, nothing else
				a.ripe += dt / float(p.ripe_s) * maxf(k, 1.0 + float(p.taste_k) * smoothstep(0.004, 0.05, a.taste))
				if a.ripe >= 1.0: a.state = SWELL; a.t = 0.0; a.at = t; _load(a, i); _say("tree %d" % i, "swells")
			SWELL:
				if a.t >= float(p.swell_s): a.state = GIVE; a.t = 0.0; a.gave = t; _say("tree %d" % i, "gives milk" if a.milk else "gives eggs"); scent.leak(Vector3(a.foot.x, crown_y + 1.0, a.foot.z), float(p.give_s), 1.0)
			GIVE:
				if a.t >= float(p.give_s): a.state = SPENT; a.t = 0.0
	clumps = clumps.filter(func(c): return t - c.birth < float(p.egg_s))
	for c in clumps: if c.left > 0 and not c.milk and t >= c.birth: last_egg = t; break

func _load(a: Coral, i: int) -> void:           # every clump knows its branch and its moment: few at first, most in the middle
	for k in int(p.clumps):
		var u := (k + _rng.randf()) / float(p.clumps); var w := 0.5 + (u - 0.5) * (0.55 + 1.8 * absf(u - 0.5) * absf(u - 0.5) * 1.0); var c := {"p0": a.tips[_rng.randi_range(0, a.tips.size() - 1)], "rise": _rng.randf_range(p.rise[0], p.rise[1]), "birth": t + float(p.swell_s) + float(p.give_s) * clampf(w, 0.0, 1.0),
			"left": 0 if a.milk else int(p.eggs), "eggs": 0 if a.milk else int(p.eggs), "milk": a.milk, "tree": i, "new": true, "eaten": []}
		clumps.append(c); a.clumps.append(c)

## ---- the giant ----
func _food(from: Vector3, ahead: Vector3, far: float):          # the thickest eggs it can reach, those before it first
	var best = null; var bw := 0.0
	for c in clumps:
		if c.left <= 4 or t - c.birth < 6.0: continue
		var q := egg_at(c.p0, c.rise, t - c.birth)
		if q.y < crown_y + 1.6: continue
		var d := q - from; var l := d.length()
		if l > far or l < 5.0: continue
		var old := maxf(0.0, t - c.birth - (crown_y - c.p0.y) / c.rise)                    # on the current for so long: the older the thinner, so the way leads up the stream to where they rise
		var w := float(c.left) * (0.35 + maxf(0.0, d.dot(ahead) / l)) / (10.0 + l) / (1.0 + old * old / 200.0)
		w *= 1.0 + 0.8 * d.dot(-current.normalized()) / l                                         # and it feeds into the current, as they do: the next mouthful rather up the stream than down
		if g_calm <= 0.0 and her_v < 1.2: w *= 1.0 + 7.0 * exp(-q.distance_to(her) / 11.0)      # the stage manager's rule: of the eggs it wants anyway, rather those before her
		if w > bw: bw = w; best = c
	return best

func _giant_think(dt: float) -> void:
	g_t += dt; var q: Vector3 = giant.pos; var mouth := q + giant.fwd() * 0.2; g_smell = scent.at(Vector3(q.x, crown_y + 1.0, q.z)) if nose else 0.0; g_calm = maxf(0.0, g_calm - dt)
	var d := q.distance_to(her); var scared := 0.0
	if d < Wariness.reach(her_v, g_trust, g_p) and her_v > 1.3 and g_calm <= 0.0:
		scared = 1.0; g_state = LEAVE; g_t = 0.0; g_calm = float(p.calm_s); _say("giant", "flees")
	g_trust = Wariness.company(g_trust, d, her_v, scared, dt, g_p)
	match g_state:
		ROUND:
			g_goal = g_way[g_i]
			if q.distance_to(g_goal) < 5.0 or g_calm > 0.0 and g_goal.distance_to(her) < 24.0 and fmod(g_t, 1.0) < dt: g_i = (g_i + 1) % g_way.size()
			if g_smell > float(p.faint) and g_calm <= 0.0: g_state = COME; g_t = 0.0; g_none = 0.0; g_met = false; _say("giant", "smells it")
		COME:
			var f = _food(q, giant.fwd(), 16.0)
			if f != null: g_state = FEED; g_clump = f; g_goal = _meet(f); g_t = 0.0; g_none = 0.0; _say("giant", "feeds"); return
			g_none = 0.0 if g_smell > float(p.faint) * 0.5 else g_none + dt
			var up := -current.normalized(); g_goal = q + up * 12.0 + Vector3(-up.z, 0, up.x) * 7.0 * sin(g_t * 0.22) * (1.0 + g_none * 0.08); g_goal.y = crown_y + 3.4      # up the stream while it smells it, wider when it has lost it
			if g_none > 25.0 or g_t > 150.0: g_state = LEAVE; g_t = 0.0; _say("giant", "gives up")
		FEED:
			var got := 0
			for c in clumps:
				if c.left <= 0 or t < c.birth: continue
				if egg_at(c.p0, c.rise, t - c.birth).distance_squared_to(mouth) < 6.0: var n := mini(c.left, maxi(1, int(c.left * 0.35))); c.left -= n; got += n; c.eaten.append([mouth, n])
			g_eaten += got; g_none = 0.0 if got > 0 else g_none + dt
			if got > 0 and g_t > 6.0: g_t = 0.0; passes += 1
			if g_clump != null: if g_clump.left > 4: g_goal = _meet(g_clump)      # the eggs drift on while it comes: it swims to where they will be
			if g_look > 0.0:                                           # on its way past her: a point beside her, on the side where it is
				g_look -= dt; var w_: Vector3 = Vector3(q.x - her.x, 0, q.z - her.z).normalized(); var side: Vector3 = w_.cross(Vector3.UP); side *= 1.0 if side.dot(giant.fwd()) >= 0.0 else -1.0
				g_goal = her + (w_ * 0.4 + side * 0.9).normalized() * 3.0; g_goal.y = clampf(her.y + 0.6, crown_y + 2.4, top_y - 1.6)
				if d < 3.8 or q.distance_to(g_goal) < 1.5 or her_v > 1.3: g_look = 0.0
				else: return
			if q.distance_to(g_goal) < 3.5 or (g_goal - q).dot(giant.fwd()) < 0.0 and q.distance_to(g_goal) < 7.0:
				var f = _food(q, giant.fwd(), 45.0)
				if not g_met and g_trust > 0.4 and her_v < 1.2 and d < 35.0 and her.y > crown_y + 1.5:      # one that has been still in its water a while is worth a look: once, on its way to the next eggs, at arm's length
					g_met = true; g_clump = null; g_look = 40.0; _say("giant", "comes to look")
				elif f != null: g_clump = f; g_goal = _meet(f)
				else: g_clump = null; g_goal = q + giant.fwd() * 9.0 + Vector3.UP * (crown_y + 3.4 - q.y)
			if g_none > float(p.gone_s): g_state = LEAVE; g_t = 0.0; _say("giant", "has had enough")
		LEAVE:
			var far := 0
			for i in g_way.size(): if g_way[i].distance_squared_to(her if her.y < 1e5 else trees[0].foot) > g_way[far].distance_squared_to(her if her.y < 1e5 else trees[0].foot): far = i
			g_goal = g_way[far]
			if g_calm > 0.0 and d < 32.0 and g_t < 40.0: g_goal = q + Vector3(q.x - her.x, 0, q.z - her.z).normalized() * 14.0; g_goal.y = crown_y + 3.4; return      # chased: straight away from her first, home later
			if q.distance_to(g_goal) < 6.0 or g_t > 80.0: g_state = ROUND; g_t = 0.0; g_i = far
func _meet(c) -> Vector3:
	var a: float = t - c.birth; return _dish(egg_at(c.p0, c.rise, a + egg_at(c.p0, c.rise, a).distance_to(giant.pos) / float(p.feed_v)))
func _dish(f: Vector3) -> Vector3: return Vector3(f.x, clampf(f.y, crown_y + 2.4, top_y - 1.6), f.z)

## ---- the soldierfish ----
func _fish_think(dt: float) -> void:
	_look = (_look + 1) % 4; var low: Array = []; var near_home: Vector3 = fish[0].home if fish.size() > 0 else Vector3.ZERO
	for c in clumps:
		if c.left <= 0 or t < c.birth: continue
		var q := egg_at(c.p0, c.rise, t - c.birth)
		if q.y < crown_y + 2.0 and q.distance_to(near_home) < float(p.fish_see) + 3.0: low.append([c, q])
	for i in fish.size():
		var f: Fish = fish[i]
		f.rest = maxf(0.0, f.rest - dt); f.scared = maxf(0.0, f.scared - dt)
		if f.pos.distance_to(her) < Wariness.reach(her_v, 0.3, f_p) and her_v > 0.4 or her_v > 2.5 and f.pos.distance_to(her) < 14.0: f.scared = _rng.randf_range(12.0, 20.0); f.clump = null; f.out = false
		if f.scared > 0.0 or f.rest > 0.0: f.out = false; f.clump = null; continue
		if f.clump != null and (f.clump.left <= 0 or egg_at(f.clump.p0, f.clump.rise, t - f.clump.birth).y > crown_y + 3.0): f.clump = null
		if f.clump == null:
			if i % 4 != _look: continue
			var bd := INF
			for e in low:
				var d: float = (e[1] as Vector3).distance_to(f.pos) + 6.0 * absf(sin(e[0].birth * 7.3 + f.k * 90.0))
				if d < bd and (e[1] as Vector3).distance_to(f.home) < float(p.fish_see): bd = d; f.clump = e[0]
			f.out = f.clump != null
		elif egg_at(f.clump.p0, f.clump.rise, t - f.clump.birth).distance_to(f.pos) < 0.7 and _rng.randf() < 0.12:
			f.clump.left -= 1; f.clump.eaten.append([f.pos, 1]); f.bites += 1; f.clump = null
			if f.bites >= int(p.bites): f.bites = 0; f.rest = float(p.digest_s); f.out = false
	for i in fish.size():                           # a little room for each
		for j in i:
			var d: Vector3 = fish[i].pos - fish[j].pos; var l := d.length()
			if l < 0.45 and l > 1e-3: d = d / l * (0.45 - l) * 0.8; fish[i].vel += d; fish[j].vel -= d
func _fish_move(f, dt: float) -> void:
	var goal: Vector3 = egg_at(f.clump.p0, f.clump.rise, t - f.clump.birth) if f.clump != null else f.home + Vector3(sin(t * 0.3 + f.k * 50.0), 0.4 * sin(t * 0.23 + f.k * 31.0), cos(t * 0.27 + f.k * 70.0)) * 0.35
	var d: Vector3 = goal - f.pos; var v := (3.2 if f.scared > 8.0 else 1.1) * float(f.k); f.vel += ((d.limit_length(1.0) * v) - f.vel) * (1.0 - exp(-3.0 * dt)); f.pos += f.vel * dt
