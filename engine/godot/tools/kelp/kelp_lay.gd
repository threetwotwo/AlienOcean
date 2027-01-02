extends SceneTree
## Where every stem of a kelp place hangs and lies once the current and the swell have had it (thread "Grow a forest of kelp", 2 Jan 2027): solves the ropes as the game does and writes their points, for growers
## that must know it (tools/kelp/grow_maze.py --lay). Args after --: kelp.json, out.json = [[[east, north, metres from the sea's level], ... 40 a stem], ...] in the file's order. Needs a renderer (xvfb-run), 16 s for 4,170 stems.
const Rope := preload("res://adapters/godot/kelp_rope.gd")
func _initialize() -> void:
	var arg := OS.get_cmdline_user_args(); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg[0])); var st := PackedFloat32Array(); var surf := 4.0; var leaf := float(rec.leaf)
	for p in rec.plants: for s in p.stems: st.append_array([p.at[0] + s[0], p.at[2] + surf, -(p.at[1] + s[1]), s[2], s[6], s[3], 1.0, 0.03, s[0] * 0.5, -s[1] * 0.5, s[4] * leaf, s[5]])      # (as kelp_forest.gd)
	var flow := LagoonCurrent.new(); flow.depth = float(rec.depth); var r := Rope.new(); r.build(RenderingServer.create_local_rendering_device(), st)
	r.step(0.1, 26.0, {"waves": flow.comps, "surf": surf, "depth": float(rec.depth), "current": Vector2(rec.current[0], -rec.current[1]), "bed": rec.bed, "eddy": rec.eddy}, PackedVector4Array(), Vector4(0, -1e6, 0, 0), 260)
	var P := Rope.drawn(r.points(), st); var out := []
	for i in r.n:
		var row := []
		for j in Rope.K: var q := P[i * Rope.K + j]; row.append([snappedf(q.x, .01), snappedf(-q.z, .01), snappedf(q.y - surf, .01)])
		out.append(row)
	FileAccess.open(arg[1], FileAccess.WRITE).store_string(JSON.stringify(out)); print("LAY ", r.n, " stems"); r = null; quit()
