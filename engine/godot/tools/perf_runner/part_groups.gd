## Part groups 0.1.0 (60 fps thread, 22 Dec 2026): everything the level draws, sorted into named parts straight from the scene, so
## the perf runner's census (--census by_part) can hide one part at a time and count what it costs. A lagoon piece is named by its
## kind and piece (all rock heads, their shadow copies, each kind of coral), a reef colony by its kind, anything else by where it sits in the tree.
## Parts are hidden on the rendering server, not in the scene, so no game code reacts to it.
extends RefCounted

static var weight := {}   # part -> its triangles standing, from the last collect()
const SMALL := 3000   # parts with fewer source triangles than this are counted together as "small"

## {part: [[instance RID, visible when shown, its lod bias], ...]}
static func collect(root: Node) -> Dictionary:
	var found := {}; var tris := {}
	var stack: Array = [[root, ""]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]; var part: String = e[1]
		if n is DressCell:
			for it in n.items: stack.append([it.node, "rock heads" if it.kind == "rock" else "dress %s: %s" % [it.kind, _piece(it.p)]])
			for c in n.get_children():
				if not n.items.any(func(it): return it.node == c): stack.append([c, "dress other"])
			continue
		if n is ReefCell:
			for i in n._rids.size():
				var mm: MultiMesh = n.draw_mm[i]
				if not n._rids[i].is_valid() or mm.mesh == null: continue
				_put(found, tris, "reef colony: " + mm.mesh.resource_path.get_file().get_slice("_t", 0), n._rids[i], mm.visible_instance_count > 0, _tris(mm.mesh) * maxi(mm.visible_instance_count, 0))
				if n._mi_rids[i].is_valid(): _put(found, tris, "reef mirror copies", n._mi_rids[i], mm.visible_instance_count > 0, _tris(n._mi_mm[i].mesh) * maxi(mm.visible_instance_count, 0))
				for k in range(i * ReefCell.BANDS, (i + 1) * ReefCell.BANDS):
					if n._sh_rids[k].is_valid(): var c: MultiMesh = n._sh_mm[k]; _put(found, tris, "reef shadow copies", n._sh_rids[k], c.visible_instance_count > 0, _tris(c.mesh) * maxi(c.visible_instance_count, 0))
		if n is GeometryInstance3D and (n as Node3D).is_visible_in_tree():
			var t := 0
			if n is MeshInstance3D: t = _tris(n.mesh)
			elif n is MultiMeshInstance3D and n.multimesh != null:
				t = _tris(n.multimesh.mesh) * (n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count)
			var nm := part if part != "" else _where(n)
			if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: nm += " (shadow copy)"
			_put(found, tris, nm, n.get_instance(), true, t, n.lod_bias)
		for c in n.get_children(): stack.append([c, part])
	var out := {}; weight = {}
	for k in found:
		var to: String = k if tris[k] >= SMALL else "small"
		if not out.has(to): out[to] = []
		out[to].append_array(found[k]); weight[to] = weight.get(to, 0) + tris[k]
	return out

static func show(group: Array, on: bool) -> void:
	for g in group: RenderingServer.instance_set_visible(g[0], on and g[1])

## Godot's own mesh levels k times coarser for one part (1 = as built). Reef colonies pick their levels themselves (lever eye_reef_coarse).
static func coarser(group: Array, k: float) -> void:
	for g in group: RenderingServer.instance_geometry_set_lod_bias(g[0], g[2] / k)

static func _put(found: Dictionary, tris: Dictionary, k: String, rid: RID, vis: bool, t: int, bias := 1.0) -> void:
	if not found.has(k): found[k] = []; tris[k] = 0
	found[k].append([rid, vis, bias]); tris[k] += t

## A piece's name up to its first number: kf_staghorn_3_v -> kf_staghorn, LG_floor_0_3_L -> LG_floor.
static func _piece(p: String) -> String:
	for i in p.length():
		if i > 0 and p[i] >= "0" and p[i] <= "9": return p.left(i).trim_suffix("_")
	return p

## Where a node sits in the level (numbers dropped, so the tiles of one floor are one part). All seagrass is one part.
static func _where(n: Node) -> String:
	var ps := str(n.get_path()).split("/", false).slice(2)
	if "Grass" in ps: return "seagrass"
	if str(n.name).begins_with("@"):   # made in code without a name: called after the script that made it (school_node = the fish)
		var by := n.get_parent()
		while by != null and by.get_script() == null: by = by.get_parent()
		if by != null: return by.get_script().resource_path.get_file().get_basename()
	var out := []
	for s: String in ps.slice(0, 5 if "RockPavement" in ps else 4):   # the built floor's hard pieces (plates, rubble, broken coral) each on their own
		out.append("node" if s.begins_with("@") else _piece(s))
	return "/".join(out)

static func _tris(m: Mesh) -> int:
	if m == null: return 0
	var t := 0
	for s in m.get_surface_count():
		if m is ArrayMesh:
			var i := (m as ArrayMesh).surface_get_array_index_len(s)
			t += (i if i > 0 else (m as ArrayMesh).surface_get_array_len(s)) / 3
		else: t += m.get_faces().size() / 3; break
	return t
