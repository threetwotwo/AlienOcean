## Plant sway 0.1.0 (lagoon surfaces thread, 22 Dec 2026): how a rooted, soft thing (a seagrass blade, a sea fan) answers the water's
## own current (core/world/lagoon_current.gd), the one that carries the swimmer, the fish and the drifting particles. No engine calls.
## The tip is dragged along by the water and pulled back by the blade's own stiffness:  d' = u(t) - d / tau.
## u is a sum of the swell's waves, so d has an exact answer for every wave (no state to step, so nothing that can jitter or depend
## on the frame rate): for u = U cos(th), th = k.x - w t + ph:  d = U (cos(th) / tau - w sin(th)) / (1 / tau^2 + w^2).
## A soft blade (tau long) moves as far as the water does and comes back slowly; a stiff one (tau short) barely leaves its place.
## The mean flow leans it by u tau. The eddies are left out: over a lagoon bed they turn over in many minutes, so they would only lean
## a blade by about a centimetre.
## look/water_sway.gdshaderinc is the same sum on the GPU; uniforms() writes its inputs. Checks: tests/test_plant_sway.gd.
class_name PlantSway
extends RefCounted

const WAVES := 28            # as SWAY_WAVES in look/water_sway.gdshaderinc: the strongest waves at the plants' height (a 9 cm swell needs 28 to hold all of it, 3 cm needed 16)
const HEIGHT := 0.35         # m over the bed where the water is read (a long wave moves the whole lower column alike)

var flow: LagoonCurrent
var comps: Array = []        # [kx, kz, w, phase, ux, uz] (u = the wave's velocity amplitude at HEIGHT)
var kept := 0.0              # share of the orbits' energy these waves hold
var _of: Array = []          # the flow's own list these were taken from, and the depth
var _h := -1.0

func _init(f: LagoonCurrent) -> void:
	flow = f

func _take() -> void:
	if is_same(_of, flow.comps) and absf(_h - flow.depth) < 0.01: return
	_of = flow.comps; _h = flow.depth
	var all := []; var sum := 0.0; var got := 0.0
	for c in flow.comps:
		var u: float = c[4] * c[3] * flow._depth_factors(c[2], minf(HEIGHT - _h, 0.0), _h).x
		all.append([c[2] * c[0], c[2] * c[1], c[3], c[5], u * c[0], u * c[1], u * u]); sum += u * u
	all.sort_custom(func(x, y): return x[6] > y[6])
	comps = all.slice(0, WAVES)
	for c in comps: got += c[6]
	kept = got / maxf(sum, 1e-12)

func mean() -> Vector2:
	var m := flow.mean(maxf(flow.depth - HEIGHT, 0.0))
	return Vector2(m.x, m.z)

func tip(at: Vector2, t: float, tau: float) -> Vector2:
	## metres the tip stands off its rest pose, for a plant rooted at `at` (x, z) at game time t
	_take()
	var d := mean() * tau
	for c in comps:
		var th: float = c[0] * at.x + c[1] * at.y - c[2] * t + c[3]
		d += Vector2(c[4], c[5]) * ((cos(th) / tau - c[2] * sin(th)) / (1.0 / (tau * tau) + c[2] * c[2]))
	return d

## The meadow's own life (thread "Make the grass react to her", 29 Dec 2026; Gary: "if they are too stationary like they are now, they read as plastic"): where water runs over a soft bed,
## its top rolls in long slow waves that travel with the current (monami, "Ackerman and Okubo 1993"), and no two leaves stir alike. Metres at the tip.
## [length of the wave m (0 = every leaf by itself), its speed m/s or, by itself, its period s, how far m, turned from the current rad, how much of a leaf's own phase]
const LIFE := [[3.4, 0.42, 0.105, 0.0, 0.10], [2.1, 0.47, 0.06, 0.45, 0.14], [1.25, 0.40, 0.035, -0.6, 0.2], [0.0, 4.3, 0.030, 1.35, 1.0], [0.0, 6.1, 0.030, 0.2, 3.0]]
static func life(t: float, comb: Vector2, k := 1.0) -> Array:
	## [life_k, life_u] of look/ribbon_leaf.gdshaderinc; the phases are wrapped here, in doubles
	var a := PackedVector4Array(); var b := PackedVector4Array(); var c := comb.normalized()
	for w: Array in LIFE:
		var d := c.rotated(float(w[3])); var q: Vector2 = d * (TAU / float(w[0])) if w[0] > 0.0 else Vector2.ZERO; var om: float = q.length() * float(w[1]) if w[0] > 0.0 else TAU / float(w[1]); var s: Vector2 = d * float(w[2]) * k
		a.append(Vector4(q.x, q.y, om, fposmod(-om * t, TAU))); b.append(Vector4(s.x, s.y, w[4], 0.0))
	return [a, b]
static func alive(at: Vector2, ph: float, l: Array) -> Array:
	## [what it adds to the foot's, to the tip's], as pose_of() does
	var d0 := Vector2.ZERO; var d1 := Vector2.ZERO
	for i in l[0].size(): var k: Vector4 = l[0][i]; var u: Vector4 = l[1][i]; var th := k.x * at.x + k.y * at.y + k.w + ph * u.z; d1 += Vector2(u.x, u.y) * sin(th); d0 += Vector2(u.x, u.y) * (0.45 * cos(th))
	return [d0, d1]

func uniforms(t: float) -> Array:
	## [sway_k: (kx, kz, w, phase now), sway_u: (ux, uz, 0, 0), the mean flow]; the phase is wrapped here, in doubles, so a long
	## session keeps its precision on the GPU
	_take()
	var a := PackedVector4Array(); var b := PackedVector4Array()
	for c in comps:
		a.append(Vector4(c[0], c[1], c[2], fposmod(c[3] - c[2] * t, TAU))); b.append(Vector4(c[4], c[5], 0.0, 0.0))
	while a.size() < WAVES: a.append(Vector4(0, 0, 1, 0)); b.append(Vector4.ZERO)
	return [a, b, mean()]
