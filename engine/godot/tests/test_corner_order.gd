extends SceneTree
## A mesh whose triangles were laid in the graphics chip's order (adapters/godot/corner_order.gd) is the same mesh: the same triangles, each still turned the same way, its corners untouched to the byte, its far levels at the same distances.
##   godot --headless --path . --script res://tests/test_corner_order.gd [-- --fault]
## CO1 a coral, a rock with its far levels and a canyon wall that comes ready from disk: the same before and after        CO2 far fewer corners are worked out: at most BEST a triangle at the finest level, never more than before at any
## --fault loses a triangle on the way: CO1 must FAIL
const BEST := 0.80
var fails := 0; var fault := "--fault" in OS.get_cmdline_user_args()

func _say(id: String, ok: bool, what: String) -> void: fails += int(not ok); print("%s %s %s" % ["PASS" if ok else "FAIL", id, what])

## [every triangle's three corners, its smallest first, sorted; corners worked out a triangle] of a list as the card holds it
func _list(q: Dictionary, d: PackedByteArray) -> Array:
	var wide := 2 if q.vertex_count <= 65536 else 4; var ix := PackedInt32Array(); ix.resize(d.size() / wide); var out := PackedInt64Array(); out.resize(ix.size() / 3)
	for i in ix.size(): ix[i] = d.decode_u16(i * 2) if wide == 2 else d.decode_u32(i * 4)
	for t in out.size():
		var a := ix[t * 3]; var b := ix[t * 3 + 1]; var c := ix[t * 3 + 2]
		while a > b or a > c: var k := a; a = b; b = c; c = k
		out[t] = a << 42 | b << 21 | c
	out.sort(); return [out, CornerOrder.runs(ix, q.vertex_count)]

func _same(what: String, was: ArrayMesh, now: ArrayMesh) -> void:
	var a: Array = was.get("_surfaces"); var b: Array = now.get("_surfaces"); var ok := a.size() == b.size(); var better := true; var say := ""
	for s in a.size() if ok else 0:
		for k: String in a[s]:
			if k == "index_data" or k == "lods" or k == "material": continue
			if a[s][k] != b[s].get(k): ok = false; say += " %s differs" % k
		var x := _list(a[s], a[s].index_data); var y := _list(b[s], b[s].index_data); ok = ok and x[0] == y[0]; better = better and y[1] <= BEST; say += "  %d triangles: %.2f -> %.2f" % [x[0].size(), x[1], y[1]]
		var fa: Array = a[s].get("lods", []); var fb: Array = b[s].get("lods", []); ok = ok and fa.size() == fb.size()
		for l in range(0, fa.size(), 2) if ok else []:
			x = _list(a[s], fa[l + 1]); y = _list(b[s], fb[l + 1]); ok = ok and is_equal_approx(fa[l], fb[l]) and x[0] == y[0]; better = better and y[1] <= x[1] + 0.02; say += ", %d: %.2f -> %.2f" % [x[0].size(), x[1], y[1]]
	_say("CO1", ok, "%s is the same mesh%s" % [what, say if not ok else ""]); _say("CO2", better, "%s, corners worked out a triangle:%s" % [what, say])

func _drawn(file: String) -> ArrayMesh:
	var sc := GlbLoader.load_scene(file); var out: ArrayMesh = null
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if out == null and not "_COL" in String(mi.name) and not String(mi.name).ends_with("_TRI"): out = mi.mesh
	sc.free(); return out

func _initialize() -> void:
	var dir := "res://assets/world/lagoon_keyframe/style_nemo/"
	for q: Array in [["a coral", dir + "kf_thicket_f2_orchid_v241_fine.glb", false], ["a rock", dir + "v8_head_garden9_tb.glb", true]]:
		GlbLoader.lods = q[2]; CornerOrder.on = false; var was := _drawn(q[1]); CornerOrder.on = true; var now := _drawn(q[1])
		if fault: var all: Array = now.get("_surfaces"); var d: PackedByteArray = all[0].index_data; all[0].index_data = d.slice(6) + d.slice(6, 12); now.set("_surfaces", all)
		_same(q[0], was, now)
	var wall := "res://assets/world/canyons/%s.res" % _a_wall(); var had: ArrayMesh = ResourceLoader.load(wall, "", ResourceLoader.CACHE_MODE_IGNORE); var got: ArrayMesh = ResourceLoader.load(wall, "", ResourceLoader.CACHE_MODE_IGNORE); var t0 := Time.get_ticks_msec(); CornerOrder.mesh(got); t0 = Time.get_ticks_msec() - t0
	_same("a canyon wall (%d ms)" % t0, had, got)
	print("CORNER ORDER: %s" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails)); quit(0 if fails == 0 else 1)

## the largest wall of the garden's edge
func _a_wall() -> String: return "solidWR_00"
