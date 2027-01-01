## Bubbles 0.2.0 (bubble thread, 27 Dec 2026: gulps, froth, rings; 0.1.0 28 Nov 2026): every air bubble under water, one MultiMesh (look/bubble.gdshader) fed by
## Thalassa's bubble sources, PORTED from Gary's Thalassa v20.19 (style/runtime.js spawnBubble call sites, style/particles.js)
## and drawn with the Unreal-era bubbles v4 look. A GameRoot plug (plug_tick in the "plugs" phase, after the girl moved).
## Sources (Thalassa -> here):
##  - exhale -> the breath master clock (M04): an exhale begun with the head under water (body_rig.underwater_exhales) lets air
##    go along the breath curve itself, in gulps (a big one, its followers, beads, froth) by turns from the grilles on her ears
##  - onSprintBurst (7 bubbles behind the kick) and onSprintTrail (behind her while sprinting) -> the swimmer's
##    sprint_burst_cd / sprinting, at her feet; real kicks only take air down near the surface, so deep ones carry 35 %
##  - onSplash (16-20 bubbles at a plunge) -> the swimmer's on_splash hook: plunging in drags a cloud of air down that then
##    rises; surfacing sheds a few from the body
##  - creatures (KORA impeller, sub wakes and vents are not in the Godot slice yet; fish and turtles do not blow bubbles)
##    -> the blockout stand-ins: a dolphin lets a blowhole stream go now and then, a humpback a rare bubble blast
##  - emit() / emit_burst(): the one entry point for any later source (vents, seagrass pearling, sand-puff gas, the sub)
## A bubble is one record in a ring of SLOTS; its whole life is a closed-form function of age (core/m34_bubbles/
## bubble_motion.gd), drawn at the render time between physics ticks. Births are spread over the tick they fall in, so a
## stream is even at 30, 60 or 120 Hz (no tick banding). Its cap (the surface over it, or the ceiling a ray finds) is set
## at birth: it rests there for a dwell and pops.
class_name Bubbles
extends MultiMeshInstance3D

const BM := preload("res://core/m34_bubbles/bubble_motion.gd")
const SLOTS := 2048
const REBASE_S := 900.0            # the shader's time base moves on every 15 min (float precision); records follow
const MAX_LIFE := 40.0             # s: a bubble that never reaches a cap dissolves
## 0.2.0: her helmet's glass is shut, so her breath leaves by the two round grilles on her ears, five petals each, a gulp on this side and a gulp on that
const VENT := Vector3(0.100, 0.015, 0.004)    # head frame (x her right, z back): the middle of the right grille
const PETAL := 0.030                          # m from its middle to a petal

var services = null
var girl = null                    # ActorRig
var roof := RoofAir.new(self)      # what gathers under rock
var craft := CraftAir.new(self)    # Atlas, the ship: what their propellers and tanks leave behind
var held := HeldAir.new(self)      # what clings to her suit and hair when she has been out of the water
var riders: Array = []             # blockout creature stand-ins [{node, species, next, until, rate}]
var epoch := 0.0
var live := 0                      # births so far (tests)
var births := {}                   # source -> count (tests, films)
var log_on := false                # tests: keep every birth record in 'log'
var log: Array = []
var listen := false; var heard: Array = []      # for the ear (game_sound.gd): every bubble born, and every one that opens at the surface: [where, mm, source]
var plug_us := 0.0                 # last plug_tick's cost (microseconds)
var rng := RandomNumberGenerator.new()
var _xf: Array = []                # per slot: Transform3D record (t0 relative to epoch)
var _rec_t0 := PackedFloat64Array()
var _rec_end := PackedFloat64Array()
var _prev_t := 0.0
var _prev_head := Transform3D()
var _have_head := false
var _exh := {"on": false, "sig": 0.0, "n": 0.0, "total": 0.0, "next": 1.0, "ex": 0.0, "big": 1.0, "first": 1.0}
const EXH_WORK := 1.2     # gulps more in a breath at her hardest (2.6 before)
const SIGH_AIR := 2.4     # calm gulps in the one a sigh begins with
var _pop_next := INF      # s: when the next of them opens
var _pops: Array = []              # bubbles on their way to the surface: [when, where, how hard], the next to open last
var old_nose := false              # (test: her breath as it was, out through the glass)
var _head := Transform3D()
var rings := 0                     # rings so far (tests)
var _seen_exhales := -1
var _last_cd := 0.0
var _trail := 0.0
var _dust := 0.0
var _puff := 0.0
var _mist := 0.0
var _side := 0
const JET_AIR := 170.0            # /s: the jets' bubbles at full push
const JET_FIZZ := 60.0            # /s: puffs of the fine fizz right behind the fans
const JET_MIST := 170.0           # /s: puffs of the mist that stays in the water behind her: the finest air, too small to rise
var _splashes: Array = []
var _motes = null
var exhale_style := "calm"         # style choice "Exhale bubbles": calm (real, thin stream; Gary 28 Nov 12:08Z, lush looked too big in game) | lush (fuller plume); AO_EXHALE=lush
var stress_rate := 0.0             # AO_BUBBLE_STRESS=<bubbles/s>: a plume 1.5 m in front of the camera (speed worst case)
var _stress_acc := 0.0

func _init() -> void:
	name = "Bubbles"; add_child(craft); add_child(roof); add_child(held)
	rng.seed = 0x5eed
	if OS.get_environment("AO_EXHALE") != "": exhale_style = OS.get_environment("AO_EXHALE")
	stress_rate = float(OS.get_environment("AO_BUBBLE_STRESS")) if OS.get_environment("AO_BUBBLE_STRESS") != "" else 0.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = crowd_mesh()
	mm.instance_count = SLOTS
	mm.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))   # placed in the shader
	multimesh = mm
	SeaFreshEffect.declare_globals(); var mat := ShaderMaterial.new(); mat.shader = load("res://look/bubble.gdshader")
	mat.render_priority = 2          # after the underwater view (0) and the marine snow (1)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	layers = 1 << 3                  # the eye's own layer (as the motes: the floor map's captures skip it)
	_xf.resize(SLOTS)
	_rec_t0.resize(SLOTS); _rec_end.resize(SLOTS); _places()
	var dead := Transform3D(Basis(), Vector3.ZERO)
	for i in SLOTS:
		_xf[i] = dead
		_rec_t0[i] = -1e9; _rec_end[i] = -1e9
		mm.set_instance_transform(i, dead)
		mm.set_instance_custom_data(i, Color(0, -1, 0, 1))
		mm.set_instance_color(i, Color(0, 0, 0, 0))

## A bubble of a jet never comes alone: five smaller ones fly with it (look/bubble.gdshader, 0.5.0), so a full trail is six times as many as the game keeps count of. UV2.x: which of the six
static func crowd_mesh(n := 6) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	for k in n:
		for c: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, -0.5)]: v.append(Vector3(c.x, c.y, 0)); u.append(Vector2(c.x + 0.5, 0.5 - c.y)); w.append(Vector2(k, 0))
		for j in [0, 1, 2, 1, 3, 2]: ix.append(k * 4 + j)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = w; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

# ------------------------------------------------------------------ plug
func plug_ready(s) -> void:
	services = s
	var gr := get_parent()
	if gr != null and "girl" in gr: girl = gr.girl
	if girl != null and girl.body != null:
		girl.body._env_dict["on_splash"] = _on_splash     # the swimmer's own hook (swimmer_locomotion._splash)
	if SeaTouch.now != null: SeaTouch.now.went_in.connect(drag_in)
	if gr != null and "blockout_gym" in gr and gr.blockout_gym.has("stations"):
		for st in gr.blockout_gym.stations:
			var rd = st.result.get("rider")
			if rd != null and rd.species in ["dolphin", "humpback"]:
				riders.append({"node": rd, "species": rd.species, "next": 3.0 + rng.randf() * 6.0, "until": -1.0})
	if s != null and s.world_root != null: _motes = s.world_root.get_node_or_null("Motes")

func plug_tick(dt: float, s) -> void:
	var us0 := Time.get_ticks_usec()
	services = s
	var t: float = s.clock.t
	if t - epoch > REBASE_S: _rebase(REBASE_S)
	if girl != null and not girl.pose.is_empty(): _girl_sources(dt, t)
	for sp in _splashes: _splash_burst(sp[0], sp[1], sp[2], t - dt * 0.5)
	_splashes.clear()
	_ring_step(t)
	for r in riders: _rider_source(r, dt, t)
	craft.tick(dt, t)
	held.tick(dt, t)
	if services.world != null and RoofAir.ON: roof.step(dt, t)
	if stress_rate > 0.0: _stress(dt, t)
	_prev_t = t
	plug_us = Time.get_ticks_usec() - us0

## A bubble that opens at the surface leaves a ring that runs out over a hand or two (BUB-SURF-1). The touched water carries it (adapters/godot/sea_touch.gd), seen from below and from above
func _ring_step(t: float) -> void:
	if t >= _pop_next: _open_up(t)

func _open_up(t: float) -> void:
	while not _pops.is_empty() and _pops[-1][0] <= t:
		var q: Array = _pops.pop_back(); var p := BM.position(q[1], q[1].t_end) + drift_at(t) - (_xf[q[1].slot] as Transform3D).basis.y
		if t - float(q[0]) < 0.2: ring(p, clampf(float(q[2]) / 0.010, 0.15, 1.5) * rng.randf_range(0.6, 1.4)); if listen and heard.size() < 400: heard.append([p, float(q[2]) * 1000.0, "opens"])
		if float(q[2]) > 0.004 and t - float(q[0]) < 0.2:      # its skin tears into a few beads that ride there a moment
			for j in rng.randi_range(3, 6): var o := _ball(0.6).normalized() * (float(q[2]) + rng.randf_range(0.004, 0.022)); emit(Vector3(p.x + o.x, p.y - 0.012, p.z + o.z), Vector3.ZERO, _log_uniform(0.8, 2.2), t, float(q[1].cap_y), 0, "opened")
	_pop_next = _pops[-1][0] if not _pops.is_empty() else INF

func ring(p: Vector3, hard: float) -> void:
	rings += 1; if SeaTouch.now != null: SeaTouch.now.ring(p, hard)

func _process(_d: float) -> void:
	if services == null or services.clock == null: return
	var c = services.clock
	var since: float = 0.0 if c.paused else Engine.get_physics_interpolation_fraction() * c.dt
	var now: float = c.t + since
	var mat := material_override as ShaderMaterial
	mat.set_shader_parameter("now", now - epoch)
	mat.set_shader_parameter("drift_now", drift_at(now))
	mat.set_shader_parameter("ball", craft.ball() if craft.is_inside_tree() else Vector4.ZERO)

## the water's own displacement (current + the swell's orbit) shared with the marine snow, at a fixed 2 m depth so it is
## one function of time for birth and draw alike
func drift_at(t: float) -> Vector3:
	return _motes.drift_at(t, 2.0) if _motes != null else Vector3.ZERO

## the same for a birth: the bubbles of one tick are all given the one of its first (under 3 mm off, for good, so nothing is seen of it), as their count is what costs
var _dt0 := -INF; var _d0 := Vector3.ZERO
func _drift_near(t: float) -> Vector3:
	if absf(t - _dt0) > 0.017: _dt0 = t; _d0 = drift_at(t)
	return _d0

# ------------------------------------------------------------------ births
## One bubble: born at p (world) at absolute sim time t, leaving at v (m/s), radius a_mm. cap: the y it stops under
## (NAN = find it: the surface over p, or a ceiling a ray finds); kind 1 = a ceiling (rests longer, flatter).
## most: s, the longest it lasts (the jets' fine ones are gone in a second or two).
func emit(p: Vector3, v: Vector3, a_mm: float, t: float, cap := NAN, kind := -1, source := "api", most := MAX_LIFE, draft := 0.0, shine := 0.0) -> Dictionary:
	var wy := _water_y(p)
	if p.y >= wy - 0.01: return {}
	if is_nan(cap):
		var cp := find_cap(p)
		cap = cp.y; kind = cp.kind
	if kind < 0: kind = 0
	var a0 := clampf(a_mm, 0.05, 40.0) * 0.001
	var w := BM.rise(a_mm)
	var tau := BM.jet_tau(a_mm)
	var a_cap := BM.grown(a0, wy - p.y, wy - cap)
	var t_cap := maxf(cap - a_cap - p.y, 0.0) / w if cap - p.y < 0.03 else BM.time_to_cap(p.y, v.y, a_cap, w, tau, cap, draft) if most >= MAX_LIFE or BM.base_y(p.y, v.y, w, tau, most, draft) > cap - a_cap else most + 1.0      # (gone before it gets there: no need to know when)
	var dwell := rng.randf_range(0.10, 0.6) if kind == 0 else rng.randf_range(3.0, 8.0)
	var slips := kind == 1 and RoofAir.ON and a_cap > RoofAir.LEAST and t_cap < most
	if slips: dwell = 0.10      # its place is given on as it arrives (roof_air.gd)
	var t_end := minf(t_cap + dwell, most)
	var i := _free(t)
	var xf := Transform3D(Basis(v, _drift_near(t), Vector3(t - epoch, a0, cap)), p)
	_xf[i] = xf; _rec_t0[i] = t; _rec_end[i] = t + t_end; _book(i)
	multimesh.set_instance_transform(i, xf)
	multimesh.set_instance_custom_data(i, Color(t_cap, t_end, w, tau))
	var seed := rng.randf()
	multimesh.set_instance_color(i, Color(seed, float(kind), draft, 1.0 + shine))
	live += 1
	births[source] = births.get(source, 0) + 1
	var rec := {"slot": i, "p0": p, "v0": v, "a0": a0, "w": w, "tau": tau, "cap_y": cap, "a_cap": a_cap, "t_cap": t_cap,
		"t_end": t_end, "seed": seed, "t0": t, "kind": kind, "source": source, "draft": draft}
	if listen and heard.size() < 400: heard.append([p, a_mm, source])
	if log_on:
		if source == "exhale": rec["ear"] = _head.affine_inverse() * p
		log.append(rec)
	if slips: roof.arrive(rec)
	if kind == 0 and a_cap > 0.0024 and t_cap + dwell < most: _will_open(t + t_end, rec, a_cap)
	return rec

## kept in their order (a sprint has hundreds on their way, and one opens at nearly every tick)
func _will_open(when: float, rec: Dictionary, a: float) -> void:
	var lo := 0; var hi := _pops.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if _pops[mid][0] > when: lo = mid + 1
		else: hi = mid
	_pops.insert(lo, [when, rec, a]); _pop_next = _pops[-1][0]

## A leg of its way along the underside of rock (roof_air.gd): from p at v m/s for life s, in the place it already has (-1: a new one)
func slide(i: int, p: Vector3, v: Vector3, a: float, life: float, t: float, seed: float) -> int:
	var fresh := i < 0
	if fresh: i = _free(t); live += 1; births["roof_slide"] = births.get("roof_slide", 0) + 1
	var xf := Transform3D(Basis(v, Vector3.ZERO, Vector3(t - epoch, a, p.y + 1.0)), p); _xf[i] = xf; _rec_t0[i] = t; _rec_end[i] = t + life + 0.05
	if fresh: _book(i)
	multimesh.set_instance_transform(i, xf); multimesh.set_instance_custom_data(i, Color(0.0, life + 0.05, 0.2, 0.2)); multimesh.set_instance_color(i, Color(seed, 1.25, 0.0, 1.0)); return i
func end_slide(i: int, t: float) -> void:
	_rec_end[i] = t; var c := multimesh.get_instance_custom_data(i); c.g = maxf(t - _rec_t0[i], 0.0); multimesh.set_instance_custom_data(i, c)

## A ball of froth (0.2.0): air too fine to draw bubble by bubble, r m wide at its start, thick 0..1, gone after life s
## clear 0..1: how little of it is the finest air. 1 = loose beads with clear water between them, as behind a thruster or in a diver's breath
func froth(p: Vector3, v: Vector3, r: float, thick: float, life: float, t: float, source := "froth", tau := 0.4, kind := 2.0, clear := 0.0, rise := 0.09) -> void:
	var wy := _water_y(p)
	if p.y >= wy - 0.01: return
	var i := _free(t)
	var xf := Transform3D(Basis(v, _drift_near(t), Vector3(t - epoch, r, wy)), p); var w := rise if kind < 2.5 else -0.03
	_xf[i] = xf; _rec_t0[i] = t; _rec_end[i] = t + life; _book(i)
	multimesh.set_instance_transform(i, xf); multimesh.set_instance_custom_data(i, Color(life, life, w, tau)); multimesh.set_instance_color(i, Color(rng.randf(), kind, clear, thick))
	live += 1; births[source] = births.get(source, 0) + 1

## One gulp of air (0.2.0): a big one goes first and wobbles, its followers climb in the water it drags up, fine beads trail behind, a breath of froth
## where it left. air: 1 = a calm breath's gulp (a lead of 17 to 22 mm across), its size goes with the cube root
func gulp(p: Vector3, v: Vector3, air: float, t: float, source := "exhale", cap := NAN, kind := -1) -> void:
	var k := pow(maxf(air, 0.05), 1.0 / 3.0)
	if is_nan(cap): var cp := find_cap(p); cap = cp.y; kind = cp.kind
	emit(p, v * 0.9, _log_uniform(9.5, 12.0) * k, t, cap, kind, source, MAX_LIFE, 0.10)
	for j in int(round(lerpf(4.0, 7.0, rng.randf()) * k)):
		emit(p + _ball(0.012 * k), v * rng.randf_range(0.6, 1.0) + _ball(0.10), _log_uniform(3.8, 8.0) * k, t + rng.randf() * 0.08, cap, kind, source, MAX_LIFE, rng.randf_range(0.10, 0.22))
	for j in int(round(lerpf(3.0, 6.0, rng.randf()) * k)):
		emit(p + _ball(0.016 * k), v * rng.randf_range(0.4, 1.0) + _ball(0.13), _log_uniform(0.9, 2.6), t + rng.randf() * 0.16, cap, kind, source, MAX_LIFE, rng.randf_range(0.03, 0.14))
	froth(p + v * 0.03, v * 0.8, 0.032 * k, 0.75, rng.randf_range(0.5, 0.8), t, source + "_froth")
	var high := cap - p.y if kind == 1 else 99.0      # under a low roof the fine air thins out before it meets the rock
	# a real diver's breath is a tall column of many small bubbles (Ifremer's photos): they come up behind the big ones, loose, for two metres and more (a ship's tank blows off in gulps, no column: it hung there as smoke)
	for j in (0 if source == "tank" else 2): froth(p + _ball(0.02), v * rng.randf_range(0.5, 1.0) + _ball(0.05), 0.052 * k, rng.randf_range(0.6, 1.3), minf(rng.randf_range(2.8, 4.6), maxf(high, 0.1) / 0.32), t + rng.randf() * 0.2, source + "_froth", 0.16, 2.0, 0.92, rng.randf_range(0.20, 0.30))

## a whole breath at once (the lab): gulps close together at first, then apart
func breath_out(p: Vector3, v: Vector3, amount: float, t: float) -> void:
	for g in [[0.0, 1.0], [0.22, 0.45], [0.50, 1.25], [0.86, 0.55], [1.25, 0.35]]: gulp(p, v, g[1] * amount, t + g[0], "lab")

func _ball(s: float) -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * s

## n bubbles in a ball of radius r round c, leaving at v (+- spread m/s), radii a_lo..a_hi mm (log-uniform), born
## spread over [t0, t1]; one cap ray for the lot
func emit_burst(c: Vector3, r: float, n: int, v: Vector3, spread: float, a_lo: float, a_hi: float, t0: float, t1: float, source := "api") -> void:
	if n <= 0: return
	var cp := find_cap(c)
	for k in n:
		var off := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (r * 0.5)
		var vv := v + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * spread
		var tt := lerpf(t0, t1, (k + rng.randf()) / n)
		emit(c + off, vv, _log_uniform(a_lo, a_hi), tt, cp.y, cp.kind, source)

## where a bubble rising from p stops: a ceiling (world geometry, layer 1) under the surface, else the surface
func find_cap(p: Vector3) -> Dictionary:
	var wy := _water_y(p)
	if services != null and services.world != null:
		var h: Dictionary = services.world.ray(p + Vector3(0, 0.02, 0), Vector3(p.x, wy, p.z))
		if not h.is_empty(): return {"y": float(h.position.y), "kind": 1}
	return {"y": wy, "kind": 0}

## the newest places filled, for a stage to print: where and how fast each left, how old
## A place whose air is gone: with the jets on some 370 are born a second, and her breath, on its way up for ten seconds and more, must not be written over.
## The places are kept by when their air ends, in lists of TENTH s each, so none is searched for. (Until 1 Jan 2027 each birth walked past up to 256 living ones: once the jets have
## filled the ring that walk took twice as long as the birth itself.) Every place is in one list: the free ones or one of these. When all live, the one with the least left is given up
const TENTH := 0.1; const LISTS := 512      # (51 s: longer than any air lasts)
var _next := PackedInt32Array(); var _heads := PackedInt32Array(); var _spare := -1; var _due := 0
func _places() -> void:
	_next.resize(SLOTS); _heads.resize(LISTS); _heads.fill(-1); _spare = 0
	for i in SLOTS: _next[i] = i + 1 if i < SLOTS - 1 else -1
func _free(t: float) -> int:
	var now := floori((t - 0.25) / TENTH)
	if now < _due - 50: _due = now      # (the clock was set back)
	elif now - _due > LISTS: _due = now - LISTS
	while _due < now:
		var q := _due % LISTS if _due >= 0 else posmod(_due, LISTS); _due += 1; var i := _heads[q]; _heads[q] = -1
		while i >= 0:
			var then := _next[i]
			if _rec_end[i] + 0.25 < t: _next[i] = _spare; _spare = i
			else: _book(i)      # it was given more time (slide)
			i = then
	if _spare >= 0: var got := _spare; _spare = _next[got]; return got
	for k in LISTS:
		var q := posmod(_due + k, LISTS); var got := _heads[q]
		if got >= 0: _heads[q] = _next[got]; return got
	return 0
## after its end is written down
func _book(i: int) -> void: var q := posmod(clampi(floori(_rec_end[i] / TENTH), _due, _due + LISTS - 1), LISTS); _next[i] = _heads[q]; _heads[q] = i

func newest(n := 6) -> Array: var by := range(SLOTS); by.sort_custom(func(a, b): return _rec_t0[a] > _rec_t0[b]); return by.slice(0, n).map(func(k): var x: Transform3D = _xf[k]; return [x.origin, x.basis.x, x.basis.z.x, multimesh.get_instance_color(k), x.basis.z.y])

func _water_y(p: Vector3) -> float:
	if services == null or services.water == null: return LagoonWaterField.SURFACE_Y
	return services.water_y(p.x, p.z)

func _log_uniform(lo: float, hi: float) -> float:
	return exp(lerpf(log(lo), log(hi), rng.randf()))

## exhaled bubble sizes: mostly 0.8-3 mm, some 3-6, a few 6-10 mm blurps (more of the big ones with exertion)
func _exhale_size(ex: float) -> float:
	var u := rng.randf()
	if exhale_style == "lush":      # fuller: more 3-6 mm and cap bubbles to 12 mm
		if u < 0.14 + 0.06 * ex: return _log_uniform(6.0, 12.0)
		if u < 0.45 + 0.10 * ex: return _log_uniform(3.0, 6.0)
		return _log_uniform(0.8, 3.0)
	if u < 0.05 + 0.06 * ex: return _log_uniform(6.0, 10.0)
	if u < 0.30 + 0.10 * ex: return _log_uniform(3.0, 6.0)
	return _log_uniform(0.8, 3.0)

func _rebase(by: float) -> void:
	epoch += by
	for i in SLOTS:
		if _rec_end[i] + 1.0 < epoch - by: continue        # long dead
		var xf: Transform3D = _xf[i]
		xf.basis.z.x -= by
		_xf[i] = xf
		multimesh.set_instance_transform(i, xf)

# ------------------------------------------------------------------ sources
## She goes in part by part (28 Dec 2026): each part of her that comes down out of the air whitens the water where it breaks it, and tears air down along its own way for half a second.
## (The swimmer's own splash comes when her eyes go under, .2 s after her feet: alone it was a burst beside her.)
const PART_FAST := 1.2      # m/s down: slower, it slips in
const PART_DRAGS := 0.55    # s
var _parts: Array = []      # of each part: where it was, since when it is dry (INF: wet), when it went in
func _shed_all(t: float) -> bool: return _parts.all(func(q: Array) -> bool: return q[1] == INF and t - float(q[2]) >= PART_DRAGS)
func _goes_in(dt: float, t: float) -> void:
	var o: Dictionary = girl.pose
	if not (o.has("legL") and o.has("pelvisMat") and o.has("chestMat")): return
	var hip: Vector3 = o.pelvisMat.origin; var l: Vector3 = o.legL.ik.eff; var r: Vector3 = o.legR.ik.eff
	var over := _water_y(hip); var deep := hip.y < over - 2.5      # (all of her under any wave: one height will do)
	if deep and _shed_all(t): _parts.clear(); return      # nothing of her comes in from the air, and what did has shed it
	var at := [l, r, l.lerp(hip, 0.5), r.lerp(hip, 0.5), hip, o.chestMat.origin, o.headMat.origin]
	if _parts.is_empty(): _parts = at.map(func(q): return [q, INF, -INF])
	for i in at.size():
		var part: Array = _parts[i]; var q: Vector3 = at[i]; var v: Vector3 = (q - part[0]) / dt; var wy := over if deep else _water_y(q); var was: Vector3 = part[0]; part[0] = q
		if q.y > wy: part[1] = minf(part[1], t); continue
		if part[1] < INF:
			if v.y < -PART_FAST and t - part[1] > 0.12 and v.length() < 15.0:
				part[2] = t
			part[1] = INF
		var age: float = t - part[2]
		if age < PART_DRAGS and v.length() > 0.5 and rng.randf() < 26.0 * dt:
			var left := 1.0 - age / PART_DRAGS; var born := was.lerp(q, rng.randf())
			froth(born + _ball(0.05), v * rng.randf_range(0.15, 0.55) + _ball(0.12), rng.randf_range(0.035, 0.075), lerpf(0.4, 1.2, left), rng.randf_range(0.7, 1.7), t - dt * rng.randf(), "entry_froth", 0.28, 2.0, rng.randf_range(0.3, 0.75), 0.16)
			if rng.randf() < 0.6: emit(born + _ball(0.05), v * 0.35 + _ball(0.15), _log_uniform(2.5, 8.0), t - dt * rng.randf(), NAN, -1, "entry", MAX_LIFE, 0.0)

func _girl_sources(dt: float, t: float) -> void:
	_goes_in(dt, t)
	var pose: Dictionary = girl.pose
	var head: Transform3D = pose.headMat
	if not _have_head: _prev_head = head; _have_head = true
	var bo: Dictionary = girl.brig.brain_out
	var s = girl.body.motor.swimmer
	var vel: Vector3 = s.vel
	var wy := _water_y(head.origin)
	var head_under := head.origin.y < wy - 0.03
	# exhale: begun under water (the breath clock's hook), then the air follows the breath's own fall
	var n_ex: int = girl.brig.underwater_exhales
	if _seen_exhales >= 0 and n_ex > _seen_exhales:
		var amp := float(bo.get("breathAmp", 1.0)); var ex := float(bo.get("exertion", 0.0))
		# a calm breath is about four gulps of air, the first one the moment her chest gives way; a hard one more and bigger
		# (28 Dec 2026, the girl's thread, with her new breath) as much air leaves as her chest gives back: twice as much a breath after hard work, and that three times as often, in fewer gulps than before (one upon the other
		# they turned to white smoke), each bigger; a sigh begins with one great one
		var many := 3.2 * amp + EXH_WORK * ex; var full := clampf(1.0 + (amp - 1.0) * 2.4, 0.6, 2.3); var sighs: bool = bo.get("breathSigh", false) and ex < 0.5
		_exh = {"on": true, "sig": float(bo.get("breathSignal", 1.0)), "n": 1.0, "total": many * (1.8 if exhale_style == "lush" else 1.0), "ex": ex, "next": 0.9, "big": full * 3.2 / many, "first": SIGH_AIR if sighs else 1.0}
	_seen_exhales = n_ex
	if _exh.on:
		var ph := float(bo.get("breathPhase", 0.0)); var sig := float(bo.get("breathSignal", 0.0))
		if ph < 0.4 or not head_under:
			_exh.on = false
		else:
			_exh.n += maxf(_exh.sig - sig, 0.0) * _exh.total
			_exh.sig = sig
			while _exh.n >= _exh.next:
				_exh.n -= _exh.next
				_exhale(_prev_head, head, vel, t - dt, t, rng.randf(), _exh.next * _exh.big * _exh.first); _exh.first = 1.0
				_exh.next = _log_uniform(0.35, 1.3) * (1.0 + 0.5 * _exh.ex)      # never two alike
	var eye_under: bool = s.pos.y < wy - 0.1
	var pack = girl.mq.skin_body.pack if s.jets and girl.mq != null and girl.mq.skin_body != null and "pack" in girl.mq.skin_body else null
	var rests: bool = pack != null and s.jet_n <= 0.0 and s.sprint_burst_cd <= _last_cd + 0.01      # the fans stand still: nothing leaves them
	var nz: Array = pack.nozzles() if pack != null and not rests else []
	if rests: pass
	elif not nz.is_empty():
		if eye_under: _jets(s, nz, vel, dt, t, wy)
	# the kick burst and the sprint trail, at her feet
	elif eye_under and pose.has("legL"):
		var feet: Vector3 = (pose.legL.ik.eff + pose.legR.ik.eff) * 0.5
		var depth_k := lerpf(1.0, 0.35, smoothstep(0.3, 1.5, wy - feet.y))
		var fwd := vel.normalized() if vel.length() > 0.3 else -head.basis.z
		if s.sprint_burst_cd > _last_cd + 0.01:
			var n := int(round(10.0 * depth_k))
			emit_burst(feet - fwd * 0.25, 0.35, n, -fwd * 1.2 + Vector3(0, 0.2, 0), 0.25, 1.0, 4.5, t - dt, t, "sprint_burst")
			for k in int(5.0 * depth_k): froth(feet - fwd * 0.15 + _ball(0.08), -fwd * rng.randf_range(0.5, 1.3), rng.randf_range(0.06, 0.11), 0.7 * depth_k, rng.randf_range(0.5, 1.0), t, "sprint_froth")
		if s.sprinting:
			_trail += dt * 7.0 * depth_k
			while _trail >= 1.0:
				_trail -= 1.0
				var f := rng.randf()
				emit(feet - fwd * 0.2 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.12, -vel * 0.15 + Vector3(0, 0.1, 0),
					_log_uniform(0.8, 3.5), t - dt * (1.0 - f), NAN, -1, "sprint_trail")
	_last_cd = s.sprint_burst_cd
	_prev_head = head

## the air behind anything that drives itself, the girl's jets, Atlas, a ship: clear bubbles of all sizes, most of them small, a few large ones that catch the light. k: how much larger than the girl's
## (Gary, 28 Dec: "another layer of bigger brighter bubbles so it doesn't look too much like white smoke")
func trail_mm(k := 1.0) -> float: var q := rng.randf(); return k * (_log_uniform(2.6, 5.0) if q < 0.30 else _log_uniform(5.0, 9.0) if q < 0.74 else _log_uniform(9.0, 16.0))
func trail_life(mm: float, k := 1.0) -> float: return rng.randf_range(9.0, 15.0) if mm > 8.0 * k else rng.randf_range(4.5, 9.0) if mm > 4.2 * k else rng.randf_range(2.0, 4.0)      # (the smallest are out of sight by then)
const SHINE := 1.0      # how much more silver a jet's bubbles are than those of a breath: they tumble, and a tumbling skin throws the daylight about from every side

## how a bit of air strays sideways as it leaves a jet: her legs are in the way on the inner side, what would go there slides off outward
func _shed(q: int, apart: Vector3, wide: float) -> Vector3:
	var o := _ball(wide); var away := apart if q == 1 else -apart; return o - away * minf(o.dot(away), 0.0) * 1.7

## her backpack's two jets (m02 jets): a puff as they light, then two fine threads of air the fans whip into the water, thicker the
## nearer the surface. They are the one thing seen of the push itself; the water it moves is clear
func _jets(s, nz: Array, vel: Vector3, dt: float, t: float, wy: float) -> void:
	var a0: Vector3 = nz[0][0]; var near_top := lerpf(1.0, 0.45, smoothstep(0.5, 3.0, wy - a0.y)); var push: float = s.jet_n
	if s.sprint_burst_cd > _last_cd + 0.01:      # the fans spin up: the air that sat in the ducts comes out at once, in one cough each
		for q in 2:
			var out: Vector3 = (nz[q][1] as Vector3) * 2.6 + vel * 0.25
			for k in 5: froth(nz[q][0] + nz[q][1] * 0.03, out * rng.randf_range(0.5, 1.1) + _ball(0.12), rng.randf_range(0.04, 0.075), 1.2, rng.randf_range(0.20, 0.36), t - dt * rng.randf(), "jet_froth", 0.22)
			for k in 14: var mm := trail_mm(); emit(nz[q][0] + nz[q][1] * 0.04 + _ball(0.012), out * rng.randf_range(0.4, 1.0) + _ball(0.30), mm, t - dt * rng.randf(), wy, 0, "sprint_burst", trail_life(mm), 0.25, SHINE)
	# a real stream is never even: it comes in surges, each jet in its own time
	var surge := 1.0 + 0.42 * sin(t * 23.0) + 0.38 * sin(t * 9.7 + 1.3); _puff += dt * JET_FIZZ * push * surge
	var apart: Vector3 = ((nz[1][0] as Vector3) - nz[0][0]).normalized(); var rush := 1.0 + 2.0 * push; var body := 0.7 + 0.3 * near_top; var drag := vel * 0.22
	while _puff >= 1.0:      # right behind the fan the air is still a fizz; a hand's breadth on it has run together into bubbles
		_puff -= 1.0; _side = 1 - _side; var g := rng.randf(); var way: Vector3 = nz[_side][1]
		froth(nz[_side][0] - vel * dt * g + way * 0.005, vel * 0.55 + way * rush * rng.randf_range(0.5, 0.9) + _shed(_side, apart, 0.18), rng.randf_range(0.018, 0.045), rng.randf_range(0.9, 1.7) * body, rng.randf_range(0.10, 0.22), t - dt * g, "jet_froth", 0.20, 2.0, rng.randf_range(0.80, 1.0), 0.16)
	# the finest air does not run together and hardly rises: it stays where the water stands, a thin mist in the shape of the two streams, wide and faint within a second and a half (Gary, 28 Dec, on the trail without it: "completely lost its mist trail. Find balance")
	_mist += dt * JET_MIST * push * lerpf(1.0, surge, 0.4)      # (an even breath: in full surges it stood in balls)
	while _mist >= 1.0:
		_mist -= 1.0; _side = 1 - _side; var e := rng.randf(); var on: Vector3 = nz[_side][1]
		froth(nz[_side][0] - vel * dt * e + on * 0.03, drag + on * rush * rng.randf_range(0.45, 1.0) + _shed(_side, apart, 0.22), rng.randf_range(0.035, 0.085), rng.randf_range(0.65, 1.15) * body, rng.randf_range(0.8, 2.0), t - dt * e, "jet_mist", 0.28, 2.0, rng.randf_range(0.25, 0.60), 0.05)
	_trail += dt * JET_AIR * push * surge * near_top
	var cp := find_cap(a0) if _trail >= 1.0 else {}
	while _trail >= 1.0:      # the air itself: clear bubbles of all sizes. The jet carries the small ones far, the big ones slip out of it at once and climb: behind her they part by size, a curtain that leans
		_trail -= 1.0; _side = 1 - _side; var f := rng.randf(); var to: Vector3 = nz[_side][1]
		var turn := TAU * (t - dt * f) * 2.3 + PI * _side; var side := to.cross(Vector3.UP if absf(to.y) < 0.9 else Vector3.RIGHT).normalized()
		var off := side * cos(turn) + side.cross(to) * sin(turn)      # they leave the fan's rim, so each thread is a loose screw
		var mm := trail_mm()
		emit(nz[_side][0] - vel * dt * f + off * 0.022 + to * 0.02, vel * 0.25 + to * (1.0 + 2.2 * push) * rng.randf_range(0.45, 1.0) + off * 0.22 + _shed(_side, apart, 0.20), mm, t - dt * f, cp.y, cp.kind, "sprint_trail", trail_life(mm), rng.randf_range(0.10, 0.30), SHINE)      # (so much air together lifts the water between, and that lifts them)
		
	_stir(nz, vel, push, dt, t)

## sand that a jet lifts where it blows near the bottom: the bottom's own grains in the water, so of its own colour, gone again in a few seconds
## reach: m a jet is still felt; a wider jet lifts more, in bigger clouds
func _stir(nz: Array, vel: Vector3, push: float, dt: float, t: float, reach := 1.1) -> void:
	if services == null or services.world == null: return
	var big := sqrt(reach / 1.1); _dust += dt * 16.0 * push * big      # (one count for all who stir: each fills it by its own share)
	while _dust >= 1.0:
		_dust -= 1.0; _side = 1 - _side; var from: Vector3 = nz[_side][0]; var to: Vector3 = nz[_side][1]
		var h: Dictionary = services.world.ray(from + to * 0.05, from + (to + Vector3(0, -0.55, 0)).normalized() * reach)
		if h.is_empty() or (h.get("normal", Vector3.UP) as Vector3).y < 0.7: continue
		var near := 1.0 - from.distance_to(h.position) / reach; if near <= 0.05: continue
		var along := Vector3(to.x, 0, to.z).normalized()
		froth((h.position as Vector3) + Vector3(0, 0.03, 0) + _ball(0.03), along * rng.randf_range(0.2, 0.7) * big + Vector3(0, rng.randf_range(0.08, 0.25) * big, 0) + vel * 0.08, rng.randf_range(0.05, 0.10) * big, 0.75 * sqrt(near) * big, rng.randf_range(1.2, 2.6), t, "stir", 0.5, 3.0)

## one gulp of her breath at fraction f through the tick (her head's place between the two), out of a petal of one ear's grille
func _exhale(h0: Transform3D, h1: Transform3D, vel: Vector3, ta: float, tb: float, f: float, air: float) -> void:
	var h := h0.interpolate_with(h1, f); _side = 1 - _side
	var out := h.basis.x.normalized() * (1.0 if _side == 1 else -1.0); var a := TAU * (rng.randi() % 5) / 5.0
	var p := h * (Vector3(VENT.x if _side == 1 else -VENT.x, VENT.y, VENT.z) + Vector3(0, cos(a), sin(a)) * PETAL)
	if old_nose: p = h * Vector3(0, -0.018, -0.088)
	_head = h
	gulp(p, out * rng.randf_range(0.60, 0.85) + h.basis.z.normalized() * 0.08 + vel * 0.35, air, lerpf(ta, tb, f))

func _on_splash(p: Vector3, impact: float, into: bool) -> void:
	_splashes.append([p, impact, into])

## whatever else goes in fast (a ship's nose, a leaping animal) drags air down where it broke the water (SeaTouch.went_in); hers comes with her own splash and parts
func drag_in(id: String, at: Vector3, v: Vector3, r: float, share: float) -> void:
	if id == "girl": return
	var t: float = services.clock.t; var way := v * 0.4; var wide := Vector3(r, 0.15 * r, r) * 0.8
	for k in int(share * (3.0 + 9.0 * r) + rng.randf()): froth(at + Vector3(0, -0.08, 0) + _ball(1.0) * wide, way * rng.randf_range(0.1, 1.0) + _ball(0.25), rng.randf_range(0.05, 0.10) * (1.0 + 1.5 * r), rng.randf_range(0.6, 1.4), rng.randf_range(0.8, 2.2), t + rng.randf() * 0.05, "plunge_froth", 0.42, 2.0, rng.randf_range(0.5, 0.9), rng.randf_range(0.10, 0.22))
	for k in int(share * (4.0 + 16.0 * r) + rng.randf()): emit(at + Vector3(0, -0.1, 0) + _ball(1.0) * wide, way * rng.randf_range(0.2, 1.0) + _ball(0.3), _log_uniform(4.0, 12.0), t + rng.randf() * 0.1, NAN, -1, "plunge", MAX_LIFE, -0.2)

func _splash_burst(p: Vector3, impact: float, into: bool, t: float) -> void:
	if into and SeaTouch.now != null: p = SeaTouch.now.hollow("girl", p)      # under the very place where the water was broken
	var wy := _water_y(p)
	if into:      # the plunge drags a cloud of air down with her, which then rises
		# 0.2.0: she goes down in a white cloud. Its froth is dragged deepest in the middle, stops, and lifts away in a second or two; out of it come the bubbles
		var hard := clampf(impact / 2.5, 0.35, 1.3)
		var n := int(clampf(25.0 + 10.0 * impact, 25.0, 70.0))
		var c := Vector3(p.x, wy - 0.3, p.z)
		emit_burst(c, 0.45, n, Vector3(0, -0.35 * impact, 0), 0.35, 1.2, 9.0, t, t + 0.25, "plunge")
		var cp := find_cap(c)
		for k in int(26.0 * hard): emit(Vector3(p.x, wy - 0.12, p.z) + _ball(0.10) * Vector3(1, 0.4, 1), Vector3(rng.randfn() * 0.25, -rng.randf_range(0.3, 1.7) * hard, rng.randfn() * 0.25), _log_uniform(4.0, 10.0), t + rng.randf() * 0.25, cp.y, cp.kind, "plunge", MAX_LIFE, -0.25)      # the air that comes out of the froth in pieces
		# the froth goes down in a few torn fingers of uneven length, wide under the surface and thin at their tips (a dive on film is a ragged plume, never a ball)
		var tips: Array = []
		for k in rng.randi_range(4, 6): var a := TAU * rng.randf(); tips.append(Vector3(cos(a) * rng.randf_range(0.05, 0.55), -rng.randf_range(0.7, 2.6), sin(a) * rng.randf_range(0.05, 0.55)) * hard)
		for k in int(52.0 * hard) + 12:
			var tip: Vector3 = tips[rng.randi() % tips.size()]; var far := rng.randf(); far *= far; var late := rng.randf()
			froth(Vector3(p.x, wy - 0.07, p.z) + _ball(0.12 + 0.12 * hard) * Vector3(1, 0.3, 1) * (1.0 - 0.5 * far), tip * lerpf(0.12, 1.0, far) + _ball(0.22) * Vector3(1, 0.6, 1), rng.randf_range(0.06, 0.13) * (1.0 - 0.45 * far), rng.randf_range(0.7, 1.6), rng.randf_range(0.7, 2.2), t + late * 0.22, "plunge_froth", 0.42, 2.0, rng.randf_range(0.55, 0.95), rng.randf_range(0.10, 0.22))
		for k in int(5.0 * hard) + 2: froth(Vector3(p.x, wy - 0.05, p.z) + _ball(0.13) * Vector3(1, 0, 1), Vector3(0, -0.12, 0), rng.randf_range(0.10, 0.16), rng.randf_range(0.5, 0.8), rng.randf_range(1.0, 1.8), t + rng.randf() * 0.15, "plunge_froth")
	else:         # surfacing: the water runs off her and takes a little air down
		for k in 4: froth(Vector3(p.x, wy - 0.06, p.z) + _ball(0.12) * Vector3(1, 0, 1), Vector3(0, -0.25, 0), rng.randf_range(0.07, 0.12), rng.randf_range(0.4, 0.7), rng.randf_range(0.6, 1.2), t + rng.randf() * 0.2, "surfacing_froth")
		emit_burst(Vector3(p.x, wy - 0.35, p.z), 0.5, 12, Vector3(0, 0.25, 0), 0.15, 0.6, 3.0, t - 0.1, t, "surfacing")

## blockout stand-ins: a dolphin's blowhole stream (real when they whistle, ~1-2 s), a humpback's rare bubble blast
func _rider_source(r: Dictionary, dt: float, t: float) -> void:
	var rd: Node3D = r.node
	if not is_instance_valid(rd): return
	var L: float = rd.LENGTH
	var blow: Vector3 = rd.global_transform * Vector3(0.0, 0.09 * L, -0.34 * L)
	if blow.y > _water_y(blow) - 0.1: return
	var vel: Vector3 = rd.velocity
	if t >= r.next and r.until < 0.0:
		if r.species == "dolphin":
			r.until = t + rng.randf_range(0.8, 1.8)
		else:
			emit_burst(blow, 0.4, 40, vel * 0.4 + Vector3(0, 0.6, 0), 0.4, 2.0, 12.0, t - dt, t + 0.3, "humpback_blast")
			for k in 8: froth(blow + _ball(0.25), vel * 0.4 + Vector3(0, 0.7, 0) + _ball(0.3), rng.randf_range(0.18, 0.35), rng.randf_range(0.6, 0.95), rng.randf_range(1.2, 2.4), t + rng.randf() * 0.25, "humpback_froth")
			r.next = t + rng.randf_range(25.0, 40.0)
	if r.until >= 0.0:
		var n := int(dt * 28.0 + rng.randf())
		for k in n:
			emit(blow + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.01, vel * 0.5 + Vector3(0, 0.5, 0),
				_log_uniform(0.8, 4.0), t - dt * rng.randf(), NAN, -1, "dolphin_stream")
		if t > r.until:
			r.until = -1.0
			r.next = t + rng.randf_range(7.0, 14.0)

## speed worst case: a steady plume of mixed sizes 1.5 m in front of the eye (fills the ring at ~50 bubbles/s)
func _stress(dt: float, t: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position - cam.global_transform.basis.z * 1.5 + Vector3(0, -0.6, 0)
	_stress_acc += dt * stress_rate
	while _stress_acc >= 1.0:
		_stress_acc -= 1.0
		emit(c + Vector3(rng.randfn(), 0.0, rng.randfn()) * 0.15, Vector3(0, 0.1, 0), _exhale_size(0.5), t - dt * rng.randf(), NAN, -1, "stress")
