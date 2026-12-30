class_name KelpWall
extends RefCounted
## The walls of a kelp maze as she feels them (thread "Grow a forest of kelp", 30 Dec 2026). A wall is a line on the plan (record coordinates: x east, y north) with leaves THICK m to each side.
## SQUEEZE (Gary, 30 Dec: "able to swim through kelp, but slower, but it should be disorienting and lose reference points. So it can be a short cut for people who have done the maze many times, but not for
## one who doesn't know the way"): she gets through at THROUGH m/s; inside, the murk closes in (WorldRoot.murk), the view comes near, and the stems turn her (turn()). How they turn her belongs to the PLACE and
## never changes: who has been there often can hold against it, who has not comes out somewhere else. GIVE: she leans in, they slow her and ease her back out. SOLID: she stops where the leaves begin.
## A level says it in its kelp record: "walls": [[x, y, along x, along y, half its length], ...], "wall": "give" | "squeeze" | "solid". AO_KELP_WALL tries another.
enum {GIVE, SQUEEZE, SOLID}
const NAMES := {"give": GIVE, "squeeze": SQUEEZE, "solid": SOLID}
const THICK := 1.25        # m from the middle of a wall to where its leaves begin to hold her
const DEEP := 0.85         # m into them she can lean; no further
const EASE := 2.2          # m/s2 back out, where she is deepest
const THROUGH := 0.34      # m/s through a wall, squeezing: whichever way she goes in there
const TURN := 0.26         # rad/s the stems turn her at most
## how far she is among the leaves of a wall, 0..1
static func within(at: Vector3, walls: Array) -> float:
	var p := Vector2(at.x, -at.z); var d := 1e9
	for w: Array in walls: var q := p - Vector2(w[0], w[1]); var t := Vector2(w[2], w[3]); d = minf(d, (q - t * clampf(q.dot(t), -w[4], w[4])).length())
	return smoothstep(THICK + 0.25, THICK - 0.35, d)
## rad/s her heading is turned there (+ = to the left)
static func turn(at: Vector3) -> float: return TURN * clampf(1.8 * sin(at.x * 0.61 - at.z * 0.43 + 1.3) + 0.6 * sin(at.z * 0.9 + 0.4), -1.0, 1.0)
static func mode_of(rec: Dictionary) -> int: var e := OS.get_environment("AO_KELP_WALL"); return NAMES.get(e if e != "" else rec.get("wall", "squeeze"), SQUEEZE)
## her speed after dt s among the walls. at, v: world (x east, z south)
static func hold(at: Vector3, v: Vector3, walls: Array, mode: int, dt: float) -> Vector3:
	if mode == SQUEEZE:      # one slow speed among the leaves, up and down too: she cannot rise over a wall faster than through it
		var k := within(at, walls); var most := lerpf(5.0, THROUGH, pow(k, 0.35)); var fast := v.length()
		return v if k <= 0.0 or fast <= most else v * lerpf(1.0, most / fast, 1.0 - exp(-6.0 * dt))      # (leaves take her speed within a sixth of a second or so, no jolt)
	var p := Vector2(at.x, -at.z)
	for pass_ in 2: for w: Array in walls:      # (twice: in a corner the second wall must not send her into the first)
		var m := Vector2(w[0], w[1]); var t := Vector2(w[2], w[3]); var off := p - m - t * clampf((p - m).dot(t), -w[4], w[4]); var d := off.length()
		if d >= THICK or d < 1e-4: continue
		var n := off / d; var deep := (THICK - d) / DEEP; var into := -(v.x * n.x - v.z * n.y)      # m/s toward the wall's middle
		var most := 0.0 if mode == SOLID else 5.0 * pow(maxf(1.0 - deep, 0.0), 1.5)
		var change := maxf(into - most, 0.0)
		if pass_ == 0:
			if mode == GIVE: change += EASE * clampf(deep, 0.0, 1.0) * dt
			if mode != SOLID: v *= exp(-1.2 * clampf(deep, 0.0, 1.0) * dt)      # leaves along her flanks slow her whichever way she goes
		v += Vector3(n.x, 0, -n.y) * change
	return v
