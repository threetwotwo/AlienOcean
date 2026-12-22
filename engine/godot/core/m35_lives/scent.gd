## M35 Lives, scent 0.1.2 (22 Dec 2026): smell as puffs that drift with the current and spread. A fish that was struck at, or eaten, leaks a
## trail; whoever has the nose for it meets the puffs downstream and can follow them back. Engine-free, seeded by its owner.
## Spread: sigma^2 = S0^2 + 2 K t in the water, flattened by the ground (half as high as wide). A few hundred puffs at most.
extends RefCounted

var s0 := 0.35                       # m: a fresh puff
var k := 0.010                       # m2/s: turbulent spread near the bottom (a guess inside the 1e-3 to 1e-1 range of coastal water)
var life := 110.0                    # s until it is too thin for any nose here
var every := 1.0                     # s between puffs from one leak
const MOST := 260

var current := Vector3(0.12, 0.0, 0.0)
var floor_y := Callable()             # if set, the water near the bottom follows the ground: a puff keeps its height over it
var puffs: Array = []                # [{p, age, s, h}]
var leaks: Array = []                # [{p, left, s, next}]
var t := 0.0

func leak(at: Vector3, secs: float, strength := 1.0) -> void:
	for l in leaks:
		if l.p.distance_to(at) < 0.5: l.left = maxf(l.left, secs); l.s = maxf(l.s, strength); return
	leaks.append({"p": at, "left": secs, "s": strength, "next": 0.0})

func step(dt: float) -> void:
	t += dt
	for l in leaks:
		l.left -= dt; l.next -= dt
		if l.next <= 0.0: l.next += every; puffs.append({"p": l.p, "age": 0.0, "s": l.s, "born": t, "h": l.p.y - (float(floor_y.call(l.p.x, l.p.z)) if floor_y.is_valid() else 0.0)})
	leaks = leaks.filter(func(l): return l.left > 0.0)
	var side := Vector3(-current.z, 0, current.x)
	for q in puffs:
		q.age += dt; q.p += (current + side * 0.45 * sin(t * 0.11 + q.p.x * 0.23 + q.p.z * 0.31)) * dt      # the stream wanders
		if floor_y.is_valid(): q.p.y = float(floor_y.call(q.p.x, q.p.z)) + q.h
	while not puffs.is_empty() and (puffs[0].age > life or puffs.size() > MOST): puffs.pop_front()

## How strong it smells at a place: 1 = in a fresh puff.
func at(x: Vector3) -> float:
	var c := 0.0
	var far := 16.0 * (s0 * s0 + 2.0 * k * life)      # past this even the widest puff smells of nothing
	for q in puffs:
		var d: Vector3 = x - q.p; d.y *= 2.0
		var d2 := d.length_squared()
		if d2 > far: continue
		var s2: float = s0 * s0 + 2.0 * k * q.age
		var e := d2 / (2.0 * s2)
		if e < 8.0: c += float(q.s) * pow(s0 * s0 / s2, 1.5) * exp(-e)
	return c
