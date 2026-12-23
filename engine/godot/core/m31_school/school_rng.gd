## M31 school: the school's random numbers. One PCG hash stream (the same hash the Unreal school lab used on the GPU,
## AOS_HASH in schoollab v1-v87), so the GDScript school, the numpy reference (tests/golden/school_trace.py) and a later
## GPU step can draw the very same numbers in the same order. Plain integer maths in 32 bits (GDScript ints are 64-bit).
extends RefCounted

var h := 0

func _init(seed_: int = 1) -> void:
	h = (seed_ * 2654435761 + 12345) & 0xFFFFFFFF

func next_u32() -> int:
	h = (h * 747796405 + 2891336453) & 0xFFFFFFFF
	var w := (((h >> ((h >> 28) + 4)) ^ h) * 277803737) & 0xFFFFFFFF
	return (w >> 22) ^ w

## Uniform in [0, 1).
func uniform() -> float:
	return float(next_u32() >> 8) * 5.9604644775390625e-8

## Whole number in [0, n).
func integer(n: int) -> int:
	return mini(int(uniform() * n), n - 1)

## Standard normal (Box-Muller, cosine branch; two uniforms per number).
func normal() -> float:
	var u1 := uniform()
	var u2 := uniform()
	return sqrt(-2.0 * log(1.0 - u1)) * cos(TAU * u2)

# Whole arrays at once: the same numbers in the same order as calls to integer(), uniform() and normal(), without a call a number
# (a step of 300 fish draws 5,100; the calls were a tenth of the step).
func fill_integers(out: PackedInt32Array, n: int) -> void:
	var g := h
	for q in out.size():
		g = (g * 747796405 + 2891336453) & 0xFFFFFFFF
		var w := (((g >> ((g >> 28) + 4)) ^ g) * 277803737) & 0xFFFFFFFF
		out[q] = mini(int(float(((w >> 22) ^ w) >> 8) * 5.9604644775390625e-8 * n), n - 1)
	h = g

func fill_uniforms(out: PackedFloat64Array) -> void:
	var g := h
	for q in out.size():
		g = (g * 747796405 + 2891336453) & 0xFFFFFFFF
		var w := (((g >> ((g >> 28) + 4)) ^ g) * 277803737) & 0xFFFFFFFF
		out[q] = float(((w >> 22) ^ w) >> 8) * 5.9604644775390625e-8
	h = g

func fill_normals3(out: PackedVector3Array) -> void:
	var u := PackedFloat64Array(); u.resize(out.size() * 6)
	fill_uniforms(u)
	for q in out.size():
		var b := q * 6
		out[q] = Vector3(sqrt(-2.0 * log(1.0 - u[b])) * cos(TAU * u[b + 1]), sqrt(-2.0 * log(1.0 - u[b + 2])) * cos(TAU * u[b + 3]),
			sqrt(-2.0 * log(1.0 - u[b + 4])) * cos(TAU * u[b + 5]))
