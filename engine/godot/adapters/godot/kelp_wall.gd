class_name KelpWall
extends RefCounted
## The walls of a kelp maze as she feels them (thread "Grow a forest of kelp", 30 Dec 2026). A wall is a line on the plan (record coordinates: x east, y north) with leaves THICK m to each side.
## GIVE (how it stands now): she leans in among the leaves, they slow her, and past them the stems ease her back out. SQUEEZE: she gets through, slowly. SOLID: she stops where the leaves begin.
## A level says it in its kelp record: "walls": [[x, y, along x, along y, half its length], ...], "wall": "give" | "squeeze" | "solid". AO_KELP_WALL tries another.
enum {GIVE, SQUEEZE, SOLID}
const NAMES := {"give": GIVE, "squeeze": SQUEEZE, "solid": SOLID}
const THICK := 1.25        # m from the middle of a wall to where its leaves begin to hold her
const DEEP := 0.85         # m into them she can lean; no further
const EASE := 2.2          # m/s2 back out, where she is deepest
const THROUGH := 0.45      # m/s through a wall, squeezing
static func mode_of(rec: Dictionary) -> int: var e := OS.get_environment("AO_KELP_WALL"); return NAMES.get(e if e != "" else rec.get("wall", "give"), GIVE)
## her speed after dt s among the walls. at, v: world (x east, z south)
static func hold(at: Vector3, v: Vector3, walls: Array, mode: int, dt: float) -> Vector3:
	var p := Vector2(at.x, -at.z)
	for turn in 2: for w: Array in walls:      # (twice: in a corner the second wall must not send her into the first)
		var m := Vector2(w[0], w[1]); var t := Vector2(w[2], w[3]); var off := p - m - t * clampf((p - m).dot(t), -w[4], w[4]); var d := off.length()
		if d >= THICK or d < 1e-4: continue
		var n := off / d; var deep := (THICK - d) / DEEP; var into := -(v.x * n.x - v.z * n.y)      # m/s toward the wall's middle
		var most := maxf(THROUGH, 5.0 * (1.0 - 4.0 * deep)) if mode == SQUEEZE else 0.0 if mode == SOLID else 5.0 * pow(maxf(1.0 - deep, 0.0), 1.5)
		var change := maxf(into - most, 0.0)
		if turn == 0:
			if mode == GIVE: change += EASE * clampf(deep, 0.0, 1.0) * dt
			if mode != SOLID: v *= exp(-1.2 * clampf(deep, 0.0, 1.0) * dt)      # leaves along her flanks slow her whichever way she goes
		v += Vector3(n.x, 0, -n.y) * change
	return v
