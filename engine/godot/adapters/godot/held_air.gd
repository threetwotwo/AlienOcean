## The air that goes down with her 0.2.0 (bubble thread, 28 Dec 2026). Whatever of her has been out of the water comes back with air in it: silver beads sit in her hair and on her suit for a moment, then they
## pop, one after the other, in a run that starts at her hips, hurries up her back and through her hair, holds its breath, and ends with one big one on her crown.
## Gary, 28 Dec: "Dive bubbles can stick to her, but for not too long and should pop in a satisfying way/sequence". (0.1.0 let them go one by one for half a minute, as real clothes do: Barwood et al., "Float First".)
## The run: STICK s of quiet once she is well under, then BEATS beats, each a patch of beads at one height, the time between them shrinking from SLOW to QUICK, then REST and the last.
## Three ways to go (Gary, 28 Dec: "Pop or disappear or rise up"): the small ones just vanish, some let go whole and rise, the rest pop; the last one always pops.
## A pop: the bead swells, bursts, and throws five droplets of air out along the cloth (look/bubble.gdshader, kind 1.4, COLOR.a = how far the pop has got); what is left rises as an ordinary small bubble.
## How: places on her suit and along her locks, chosen once. A place out of the water fills; under water it shows its bead. While her head is at the surface nothing pops. With no air left nothing is worked out.
## Checks: tests/test_held_air.gd. Bubbles ticks it once a tick. AO_HELD_AIR=0: off (to look at before and after).
class_name HeldAir
extends MultiMeshInstance3D
static var ON := OS.get_environment("AO_HELD_AIR") != "0"
const ON_SUIT := 130         # places on her suit ...
const IN_HAIR := 20         # ... and in her hair
const OUT := 0.013           # m from the middle of a lock to its outside, away from her head
const LOCKS := 0.60         # share of her locks that hold air
const DRY_S := 0.2          # s out of the water until a place has all its air again
const STICK := 0.5           # s they all sit still once she is well under
const BEATS := 12; const ON_CLOTH := 4; const SLOW := 0.13; const QUICK := 0.055      # s between two beats, the first and the last
const REST := 0.30           # s of nothing before the last
const POP := 0.34            # s a pop lasts; it bursts at BURST of it, and that is its beat
const BURST := 0.3
const SMALL := 9.0           # mm: smaller ones vanish
const RISERS := 0.35         # share of the others that let go whole and rise
enum { POPS, VANISHES, RISES }

var bub: Bubbles
var her = null                                   # girl_model.gd
var n := 0
var on := []                                     # suit: its joints
var knot := []; var loose := PackedFloat32Array()                                                   # the four knots of the cloth round it and their shares, how far it follows them
var lock := PackedInt32Array(); var tip := PackedFloat32Array(); var along := PackedFloat32Array(); var off := PackedVector3Array()  # hair: joint of a lock, how far to the next, how far beside it
var size := PackedFloat32Array(); var seed_ := PackedFloat32Array()
var air := PackedFloat32Array(); var till := PackedFloat32Array()                                   # how full, and when it lets go (s; INF: out of the water)
var face := PackedVector3Array()                                    # which way the cloth faces there now
var now_at := PackedVector3Array(); var was_at := PackedVector3Array()
var high := PackedFloat32Array()                                                                     # how high on her it sits, as she was made, m: the order of the run
var way := PackedInt32Array()                                                                        # how it goes: POPS, VANISHES, RISES
var run_ := INF; var deep_ := 0.0; var beats := []                                                    # when the last of the run is over; how long she has been well under; the beats of this run (tests)
var held := 0; var shown := 0; var used_us := 0; var let_go := 0
const NEVER := 1e12           # under water, its beat not yet given
var _burst: Array = []        # [place, when it burst]: droplets still flying
var _t := 0.0; var _wet := true; var _drawn := false; var _know := false

func _init(b: Bubbles) -> void:
	bub = b; top_level = true; name = "HeldAir"; layers = 1 << 3; visible = false; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _enter_tree() -> void: RenderingServer.frame_pre_draw.connect(_draw_held)
func _exit_tree() -> void: RenderingServer.frame_pre_draw.disconnect(_draw_held)

## the places, once: spread over the near mesh of her suit by area, gathered in patches (cloth holds air in some folds and not in others)
func wear(g) -> void:
	her = g; n = 0
	if g == null or not ("gear" in g) or not g.gear.has("suit_LOD1") and not g.gear.has("girl_suit_LOD1"): return
	var m: MeshInstance3D = g.gear.get("girl_suit_LOD1", g.gear.get("suit_LOD1")); var a := m.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var u2 = a[Mesh.ARRAY_TEX_UV2]; var co = a[Mesh.ARRAY_COLOR]; var per := bo.size() / v.size(); var r := RandomNumberGenerator.new(); r.seed = 71
	var sum := PackedFloat32Array(); var s := 0.0
	for i in range(0, ix.size(), 3): s += (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length(); sum.append(s)
	var patch := FastNoiseLite.new(); patch.seed = 5; patch.frequency = 5.0
	for tries in 4000:
		if n >= ON_SUIT: break
		var f := sum.bsearch(r.randf() * s) * 3; var i := ix[mini(f, ix.size() - 3)]; var q := v[i]
		if patch.get_noise_3dv(q) < r.randf_range(-0.05, 0.30): continue
		var js := []; var sum_w := 0.0      # the joints that carry this spot, their shares, and the spot seen from each
		for k in per: if bw[i * per + k] > 0.08: sum_w += bw[i * per + k]
		for k in per:
			if bw[i * per + k] > 0.08: var inv := m.skin.get_bind_pose(bo[i * per + k]); js.append([m.skin.get_bind_bone(bo[i * per + k]), bw[i * per + k] / sum_w, inv * q, (inv.basis * nn[i]).normalized()])
		on.append(js); high.append(q.y); lock.append(-1); tip.append(0.0); along.append(0.0); off.append(Vector3.ZERO)
		loose.append(co[i].a if co != null and u2 != null and g.cloth != null and g.cloth.ok else 0.0); knot.append(_knots(u2[i], g.cloth) if loose[n] > 0.004 else [])
		size.append(exp(lerpf(log(7.0), log(16.0), pow(r.randf(), 1.5)))); n += 1
	if g.hair != null and g.hair.n > 0:
		var nj: int = g.hair.p.size() / g.hair.n
		var full_ := []; for k in g.hair.n: if r.randf() < LOCKS and (g.hair.rest[k * nj + 1] as Vector3).z > g.hair.HEAD_C.z: full_.append(k)      # air sits in some locks and leaves the others bare
		for tries in 2000:
			if full_.is_empty(): break
			if n >= ON_SUIT + IN_HAIR: break
			var j := mini(int(lerpf(1.0, nj - 1.0, sqrt(r.randf()))), nj - 2); var l: int = full_[r.randi() % full_.size()]; var who: int = l * nj + j      # most of it toward the tips
			if (g.hair.rest[who] as Vector3).z < g.hair.HEAD_C.z - 0.01: continue      # her fringe is dry behind the glass
			on.append([]); high.append((g.hair.rest[who] as Vector3).y); loose.append(0.0); knot.append([]); lock.append(who); tip.append(nj - 1.02 - j); along.append(r.randf()); off.append(Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.006)
			size.append(exp(lerpf(log(8.0), log(15.0), pow(r.randf(), 1.4)))); n += 1
	if n > ON_SUIT:      # the last of the run: a big one on the back of her crown, where she is seen from (not in her topknot: it would hide in the curl)
		var top := n - 1; var c: Vector3 = g.hair.HEAD_C + Vector3(0, 0.07, 0.09)
		for k in range(ON_SUIT, n): if (g.hair.rest[lock[k]] as Vector3).distance_to(c) < (g.hair.rest[lock[top]] as Vector3).distance_to(c): top = k
		size[top] = 24.0; high[top] = 9.0; off[top] = Vector3.ZERO
	for k in n: seed_.append(r.randf())
	air.resize(n); air.fill(0.0); till.resize(n); way.resize(n); till.fill(-INF); now_at.resize(n); face.resize(n); was_at.resize(n)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _six(); mm.instance_count = n; mm.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5)); multimesh = mm; material_override = bub.material_override

## one bead and five small ones, each a square of its own that the shader turns to the eye (look/bubble.gdshader, kind 1.4)
static func _six() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: st.set_uv(c); st.set_uv2(Vector2(k, 0)); st.add_vertex(Vector3(c.x - 0.5, 0.5 - c.y, 0.0))
	return st.commit()

func _knots(u: Vector2, c) -> Array:
	var sheet := int(u.x); var x: float = fposmod(u.x, 1.0) * c.nu; var y: float = clampf(u.y * c.nv - 0.5, 0.0, c.nv - 1.0); var r0 := int(y); var r1 := mini(r0 + 1, c.nv - 1); var c0: int = int(x) % int(c.nu); var c1: int = (c0 + 1) % int(c.nu); var row: int = sheet * c.nv
	return [(row + r0) * c.nu + c0, (row + r0) * c.nu + c1, (row + r1) * c.nu + c0, (row + r1) * c.nu + c1, x - floorf(x), y - r0]

## where every place is in the picture that is being made
func _place() -> void:
	var sk: Skeleton3D = her.skel; var home := sk.global_transform; var pose := {}; var hp: PackedVector3Array = her.hair.p if her.hair != null else PackedVector3Array(); var mid: Vector3 = her.hair._hc if her.hair != null else Vector3.ZERO
	for i in n:
		var l := lock[i]
		if l >= 0:
			var s := along[i]
			var q := hp[l + int(s)].lerp(hp[l + int(s) + 1], s - floorf(s)); face[i] = (q - mid).normalized(); now_at[i] = q + face[i] * OUT + off[i]; continue
		var w := Vector3.ZERO; var f := Vector3.ZERO
		for j: Array in on[i]:
			var b: int = j[0]
			if not pose.has(b): pose[b] = home * sk.get_bone_global_pose(b)
			var x: Transform3D = pose[b]; var share: float = j[1]; w += x * (j[2] as Vector3) * share; f += x.basis * (j[3] as Vector3) * share
		if loose[i] > 0.004:
			var k: Array = knot[i]; var o: PackedVector4Array = her.cloth.out; var e := o[k[0]].lerp(o[k[1]], k[4]).lerp(o[k[2]].lerp(o[k[3]], k[4]), k[5]); w += home.basis * Vector3(e.x, e.y, e.z) * loose[i]
		face[i] = f.normalized(); now_at[i] = w + face[i] * (size[i] * 0.0009 + 0.002 + 0.004 * loose[i])

func tick(dt: float, t: float) -> void:
	if not ON or bub.girl == null or bub.girl.mq == null: return
	var g = bub.girl.mq.skin_body
	if g != her: wear(g)
	if n == 0: return
	var u := Time.get_ticks_usec(); _t = t
	var head: Vector3 = bub.girl.pose.headMat.origin; var wy := bub._water_y(head); var indoors: bool = g.rides != null
	if held > 0 or not _burst.is_empty() or indoors or head.y > wy - 0.5 or not _wet: _step(dt, t, wy, indoors)
	else: _know = false
	used_us += Time.get_ticks_usec() - u

func _step(dt: float, t: float, wy: float, indoors: bool) -> void:
	was_at = now_at.duplicate(); _place(); var first := not _know; _know = true
	var some := 0; var out := 0; var went: Array = []; var fast: Vector3 = bub.girl.body.motor.swimmer.vel
	for i in n:
		var dry: bool = indoors or now_at[i].y > wy
		if dry: out += 1; air[i] = minf(air[i] + dt / DRY_S, 1.0); till[i] = INF; some += 1; continue
		if air[i] <= 0.0: continue
		some += 1
		if till[i] == INF:
			till[i] = NEVER
			if air[i] > 0.6: went.append(i)      # treading water the swell wets her hair again and again: only what had time to dry gives a gulp
		if t >= till[i]:
			var v := (now_at[i] - was_at[i]) / dt if not first else fast
			match way[i]:
				POPS when high[i] > 8.0:      # what is left of the big one: a few of all sizes, up and away
					for a: float in [0.52, 0.36, 0.30, 0.22]: bub.emit(now_at[i] + face[i] * 0.02 + bub._ball(0.02), v.limit_length(4.0) * 0.6 + face[i] * 0.25 + bub._ball(0.12), size[i] * a, t + bub.rng.randf() * 0.05, NAN, -1, "held")
				RISES: bub.emit(now_at[i], v.limit_length(4.0) * 0.6 + face[i] * 0.10, size[i], t, NAN, -1, "held")
				POPS: bub.emit(now_at[i] + face[i] * 0.01, v.limit_length(4.0) * 0.5 + face[i] * 0.12, size[i] * lerpf(0.40, 0.65, bub.rng.randf()), t, NAN, -1, "held")
			let_go += 1; air[i] = 0.0
			if way[i] != RISES: _burst.append([i, t])
	deep_ = deep_ + dt if out == 0 and some > 0 and now_deep(wy) else 0.0
	if deep_ > 0.0 and run_ == INF: _run(t)
	elif deep_ == 0.0 and out > 0: run_ = INF
	if some == 0: run_ = INF
	if not went.is_empty() and not first: _gulps(went, fast, dt, t)
	while not _burst.is_empty() and t > float(_burst[0][1]) + POP: _burst.pop_front()
	held = some; _wet = out == 0; visible = held > 0 or not _burst.is_empty(); _drawn = false

func now_deep(wy: float) -> bool: return bub.girl.pose.headMat.origin.y < wy - 0.45

## Every bead gets its beat: from the lowest to the highest, a patch at a time, faster and faster; the big one alone at the end
func _run(t: float) -> void:
	var w := []; for i in n: if air[i] > 0.0: w.append(i)
	w.sort_custom(func(a, b): return high[a] < high[b]); var last: int = w.pop_back(); beats = []
	var at := t + STICK
	var cloth := w.filter(func(i): return lock[i] < 0); var hair_ := w.filter(func(i): return lock[i] >= 0)      # her hair is what the player looks at: it gets most of the run
	for b in BEATS:
		var of: Array = cloth if b < ON_CLOTH else hair_; var m := ON_CLOTH if b < ON_CLOTH else BEATS - ON_CLOTH; var q := b if b < ON_CLOTH else b - ON_CLOTH; beats.append(at)
		for k in range(of.size() * q / m, of.size() * (q + 1) / m): till[of[k]] = at + bub.rng.randf_range(-0.012, 0.012)
		at += lerpf(SLOW, QUICK, sqrt(float(b) / (BEATS - 1)))
	for i in w: way[i] = VANISHES if size[i] < SMALL else RISES if bub.rng.randf() < RISERS else POPS
	at += REST; beats.append(at); till[last] = at; way[last] = POPS; run_ = at

## what sat loose between cloth and skin, and between the locks, leaves as she goes under: gulps and a breath of froth, from the places that go under now
func _gulps(went: Array, vel: Vector3, dt: float, t: float) -> void:
	for i in went:
		var p := now_at[i]; var hair_ := lock[i] >= 0
		if bub.rng.randf() < 0.55: bub.froth(p, vel * 0.55 + bub._ball(0.08), bub.rng.randf_range(0.020, 0.045), bub.rng.randf_range(0.35, 0.7), bub.rng.randf_range(0.5, 1.3), t + bub.rng.randf() * 0.25, "held_froth", 0.35, 2.0, 0.6)
		if bub.rng.randf() < (0.30 if hair_ else 0.42):
			for k in bub.rng.randi_range(1, 3): bub.emit(p + bub._ball(0.012), vel * 0.5 + bub._ball(0.10), bub._log_uniform(3.5, 10.0), t + bub.rng.randf() * 0.3, NAN, -1, "held", Bubbles.MAX_LIFE, 0.08)

## the beads that sit on her, in the very picture she is drawn in (last of all, so that none lags behind her)
func _draw_held() -> void:
	if not visible or n == 0 or her == null or not is_instance_valid(her): return
	var u := Time.get_ticks_usec(); _place(); var since := _t - bub.epoch; var dr := bub.drift_at(_t)
	shown = 0; var gone := {}; for q in _burst: gone[q[0]] = BURST + (_t - float(q[1])) / POP
	for i in n:
		var there := air[i] > 0.0 and till[i] != INF; var pop := 0.0      # under water, with air in it
		if gone.has(i): pop = minf(gone[i], 1.0)
		elif there and till[i] < NEVER and way[i] != RISES: pop = clampf(BURST - (till[i] - _t) / POP, 0.0, BURST)
		var a := size[i] * 0.001 if there or gone.has(i) and pop < 1.0 else 0.0; shown += 1 if a > 0.0 else 0
		multimesh.set_instance_transform(i, Transform3D(Basis(face[i], dr, Vector3(since - 5.0, a, now_at[i].y + 1.0)), now_at[i]))
		multimesh.set_instance_custom_data(i, Color(0.0, 60.0, 0.2, 0.2)); multimesh.set_instance_color(i, Color(seed_[i], 1.4, 0.0 if way[i] == VANISHES else 1.0, pop))
	used_us += Time.get_ticks_usec() - u
