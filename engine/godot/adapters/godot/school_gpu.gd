## The thinking of a big school on the graphics chip 0.1.0 (2 Jan 2027): core/m31_school/school_step.glsl with its buffers, for thousands of fish where school_sim.gd on the processor does a few hundred.
## The same records (school_species.gd), the same rules; the processor only says what the whole school shares (the clock, her, the kind's journey). adapters/godot/school_crowd.gd draws it.
## Use: setup(params, n, seed, body_m, origin), then start(rd) on the thread that draws, step() for each 1/30 s. All but setup() runs there.
extends RefCounted

const Sim := preload("res://core/m31_school/school_sim.gd")
const Rng := preload("res://core/m31_school/school_rng.gd")
const Senses := preload("res://core/m31_school/fish_senses.gd")
const Journey := preload("res://core/m31_school/journey.gd")
const FILE := "res://core/m31_school/school_step.glsl"
const FISH := 112; const NOW := 352; const ACTOR := 80; const ACTORS := 8; const CLOSE := 12
const PLACES := 64             # DEFAULT: so many clocks the school's journey has; fish i goes by clock i mod this
const KINDS := {"player": 0, "predator": 1, "observer": 2, "ride": 3, "clear": 4}
# which buffers each pass names: 0 now, 1 state before, 2 after, 3 grid, 4 sorted, 5 on its way, 6 close, 7 sums, 8 actors, 9 journey, 10 test numbers
const NEEDS := {"COUNT": [0, 1, 3], "SUM": [0, 3], "SUM2": [0, 3, 5], "SUM3": [0, 3, 5], "SORT": [0, 1, 3, 4], "THINK": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], "PUSH": [0, 2, 5, 6, 8], "DONE": [0, 2, 7]}

var p := {}; var N := 0; var bl := 0.2; var origin := Vector3.ZERO; var dt := 1.0 / 30.0; var seed := 1; var t := 0.0; var steps := 0
var light := 1.0; var water_c := 0.2; var flow := Vector3.ZERO; var actors: Array = []; var senses := true
var floor_y := -INF; var surf_y := INF      # m, the same everywhere (INF = none)
var go = null; var burst_hops := 1
var first: PackedByteArray; var cells := 256; var side := 0      # which of the two states is the newest
var rd: RenderingDevice; var buf := {}; var _pipe := {}; var _sh := {}; var _sets := {}; var bad := false
var _noise := {}; var _rng; var _br := Vector2.ZERO; var test_numbers := PackedFloat32Array()
var ms := 0.0                       # the processor's share of the last step

## n fish as school_sim.gd starts them (its own stream of numbers), or from another sim's state: from_sim()
func setup(params: Dictionary, n: int, seed_: int, body_m: float, origin_m: Vector3) -> void:
	p = params.duplicate(); N = n; seed = seed_; bl = body_m; origin = origin_m; burst_hops = int(p.get("burst_hops", 1)); _rng = Rng.new(seed_)
	while cells < 2 * N: cells *= 2
	cells = mini(cells, 65536)
	var gait: Dictionary = Journey.record(String(p.get("asset", ""))); go = Journey.new(gait.goes, mini(PLACES, N), seed_) if gait.has("goes") else null
	var f := PackedFloat32Array(); f.resize(N * FISH / 4); var sp: float = p.spread / 2.5 * pow(maxf(N / 160.0, 1.0), 1.0 / 3.0)      # (a bigger school starts as wide as its fish need)
	for i in N:
		var x: Vector3 = p.home + Vector3(_rng.normal(), _rng.normal() * 0.4, _rng.normal()) * sp; var e: Vector3 = (Vector3(1.0, 0.0, 0.2) + Vector3(_rng.normal(), _rng.normal() * 0.1, _rng.normal()) * p.get("init_spread", 0.5)).normalized()
		var L := clampf(1.0 + 0.05 * _rng.normal(), 0.85, 1.15); var v: float = p.v0 * clampf(1.0 + p.vspread * _rng.normal(), 0.7, 1.3)
		_put(f, i, x, e, v, L, v, _rng.uniform() * TAU, Vector3.ZERO, 0.0, -99.0, -99.0, 1.0, 1e6, 1.0, 1.0, x, 0.0)
	first = f.to_byte_array()

static func _put(f: PackedFloat32Array, i: int, x: Vector3, e: Vector3, v: float, L: float, v0i: float, ph: float, cd: Vector3, s: float, on: float, al: float, calm: float, hop: float, nerve: float, keen: float, was: Vector3, yaw: float) -> void:
	var q := [x.x, x.y, x.z, v, e.x, e.y, e.z, ph, cd.x, cd.y, cd.z, s, on, al, calm, hop, L, v0i, nerve, keen, 0.0, 0.0, 0.0, 0.0, was.x, was.y, was.z, yaw]
	for k in 28: f[i * 28 + k] = q[k]

## (tests) the state of a school on the processor, as this one keeps it
static func state_of(s, aware := []) -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(s.N * 28)
	for i in s.N:
		_put(f, i, s.x[i], s.e[i], s.v[i], s.L[i], s.v0i[i], s.phase[i], s.cdir[i], s.s[i], s.t_on[i], s.t_alert[i], s.calm[i], s.hop[i], s.nerve[i], s.keen[i], s.x_prev[i], s.yaw_rate[i])
		for a in mini(aware.size(), 4): f[i * 28 + 20 + a] = aware[a][i]
	return f.to_byte_array()

func start(device: RenderingDevice) -> void:
	rd = device; var code := FileAccess.get_file_as_string(FILE)
	for s: String in NEEDS:
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = code.replace("#version 450\n", "#version 450\n#define STEP_%s\n" % s)
		for m in _blocks(code, NEEDS[s]): src.source_compute = src.source_compute.replace(m, "")
		var spv := rd.shader_compile_spirv_from_source(src)
		if spv.compile_error_compute != "": push_error("school_step.glsl %s: %s" % [s, spv.compile_error_compute]); bad = true; return
		_sh[s] = rd.shader_create_from_spirv(spv, "school " + s); _pipe[s] = rd.compute_pipeline_create(_sh[s])
	var nf: int = maxi(N * (int(p.n_far) + int(p.k) + 3), 1) if not test_numbers.is_empty() else 1; var z := PackedByteArray(); z.resize(64); z.encode_u32(56, 1000000)
	buf = {0: rd.uniform_buffer_create(NOW), 1: rd.storage_buffer_create(N * FISH, first), 2: rd.storage_buffer_create(N * FISH, first), 3: rd.storage_buffer_create(8 * (cells + 1)), 4: rd.storage_buffer_create(32 * N), 5: rd.storage_buffer_create(32 * maxi(N, 256)),
		6: rd.storage_buffer_create(4 * N * (CLOSE + 1)), 7: rd.storage_buffer_create(64, z), 8: rd.storage_buffer_create(ACTORS * ACTOR), 9: rd.storage_buffer_create(16 * maxi(N if nf > 1 else PLACES, 1)), 10: rd.storage_buffer_create(4 * nf)}
	for s: String in NEEDS: for k in 2: _sets[s + str(k)] = _bind(s, k)

## the declarations of a pass's file that it does not use are left out: a set must hold exactly what its program names
static func _blocks(code: String, need: Array) -> Array:
	var out := []
	for l in code.split("\n"): if l.begins_with("layout(set = 0, binding = ") and l.contains(" buffer "): if not int(l.get_slice("binding = ", 1).get_slice(",", 0)) in need: out.append(l + "\n")
	return out

func _bind(s: String, k: int) -> RID:
	var us := []
	for b: int in NEEDS[s]:
		var w := RDUniform.new(); w.binding = b; w.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER if b == 0 else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		w.add_id(buf[(1 if k == 0 else 2) if b == 1 else (2 if k == 0 else 1) if b == 2 else b]); us.append(w)
	return rd.uniform_set_create(us, _sh[s], 0)

func newest() -> RID: return buf[1 if side == 0 else 2]
func before() -> RID: return buf[2 if side == 0 else 1]

func load_state(b: PackedByteArray) -> void: rd.buffer_update(newest(), 0, b.size(), b)

## What the whole school shares in this step: on the processor, a few numbers.
func _now() -> PackedByteArray:
	var d0: float = p.d0
	if p.breathe > 0.0: var w0: float = TAU / p.breathe_T; var ydd: float = -w0 / 2.0 * _br.y - w0 * w0 * _br.x + w0 * sqrt(w0) * _rng.normal() / sqrt(dt); _br.y += ydd * dt; _br.x += _br.y * dt; d0 *= clampf(1.0 + p.breathe * _br.x, 0.5, 1.5)
	var lead := path.size() >= 4; var flags := (1 if senses else 0) | (2 if lead else 0) | (4 if p.get("band_fit", true) else 0) | (8 if floor_y > -INF else 0) | (16 if surf_y < INF else 0); var home: Vector3 = p.home; var tgt := Vector3.ZERO
	if lead: home = at_path(path_v * t + path_phase); tgt = at_path(path_v * t + path_phase + float(p.get("lead_ahead", 6.0)))
	var own0 := float(p.get("v0_own", p.v0)); var noise: float = p.noise * (1.0 + 1.5 * (1.0 - light)) * sqrt(dt) * (1.0 if go == null or lead else go.noise); var pace: float = 1.0 / own0 * (own0 / go.mean_v if go != null and lead else 1.0)
	var u := PackedInt32Array([N, cells - 1, int(p.k), int(p.n_far), steps, mini(actors.size(), ACTORS), seed, 0 if test_numbers.is_empty() else 1, int(p.get("lead_n", 0)) if lead else 0, 0 if go == null else go.v.size(), burst_hops + 1, flags])
	var f := PackedFloat32Array([t, dt, light, bl, cos(p.fov * 0.5), d0, p.search_R, p.grid_cell, p.g_att, p.la, p.g_ali, p.lal, p.eps, p.k_speed, p.alert_T, p.alert_ali, p.g_far, p.alert_far, p.d0_scared_k, p.overlap, p.startle_k, p.k_turn, p.tau_v, p.flee_tau,
		p.wmax, p.burst_v, deg_to_rad(p.burst_turn_deg), p.vmin * p.v0, p.v0, p.calm_T, noise, deg_to_rad(p.pitch_max_deg), p.depth_lo, p.depth_hi, p.surface_clear, p.R_home, home.x, home.y, home.z, (floor_y - origin.y) / bl if floor_y > -INF else 0.0, flow.x, flow.y, flow.z, (surf_y - origin.y) / bl if surf_y < INF else 0.0,
		p.pred_R, p.fid, p.calm_push, p.keep_out, p.rush_speed, p.rush_ttc, p.touch_R, p.flee_v, p.curious, p.calm_diver_v_m, p.curious_r0_m, p.curious_r1_m, p.curious_ring_m, origin.y, go.together if go != null else 0.0, pace,
		go.up if go != null else 1.0, go.down if go != null else 1.0, go.rate if go != null else 0.0, go.keeps if go != null else 0.0, tgt.x, tgt.y, tgt.z, float(p.get("lead_ahead", 6.0)), float(p.get("g_lead", 1.0)), 0.25 if lead else 1.0, 0.0, 0.0])
	var b := u.to_byte_array(); b.append_array(f.to_byte_array()); b.resize(NOW); return b

func _who() -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(ACTORS * 20)
	for a in mini(actors.size(), ACTORS):
		var d: Dictionary = actors[a]; var id := String(d.get("id", "a%d" % a)); var pre := Senses.prepare(d, {"c": water_c, "light": light, "fov": p.fov}, flow * bl, p.get("hear_db", 95.0)); var on := 1.0 if pre[2] - float(_noise.get(id, pre[2])) >= 15.0 else 0.0; _noise[id] = pre[2]
		var at: Vector3 = (d.pos - origin) / bl; var v: Vector3 = d.vel / bl; var ax: Vector3 = d.get("axis", Vector3.RIGHT); var kind: int = KINDS[d.get("kind", "player")]
		var q := [at.x, at.y, at.z, d.get("radius", 0.0) / bl, v.x, v.y, v.z, kind, ax.x, ax.y, ax.z, d.get("half_len", 0.0) / bl, pre[0], pre[1], pre[2], pre[3], pre[4], on, d.get("ring_m", 4.8) if kind == 2 else d.get("part_m", 3.8), clampf(d.get("strength", 1.0), 0.0, 1.0)]
		for k in 20: f[a * 20 + k] = q[k]
	return f.to_byte_array()

# a closed way the leaders swim (school_sim.gd D10), BL from the origin
var path := PackedVector3Array(); var _way := PackedFloat64Array(); var path_v := 0.0; var path_phase := 0.0
func set_path(pts: Array, v: float, phase := 0.0) -> void:
	path = PackedVector3Array(); _way = PackedFloat64Array(); path_v = v; path_phase = phase; var all := 0.0
	for q in pts.size() + 1: var x: Vector3 = pts[q % pts.size()]; all += x.distance_to(path[q - 1]) if q > 0 else 0.0; path.append(x); _way.append(all)
func at_path(s: float) -> Vector3:
	var u := fposmod(s, _way[-1]); var k := clampi(_way.bsearch(u), 1, _way.size() - 1); return path[k - 1].lerp(path[k], (u - _way[k - 1]) / maxf(_way[k] - _way[k - 1], 1e-9))

## the journey's clocks go on by one step (the turns a fish does not swim out, because its school or home pulls the other way, are its own affair: in the program)
func _clocks() -> PackedByteArray:
	var f := PackedFloat32Array(); var n: int = go.v.size(); f.resize(4 * n)
	for i in n: go.step(i, dt, 0.0, INF); var a = go.acts[go.act[i]]; f[4 * i] = go.v[i]; f[4 * i + 1] = a.up; f[4 * i + 2] = go.yaw[i]; f[4 * i + 3] = go.lift[i]
	return f.to_byte_array()

func step() -> void:
	if bad: return
	var t0 := Time.get_ticks_usec(); var now := _now(); var who := _who(); rd.buffer_update(buf[0], 0, now.size(), now); rd.buffer_update(buf[8], 0, who.size(), who)
	if go != null: var c := _clocks(); rd.buffer_update(buf[9], 0, c.size(), c)
	if not test_numbers.is_empty(): var g := test_numbers.to_byte_array(); rd.buffer_update(buf[10], 0, g.size(), g)
	var l := rd.compute_list_begin(); var k := str(side); var each := ceili(N / 64.0); var blocks := cells / 256
	_do(l, "COUNT", k, ceili(2.0 * (cells + 1) / 64.0), 1); _do(l, "COUNT", k, each, 0); _do(l, "SUM", k, blocks); _do(l, "SUM2", k, 1)
	if blocks > 1: _do(l, "SUM3", k, blocks)
	_do(l, "SORT", k, each); _do(l, "THINK", k, each); _do(l, "PUSH", k, each, 0); _do(l, "PUSH", k, each, 1); _do(l, "DONE", k, 1, 1); _do(l, "DONE", k, each, 0)
	rd.compute_list_end(); side = 1 - side; t += dt; steps += 1; ms = (Time.get_ticks_usec() - t0) / 1000.0

func _do(l: int, s: String, k: String, groups: int, turn := 0) -> void:
	rd.compute_list_bind_compute_pipeline(l, _pipe[s]); rd.compute_list_bind_uniform_set(l, _sets[s + k], 0); var c := PackedInt32Array([turn, 0, 0, 0]).to_byte_array(); rd.compute_list_set_push_constant(l, c, 16)
	rd.compute_list_dispatch(l, groups, 1, 1); rd.compute_list_add_barrier(l)

## The school's numbers from what DONE wrote: {P, speed, burst, startled, lost, lo, hi (m)}
func numbers(b: PackedByteArray) -> Dictionary:
	var h := Vector3(b.decode_s32(0), b.decode_s32(4), b.decode_s32(8)) / 1024.0; var q := func(k: int) -> float: return (b.decode_u32(4 * k) - 1073741824) / 64.0
	return {"P": h.length() / N, "speed": b.decode_u32(36) / 256.0 / N, "burst": b.decode_u32(40), "startled": b.decode_u32(44), "lost": b.decode_u32(48), "lo": origin + Vector3(q.call(3), q.call(4), q.call(5)) * bl, "hi": origin + Vector3(q.call(6), q.call(7), q.call(8)) * bl}

func free_all() -> void:
	if rd == null: return
	for s in _sets.values(): if rd.uniform_set_is_valid(s): rd.free_rid(s)
	for d in [_pipe, _sh, buf]: for r in d.values(): rd.free_rid(r)
	_sets.clear(); _pipe.clear(); _sh.clear(); buf.clear()
