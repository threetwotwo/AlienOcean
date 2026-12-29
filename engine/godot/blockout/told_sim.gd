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

func step(_env: Dictionary = {}) -> void:
	t += dt; steps += 1; x_prev = x.duplicate(); var k := 1.0 - exp(-TURNS * dt)
	for i in mini(N, pos.size()):
		var was: Vector3 = e[i]; var go := vel[i]; var fast := go.length()
		var to := go / fast if fast > hangs else faces[i] if i < faces.size() else was
		var flat := Vector2(to.x, to.z).length(); var yaw := atan2(was.z, was.x); var up := lerpf(asin(clampf(was.y, -1.0, 1.0)), clampf(atan2(to.y, maxf(flat, 1e-3)), -STEEP, STEEP), k)
		if flat > 0.2 * absf(to.y): yaw = lerp_angle(yaw, atan2(to.z, to.x), k)      # it turns about the upright: going straight up or down it keeps its heading
		var now := Vector3(cos(yaw) * cos(up), sin(up), sin(yaw) * cos(up))
		x[i] = (pos[i] - origin) / bl; e[i] = now; v[i] = fast / (bl * L[i])
		s[i] = maxf(s[i] - 1.6 * dt, float(flees[i]) if i < flees.size() else 0.0); yaw_rate[i] = clampf(wrapf(atan2(-now.z, now.x) - atan2(-was.z, was.x), -PI, PI) / dt, -6.0, 6.0)
func guard(_seg: Callable) -> void: pass
