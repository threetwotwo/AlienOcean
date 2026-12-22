## Leaf chain (thread "Rebuild the seagrass", 22 Dec 2026): the pass that bends the leaves on the graphics chip (look/leaf_chain.glsl) and the sum the
## other checks use (LeafChain.step) are one: 128 leaves, some beside a wall, some on a slope, in a moving swell, while a body swims over them.
##  G1 how far each stretch is turned: the same to TURN rad, through the whole swim; planted fault "late": the script is one frame behind
##  G2 both have been bent at all, and both come back to exactly nothing
## Needs the renderer (compute): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_leaf_chain.gd [-- late]
extends SceneTree
const LeafChain := preload("res://adapters/godot/leaf_chain.gd")
const TURN := [0.0005, 0.02]      # half of them, 99 of 100 (what is left is each side's own sine in the leaf's stiffness)
class Mv extends RefCounted:
	var bound := Vector4(0, 0.5, 0, 9); var r := PackedVector4Array()
	func rows() -> PackedVector4Array: return r

func _initialize() -> void:
	var late := "late" in OS.get_cmdline_user_args(); var rd := RenderingServer.create_local_rendering_device()
	if rd == null: print("FAIL G1 no renderer"); quit(1); return
	var c := LeafChain.new(); c.build(rd, 128); c.used = 128; var rng := RandomNumberGenerator.new(); rng.seed = 5; var rows := PackedFloat32Array(); var leaves := []
	for i in 128:
		var o := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.4, 0.4)); var L := rng.randf_range(0.25, 1.4); var W := rng.randf_range(0.015, 0.035)
		var wall := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.3, 2.2) if i % 4 == 0 else Vector2.ZERO; var rise := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) if i % 3 == 0 else Vector2.ZERO
		var foot := Vector2(rng.randf_range(-0.2, 0.3), rng.randf_range(-0.2, 0.2)); var tip := Vector2(rng.randf_range(0.4, 1.3), rng.randf_range(-0.4, 0.4)); var ph := GrassField._f32(rng.randf() * TAU)
		rows.append_array(PackedFloat32Array([W, wall.x, 0, o.x, rise.x, L, i, o.y, rise.y, wall.y, 0, o.z, foot.x, foot.y, tip.x, tip.y, ph, 0.5, 1.0, 0.0])); var be := PackedVector2Array(); be.resize(LeafChain.N)
		leaves.append([o, L, W, wall, rise, foot, tip, ph, be])
	c._put(0, rows.to_byte_array()); var off := []; var most := 0.0; var left := 0.0; var bent := 0.0; var before := []
	for f in 320:
		var dt := 1.0 / (60.0 if f % 7 else 25.0); var x := -1.6 + 0.02 * f; var k := PackedVector4Array(); var u := PackedVector4Array()
		for w in PlantSway.WAVES: k.append(Vector4(0.3 * w, 0.2, 0.5 + 0.1 * w, fposmod(0.5 * w - (0.5 + 0.1 * w) * f / 60.0, TAU))); u.append(Vector4(0.05, 0.02, 0, 0) if w < 6 else Vector4.ZERO)
		var sway := [k, u, Vector2(0.02, 0.0), 1.6]; var mv := Mv.new()
		if f < 200: for q in [[Vector3(0.35, 0.45, 0.02), Vector3(-0.35, 0.4, -0.03), 0.12, 0.1], [Vector3(0.2, 0.4, 0.15), Vector3(0.4, 0.25, 0.3), 0.045, 0.045]]:
			for e in 2: for b in 2: var p: Vector3 = q[b] + Vector3(x - 0.02 * e, 0, 0); mv.r.append(Vector4(p.x, p.y, p.z, q[2 + b] if e == 0 else 0.0))
		c._run(128, dt, LeafChain.pack(sway, mv.r), mv.r.size() / 4, mv.bound); rd.submit(); rd.sync()
		var got := rd.texture_get_data(c._tex[0], 0)
		for i in 128:
			var l: Array = leaves[i]; var be: PackedVector2Array = l[8]; if late and f > 0: before.resize(128); before[i] = be.duplicate()
			var d := []
			for tau: float in [0.6 / _stiff(l[7]), 1.6 / _stiff(l[7])]:
				var s: Vector2 = sway[2] * tau
				for w in 6: var th: float = k[w].x * l[0].x + k[w].y * l[0].z + k[w].w; s += Vector2(u[w].x, u[w].y) * ((cos(th) / tau - k[w].z * sin(th)) / (1.0 / (tau * tau) + k[w].z * k[w].z))
				d.append(s)
			LeafChain.step(be, l[0], [l[5], l[6], d[0], d[1], l[3], l[1]], l[2], l[4], mv.r, mv.r.size() / 4, dt); l[8] = be
			var cmp: PackedVector2Array = before[i] if late and f > 0 else be; var n := 0.0; var e := 0.0
			for j in LeafChain.N: var g := Vector2(got.decode_half((i * LeafChain.N + j) * 4), got.decode_half((i * LeafChain.N + j) * 4 + 2)); e = maxf(e, g.distance_to(cmp[j])); n = maxf(n, g.length())
			if n > 0.01: off.append(e)
			bent = maxf(bent, n); if f == 319: left = maxf(left, n)
	off.sort(); var p99: float = off[int(off.size() * 0.99)]; var good: bool = p99 < TURN[1] and off[off.size() / 2] < TURN[0]
	print("PASS" if good != late else "FAIL", " G1 one sum on both sides", " (fault late: caught)" if late and not good else "", ": %d leaf frames, half off by %.5f rad, 99 of 100 by %.5f, the worst %.4f" % [off.size(), off[off.size() / 2], p99, off[-1]])
	var g2 := bent > 0.5 and left < 0.3; print("PASS" if g2 else "FAIL", " G2 bent by up to %.2f rad, %.3f left at the end" % [bent, left]); quit(0 if (good != late) and g2 else 1)

## the leaf's own stiffness as the shader works it out, in its 32 bits
static func _stiff(ph: float) -> float:
	var a := GrassField._f32(GrassField._f32(GrassField._f32(ph * 2.71) * GrassField._f32(12.9898))); var v := GrassField._f32(sin(a)) * GrassField._f32(43758.5453); v = GrassField._f32(v); return 0.75 + 0.5 * (v - floorf(v))
