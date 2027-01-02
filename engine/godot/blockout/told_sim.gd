## Told sim 0.1.0 (ecosystem thread, 28 Dec 2026): a FishSchool (adapters/godot/school_node.gd) whose fish are where somebody else says, for minds that keep their fish in plain arrays (core/m35_lives/lamps.gd, core/m08_wary/wary_colony.gd).
## The school still draws them: bodies, swimming, eyes, fins. Who tells fills pos and vel before every advance(); a fish turns its nose along its way, and keeps it when it hangs.
extends "res://core/m31_school/school_sim.gd"

const TURNS := 7.0                       # DEFAULT (1/s): how quickly the nose follows the way
const STEEP := 0.65                      # DEFAULT (rad): they climb and dive on a slant, never on their tail
const HANGS := 0.05                      # DEFAULT (m/s): slower than this it only drifts, and keeps its heading (or takes `faces`)
var pos := PackedVector3Array(); var vel := PackedVector3Array()
var faces := PackedVector3Array()        # where each looks while it hangs; empty = as it came
var hangs := HANGS
var flees := PackedByteArray()           # 1 = it bolts

## A school of `n` fish for a mind of this kind. The caller adds it, feeds it and calls advance(dt, false) and draw_now().
static func school(species: String, n: int, seed_: int, home: Vector3) -> FishSchool:
	var c := FishSchool.new(); c.species_id = species; c.count = n; c.seed_ = seed_; c.home = home; c.threaded = false; c.thinks = load("res://blockout/told_sim.gd"); c.notices = false; c.process_mode = Node.PROCESS_MODE_DISABLED
	return c

var _yaw := PackedFloat32Array(); var _up := PackedFloat32Array(); var _was := PackedVector3Array()      # the way each looks as two angles, kept with e: worked back out of it each time they cost a third of the step
func step(_env: Dictionary = {}) -> void:
	t += dt; steps += 1; x_prev = x.duplicate(); var k := 1.0 - exp(-TURNS * dt); var nf := faces.size(); var ng := flees.size(); var tired := 1.6 * dt; var per := 1.0 / bl; var much := 6.0 * dt
	if _yaw.size() != N: _yaw.resize(N); _up.resize(N); _was.resize(N); _was.fill(Vector3.INF)
	for i in mini(N, pos.size()):
		var was: Vector3 = e[i]
		if was != _was[i]: _yaw[i] = atan2(was.z, was.x); _up[i] = asin(clampf(was.y, -1.0, 1.0))      # somebody else turned it
		var go := vel[i]; var fast := go.length(); var y0 := _yaw[i]
		var to := go / fast if fast > hangs else faces[i] if i < nf else was
		var flat := sqrt(to.x * to.x + to.z * to.z); var up := lerpf(_up[i], clampf(atan2(to.y, maxf(flat, 1e-3)), -STEEP, STEEP), k); var yaw := y0
		if flat > 0.2 * absf(to.y): yaw = lerp_angle(y0, atan2(to.z, to.x), k)      # it turns about the upright: going straight up or down it keeps its heading
		var c := cos(up); var now := Vector3(cos(yaw) * c, sin(up), sin(yaw) * c)
		x[i] = (pos[i] - origin) * per; e[i] = now; _was[i] = now; _yaw[i] = wrapf(yaw, -PI, PI); _up[i] = up; v[i] = fast / (bl * L[i])
		s[i] = maxf(s[i] - tired, float(flees[i]) if i < ng else 0.0); yaw_rate[i] = clampf(y0 - yaw, -much, much) / dt
func guard(_seg: Callable) -> void: pass
