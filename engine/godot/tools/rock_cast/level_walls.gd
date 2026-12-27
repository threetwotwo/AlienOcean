## The rock walls of a level (its record's "ledges", also those borrowed from another level) as one list of corners for the tools that lay rock beside them: triangles of three floats a corner, Z up, the tools' frame
## (rock_fall.py --walls: no stone may lie in them, and one can ask for a heap that broke off them). 27 Dec 2026.
## Usage: godot --headless --path . --script res://tools/rock_cast/level_walls.gd -- <level's profile.json> <out.f32>
extends SceneTree

func _init() -> void:
	var a := OS.get_cmdline_user_args(); var q: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(a[0])) as Dictionary).get("ledges", {}); var o: Array = q.get("from", [0, 0, 0]); var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(float(o[2]))), Vector3(float(o[0]), 0, -float(o[1]))); var out := PackedFloat32Array()
	for f: String in q.get("parts", []):
		for v in (load(String(q.dir).path_join(f) + ".res") as Mesh).get_faces(): var p := stand * v; out.append_array([p.x, -p.z, p.y])
	var file := FileAccess.open(a[1], FileAccess.WRITE); file.store_buffer(out.to_byte_array()); file.close(); print("%s: %d walls, %d triangles" % [a[1], q.get("parts", []).size(), out.size() / 9]); quit()
