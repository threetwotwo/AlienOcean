## The air that goes down with her 0.3.0 (bubble thread, 28 Dec 2026). A part of her that has been out of the water takes its own air down with it: small silver beads in her hair and on her suit.
## Nothing here has a time of its own. A bead sits as long as the cloth holds it, creeps uphill to the next spot, joins what sits there, and goes when it has a reason:
##   grown too big for its hold: a big one in her hair bursts, any other lets go and rises.  Torn off by a stroke: the same.  Left over and small: it soaks away.
## Gary, 28 Dec: "Dive bubbles can stick to her, but for not too long and should pop in a satisfying way/sequence", "Pop or disappear or rise up"; on 0.2.0, which gave each its beat: "Bubbles seem a bit big to me", "way to scripted".
## The hold: a wet spot loses its grip on air as the water creeps under it (FADE). Against it: the bead's lift, with the square of its size, most where the cloth faces up (under her arms it is caught), and the water that streams past.
## A pop: the bead swells, bursts, and throws five droplets of air out along the cloth (look/bubble.gdshader, kind 1.4, COLOR.a = how far the pop has got); what is left rises as an ordinary small bubble.
## How: places on her suit and along her locks, chosen once, each with its neighbours. A place out of the water fills; under water it shows its bead. With no air left nothing is worked out.
## Checks: tests/test_held_air.gd. Bubbles ticks it once a tick. AO_HELD_AIR=0: off (to look at before and after).
class_name HeldAir
extends MultiMeshInstance3D
static var ON := OS.get_environment("AO_HELD_AIR") != "0"
const ON_SUIT := 130         # places on her suit ...
const IN_HAIR := 42         # ... and in her hair
const OUT := 0.013           # m from the middle of a lock to its outside, away from her head
const LOCKS := 0.60         # share of her locks that hold air
const DRY_S := 0.2          # s out of the water until a place has all its air again
const FADE := 1.4            # s in which a spot's hold falls to a third
const HOLD_MM := 8.5         # mm: a bead of this size on cloth that faces up just lets go at a hold of 1
const FLOW := 7.0            # m/s past her at which the stream pulls as hard as such a bead lifts
const CREEP := 3.2           # times a second a bead looks for a higher spot
const CREEP_V := 0.17        # m/s it creeps at
const NEAR := 0.07           # m to the next spot at most
const SOAK := 1.7            # s after which what is left over soaks away
const POP := 0.40            # s a pop lasts; it bursts at BURST of it
const BURST := 0.3
const SPLASH := 0.30         # s after it went under in which the splash hides a pop: what goes then just rises
const ALONE := 0.08          # s between two pops: they push the water about, and what is loose near by goes whole; and one at a time is one the eye can follow
enum { POPS, VANISHES, RISES }

var bub: Bubbles
var her = null                                   # girl_model.gd
var n := 0
var on := []                                     # suit: its joints
var knot := []; var loose := PackedFloat32Array()                                                   # the four knots of the cloth round it and their shares, how far it follows them
var lock := PackedInt32Array(); var tip := PackedFloat32Array(); var along := PackedFloat32Array(); var off := PackedVector3Array()  # hair: joint of a lock, how far to the next, how far beside it
var size := PackedFloat32Array(); var seed_ := PackedFloat32Array()
var rad := PackedFloat32Array()                                                                      # mm: the bead that sits there now, 0: none
var wet := PackedByteArray(); var since := PackedFloat64Array(); var hold := PackedFloat32Array()    # under water; when it went under; how well it holds
var near: Array = []; var to := PackedInt32Array(); var k_ := PackedFloat32Array()                    # its neighbours; the one its bead creeps to (-1: none), how far it has got
var left := PackedFloat64Array(); var way := PackedInt32Array()                                       # when its bead began to go (-1: it sits), and how
var face := PackedVector3Array(); var rest := PackedVector3Array()                                    # which way the cloth faces there now; where the place is as she was made
var now_at := PackedVector3Array(); var tick_at := PackedVector3Array()
var popped := -INF; var ways := [0, 0, 0]; var joined := 0                                                                # how many went each way, how many joined another (tests)
var held := 0; var shown := 0; var used_us := 0; var let_go := 0
var _t := 0.0; var _wet := true; var _drawn := false; var _know := false

func _init(b: Bubbles) -> void:
	bub = b; top_level = true; name = "HeldAir"; layers = 1 << 3; visible = false; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _enter_tree() -> void: RenderingServer.frame_pre_draw.connect(_draw_held)
func _exit_tree() -> void: RenderingServer.frame_pre_draw.disconnect(_draw_held)

## the places, once: spread over the near mesh of her suit by area, gathered in patches (cloth holds air in some folds and not in others)
func wear(g) -> void:
	her = g; n = 0; rest.clear()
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
		on.append(js); rest.append(q); lock.append(-1); tip.append(0.0); along.append(0.0); off.append(Vector3.ZERO)
		loose.append(co[i].a if co != null and u2 != null and g.cloth != null and g.cloth.ok else 0.0); knot.append(_knots(u2[i], g.cloth) if loose[n] > 0.004 else [])
		size.append(exp(lerpf(log(4.4), log(10.0), pow(r.randf(), 1.6)))); n += 1
	if g.hair != null and g.hair.n > 0:
		var nj: int = g.hair.p.size() / g.hair.n
		var full_ := []; for k in g.hair.n: if r.randf() < LOCKS and (g.hair.rest[k * nj + 1] as Vector3).z > g.hair.HEAD_C.z: full_.append(k)      # air sits in some locks and leaves the others bare
		for tries in 2000:
			if full_.is_empty(): break
			if n >= ON_SUIT + IN_HAIR: break
			var j := mini(int(lerpf(1.0, nj - 1.0, sqrt(r.randf()))), nj - 2); var l: int = full_[r.randi() % full_.size()]; var who: int = l * nj + j      # most of it toward the tips
			if (g.hair.rest[who] as Vector3).z < g.hair.HEAD_C.z - 0.01: continue      # her fringe is dry behind the glass
			on.append([]); rest.append(g.hair.rest[who]); loose.append(0.0); knot.append([]); lock.append(who); tip.append(nj - 1.02 - j); along.append(r.randf()); off.append(Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.006)
			size.append(exp(lerpf(log(4.4), log(10.0), pow(r.randf(), 1.6)))); n += 1
	for k in n: seed_.append(r.randf())
	rad.resize(n); wet.resize(n); since.resize(n); hold.resize(n); to.resize(n); to.fill(-1); k_.resize(n); left.resize(n); left.fill(-1.0); way.resize(n); now_at.resize(n); face.resize(n); tick_at.resize(n)
	near = []; for i in n: near.append(range(n).filter(func(j): return j != i and (lock[i] >= 0) == (lock[j] >= 0) and rest[i].distance_to(rest[j]) < NEAR))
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
	if held > 0 or indoors or head.y > wy - 0.5 or not _wet: _step(dt, t, wy, indoors)
	else: _know = false
	used_us += Time.get_ticks_usec() - u

func _step(dt: float, t: float, wy: float, indoors: bool) -> void:
	_place(); var first := not _know; _know = true; var was := tick_at; tick_at = now_at.duplicate()
	var some := 0; var out := 0; var went: Array = []; var fast: Vector3 = bub.girl.body.motor.swimmer.vel; var rng := bub.rng
	for i in n:
		if indoors or now_at[i].y > wy:
			out += 1; some += 1; wet[i] = 0; to[i] = -1; left[i] = -1.0; rad[i] = minf(rad[i] + size[i] * dt / DRY_S, maxf(size[i], rad[i])); continue
		if rad[i] <= 0.0: continue
		some += 1
		if wet[i] == 0:      # it goes under now, with the air it has
			wet[i] = 1; since[i] = t; hold[i] = exp(rng.randf_range(0.0, 1.2))
			if rad[i] > 0.6 * size[i]: went.append(i)      # treading water the swell wets her hair again and again: only what had time to dry gives a gulp
		var v := (now_at[i] - was[i]) / dt if not first else fast
		if left[i] >= 0.0: _going(i, t, dt, v); continue
		var age := t - since[i]; var big := rad[i] / HOLD_MM; var lift := big * big * (0.35 + 0.65 * maxf(face[i].y, 0.0)); var pull := big * v.length_squared() / (FLOW * FLOW)
		if lift + pull > hold[i] * exp(-age / FADE): _go(i, t, v, POPS if rad[i] > 5.0 and lock[i] >= 0 and age > SPLASH and t - popped > ALONE else RISES)
		elif age > SOAK * (0.7 + 0.4 * seed_[i]): _go(i, t, v, VANISHES)
		elif to[i] >= 0: _creep(i, dt)
		elif rng.randf() < CREEP * dt: _look(i)
	if not went.is_empty() and not first: _gulps(went, fast, dt, t)
	held = some; _wet = out == 0; visible = held > 0; _drawn = false

func _go(i: int, t: float, v: Vector3, how: int) -> void:
	ways[how] += 1; let_go += 1
	if how == POPS: popped = t
	if how == RISES: bub.emit(_at(i), v.limit_length(4.0) * 0.9 + face[i] * 0.16, rad[i], t, NAN, -1, "held"); rad[i] = 0.0; to[i] = -1
	else: left[i] = t; way[i] = how

func _going(i: int, t: float, dt: float, v: Vector3) -> void:
	var p := _pop(i, t)
	if way[i] == POPS and p >= BURST and p - dt / POP < BURST:      # what was one bubble is a pinch of fizz and one small bubble
		var c := _at(i) + face[i] * 0.008; var go := v.limit_length(4.0) * 0.9 + face[i] * 0.12
		bub.froth(c, go, bub.rng.randf_range(0.022, 0.030), bub.rng.randf_range(0.9, 1.2), bub.rng.randf_range(0.28, 0.40), t, "held_pop", 0.2, 2.0, 0.0)
		bub.emit(c, go, rad[i] * bub.rng.randf_range(0.45, 0.65), t, NAN, -1, "held")
	if p >= 1.0: rad[i] = 0.0; left[i] = -1.0; to[i] = -1

func _pop(i: int, t: float) -> float: return clampf((t - left[i]) / (POP if way[i] == POPS else 0.6), 0.0, 1.0) if left[i] >= 0.0 else 0.0

## uphill, as she lies in the water now: to a spot near by, full or empty
func _look(i: int) -> void:
	var best := -1; var up := 0.008
	for j: int in near[i]:
		if wet[j] == 0 and rad[j] > 0.0 or left[j] >= 0.0 or now_at[i].distance_to(now_at[j]) > NEAR: continue
		var d := (now_at[j].y - now_at[i].y) * (1.5 if rad[j] > 0.0 else 1.0)      # (two beads that lie close draw together)
		if d > up: up = d; best = j
	to[i] = best; k_[i] = 0.0

func _creep(i: int, dt: float) -> void:
	var j := to[i]; k_[i] += dt * CREEP_V / maxf(now_at[i].distance_to(now_at[j]), 0.01)
	if k_[i] < 1.0: return
	if left[j] >= 0.0 or wet[j] == 0 and rad[j] > 0.0: to[i] = -1; return
	if rad[j] > 0.0: rad[j] = pow(pow(rad[i], 3.0) + pow(rad[j], 3.0), 1.0 / 3.0); joined += 1      # one bead of the air of two; the spot's own hold decides whether it can bear it
	else: rad[j] = rad[i]; wet[j] = 1; since[j] = since[i]; hold[j] = hold[i]; to[j] = -1
	rad[i] = 0.0; to[i] = -1

## where its bead is: on its place, or on its way over the cloth to the next
func _at(i: int) -> Vector3: return now_at[i] if to[i] < 0 else now_at[i].lerp(now_at[to[i]], minf(k_[i], 1.0)) + face[i] * 0.004 * sin(PI * minf(k_[i], 1.0))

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
	var u := Time.get_ticks_usec(); _place(); var clock := _t - bub.epoch; var dr := bub.drift_at(_t); shown = 0
	for i in n:
		var a := rad[i] * 0.001 if wet[i] == 1 else 0.0; var p := _at(i); shown += 1 if a > 0.0 else 0
		multimesh.set_instance_transform(i, Transform3D(Basis(face[i], dr, Vector3(clock - 5.0, a, p.y + 1.0)), p))
		multimesh.set_instance_custom_data(i, Color(0.0, 60.0, 0.2, 0.2)); multimesh.set_instance_color(i, Color(seed_[i], 1.4, 0.0 if left[i] >= 0.0 and way[i] == VANISHES else 1.0, _pop(i, _t)))
	used_us += Time.get_ticks_usec() - u
