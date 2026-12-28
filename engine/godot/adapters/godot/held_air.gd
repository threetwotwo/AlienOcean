## The air that goes down with her 0.1.0 (bubble thread, 28 Dec 2026). Whatever of her has been out of the water comes back with air in it: beads of silver sit in her hair and in the
## cloth of her suit, the big gulps leave at once by collar, cuffs and hem, the rest lets go bead by bead, for half a minute.
## What is real about it: trapped air lifts a clothed person by 25 N when they go under and by 10 N some 20 s later, and swimming makes no difference (Barwood et al., "Float First": trapped air between
## clothing layers, so about half is gone every 15 s, HALF_S). Hair and fur keep air because water has to creep between the hairs (Nasto, Regli, Brun et al. 2016, "Air entrainment in hairy surfaces").
## A bead that sits on cloth is 1 to 5 mm across the radius (drawn half as big again, or from 2 m away none of it is seen); one that lets go takes its neighbours along, so what rises is bigger than what sat there.
## How: places on her skin of cloth and along her locks, chosen once. Each remembers whether it has air. A place out of the water fills; under water it shows its bead, until its own moment comes and the
## bead goes on as an ordinary bubble (Bubbles.emit) from where it sat, as fast as she was there. Nothing happens, and nothing is worked out, while she is under water with no air left.
## Checks: tests/test_held_air.gd. Bubbles ticks it once a tick. AO_HELD_AIR=0: off (to look at before and after).
class_name HeldAir
extends MultiMeshInstance3D
static var ON := OS.get_environment("AO_HELD_AIR") != "0"
const ON_SUIT := 150        # places on her suit ...
const IN_HAIR := 44         # ... and in her hair
const OUT := 0.013           # m from the middle of a lock to its outside, away from her head
const LOCKS := 0.60         # share of her locks that hold air
const HALF_S := 9.0         # s until half of what clings is gone: a little sooner than the 15 s measured on winter clothes, her suit is thinner
const DRY_S := 0.2          # s out of the water until a place has all its air again
const RUSH := 1.4           # s in which the loose air leaves by the openings

var bub: Bubbles
var her = null                                   # girl_model.gd
var n := 0
var on := []                                     # suit: its joints
var knot := []; var loose := PackedFloat32Array()                                                   # the four knots of the cloth round it and their shares, how far it follows them
var lock := PackedInt32Array(); var tip := PackedFloat32Array(); var along := PackedFloat32Array(); var off := PackedVector3Array()  # hair: joint of a lock, how far to the next, how far beside it
var size := PackedFloat32Array(); var seed_ := PackedFloat32Array()
var air := PackedFloat32Array(); var till := PackedFloat32Array()                                   # how full, and when it lets go (s; INF: out of the water)
var face := PackedVector3Array(); var since_ := PackedFloat32Array()                                    # which way the cloth faces there now; when it went under
var now_at := PackedVector3Array(); var was_at := PackedVector3Array()
var held := 0; var used_us := 0; var let_go := 0
var _t := 0.0; var _rush := 0.0; var _wet := true; var _drawn := false; var _know := false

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
		on.append(js); lock.append(-1); tip.append(0.0); along.append(0.0); off.append(Vector3.ZERO)
		loose.append(co[i].a if co != null and u2 != null and g.cloth != null and g.cloth.ok else 0.0); knot.append(_knots(u2[i], g.cloth) if loose[n] > 0.004 else [])
		size.append(exp(lerpf(log(3.8), log(8.0), pow(r.randf(), 1.3)))); n += 1
	if g.hair != null and g.hair.n > 0:
		var nj: int = g.hair.p.size() / g.hair.n
		var full_ := []; for k in g.hair.n: if r.randf() < LOCKS and (g.hair.rest[k * nj + 1] as Vector3).z > g.hair.HEAD_C.z: full_.append(k)      # air sits in some locks and leaves the others bare
		for tries in 2000:
			if full_.is_empty(): break
			if n >= ON_SUIT + IN_HAIR: break
			var j := mini(int(lerpf(1.0, nj - 1.0, sqrt(r.randf()))), nj - 2); var l: int = full_[r.randi() % full_.size()]; var who: int = l * nj + j      # most of it toward the tips
			if (g.hair.rest[who] as Vector3).z < g.hair.HEAD_C.z - 0.01: continue      # her fringe is dry behind the glass
			on.append([]); loose.append(0.0); knot.append([]); lock.append(who); tip.append(nj - 1.02 - j); along.append(r.randf()); off.append(Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.006)
			size.append(exp(lerpf(log(3.0), log(9.0), pow(r.randf(), 1.6)))); n += 1
	for k in n: seed_.append(r.randf())
	air.resize(n); air.fill(0.0); till.resize(n); till.fill(-INF); now_at.resize(n); face.resize(n); since_.resize(n); was_at.resize(n)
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
			if till[i] != INF and air[i] > 0.0: s = minf(s + 1.6 * pow(clampf((_t - since_[i]) / maxf(till[i] - since_[i], 0.1), 0.0, 1.0), 2.0), float(tip[i]))      # it creeps to the tip before it lets go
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
	was_at = now_at.duplicate(); _place(); var first := not _know; _know = true
	var some := 0; var out := 0; var went: Array = []; var fast: Vector3 = bub.girl.body.motor.swimmer.vel
	for i in n:
		var dry: bool = indoors or now_at[i].y > wy
		if dry: out += 1; air[i] = minf(air[i] + dt / DRY_S, 1.0); till[i] = INF; some += 1; continue
		if air[i] <= 0.0: continue
		some += 1
		if till[i] == INF:      # just gone under: its own moment, a few at once, most of them later
			since_[i] = t; till[i] = t - log(maxf(bub.rng.randf(), 1e-4)) * HALF_S / log(2.0) * (0.5 + 0.8 * seed_[i])
			if bub.rng.randf() < 0.35: till[i] = t + bub.rng.randf() * RUSH
			if air[i] > 0.6: went.append(i)      # treading water the swell wets her hair again and again: only what had time to dry gives a gulp
		if t >= till[i]:
			var v := (now_at[i] - was_at[i]) / dt if not first else fast
			bub.emit(now_at[i], v.limit_length(4.0) * 0.6, size[i] * lerpf(1.15, 1.9, bub.rng.randf()) * pow(air[i], 0.33), t, NAN, -1, "held"); air[i] = 0.0; let_go += 1
	if not went.is_empty() and not first: _gulps(went, fast, dt, t)
	held = some; _wet = out == 0; visible = held > 0; _drawn = false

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
	for i in n:
		var a := size[i] * 0.001 * pow(air[i], 0.33) if till[i] != INF and air[i] > 0.0 else 0.0
		multimesh.set_instance_transform(i, Transform3D(Basis(face[i], dr, Vector3(since - 5.0, a, now_at[i].y + 1.0)), now_at[i]))
		multimesh.set_instance_custom_data(i, Color(0.0, 60.0, 0.2, 0.2)); multimesh.set_instance_color(i, Color(seed_[i], 1.4, clampf(1.0 - (_t - since_[i]) / maxf(till[i] - since_[i], 0.1), 0.0, 1.0) if till[i] != INF else 1.0, 1.0))
	used_us += Time.get_ticks_usec() - u
