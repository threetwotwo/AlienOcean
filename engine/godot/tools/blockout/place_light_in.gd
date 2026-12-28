## What tools/blockout/place_light.py works a place's light out from (water and light thread, 24 Dec 2026): the level is opened as in the game and its rock, ground and light are written down.
## Run: godot --headless --path . --script res://tools/blockout/place_light_in.gd -- <level record, profile.json> <out folder> [hour]
extends SceneTree
const ScenePlaceS := preload("res://adapters/godot/scene_place.gd")
var m: KitPlay; var n := 0; var u := OS.get_cmdline_user_args()

func _initialize() -> void:
	m = KitPlay.new(); m.g = KitPlay.make_game(u[0]); root.add_child.call_deferred(m)

func _process(_d: float) -> bool:
	if not m.g.ready_done: return false
	n += 1; var wr := m.g.world_root
	if n == 1 and u.size() > 2: m.g.clock.hours = float(u[2])
	if n < 4: return false
	if wr.reef_light == null: wr.reef_light = ReefLight.new()      # (without a screen the world makes none; it is only asked for the light that comes in)
	wr.roof_light = 1.0; wr.apply(-6.0); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(u[0]))
	var o := {"y0": LagoonWaterField.SURFACE_Y, "hour": m.g.clock.hours}
	for k: String in wr._rl_s: var q = wr._rl_s[k]; o[k] = [q.x, q.y, q.z] if q is Vector3 else q
	DirAccess.make_dir_recursive_absolute(u[1]); FileAccess.open(u[1].path_join("light.json"), FileAccess.WRITE).store_string(JSON.stringify(o, " "))
	var f := FileAccess.open(u[1].path_join("rock.f32"), FileAccess.WRITE); var tris := 0; var stones := 0
	for p: String in rec.get("ledges", {}).get("parts", []): var s: ConcavePolygonShape3D = load(String(rec.ledges.dir).path_join(p + "_col.res")); var v := s.get_faces(); f.store_buffer(v.to_byte_array()); tris += v.size() / 3
	for q: Array in rec.get("forest", {}).get("trees", []):      # giant coral trees stand in the light as rock does (adapters/godot/coral_forest.gd)
		var s: ConcavePolygonShape3D = load(String(rec.forest.dir).path_join(q[0] + "_col.res")); var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[3]))).scaled(Vector3.ONE * float(q[2])), Vector3(float(q[1][0]), float(q[1][2]), -float(q[1][1])))
		var v := at * s.get_faces(); f.store_buffer(v.to_byte_array()); tris += v.size() / 3
	for w: Node in m.g.find_children("*", "Node3D", true, false):      # the reusable rocks of the level's parts ("beside") stand in the light as well: what she touches of them, from the world's heights to the level's
		if w.get_script() != ScenePlaceS or not w.part: continue
		for c: CollisionShape3D in w.find_children("*", "CollisionShape3D", true, false):
			if not c.shape is ConcavePolygonShape3D or not c.get_parent().get_parent().has_meta("rock"): continue
			var v := Transform3D(Basis(), Vector3(0, -LagoonWaterField.SURFACE_Y, 0)) * c.global_transform * (c.shape as ConcavePolygonShape3D).get_faces(); f.store_buffer(v.to_byte_array()); tris += v.size() / 3; stones += 1
	print("PLACE LIGHT IN ", tris, " triangles, ", stones, " reusable rocks, ", o); return true
