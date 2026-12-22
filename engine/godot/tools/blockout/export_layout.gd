## Export a grey level for the layout checks (22 Dec 2026): one layout file in the form of world_dress/lagoon_v8.json, and the blocks as .glb.
## Run: godot --headless --path . --script res://tools/blockout/export_layout.gd -- --record res://sandboxes/grey_garden/profile.json --out DIR [--swim run.json]
## --swim: a run of tests/test_grey_garden.gd (--out); where she really swam becomes the path. Frame: metres, x east, y north, z up, the water's surface at 0.
extends SceneTree

const Level := preload("res://blockout/blockout_level.gd")
const CLASS := {"bommie": "rock", "block": "rock", "rock": "rock", "heightfield": "sand"}      # everything else that grows is coral
const BANDS := [["top", 0.0, 5.0], ["terraces", 5.0, 10.0], ["bowl", 10.0, 15.0], ["drop", 15.0, 60.0]]      # zones by the depth of the ground, m

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var rec_path := ""; var out := "/tmp/layout"; var swim := ""
	for k in a.size():
		match a[k]:
			"--record": rec_path = a[k + 1]
			"--out": out = a[k + 1]
			"--swim": swim = a[k + 1]
	DirAccess.make_dir_recursive_absolute(out)
	var rec := Level.load_record(rec_path); var world := Node3D.new(); root.add_child(world)
	var only := rec.duplicate(); only.colonies = []; only.visitors = []; only.schools = []; only.items = []      # the ground and the shapes; the living are listed below
	Level.build(world, only, 0.0)
	var items := []; var i := 0; var kids := world.get_children()
	_glb(kids[0], out + "/ground.glb")
	for s in rec.shapes:
		var n: Node3D = kids[kids.size() - rec.shapes.size() + i]; var form: String = s[1].get("form", s[0]); var nm := "grey_%s_%03d" % [form, i]; i += 1
		var at := n.position; var rot := rad_to_deg(n.rotation.y); n.transform = Transform3D.IDENTITY
		var box := AABB(); var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.transform * mi.mesh.get_aabb(); box = b if first else box.merge(b); first = false
		_glb(n, "%s/%s.glb" % [out, nm])
		items.append({"p": nm, "at": [snappedf(at.x, .01), snappedf(-at.z, .01), snappedf(at.y, .01)], "rot": snappedf(rot, .1), "size": [snappedf(box.size.x, .01), snappedf(box.size.z, .01), snappedf(box.size.y, .01)],
			"role": form, "class": CLASS.get(form, "coral")})
	var life := []
	for c in rec.colonies: life.append({"species": c.species, "count": c.at.size(), "at": c.at[0].slice(0, 2)})
	for v in rec.visitors: life.append({"species": v.species, "route": v.route})
	for q in rec.schools: life.append({"species": q.species, "count": q.count, "at": q.at})
	var path := []
	if swim != "":
		var last := -9.0
		for r in JSON.parse_string(FileAccess.get_file_as_string(swim)).rows:
			if float(r[0]) - last >= 2.0: last = float(r[0]); path.append([r[1], r[2], r[3]])
	var d := {"version": "0.1.0", "name": rec.id, "frame": "metres, x east, y north, z up; z 0 = the water's surface; godot = (x, z, -y)", "seat": "at = the foot on the ground, already seated", "water_z": 0.0,
		"items": items, "life": life, "zones": _zones(rec), "ground": {"glb": "ground.glb", "record": rec.ground, "note": "heights in cm, int16, base64, south row first, beside the record"},
		"path": path, "cams": {"start": {"at": rec.spawn.at, "yaw_compass": rec.spawn.yaw, "vfov": 60}}}
	var f := FileAccess.open(out + "/layout.json", FileAccess.WRITE); f.store_string(JSON.stringify(d, " ")); f.close()
	print("layout: %d pieces, %d zones, path %d points -> %s" % [items.size(), d.zones.size(), path.size(), out]); quit()

func _glb(n: Node3D, file: String) -> void:
	var only := Node3D.new(); only.name = file.get_file().get_basename()                # the drawn shape alone: glTF has no height map collision
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var c := MeshInstance3D.new(); c.mesh = mi.mesh; c.transform = mi.transform; only.add_child(c); c.owner = only
	var doc := GLTFDocument.new(); var st := GLTFState.new(); var err := doc.append_from_scene(only, st)
	if err == OK: err = doc.write_to_filesystem(st, file)
	only.free()
	if err != OK: push_error("export_layout: %s: %s" % [file, error_string(err)])

## The water a swimmer can reach, by the depth of its ground: for each band a grid row list of [y, x from, x to] runs, 2 m apart, and its depth range.
func _zones(rec: Dictionary) -> Array:
	var g: Dictionary = rec.ground; var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string(String(rec._dir).path_join(g.file)).strip_edges()); var out := []
	for b in BANDS:
		var runs := []; var lo := INF; var hi := -INF
		for j in range(0, int(g.ny), 2):
			var from := NAN
			for i in int(g.nx) + 1:
				var dep := -raw.decode_s16((j * int(g.nx) + i) * 2) * 0.01 if i < int(g.nx) else -1.0
				var inside: bool = dep >= maxf(b[1], 0.8) and dep < b[2]
				if inside: lo = minf(lo, dep); hi = maxf(hi, dep)
				if inside and is_nan(from): from = float(g.x0) + i
				elif not inside and not is_nan(from): runs.append([float(g.y0) + j, from, float(g.x0) + i - 1]); from = NAN
		if not runs.is_empty(): out.append({"name": b[0], "depth": [snappedf(lo, .1), snappedf(hi, .1)], "runs": runs})
	return out
