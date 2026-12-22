## M35 Lives, mind 0.1.0 (22 Dec 2026): what one animal knows, and nothing else. Its organs (eyes, side line, hearing: core/m31_school/
## fish_senses.gd, the school fish's own model) give it an awareness of each other animal and of her; what it has sensed it remembers with
## the place and the time, and that is all lives.gd may act on. Prior work: behaviour/v18 (percepts only, no omniscience; Gary, 27 Oct:
## one brain and sense-organ system for every creature). Engine-free.
## Record keys: eye (share of the school fish's sighting range), fov_deg, hears_db. Smell is scent.gd.
extends RefCounted

const Senses := preload("res://core/m31_school/fish_senses.gd")
const AWARE := 0.30                  # above this it acts on it

var known := {}                      # who -> {aw, pos, vel, t (last sensed)}
var places := {}                     # coral -> {share (of its fish outside), t}
var ctx := {"c": 0.2, "light": 1.0, "fov": deg_to_rad(300.0)}
var eye := 1.0
var hears := 95.0

func setup(p: Dictionary) -> void:
	eye = float(p.get("eye", 1.0)); hears = float(p.get("hears_db", 95.0)); ctx.fov = deg_to_rad(float(p.get("fov_deg", 300.0)))

## body: {radius, half_len, vel, noise_db}; hidden: something solid between them (no sight; the other senses still work)
func sense(who, me: Vector3, fwd: Vector3, at: Vector3, body: Dictionary, hidden: bool, dt: float, now: float) -> void:
	if not known.has(who): known[who] = {"aw": 0.0, "pos": at, "vel": Vector3.ZERO, "t": -999.0}
	var k: Dictionary = known[who]
	var pre := Senses.prepare(body, ctx, Vector3.ZERO, hears); pre[0] *= eye
	var before: float = k.aw
	k.aw = Senses.update_fast(k.aw, pre, fwd, at - me, dt, hidden)
	if k.aw >= before and k.aw > AWARE: k.pos = at; k.vel = body.vel; k.t = now          # it senses it now; else it only remembers

func aware(who) -> bool: return known.has(who) and known[who].aw > AWARE
func since(who, now: float) -> float: return now - float(known[who].t) if known.has(who) else 1e9
func where(who, other: Vector3) -> Vector3: return known[who].pos if known.has(who) else other

## Is there a coral between two points? One that holds either of them does not count (a head in a hole looks out of it).
static func hidden(a: Vector3, b: Vector3, solids: Array) -> bool:
	var ab := Vector2(b.x - a.x, b.z - a.z); var l2 := maxf(ab.length_squared(), 1e-6)
	for s in solids:
		var r: float = s.r; var c := Vector2(s.c.x, s.c.z)
		var u := (c - Vector2(a.x, a.z)).dot(ab) / l2
		if u <= 0.0 or u >= 1.0: continue
		if (Vector2(a.x, a.z) + ab * u).distance_to(c) > r * 0.9: continue
		if Vector2(a.x, a.z).distance_to(c) < r + 0.15 or Vector2(b.x, b.z).distance_to(c) < r + 0.15: continue
		var y := lerpf(a.y, b.y, u)
		if y < s.c.y + float(s.h) and y > s.c.y + float(s.get("lo", 0.0)): return true
	return false
