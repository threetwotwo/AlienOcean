## M31 school sim 0.1.0: one fish school, engine-free (RefCounted, no Nodes, no physics calls).
## A port of the Nov 1 2026 schooling paper's rule set ("Fish Schools at Sixty", papers/systems/schooling/; the numpy
## prototype research/schooling/school.py, model "ao") with the Unreal school lab's fixes (schoollab v1-v87):
##   Calovi et al. 2018 smooth attraction / alignment, Katz et al. 2011 split (along-heading pull -> speed, sideways ->
##   turn), k visible nearest neighbours weighted by size on the eye, a few random far schoolmates a step, Rosenthal et al.
##   2015 startle cascade on ONSETS with a 3 s refractory time, vision fading with light, the alarm (alert_T), lateral
##   line inside 1 BL, rotational noise, Bainbridge tail beat.
## Units inside: body lengths (BL) and seconds, positions relative to `origin` (metres) divided by `bl` (metres per BL).
## Everything the world gives (floor, water surface, rocks, the girl) comes in through `env` in metres and is converted.
## Steps at a FIXED rate (`dt`, 1/30 s as the prototype); the adapter interpolates for drawing, so the school does the
## same thing at 30, 60 or 120 frames a second.
## Deviations from school.py, each one a lab-proven fix (listed in engine/godot/CHANGELOG.md):
##   D1 startle onset window centred on the latency, [LAT - dt/2, LAT + dt/2) (LESSONS: schools, event timing, v1)
##   D2 neighbours from a uniform grid inside search_R (default 8 BL), exact inside it; fish farther than that are
##      reached by the far glimpses only (school.py searches every pair, O(N^2))
##   D3 a fish startled directly by an actor flees away from it (school.py kept its stale cascade direction)
##   D4 rocks are the world's own surfaces (env.nearest_surface ahead of the fish + a swept-segment guard), not spheres
##   D5 calm and scared personal space differ (behaviour v3: 0.8 vs 0.48 BL) and the girl is perceived calmly (M08)
##   D6 an actor's push also changes speed (Katz split) and urgency raises the swim speed (escape swim, flee_v);
##      no fish ends a step inside the girl's keep-out sphere; a touch startles; a fast mover on a collision course
##      inside the flight zone startles (behaviour v18 senseThreat), as does a short time to contact
##   D7 the overlap guard separates every close pair after the move, not only each fish's nearest (overlap_pairs;
##      golden traces turn it off to match school.py)
##   D8 Thalassa v20.19 social behaviours (wildlife-ecosystem.js section 1): calm-diver circling (species `curious`),
##      silent-observation viewing ring (actor kind "observer"), escort of a ridden creature (kind "ride"); its m/s2
##      accelerations go through the Katz split
##   D9 graded alarm (schoollab v31): only the actor's own startles and the first burst_hops (1) hops of the wave burst;
##      later hops are agitated (AGITATED 0.45: a turn away and 1.35 x speed); burst_hops < 0 = school.py (the golden)
##   D11 real senses (11 Dec, fish_senses.gd): each fish's awareness of each actor comes from vision (water clarity, light,
##      her lamp, the blind cone behind), the lateral line (her moving water, close) and hearing (her noise); every
##      reaction to her (making way, circling, the ring, escort, startles) is scaled by it. senses = false: omniscient
##   D10 a lead path (v8 life, 13 Dec 2026): a few INFORMED fish (Couzin et al. 2005, "Effective leadership and decision-making
##      in animal groups on the move": ~5-10 % informed fish steer a whole school) pursue a point that travels a closed path
##      (p.path, BL from origin; p.path_v BL/s; p.lead_n fish; gain g_lead; pursuit point lead_ahead BL ahead), easing their speed
##      to keep that distance; the rest only school, and the home tether (R_home) follows the travelling point, so a straggler
##      comes back. The school strings out behind its leaders and bends where the path turns (the comma a real school draws as it
##      turns). No path = no change (every rule above, the golden trace and its random sequence are untouched).
extends RefCounted

const HALT := 0.1      # ESTIMATE (s): a fish that backs up brakes with its side fins in about a tenth of a second, before the rock behind it
const Journey := preload("res://core/m31_school/journey.gd")
const Rng := preload("res://core/m31_school/school_rng.gd")
const Senses := preload("res://core/m31_school/fish_senses.gd")

const LAT_S := 2.0 / 30.0       # visual startle latency, two 30 Hz frames
const REFRACTORY := 3.0

# ---------------------------------------------------------------- parameters (BL, BL/s, s, rad); see school_species.gd
const CLOSE_MAX := 12          # close neighbours kept per fish for the pair separation (D7)
var p: Dictionary = {}
var N := 0
var bl := 0.2                   # metres per body length
var origin := Vector3.ZERO      # metres; positions are stored relative to it, in BL
var dt := 1.0 / 30.0
var light := 1.0                # 0 dark .. 1 day (the sky clock gives it)
var flow := Vector3.ZERO        # BL/s, the water current at the school
var actors: Array = []          # M08 perceived actors: [{pos: Vector3 m, vel: Vector3 m/s, radius: m, kind: "player"|"predator",
                                #   optional axis: Vector3, half_len: m (a capsule)}]
var water_c := 0.2              # beam attenuation at green, 1/m (fish_senses: sighting range 4.8 / c = 24 m)
var senses := true              # D11: fish react to an actor only once they sense it (false = omniscient, the golden)
var aware := {}                 # D11: actor id -> PackedFloat64Array(N) awareness 0..1 per fish
var _noise_prev := {}           # D11: actor id -> last step's noise source level (sound onsets)
var occ_rays := 4               # D11 occlusion: line-of-sight rays per actor per step (main thread), round robin over the
                                #   school: every fish re-tested every N / occ_rays steps (120 fish: 1 s)
var _occ := {}                  # actor id -> PackedByteArray(N): 1 = rock between her and that fish (vision blocked)
var _occ_cursor := {}           # actor id -> next fish to test
var _occ_now: Array = []        # this step's _occ per actor index (empty = none tested)
var occ_cast := 0               # rays cast in the last world_queries (diagnostics, the budget check)
var _aw := PackedFloat64Array() # D11: this step's awareness, actor-major [ai * N + i] (written in place, no copies)
var _sense_pre: Array = []      # D11: per actor fish_senses.prepare() numbers for this step
var by_sound := 0               # fish startled by a sound onset this step
var spheres: Array = []         # [(centre BL, radius BL)]: test obstacles (school.py's own), world rocks come from env

# ---------------------------------------------------------------- state
var go = null                   # D12 how this species spends its seconds (journey.gd, from gaits.json by the record's asset); null = it swims on at one speed, as the paper's school
var x := PackedVector3Array()   # BL from origin
var x_prev := PackedVector3Array()  # before the last step (drawing interpolates; the swept guard)
var e := PackedVector3Array()   # heading, unit
var v := PackedFloat64Array()   # speed BL/s
var L := PackedFloat64Array()   # own size (BL of the species' mean), size matched within 5 %
var v0i := PackedFloat64Array() # own preferred speed
var phase := PackedFloat64Array()
var s := PackedFloat64Array()   # startle level 0..1
var t_on := PackedFloat64Array()
var t_alert := PackedFloat64Array()   # last time it fled an actor (keeps the alarm on, D6)
var cdir := PackedVector3Array()  # escape direction of the last startle
const SIT_NOSE := 0.14           # ESTIMATE (sine): a hawkfish on its seat holds its nose up this much (m35_lives/perch.gd NOSE_UP)
const AGITATED := 0.45          # D9: the startle level of a fish the wave only agitates (bursting is > 0.5)
var burst_hops := 2             # D9: hops of the wave that still burst (< 0: all, as school.py)
var hop := PackedInt32Array()    # D9: wave hops from a direct startle (0 = startled by the actor itself)
var nerve := PackedFloat64Array()     # x how near she may come before this fish minds (temperament, core/m36_individual: the bold under 1); 1 = the species
var keen := PackedFloat64Array()      # x how strongly a calm diver draws it over; 1 = the species
var calm := PackedFloat64Array()  # 1 calm .. 0 scared, eases back after a threat (personal space follows it)
var turn_rate := PackedFloat64Array()
var yaw_rate := PackedFloat64Array()   # signed rad/s about world up
var keep_outs := 0              # fish put back on the girl's keep-out sphere this step (a last-resort constraint, counted)
var _swept := PackedByteArray()  # fish moved by a constraint this step: the swept guard checks them too
var nb := PackedInt32Array()    # k neighbours per fish of the last step (-1 none), for metrics and the GPU check
var t := 0.0
var steps := 0
var rng
var seed := 1
var br_y := 0.0
var br_yd := 0.0
var ou := 0.0
var by_cascade := 0             # fish startled by a neighbour this step
var by_actor := 0               # fish startled by an actor this step

# world cache (staggered queries; see env_period)
var _wall_pt := PackedVector3Array()   # nearest rock point ahead (BL), or INF
var _wall_n := PackedVector3Array()
var _floor_y := PackedFloat64Array()   # floor under the fish (BL, relative to origin), -INF = none
var _surf_y := 1.0e9                   # water surface (BL, relative to origin)
var hits := 0                          # swept-segment guard catches (a fish that would have entered rock)

# D10 lead path (arc-length table of the closed path, BL)
var _path := PackedVector3Array()
var _path_s := PackedFloat64Array()     # cumulative arc length at each vertex; last = the loop's length
var lead_pt := Vector3.ZERO             # the travelling point now (BL from origin): the tether's home while a path is set

## p: species parameters (school_species.gd fills defaults). seed: the school's seed.
func setup(params: Dictionary, n: int, seed_: int, body_m: float, origin_m: Vector3, home_rel_bl = null) -> void:
	p = params.duplicate()
	N = n
	bl = body_m
	origin = origin_m
	seed = seed_
	rng = Rng.new(seed_)
	for a in [x, x_prev, e, cdir, _wall_pt, _wall_n]: a.resize(N)
	for a in [v, L, v0i, phase, s, t_on, t_alert, calm, turn_rate, yaw_rate, _floor_y]: a.resize(N)
	_swept.resize(N); nerve.resize(N); nerve.fill(1.0); keen.resize(N); keen.fill(1.0)
	hop.resize(N); hop.fill(1000000)
	var gait: Dictionary = Journey.record(String(params.get("asset", ""))); go = Journey.new(gait.goes, n, seed_) if gait.has("goes") else null
	burst_hops = int(params.get("burst_hops", 1))
	nb.resize(N * int(p.k))
	nb.fill(-1)
	var c: Vector3 = home_rel_bl if home_rel_bl != null else Vector3.ZERO
	var sp: float = p.spread / 2.5
	for i in N:
		x[i] = c + Vector3(rng.normal(), rng.normal() * 0.4, rng.normal()) * sp
		e[i] = (Vector3(1.0, 0.0, 0.2) + Vector3(rng.normal(), rng.normal() * 0.1, rng.normal()) * p.get("init_spread", 0.5)).normalized()
		L[i] = clampf(1.0 + 0.05 * rng.normal(), 0.85, 1.15)
		v0i[i] = p.v0 * clampf(1.0 + p.vspread * rng.normal(), 0.7, 1.3)
		v[i] = v0i[i]
		phase[i] = rng.uniform() * TAU
		s[i] = 0.0
		t_on[i] = -99.0
		t_alert[i] = -99.0
		cdir[i] = Vector3.ZERO
		calm[i] = 1.0
		_wall_pt[i] = Vector3.INF
		_wall_n[i] = Vector3.UP
		_floor_y[i] = -INF
	x_prev = x.duplicate()
	set_path(p.get("path", []))
	assert(p.look_R >= p.env_period * p.burst_v * dt, "look_R must cover a burst between world queries")

## D10: the lead path, closed polyline in BL from origin ([] = none). Samples are taken on arc length, so the point moves evenly.
func set_path(pts: Array) -> void:
	_path = PackedVector3Array(); _path_s = PackedFloat64Array()
	if pts.size() < 3: return
	var acc := 0.0
	for q in pts.size() + 1:
		var v: Vector3 = pts[q % pts.size()]
		if q > 0: acc += v.distance_to(_path[q - 1])
		_path.append(v); _path_s.append(acc)
	p.path = pts
	lead_pt = path_at(p.get("path_phase", 0.0))

func has_path() -> bool:
	return _path.size() >= 4

func path_length() -> float:
	return _path_s[_path_s.size() - 1] if has_path() else 0.0

## The point at arc length s along the closed path (wraps), BL from origin.
func path_at(s_: float) -> Vector3:
	if not has_path(): return Vector3.ZERO
	var L_ := path_length()
	var u := fposmod(s_, L_)
	var lo := 0; var hi := _path_s.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _path_s[mid] <= u: lo = mid
		else: hi = mid
	var seg := maxf(_path_s[hi] - _path_s[lo], 1e-9)
	return _path[lo].lerp(_path[hi], (u - _path_s[lo]) / seg)

## Where the path's travelling point is at sim time t_ (arc length, BL).
func path_s_at(t_: float) -> float:
	return float(p.get("path_phase", 0.0)) + float(p.get("path_v", p.v0)) * t_

## D10 start: the school strung out BEHIND its starting point along the path (length len_bl), heading along it, so the first
## seconds show a school on its way, not a cloud turning to find the path. Uses the school's own random stream (only schools
## with a path call this; the golden never does).
func spawn_on_path(len_bl: float, width_bl: float) -> void:
	if not has_path(): return
	var s0 := path_s_at(0.0)
	for i in N:
		var u: float = rng.uniform()
		if i < int(p.get("lead_n", 0)): u *= 0.12     # the informed fish start at the head
		var sp: float = s0 - u * len_bl
		var c := path_at(sp)
		var tg := (path_at(sp + 0.5) - path_at(sp - 0.5)).normalized()
		var side := tg.cross(Vector3.UP).normalized()
		var w: float = width_bl * (1.0 - 0.6 * u)          # the tail thinner than the head
		x[i] = c + side * (rng.normal() * w * 0.5) + Vector3.UP * (rng.normal() * w * 0.2)
		e[i] = (tg + Vector3(rng.normal(), rng.normal() * 0.1, rng.normal()) * 0.15).normalized()
	x_prev = x.duplicate()
	lead_pt = path_at(s0)
	assert(2.0 * p.overlap <= p.grid_cell, "D7 close pairs are collected from grid ring 1 (d < grid_cell)")

## Overwrite the state (golden traces): arrays in BL / BL/s.
func load_state(xs: Array, es: Array, vs: Array, Ls: Array, v0s: Array, ph: Array) -> void:
	for i in N:
		x[i] = Vector3(xs[i][0], xs[i][1], xs[i][2]); e[i] = Vector3(es[i][0], es[i][1], es[i][2]).normalized()
		v[i] = vs[i]; L[i] = Ls[i]; v0i[i] = v0s[i]; phase[i] = ph[i]
	rng = Rng.new(seed)      # the step's stream starts fresh, as the reference's (its start state came from elsewhere)

## A startle that begins now (tests, a predator's lunge): fish i bursts away from `away`.
func poke(i: int, away: Vector3 = Vector3.ZERO) -> void:
	t_on[i] = t
	s[i] = 1.0
	hop[i] = 0
	cdir[i] = away.normalized() if away.length() > 0.0 else e[i]
	calm[i] = 0.0

func world_pos(i: int) -> Vector3:
	return origin + x[i] * bl

# ---------------------------------------------------------------- neighbours: uniform grid (D2)
var _grid := {}

func _key(q: Vector3, inv: float) -> Vector3i:
	return Vector3i(floori(q.x * inv), floori(q.y * inv), floori(q.z * inv))

var _rings: Array = []            # cell offsets of each grid ring (the shell at Chebyshev distance r)
func _ring(r: int) -> Array:
	while _rings.size() <= r:
		var rr := _rings.size()
		var offs := []
		for gx in range(-rr, rr + 1):
			for gy in range(-rr, rr + 1):
				for gz in range(-rr, rr + 1):
					if maxi(absi(gx), maxi(absi(gy), absi(gz))) == rr: offs.append(Vector3i(gx, gy, gz))
		_rings.append(offs)
	return _rings[r]

func _build_grid(cs: float) -> void:
	_grid.clear()
	var inv := 1.0 / cs
	for i in N:
		var k := _key(x[i], inv)
		if _grid.has(k): _grid[k].append(i)
		else: _grid[k] = PackedInt32Array([i])
	_shells.clear()

var _shells := {}                 # this step: cell -> [the fish of ring 0, of ring 1, ..], filled as fish ask
func _shell(kc: Vector3i, r: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for off: Vector3i in _ring(r):
		var cell = _grid.get(kc + off)
		if cell != null: out.append_array(cell)
	return out

# ---------------------------------------------------------------- one step
## env (all optional, metres): floor_height(x, z) -> float (-INF none), floor_below(x, y, z) -> float (the floor under that point;
##   preferred), water_y(x, z, t) -> float,
##   nearest_surface(p, r) -> {dist, normal, point} or {}, segment_hit(a, b) -> {point, normal} or {}, current(p, t) -> Vector3
func step(env: Dictionary = {}) -> void:
	var kk: int = p.k
	var nf: int = p.n_far
	var cosfov := cos(p.fov * 0.5)
	var d0b: float = p.d0
	# breathing (lagoon shoals): an underdamped random oscillator on the spacing
	var br: float = p.breathe
	var pre_breathe := 0.0
	if br > 0.0:
		pre_breathe = rng.normal()
	# all of this step's random numbers, in the reference's order
	var far_j := PackedInt32Array(); far_j.resize(N * nf)
	rng.fill_integers(far_j, N)
	var cas_u := PackedFloat64Array(); cas_u.resize(N * kk)
	rng.fill_uniforms(cas_u)
	var noise := PackedVector3Array(); noise.resize(N)
	rng.fill_normals3(noise)
	if br > 0.0:
		var w0: float = TAU / p.breathe_T
		var Q := 2.0
		var ydd: float = -w0 / Q * br_yd - w0 * w0 * br_y + w0 * sqrt(2.0 * w0 / Q) * pre_breathe / sqrt(dt)
		br_yd += ydd * dt; br_y += br_yd * dt
		ou = br_y
	var d0 := d0b * clampf(1.0 + br * ou, 0.5, 1.5)     # breathing, bounded (an unbounded oscillator could blow up)
	var aT: float = p.alert_T
	if not env.is_empty():
		world_queries(env)

	var S := PackedVector3Array(); S.resize(N)
	var dvv := PackedFloat64Array(); dvv.resize(N)
	var trig := PackedByteArray(); trig.resize(N)
	var hop_new := PackedInt32Array(); hop_new.resize(N)
	var nearest_j := PackedInt32Array(); nearest_j.resize(N)
	var nearest_d := PackedFloat64Array(); nearest_d.resize(N)
	var pairs_on: bool = p.get("overlap_pairs", true)
	var close_j := PackedInt32Array(); close_j.resize(N * CLOSE_MAX if pairs_on else 0)
	var close_n := PackedInt32Array(); close_n.resize(N)
	var close_d := PackedFloat64Array(); close_d.resize(N * CLOSE_MAX if pairs_on else 0)
	var cs: float = p.grid_cell
	var inv := 1.0 / cs
	var rmax := int(ceil(p.search_R / cs))
	_build_grid(cs)
	by_cascade = 0
	var idx := PackedInt32Array(); idx.resize(kk)
	# parameters used per neighbour, read once (a Dictionary lookup per pair costs more than the maths)
	var searchR: float = p.search_R
	var ovl2: float = 2.0 * p.overlap
	var g_att: float = p.g_att
	var inv_la: float = 1.0 / p.la
	var inv_lal: float = 1.0 / p.lal
	var eps: float = p.eps
	var wk := PackedFloat64Array(); wk.resize(kk)
	var dk := PackedFloat64Array(); dk.resize(kk)
	# is any fish's startle seen this step? (almost never: then no fish needs the cascade test)
	var onset := false
	for i in N:
		var age0 := t - t_on[i]
		if age0 >= LAT_S - dt * 0.5 and age0 < LAT_S + dt * 0.5: onset = true; break
	var g_ali: float = p.g_ali
	var al_ali: float = p.alert_ali
	var al_far: float = p.alert_far
	var g_far: float = p.g_far
	var k_speed: float = p.k_speed
	var d0_scared: float = p.d0_scared_k
	var need_nearest: bool = p.no_overlap and not pairs_on
	var far2 := INF if need_nearest else searchR * searchR * 1.0001      # (a hair wide: the exact test follows)
	for i in N:
		var xi := x[i]
		var ei := e[i]
		var al := clampf(1.0 - (t - maxf(t_on[i], t_alert[i])) / aT, 0.0, 1.0) if aT > 0.0 else 0.0
		# k nearest visible (exact inside search_R), and the close pairs of all directions (overlap guard)
		var cnt := 0
		var nd := INF
		var nj := -1
		var kc := _key(xi, inv)
		var shells: Array = _shells.get_or_add(kc, [])      # fish of one cell share the lists of fish round it
		var b := i * CLOSE_MAX
		var c := 0
		var lim2 := far2        # a fish farther than this (squared) can change nothing: search_R, then the k-th found
		var r := 0
		while r <= rmax:
			if shells.size() <= r: shells.append(_shell(kc, r))
			var near: PackedInt32Array = shells[r]
			for j: int in near:
				if xi.distance_squared_to(x[j]) > lim2 or j == i: continue
				var rv := x[j] - xi
				var d := rv.length()
				if need_nearest and d < nd:
					nd = d; nj = j
				if pairs_on and d < ovl2:   # wide: pairs that close up during the move; keep the nearest
					if c < CLOSE_MAX or d < close_d[b + CLOSE_MAX - 1]:
						var q3 := c if c < CLOSE_MAX else CLOSE_MAX - 1
						while q3 > 0 and close_d[b + q3 - 1] > d:
							close_d[b + q3] = close_d[b + q3 - 1]; close_j[b + q3] = close_j[b + q3 - 1]; q3 -= 1
						close_d[b + q3] = d; close_j[b + q3] = j
						if c < CLOSE_MAX: c += 1
				if d > searchR or (cnt == kk and d >= dk[kk - 1]): continue
				if ei.dot(rv) < cosfov * d: continue      # blind cone behind
				var q := cnt if cnt < kk else kk - 1
				while q > 0 and dk[q - 1] > d:
					dk[q] = dk[q - 1]; idx[q] = idx[q - 1]; q -= 1
				dk[q] = d; idx[q] = j
				if cnt < kk: cnt += 1
				if cnt == kk and not need_nearest:
					var lim := maxf(dk[kk - 1], ovl2)
					lim2 = lim * lim * 1.0001
			# ring r covers every fish nearer than r * cs: stop once the k-th found is inside that
			if cnt == kk and dk[kk - 1] <= r * cs: break
			r += 1
		close_n[i] = c
		nearest_j[i] = nj
		nearest_d[i] = nd
		# weights ~ size on the eye, (L/d)^2, normalised over the k
		var wsum := 0.0
		for q in cnt:
			var lr := L[idx[q]] / maxf(dk[q], 0.3)
			wk[q] = lr * lr
			wsum += wk[q]
		wsum = maxf(wsum, 1e-9)
		var Sv := Vector3.ZERO
		var ali_gain := g_ali * (1.0 + al_ali * al)
		# personal space: scared fish pack closer (behaviour v3, D5); calm = 1 keeps the species' d0
		var d0i := d0 * lerpf(d0_scared, 1.0, calm[i])
		for q in cnt:
			var j := idx[q]
			var d := dk[q]
			var rh := (x[j] - xi) / maxf(d, 1e-9)
			var cv := ei.dot(rh)
			var w := wk[q] / wsum
			var dla := d * inv_la
			var fa: float = g_att * (d - d0i) / (1.0 + dla * dla) * (1.0 + eps * cv)
			if d < d0i: fa *= 3.0
			var dll := d * inv_lal
			var fl := ali_gain * (d + 0.3) * exp(-dll * dll) * 0.5 * (1.0 + cv)
			var ej := e[j]
			var ali := ej - ei * ej.dot(ei)
			var g := 1.0 if d < 1.0 else light
			Sv += (rh * fa + ali * fl) * (w * g)
		# far schoolmates: a few random members a step (re-joins split schools)
		if nf > 0:
			var acc := Vector3.ZERO
			for q in nf:
				var j := far_j[i * nf + q]
				var fr := x[j] - xi
				var fd := fr.length()
				var fu := fr / maxf(fd, 1e-9)
				if j == i or fd <= 3.0 or ei.dot(fu) < cosfov: continue
				var fw := 1.0 - exp(-(fd - 3.0) / 5.0)
				acc += fu * fw
			var gf := g_far * (1.0 + al_far * al)
			Sv += acc * (gf * light / nf)
		# Katz: along-heading part -> speed, sideways part -> turn
		var par := Sv.dot(ei)
		dvv[i] = k_speed * par
		S[i] = Sv - ei * par
		# startle cascade: a neighbour's startle ONSET seen after the latency (window centred on it, D1)
		if onset:
			var hit_any := false
			var hmin := 1000000
			var away := Vector3.ZERO
			var refr := (t - t_on[i]) > REFRACTORY
			for q in cnt:
				var j := idx[q]
				var age := t - t_on[j]
				if age < LAT_S - dt * 0.5 or age >= LAT_S + dt * 0.5: continue
				var rank := 1
				for q2 in cnt:
					if wk[q2] > wk[q]: rank += 1
				var pr: float = 1.0 / (1.0 + exp(-0.302 + 1.421 * log(maxf(dk[q], 0.3)) + 0.126 * rank)) * light * p.startle_k
				if cas_u[i * kk + q] < pr:
					hit_any = true
					hmin = mini(hmin, hop[j])
					away -= (x[j] - xi) / maxf(dk[q], 1e-9)
			if hit_any and refr:
				trig[i] = 1
				hop_new[i] = mini(hmin + 1, 1000000)
				by_cascade += 1
				cdir[i] = away.normalized() if away.length() > 1e-9 else ei
		for q in kk:
			nb[i * kk + q] = idx[q] if q < cnt else -1

	# environment, actors, startle state, turn, speed, move (from the pre-step state, as the reference)
	by_actor = 0
	by_sound = 0
	if senses:
		var live := {}
		for ai in actors.size():
			var aid := String(actors[ai].get("id", "a%d" % ai))
			live[aid] = true
			if not aware.has(aid) or (aware[aid] as PackedFloat64Array).size() != N:
				var z := PackedFloat64Array(); z.resize(N); aware[aid] = z
		for k in aware.keys():
			if not live.has(k): aware.erase(k); _noise_prev.erase(k)
		_sense_pre.clear()
		_occ_now.clear()
		for ai in actors.size():
			_occ_now.append(_occ.get(String(actors[ai].get("id", "a%d" % ai)), PackedByteArray()))
		_aw.resize(actors.size() * N)
		for ai in actors.size():
			var src: PackedFloat64Array = aware[String(actors[ai].get("id", "a%d" % ai))]
			for i in N: _aw[ai * N + i] = src[i]
		for ai in actors.size():
			var pre := Senses.prepare(actors[ai], {"c": water_c, "light": light, "fov": p.fov}, flow * bl, p.get("hear_db", 95.0))
			var sl := pre[2]
			pre.append(1.0 if sl - float(_noise_prev.get(String(actors[ai].get("id", "a%d" % ai)), sl)) >= 15.0 else 0.0)
			_sense_pre.append(pre)
	# D10 lead path: the travelling point (the tether's home) and the leaders' pursuit point
	var lead_on := has_path()
	var lead_n: int = int(p.get("lead_n", 0)) if lead_on else 0
	var lead_tgt := Vector3.ZERO
	var lead_ahead: float = p.get("lead_ahead", 6.0)
	if lead_on:
		var s_now := path_s_at(t)
		lead_pt = path_at(s_now)
		lead_tgt = path_at(s_now + lead_ahead)
		p.home = lead_pt
	# (read once: a Dictionary lookup a fish costs as much as the maths)
	var depth_lo: float = p.depth_lo
	var depth_hi: float = p.depth_hi
	var surf_clear: float = p.surface_clear
	var R_home: float = p.R_home
	var k_turn: float = p.k_turn
	var rock_clear: float = p.rock_clear
	var rock_fade: float = p.rock_fade
	var rock_push: float = p.rock_push
	var rock_steer: float = p.rock_steer
	var look_R: float = p.look_R
	var calm_T: float = p.calm_T
	var burst_v: float = p.burst_v
	var vmin: float = p.vmin
	var v0: float = p.v0
	var tau_v: float = p.tau_v
	var flee_tau: float = p.flee_tau
	var wmax: float = p.wmax
	var home: Vector3 = p.home
	var band_fit: bool = p.get("band_fit", true)
	var abs_depth: Array = p.get("abs_depth", [])
	var burst_turn: float = deg_to_rad(p.burst_turn_deg)
	var pmax: float = deg_to_rad(p.pitch_max_deg)
	var sin_pmax := sin(pmax)
	var watched := false      # is anyone silently observing? (else no fish needs the test)
	for a in actors: watched = watched or a.get("kind", "") == "observer"
	var s_fade := exp(-dt / 0.25)
	var turn_noise: float = p.noise * (1.0 + 1.5 * (1.0 - light)) * sqrt(dt)
	var pace: float = 1.0 / float(p.get("v0_own", v0)); var on_way := 0.25 if lead_on else 1.0      # D12: a place that slows or hurries this school does so to its journey too; one on a path keeps to the path, and to its time
	var wary := 1.0; if go != null: turn_noise *= 1.0 if lead_on else go.noise; pace *= float(p.get("v0_own", v0)) / go.mean_v if lead_on else 1.0; for i in N: wary = minf(wary, calm[i])      # (fish that do things together close ranks after a fright: none goes its own way until the last of them has calmed down)
	var rises := PackedFloat64Array(); rises.resize(N if go != null else 0); var stays := PackedFloat64Array(); stays.resize(N)
	for i in N:
		var xi := x[i]
		var over_home := 0.0; var homeward := 0.0      # D12: past the end of its home, and swimming off: which way round is home, and how much it matters
		var lk := 1.0      # D10: a leader's speed factor (1 for every other fish)
		var ei := e[i]
		var Si := S[i]
		# keep off the floor and the surface, level the pitch (school.py's depth band, measured from the real floor)
		var y := xi.y
		var fy := _floor_y[i]
		var zlo := -1.0e9
		var zhi := 1.0e9
		var mg := 2.0      # BL: soft edge of the band
		var fitted := false
		if fy > -INF:
			zlo = fy + depth_lo; zhi = fy + depth_hi
			# A8 depth stacking: in water shallower than the band needs (the 2.4 m lagoon is ~4.7 trevally BL against
			# 3 + 3 BL of clearance + 2 BL edges), the floor and surface clearances shrink in proportion so the band keeps
			# 55 % of the column free, with edges a quarter of the band. Before, zlo > zhi turned both edges into one stiff
			# spring that pressed every fish to a single height: one flat sheet (lead's G3 critics, 14 Dec).
			var col := _surf_y - fy
			var lo_c: float = depth_lo
			var hi_c: float = surf_clear
			if band_fit and _surf_y < 1.0e8 and lo_c + hi_c > 0.45 * col and col > 0.0:
				var k := 0.45 * col / (lo_c + hi_c)
				zlo = fy + lo_c * k
				zhi = minf(zhi, _surf_y - hi_c * k)
				mg = clampf(0.25 * (zhi - zlo), 0.25, 2.0)
				fitted = true
		if not fitted:
			zhi = minf(zhi, _surf_y - surf_clear)
		if not abs_depth.is_empty():     # golden traces: school.py's absolute band
			zlo = abs_depth[0]; zhi = abs_depth[1]; mg = 2.0
		var up := maxf((zlo + mg - y) / mg, 0.0) - maxf((y - (zhi - mg)) / mg, 0.0)
		Si.y += 1.5 * up - 0.8 * ei.y
		# silent observation (Thalassa wildlife-ecosystem.js B): an observing girl draws the school onto a viewing ring and
		# the home pull gives way (no tug-of-war)
		var obs_attr := 0.0
		for ai in (actors.size() if watched else 0):
			var a: Dictionary = actors[ai]
			if a.get("kind", "") == "observer":
				var d_m: float = (origin + xi * bl).distance_to(a.pos)
				var seen := Senses.react(_aw[ai * N + i]) if senses else 1.0
				obs_attr = maxf(obs_attr, smoothstep(66.0, 26.0, d_m) * clampf(a.get("strength", 1.0), 0.0, 1.0) * seen)
		# home tether
		if R_home > 0.0 and obs_attr < 0.99:
			var hv := home - xi
			hv.y *= 0.3
			var dh := Vector2(hv.x, hv.z).length()
			var pull := hv.normalized() * clampf((dh - R_home) / R_home, 0.0, 3.0) * (1.0 - 0.92 * obs_attr)
			Si += (pull - ei * pull.dot(ei)) * 0.9
			over_home = clampf((dh - R_home) / R_home, 0.0, 1.0) * (1.0 - obs_attr) if go != null else 0.0
			if over_home > 0.0 and ei.dot(hv) < 0.0: homeward = over_home * (1.0 if ei.cross(hv).y > 0.0 else -1.0)
		# D10: an informed fish pursues the point ahead on the path, and eases its speed to keep lead_ahead from it
		if i < lead_n:
			var lv := lead_tgt - xi
			var ld := lv.length()
			if ld > 1e-6:
				var fl: Vector3 = lv / ld * float(p.get("g_lead", 1.0))
				Si += fl - ei * fl.dot(ei)
				lk = clampf(ld / lead_ahead, 0.7, 1.25)
		# test spheres (school.py) and the world's rocks (D4): a push that fades over 1 BL from the surface
		for sph in spheres:
			var ov: Vector3 = xi - sph[0]
			var dist: float = ov.length() - sph[1]
			var push := ov.normalized() * (exp(-maxf(dist, 0.0) / 1.0) * 3.0)
			Si += push - ei * push.dot(ei)
		var wp := _wall_pt[i]
		if wp.x != INF:
			var ov2 := xi - wp
			var dist2 := ov2.length()
			var nrm := _wall_n[i] if ov2.dot(_wall_n[i]) >= 0.0 or dist2 < 1e-6 else ov2 / dist2
			if nrm == _wall_n[i]:
				dist2 = maxf(ov2.dot(nrm), 0.0)    # the fish's own distance from the face (the cached point is ahead)
			var push2: Vector3 = nrm * (exp(-maxf(dist2 - rock_clear, 0.0) / rock_fade) * rock_push)
			Si += push2 - ei * push2.dot(ei)
			if over_home > 0.0 and dist2 < 3.0:      # (home lies behind this rock: along its face first)
				var hw := Vector3(home.x - xi.x, 0.0, home.z - xi.z); var into_h := hw.dot(nrm)
				if into_h < 0.0: hw -= nrm * into_h; homeward = over_home * (1.0 if ei.cross(hw).y > 0.0 else -1.0) if ei.dot(hw) < 0.7 * hw.length() else 0.0
			dvv[i] += k_speed * push2.dot(ei)      # D4: heading into rock slows the fish (Katz split, as for actors)
			# and a fish heading into the face turns to swim along it (slides round the rock instead of piling on it)
			var into := ei.dot(nrm)
			if into < 0.0:
				var steer: Vector3 = nrm * (-into * rock_steer * exp(-maxf(dist2 - rock_clear, 0.0) / look_R))
				Si += steer - ei * steer.dot(ei)
		# perceived actors (M08): the girl calmly (make way), a predator as school.py's (fountain + startle)
		var direct := false
		var flee := Vector3.ZERO
		var flee_v := 0.0
		for ai in actors.size():
			var a: Dictionary = actors[ai]
			var ap: Vector3 = _closest_on_actor(a, xi)
			# D11: what this fish senses of her (fish_senses.gd); no reaction until it has
			var rf := 1.0
			var aw_i := 1.0
			if senses:
				var off_m: Vector3 = (ap - xi) * bl
				var pre: PackedFloat64Array = _sense_pre[ai]
				var oc: PackedByteArray = _occ_now[ai]
				var hidden := not oc.is_empty() and oc[i] == 1
				aw_i = Senses.update_fast(_aw[ai * N + i], pre, ei, off_m, dt, hidden)
				_aw[ai * N + i] = aw_i
				rf = Senses.react(aw_i)
				# a sudden loud onset (Mauthner startle): +15 dB within a step (pre[5] = 1) and received >= threshold + 30 dB
				if pre[5] > 0.0 and Senses.received_db(off_m, pre[2]) >= pre[3] + 30.0:
					direct = true; flee = -off_m.normalized() if off_m.length() > 1e-6 else -ei; by_sound += 1
				if rf <= 0.0: continue
			var av: Vector3 = a.vel / bl
			var pv := xi - ap
			var dp := pv.length()
			var kind: String = a.get("kind", "player")
			var is_pred: bool = kind == "predator"
			var R: float = p.pred_R * nerve[i] if is_pred else p.fid * nerve[i] + a.get("radius", 0.0) / bl
			# Thalassa v20.19 social behaviours (wildlife-ecosystem.js section 1 B and D), its accelerations in m/s2
			# applied through the Katz split: sideways part / (v x k_turn) turns, along-heading part / bl changes speed
			var acc_m := Vector3.ZERO
			var d_m := dp * bl
			var off_m := pv * bl
			var sp_m: float = a.vel.length()
			if kind == "observer":
				# viewing ring: each fish on its own radius, gliding round tangentially, gently bobbing
				var ring_m: float = a.get("ring_m", 4.8) * (0.72 + float((i * 19) % 7) * 0.08)
				var hz := Vector3(off_m.x, 0.0, off_m.z)
				var hl := maxf(hz.length(), 1e-6)
				var tang := Vector3(-hz.z, 0.0, hz.x) / hl
				var bob: float = sin(t * 0.44 + i * 0.65) * 1.55
				acc_m = (hz / hl * (ring_m - hl) * 0.92 + (tang * 1.55 - ei * v[i] * bl) * 0.68) * obs_attr
				acc_m.y += ((a.pos.y + bob) - (origin.y + xi.y * bl)) * 0.85 * obs_attr
			elif kind == "ride":
				# the ridden manta / turtle: part calmly round it, escort it in its slipstream further out
				var part_m: float = a.get("part_m", 3.8)
				if d_m >= part_m and d_m < 14.5:
					var cv: Vector3 = a.vel
					var ring_pull := clampf((7.0 - d_m) * 0.14, -0.35, 0.35)
					acc_m = (cv - ei * v[i] * bl) * 0.38 + off_m / d_m * ring_pull
					acc_m.y = (a.pos.y + 0.35 - (origin.y + xi.y * bl)) * 0.28
			elif not is_pred and p.curious > 0.0 and sp_m < p.calm_diver_v_m and t - maxf(t_on[i], t_alert[i]) > p.alert_T * 0.7:   # not while alarmed
				# a calm diver: curious fish circle her at a respectful distance (ring 5 m, between 2.6 and 12.5 m)
				if d_m > p.curious_r0_m * nerve[i] and d_m < p.curious_r1_m:
					var hz2 := Vector3(off_m.x, 0.0, off_m.z)
					var hl2 := maxf(hz2.length(), 1e-6)
					var tang2 := Vector3(-hz2.z, 0.0, hz2.x) / hl2
					acc_m = (tang2 * 1.05 + hz2 / hl2 * ((p.curious_ring_m * nerve[i] - hl2) * 0.28)) * p.curious * keen[i]
					acc_m.y = (a.pos.y + 0.25 - (origin.y + xi.y * bl)) * 0.25 * p.curious * keen[i]
			if acc_m != Vector3.ZERO:
				var a_bl := acc_m * rf / bl
				var apar := a_bl.dot(ei)
				Si += (a_bl - ei * apar) / maxf(v[i] * k_turn, 0.3)
				if kind != "observer" and kind != "ride" and apar > 0.0: apar *= clampf((1.2 * v0i[i] - v[i]) / (0.2 * v0i[i]), 0.0, 1.0)      # (it looks at her at its own easy pace, at most a fifth over its cruise: the pull round her was a steady push from behind, and a school that ringed her raced at three times its cruise, 2 Jan 2027)
				dvv[i] += apar
			if kind == "observer": continue          # silent observation: no flight from her (Thalassa: no scatter)
			if dp >= R: continue
			var ph := av.normalized() if av.length() > 1e-6 else -pv.normalized()
			var side := pv - ph * pv.dot(ph)
			if side.length() <= 1e-6:      # she is still or the fish is on her line: any side square to pv (never toward her)
				side = ei.cross(Vector3.UP)
				side -= pv * (side.dot(pv) / maxf(pv.length_squared(), 1e-12))
			side = side.normalized() if side.length() > 1e-6 else Vector3.ZERO
			var fv := (pv.normalized() * 0.6 + side * 0.8).normalized()
			var gain := 1.0 - dp / R
			var closing := maxf(av.dot(pv / maxf(dp, 1e-6)), 0.0)     # BL/s toward this fish (pv points from her to the fish)
			var F := Vector3.ZERO
			var ra: float = a.get("radius", 0.0) / bl
			if is_pred:
				F = fv * (6.0 * gain * rf)
				if dp < 0.6 * R and aw_i >= Senses.STARTLE_AWARE: direct = true; flee = fv
			else:
				# calm: part smoothly round her, more as she comes faster (time to contact); a startle only if she
				# rushes in close, or touches
				var urg := gain * (1.0 + closing / maxf(v0, 0.1))
				F = fv * (p.calm_push * urg * rf)
				# startle by time to contact (behaviour v1/v4: look ahead by the closing speed, not a fixed radius)
				var ttc := (dp - ra) / maxf(closing, 1e-6)
				# or she is on a collision course inside the flight zone and coming fast (behaviour v18 brain.js
				# senseThreat: predicted miss distance from the relative motion, the mover's own speed toward the fish)
				var rv: Vector3 = av - ei * v[i]
				var rr := rv.length_squared()
				var course := false
				if rr > 1e-4:
					var tc := pv.dot(rv) / rr              # her offset from the fish is -pv, closing at rv
					var miss := (rv * tc - pv).length()
					course = tc > 0.0 and tc < maxf(2.5, 1.2 * R / sqrt(rr)) and miss < ra + a.get("half_len", 0.0) / bl * 0.5 + 0.3
				if kind != "ride" and aw_i >= Senses.STARTLE_AWARE and ((closing > p.rush_speed and (ttc < p.rush_ttc or course)) or (dp < ra + p.touch_R and closing > 0.0)):   # a ridden creature parts them calmly, never a panic burst (Thalassa)     # a touch she moves into (not fish parked on her keep-out)
					direct = true; flee = fv
			# Katz split for the actor's push too: the sideways part turns, the along-heading part changes speed;
			# and a fish swims away faster (an escape swim, not a C-start) the more urgent the threat (D6)
			Si += F - ei * F.dot(ei)
			dvv[i] += k_speed * F.dot(ei)
			var fu: float = gain * (1.0 + closing / maxf(v0, 0.1)) * rf
			flee_v = maxf(flee_v, minf(p.flee_v * fu, p.flee_v))
			if fu > 0.5: t_alert[i] = t      # a fish that had to flee keeps the alarm too: it seeks the school after
		var refr := (t - t_on[i]) > REFRACTORY
		if direct and refr and trig[i] == 0:
			trig[i] = 1
			hop_new[i] = 0
			by_actor += 1
			cdir[i] = flee      # D3
		# D9 graded alarm (schoollab v31, Gary 1 Nov "sharper school shape ... a pocket round the predator"): only the
		# fish the threat startles itself and the first burst_hops hops of the wave burst; further out the wave passes as
		# agitation (a turn away and a little more speed), as real schools do (flash expansion near the predator,
		# Gerlotto et al. 2006). burst_hops < 0 = every hop bursts (school.py, the golden).
		var lvl := 0.0
		if trig[i] == 1:
			t_on[i] = t
			calm[i] = 0.0
			hop[i] = hop_new[i]
			lvl = 1.0 if (burst_hops < 0 or hop[i] <= burst_hops) else AGITATED
		s[i] = maxf(s[i] * s_fade, lvl)
		calm[i] = minf(calm[i] + dt / calm_T, 1.0)
		var burst := s[i] > 0.5
		var agit := not burst and s[i] > 0.2 and burst_hops >= 0 and hop[i] > burst_hops   # agitated by the wave (not a burst fading)
		if burst:
			var cd := cdir[i] * 6.0
			Si += cd - ei * cd.dot(ei)
		elif agit:
			var ca := cdir[i] * 2.0
			Si += ca - ei * ca.dot(ei)
		# D12 its journey: what it does of its own accord while nothing frightens it
		var own: bool = go != null and s[i] <= 0.2 and flee_v <= v0i[i]; var seat := false; var ease := lerpf(calm[i], wary, go.together) if go != null else 1.0
		var gap := y - fy if fy > -INF else 0.0
		if go != null: go.step(i, dt, v[i], minf(gap if fy > -INF else 1e9, xi.distance_to(wp) if wp.x != INF else 1e9), ei.cross(Si).y, homeward)      # (its clock runs on while it flees: fish that do things together would part for good at the first fright)
		if own:
			rises[i] = go.lift[i]; stays[i] = go.keeps
			go.down_v[i] = 0.0
			if go.eating(i):      # it has seen something on the ground or on the rock face before it (what is nearer as it sets out) and goes there
				var face := _wall_n[i]; var far := maxf((xi - wp).dot(face), 0.0) if wp.x != INF else INF; var deep := gap if fy > -INF else INF
				if go.wall[i] == 0: go.wall[i] = 2 if far < deep and absf(face.y) < 0.6 else 1
				if (far if go.wall[i] == 2 else deep) == INF or go.deeper[i] == INF: go.give_up(i)
				elif go.wall[i] == 2:      # (it faces it: the rock pushes away only those who want nothing from it)
					var to := Vector3(-face.x, 0.0, -face.z).normalized(); go.to_wall(i, far, ei.dot(to)); go.yaw[i] = 0.0; Si = to * (3.0 if ei.dot(to) < 0.97 else 1.0); dvv[i] = 0.0; rises[i] = 0.0
				else:      # (its mouth goes there whatever height it likes to swim at, and near its food neither its fellows nor its home turn it from it)
					rises[i] = (go.to_ground(i, gap) if gap > Journey.LOW else maxf(go.to_ground(i, gap), minf((Journey.LOW - gap) / Journey.DOWN_S, 0.8))) - ei.y * v[i]; Si.y = 0.0; Si *= lerpf(1.0, Journey.AT_FOOD, go.settled); stays[i] = maxf(stays[i], go.settled)      # (one at its food stays over it: a current of 5 cm a second carried a boxfish of 3 cm off by two lengths a second, up the slope behind it, and it never got to bite)
			if go.sit[i] == 1:
				var over: float = gap - go.sit_h if fy > -INF else 0.0; seat = over < 0.04
				rises[i] = clampf(-over / dt, -go.sink, 0.5)
				if seat and Vector2(home.x - xi.x, home.z - xi.z).length() < maxf(R_home, 0.5): Si = Vector3.ZERO      # (it sits and points where it points; too far from home it shifts round)
			elif fy > -INF and not (go.eating(i) and go.wall[i] == 1): rises[i] = maxf(rises[i], clampf((Journey.BELLY - gap) / Journey.DOWN_S, 0.0, 0.8))      # (done with its food it swims off with its belly clear of the ground: a boxfish of 3 cm backed up a slope and hung in the sand to its middle for ten seconds)
		if go != null: go.seated[i] = move_toward(go.seated[i], 1.0 if seat else 0.0, dt / 0.15)
		# turn, rate limited
		Si -= ei * Si.dot(ei)
		var w: float = Si.length() * k_turn
		w = minf(w, burst_turn if burst else wmax)
		var ang: float = w * dt
		var en := ei
		if Si.length() > 1e-12:
			en = (ei * cos(ang) + Si.normalized() * sin(ang)).normalized()
		# rotational diffusion, flatter in pitch; more in the dark (nothing to follow)
		if own and go.yaw[i] != 0.0: en = en.rotated(Vector3.UP, go.yaw[i] * on_way * ease * dt)
		if own and absf(v[i]) < 0.35: en.y *= 1.0 - minf(4.0 * dt * (1.0 - absf(v[i]) / 0.35), 1.0)      # (a fish that hangs hangs level: how far it tips is its journey's to say)
		if own and go.eating(i): en.y *= 1.0 - minf(8.0 * dt, 1.0); en = en.normalized()      # (level: its journey tips it to its food)
		if own and go.sit[i] == 1: en.y = lerpf(en.y, SIT_NOSE, minf(8.0 * dt, 1.0)); en = en.normalized()      # (it comes down level and sits propped on its front fins)
		var nz: Vector3 = noise[i] * Vector3(1.0, 0.35, 1.0) * turn_noise
		nz -= en * nz.dot(en)
		en = (en + nz).normalized()
		# pitch cap (schoollab v46: a frame from world up flips near vertical)
		if absf(en.y) > sin_pmax:
			var hz := Vector2(en.x, en.z)
			if hz.length() < 1e-6: hz = Vector2(ei.x, ei.z)
			hz = hz.normalized() * cos(pmax)
			en = Vector3(hz.x, signf(en.y) * sin(pmax), hz.y)
		yaw_rate[i] = atan2(ei.cross(en).y, ei.dot(en)) / dt     # signed, about world up (drawing: bank and body bend)
		e[i] = en
		turn_rate[i] = w
		# speed
		var vt: float = burst_v if burst else maxf(v0i[i] * (1.35 if agit else 1.0) * lk, flee_v)
		if own and not agit:
			vt = 0.0 if seat else lerpf(maxf(go.v[i] * pace, 1.0), go.v[i] * pace, ease) * v0i[i] * lk
			dvv[i] = (0.0 if seat else dvv[i]) + (vt - v[i]) / maxf(go.tau[i], dt)
			var least := minf(vt, vmin * v0); if v[i] < least and not go.eating(i): least = v[i] + (least - v[i]) * minf(dt / maxf(minf(go.tau[i], HALT) if v[i] < 0.0 else go.tau[i], dt), 1.0)      # (out of a hang or of backing it comes at its own pace, whatever pushes it: until 2 Jan 2027 it stood dead, or was off, within one picture. At its food its journey eases its speed by the distance, and a second easing would have it miss)
			v[i] = clampf(v[i] + dvv[i] * dt, least, burst_v + 2.0)      # (slower than the school's least only where its journey says so: it hovers, it backs up)
		else:
			dvv[i] += (vt - v[i]) / (0.12 if burst else (tau_v if flee_v <= v0i[i] else flee_tau))
			v[i] = clampf(v[i] + dvv[i] * dt, vmin * v0, burst_v + 2.0)
	if senses:
		for ai in actors.size():
			var aid := String(actors[ai].get("id", "a%d" % ai))
			_noise_prev[aid] = float(actors[ai].get("noise_db", -1.0))
			aware[aid] = _aw.slice(ai * N, (ai + 1) * N)
	# move (all fish), then the overlap guard from the moved positions (as school.py); the swept guard against rock after
	var xn := PackedVector3Array(); xn.resize(N)
	for i in N:
		xn[i] = x[i] + (e[i] * v[i] + flow * (1.0 - stays[i])) * dt
	if go != null: for i in N: xn[i].y += rises[i] * dt
	var pushes := PackedVector3Array(); pushes.resize(N)
	if p.no_overlap and pairs_on:
		# D7: every close neighbour (not only the nearest), measured after the move, each pair shares the gap; two
		# passes. school.py's one-neighbour guard lets a crowd pressed on a rock face or the tether stay packed.
		var xs := xn.duplicate()
		for _pass in 2:
			var dp := PackedVector3Array(); dp.resize(N)
			for i in N:
				for q in close_n[i]:
					var j := close_j[i * CLOSE_MAX + q]
					var away := xs[i] - xs[j]
					var dl := away.length()
					if dl < p.overlap and dl > 1e-9:
						dp[i] += away / dl * ((p.overlap - dl) * 0.5)   # j moves its half when it sees i
			for i in N:
				xs[i] += dp[i].limit_length(0.5 * p.overlap)
		for i in N: pushes[i] = xs[i] - xn[i]
	elif p.no_overlap:
		for i in N:
			if nearest_j[i] >= 0 and nearest_d[i] < p.overlap:
				var away := xn[i] - xn[nearest_j[i]]
				if away.length() > 1e-9:
					pushes[i] = away.normalized() * ((p.overlap - nearest_d[i]) * 0.5)
	x_prev = x.duplicate()
	var aps := []
	for a in actors:
		if a.get("kind", "player") != "predator":
			aps.append([a, a.get("radius", 0.0) / bl + p.keep_out])
	keep_outs = 0
	_swept.fill(0)
	for i in N:
		x[i] = xn[i] + pushes[i]
		if pushes[i] != Vector3.ZERO: _swept[i] = 1      # a pair push can carry a fish past what look_R covers
		# no fish inside the girl (D6): a fish that would end inside her keep-out sphere stays on its surface
		for ka in aps:
			var cpt := _closest_on_actor(ka[0], x[i])
			var dv3: Vector3 = x[i] - cpt
			var dl := dv3.length()
			if dl < ka[1] and dl > 1e-6:
				x[i] = cpt + dv3 / dl * ka[1]
				keep_outs += 1
				_swept[i] = 1
		var f := (4.0 * v[i] / L[i] + 4.0) / 3.0                       # Bainbridge 1958: U = L(3f - 4)/4
		phase[i] = fmod(phase[i] + TAU * f * dt, TAU)
	hits = 0
	if env.has("segment_hit"):
		guard(env.segment_hit)
	t += dt
	steps += 1

## Swept guard (D4): a fish whose last move crossed a world surface is put back on the outside of it and turned away.
## Only fish that had rock or floor within look_R at their last query can reach one before the next query
## (look_R >= env_period x burst_v x dt, checked in setup), so only those are swept. Main thread only (physics).
func guard(seg: Callable) -> void:
	hits = 0
	var unseen: bool = steps < p.env_period      # not every fish has looked round once: "no rock near" is only where it starts from (29 Dec 2026: a baitfish set down half a millimetre before a rock swam into it in its third step and stayed there)
	for i in N:
		if not unseen and _wall_pt[i].x == INF and _swept[i] == 0 and x_prev[i].distance_to(x[i]) < p.look_R - p.env_period * p.burst_v * dt: continue
		var a := origin + x_prev[i] * bl
		var h: Dictionary = seg.call(a, origin + x[i] * bl)
		if h.is_empty(): continue
		hits += 1
		var hn: Vector3 = h.normal
		var put: Vector3 = h.point + hn * (p.hit_margin * bl)
		# the put-back point must itself be reachable (concave corners): else the fish stays where it was
		if not seg.call(a, put).is_empty(): put = a
		x[i] = (put - origin) / bl
		if go != null and s[i] <= 0.5:      # a calm fish turns away no faster than it ever turns, and one that eats is where it wants to be (28 Dec 2026: put straight about, a wrasse nosing down into a coral stood on its tail one frame later)
			if go.eating(i): continue
			var away := (e[i] - hn * minf(e[i].dot(hn), 0.0) * 2.0).normalized(); var ax := e[i].cross(away)
			e[i] = e[i].rotated(ax.normalized() if ax.length() > 1e-3 else Vector3.UP, minf(e[i].angle_to(away), p.wmax * dt)).normalized(); continue
		var ee := e[i] - hn * minf(e[i].dot(hn), 0.0) * 2.0      # turn away from the face it met
		e[i] = ee.normalized()

## An actor is a sphere (pos, radius) or a capsule (plus axis: unit Vector3 and half_len: metres, e.g. a swimming
## child lying along her heading). Returns the nearest point of its core segment to q, in BL from origin.
func _closest_on_actor(a: Dictionary, q: Vector3) -> Vector3:
	var c: Vector3 = (a.pos - origin) / bl
	var hl: float = a.get("half_len", 0.0) / bl
	if hl <= 0.0: return c
	var ax: Vector3 = a.axis
	return c + ax * clampf((q - c).dot(ax), -hl, hl)

# ---------------------------------------------------------------- world queries (staggered)
## Floor, surface, current and rock-ahead for the fish due this step (staggered: env_period). Main thread only (physics).
func world_queries(env: Dictionary) -> void:
	_occlusion_rays(env.get("segment_hit"))
	var fh = env.get("floor_height")
	var fb = env.get("floor_below")     # optional (x, y, z) -> the first floor BELOW that point (preferred over floor_height)
	var wy = env.get("water_y")
	var ns = env.get("nearest_surface")
	var cur = env.get("current")
	var per: int = p.env_period
	var c := origin + _centre() * bl
	if wy != null:
		_surf_y = (wy.call(c.x, c.z, t) - origin.y) / bl
	if cur != null:
		flow = cur.call(c, t) / bl
	for i in N:
		if (i + steps) % per != 0: continue
		var wpos := origin + x[i] * bl
		if go != null and (go.eating(i) or _wall_pt[i].x != INF) and env.get("segment_hit") != null:      # what lies before its mouth: a fish that swims stops short of it and backs off (28 Dec 2026: only its middle was kept out of the coral, its head went in)
			var nose := (Vector3(e[i].x, 0.0, e[i].z).normalized() * cos(go.pitch[i]) + Vector3.UP * sin(go.pitch[i])); var mouth: float = Journey.MOUTH * L[i]; go.size[i] = L[i]; var most: float = mouth + absf(go.stand(i)) + (1.0 if go.eating(i) else 0.35)
			var hit: Dictionary = env.segment_hit.call(wpos, wpos + nose * (most * bl)); go.before[i] = INF if hit.is_empty() else wpos.distance_to(hit.point) / bl - mouth - go.stand(i)
		if go != null and env.get("segment_hit") != null: go.behind[i] = INF if v[i] > -0.02 else _behind(i, wpos, env.segment_hit)
		if go != null and go.eating(i) and go.looked[i] == 0 and go.wall[i] == 1 and env.get("segment_hit") != null:      # is there ground where it is heading? It would swim down along a falling slope and never come nearer (28 Dec 2026)
			go.looked[i] = 1; var way := Vector3(e[i].x, 0.0, e[i].z).normalized()
			if (env.segment_hit.call(wpos, wpos + (way + Vector3.DOWN) * (Journey.SEES * bl)) as Dictionary).is_empty(): go.give_up(i)
		if fb != null:      # the floor under the fish itself (a lintel or a table plate above it is not its floor)
			var at := wpos if go == null or not go.eating(i) else wpos + e[i] * (Journey.MOUTH * L[i] * cos(go.pitch[i]) * bl)      # (a fish that eats goes by what lies under its mouth)
			var f2: float = fb.call(at.x, wpos.y, at.z)
			_floor_y[i] = (f2 - origin.y) / bl if f2 > -INF else -INF
		elif fh != null:
			var f: float = fh.call(wpos.x, wpos.z)
			_floor_y[i] = (f - origin.y) / bl if f > -INF else -INF
		if ns != null:
			# one sphere covering the fish and the water ahead of it
			var ahead: Vector3 = wpos + e[i] * (p.look_ahead * 0.5 * bl)
			var hit: Dictionary = ns.call(ahead, (p.look_R + p.look_ahead * 0.5) * bl)
			if hit.is_empty():
				_wall_pt[i] = Vector3.INF
			else:
				_wall_pt[i] = (hit.point - origin) / bl
				_wall_n[i] = hit.normal

## How far behind the tail of a fish that backs up the next rock is (BL). It cannot see there; it feels the water it pushes (28 Dec 2026: a boxfish backed into a coral as far as its middle).
func _behind(i: int, at: Vector3, seg: Callable) -> float:
	var tail: float = Journey.TAIL * L[i]; var hit: Dictionary = seg.call(at, at - Vector3(e[i].x, 0.0, e[i].z).normalized() * ((tail + 0.3) * bl)); return INF if hit.is_empty() else at.distance_to(hit.point) / bl - tail

## D11 occlusion (main thread, physics): occ_rays rays per actor from her to the next fish in turn; a hit = rock between
## them, so that fish cannot see her (the lateral line and hearing go round rock). Only actors within the school's sight.
func _occlusion_rays(seg) -> void:
	occ_cast = 0
	if not senses or seg == null or occ_rays <= 0: return
	var c := origin + _centre() * bl
	var live := {}
	for ai in actors.size():
		var a: Dictionary = actors[ai]
		var aid := String(a.get("id", "a%d" % ai))
		live[aid] = true
		if not _occ.has(aid) or (_occ[aid] as PackedByteArray).size() != N:
			var z := PackedByteArray(); z.resize(N); _occ[aid] = z; _occ_cursor[aid] = 0
		var ap: Vector3 = a.pos
		if ap.distance_to(c) > Senses.sight_range(water_c) * 1.5 + 30.0 * bl: continue     # beyond any fish's sight
		var oc: PackedByteArray = _occ[aid]
		var cur: int = _occ_cursor[aid]
		for r in mini(occ_rays, N):
			var j := (cur + r) % N
			var fp := origin + x[j] * bl
			var d := fp - ap
			var L := d.length()
			var blocked := 0
			if L > 0.4:      # stop 0.2 m short of the fish (a fish sitting on a rock face is not hidden by it)
				blocked = 0 if (seg.call(ap, ap + d * ((L - 0.2) / L)) as Dictionary).is_empty() else 1
			oc[j] = blocked
			occ_cast += 1
		_occ[aid] = oc
		_occ_cursor[aid] = (cur + mini(occ_rays, N)) % N
	for k in _occ.keys():
		if not live.has(k): _occ.erase(k); _occ_cursor.erase(k)

func _centre() -> Vector3:
	var c := Vector3.ZERO
	for i in N: c += x[i]
	return c / maxf(N, 1)

# ---------------------------------------------------------------- measures (school.py metrics(), in BL)
func metrics() -> Dictionary:
	var c := _centre()
	var esum := Vector3.ZERO
	var msum := Vector3.ZERO
	var vs := 0.0
	var vs2 := 0.0
	for i in N:
		esum += e[i]
		var rc := (x[i] - c).normalized()
		msum += rc.cross(e[i])
		vs += v[i]; vs2 += v[i] * v[i]
	var nnd := PackedFloat64Array(); nnd.resize(N)
	var iid := 0.0
	var close := 0
	for i in N:
		var m := INF
		for j in N:
			if j == i: continue
			var d := x[i].distance_to(x[j])
			m = minf(m, d)
			iid += d
		nnd[i] = m
		if m < 0.3: close += 1
	var sorted := nnd.duplicate(); sorted.sort()
	var vm := vs / N
	return {"P": (esum / N).length(), "M": (msum / N).length(), "nnd_mean": _mean(nnd), "nnd_min": sorted[0],
		"nnd_med": sorted[N / 2], "iid": iid / (N * (N - 1)), "speed": vm,
		"speed_cv": sqrt(maxf(vs2 / N - vm * vm, 0.0)) / maxf(vm, 1e-9), "close": float(close) / N,
		"startled": _count_burst(), "alarmed": _count_alarmed(), "centre_m": origin + c * bl}

func _mean(a: PackedFloat64Array) -> float:
	var sm := 0.0
	for q in a: sm += q
	return sm / maxf(a.size(), 1)

func _count_alarmed() -> int:
	var n := 0
	for q in s:
		if q > 0.2: n += 1
	return n

func _count_burst() -> int:
	var n := 0
	for q in s:
		if q > 0.5: n += 1
	return n

## Biggest group of fish linked by gaps under `link` BL, as a share of the school (cohesion; 1 = one school).
func largest_group(link: float = 3.0) -> float:
	var seen := PackedByteArray(); seen.resize(N)
	var best := 0
	for i0 in N:
		if seen[i0]: continue
		var stack := [i0]; seen[i0] = 1
		var n := 0
		while not stack.is_empty():
			var i: int = stack.pop_back(); n += 1
			for j in N:
				if not seen[j] and x[i].distance_to(x[j]) < link:
					seen[j] = 1; stack.append(j)
		best = maxi(best, n)
	return float(best) / maxf(N, 1)
