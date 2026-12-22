## Sand pieces 0.1.0 (60 fps thread, 23 Dec 2026): the built floor's sand is drawn in pieces, each at its own level of detail (tools/floor/split_sand.py).
##   SP1 every tile is in several pieces and its big ones have coarser levels: the far sand costs less.
##   SP2 no cracks: every open edge of a piece is in each of its levels, so two neighbours meet whatever level each is drawn at.
##       Planted fault inside: one edge left out of a level must be caught.
## Headless. Run: godot --headless --path . --script res://tests/test_sand_pieces.gd   (AO_FLOOR_LAYERS=<dir> tests another pack; no assets = SKIP)
extends SceneTree

var fails := 0

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

## The open edges of a triangle list: used by one triangle only. Key = its two corners.
static func open_edges(idx: PackedInt32Array, at: PackedInt32Array) -> Dictionary:
	var n := {}
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := at[idx[t + e]]; var b := at[idx[t + (e + 1) % 3]]
			var k := Vector2i(mini(a, b), maxi(a, b)); n[k] = n.get(k, 0) + 1
	var out := {}
	for k in n: if n[k] == 1: out[k] = true
	return out

static func missing(full: Dictionary, lod: Dictionary) -> int:
	var m := 0
	for k in full: if not lod.has(k): m += 1
	for k in lod: if not full.has(k): m += 1
	return m

func _init() -> void:
	var dir := LayeredFloor.wanted()
	var st: Dictionary = DressCell.load_manifest(dir.path_join("floor.json")) if dir != "" else {}
	if st.is_empty(): print("SKIP no floor pack"); quit(0); return
	GlbLoader.lods = true
	var single := []; var pieces := 0; var big := 0; var flat := []; var cracks := 0; var levels := 0; var fault := 0; var full := 0; var last := 0
	for f: String in st.sand:
		var sc := GlbLoader.load_scene(dir.path_join(f)); var mis := sc.find_children("*", "MeshInstance3D", true, false)
		if mis.size() < 4: single.append(f)
		for mi in mis:
			var m: ArrayMesh = mi.mesh; pieces += 1
			var a := m.surface_get_arrays(0); var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var first := {}; var at := PackedInt32Array(); at.resize(v.size())      # corners at one place are one
			for i in v.size():
				if not first.has(v[i]): first[v[i]] = i
				at[i] = first[v[i]]
			var d := RenderingServer.mesh_get_surface(m.get_rid(), 0); var lods: Array = d.get("lods", [])
			full += idx.size() / 3; last += idx.size() / 3 if lods.is_empty() else (lods[-1].index_data as PackedByteArray).size() / (2 if v.size() <= 65536 else 4) / 3
			if idx.size() / 3 < 2000: continue
			big += 1
			if lods.is_empty(): flat.append(mi.name); continue
			var want := open_edges(idx, at)
			for l in lods:
				var raw: PackedByteArray = l.index_data; var li := PackedInt32Array()
				if v.size() <= 65536:
					li.resize(raw.size() / 2)
					for i in li.size(): li[i] = raw.decode_u16(i * 2)
				else: li = raw.to_int32_array()
				levels += 1; cracks += missing(want, open_edges(li, at))
				if fault == 0:
					var cut := li.slice(3)      # one triangle gone: its edges open up
					fault = missing(want, open_edges(cut, at))
		sc.free()
	check("SP1 every sand tile is in pieces, the big ones with coarser levels", single.is_empty() and flat.is_empty() and big > 0, "%d pieces, %d over 2,000 triangles; whole tiles %s, without levels %s; %d triangles at full, %d at the coarsest" % [pieces, big, str(single), str(flat.slice(0, 4)), full, last])
	check("SP2 every level keeps every open edge (no cracks between neighbours)", cracks == 0 and levels > 0, "%d levels, %d edges differ" % [levels, cracks])
	check("SP2 planted fault: a triangle left out is caught", fault > 0, "%d" % fault)
	print("SAND PIECES %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
