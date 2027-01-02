extends SceneTree
## The plankton's own light on the place (adapters/godot/plankton_lamps.gd), no renderer needed:
##   L1 what rests gives no light; L2 a swimmer is lit within half a second, and never a body itself (cull mask); L3 never more lamps than COUNT, whoever swims; L4 the light never jumps: what
##   all lamps give together changes by less than 12 % of its most in a 60th of a second; L5 after the last stroke it goes out; L6 a bigger swimmer lights more
## godot --headless --path . -s res://tests/test_plankton_lamps.gd
const DT := 1.0 / 60.0
var bad := 0

func _init() -> void: _go.call_deferred()

func _is(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok: bad += 1

func _row(at: Vector3, v: Vector3, r: float) -> PackedVector4Array:
	var f := at + v.normalized() * r * 3.0 if v.length() > 0.01 else at
	return PackedVector4Array([Vector4(f.x, f.y, f.z, r), Vector4(at.x, at.y, at.z, r), Vector4(v.x, v.y, v.z, 1.0), Vector4(v.x, v.y, v.z, 0.0)])

func _sum(l: PlanktonLamps) -> float:
	var s := 0.0
	for q: RoundLamp in l._pool: if q.visible: s += q.light_intensity_lumens
	return s

func _run(l: PlanktonLamps, n: int, r: float, secs: float) -> Array:      # most light, biggest jump, most lamps
	var most := 0.0; var jump := 0.0; var was := _sum(l); var used := 0
	for i in int(secs / DT):
		var rows := PackedVector4Array()
		for k in n: rows.append_array(_row(Vector3(i * DT * 3.0, -2.0, k * 3.0), Vector3(3.0, 0.0, 0.0), r))
		l.go(rows, Vector3.ZERO, 0.0, DT); var s := _sum(l); most = maxf(most, s); jump = maxf(jump, absf(s - was)); was = s
		var u := 0
		for q: RoundLamp in l._pool: if q.visible: u += 1
		used = maxi(used, u)
	return [most, jump, used]

func _go() -> void:
	var l := PlanktonLamps.new(); root.add_child(l)
	for i in 60: l.go(_row(Vector3(0, -2, 0), Vector3.ZERO, 0.15), Vector3.ZERO, 0.0, DT)
	_is(_sum(l) == 0.0, "L1 at rest: %.3f" % _sum(l))
	var a := _run(l, 1, 0.15, 0.5)
	_is(a[0] > 0.3, "L2 a swimmer is lit in half a second: %.2f" % a[0])
	var mask: int = (l._pool[0] as RoundLamp).light_cull_mask
	_is(mask & (1 << (SeaFloorMap.MOVER_LAYER - 1)) == 0, "L2 bodies are left out")
	var b := _run(l, 1, 0.15, 3.0); _is(b[1] < 0.12 * b[0], "L4 one swimmer: biggest step %.3f of %.2f" % [b[1], b[0]])
	for i in int(8.0 / DT): l.go(PackedVector4Array(), Vector3.ZERO, 0.0, DT)
	_is(_sum(l) < 0.01, "L5 out after the last stroke: %.4f" % _sum(l))
	l.rest(); var c := _run(l, 12, 0.15, 3.0); _is(c[2] <= PlanktonLamps.COUNT, "L3 lamps for twelve swimmers: %d" % c[2]); _is(c[1] < 0.12 * c[0], "L4 twelve swimmers: biggest step %.3f of %.2f" % [c[1], c[0]])
	l.rest(); var d := _run(l, 1, 0.3, 3.0); _is(d[0] > 1.5 * b[0], "L6 twice as thick: %.2f against %.2f" % [d[0], b[0]])
	print("plankton lamps: %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad)); quit(1 if bad else 0)
