## Lantern sponge test 0.1.0 (adapters/godot/lantern_sponges.gd): light enough for a grove of twenty, solid, and it keeps its light through the night.
## Pass checks (written first): 3 shapes x 3 detail levels, near <= 12,000 triangles, middle <= 2,000, far <= 400; every level the same height within 3 %; skin side out;
## the shell inside its hulls within 0.03 m (feet left out); one material for the whole grove; one lamp a grove, which gives a quarter once the exposure is four times as large (so it looks the same); after dusk it still has half its light ten minutes
## later, and after a night at least a fifth; the same at 30 and 120 ticks a second.
## Run: godot --headless --path . --script res://tests/test_lantern_sponges.gd     (-- --fault winding: skin inside out, must FAIL)
extends SceneTree

const LIMIT := [12000, 2000, 400]
var bad := 0

func _initialize() -> void: _run.call_deferred()

func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])

func _run() -> void:
	if not LanternSponges.available(): _res("lantern sponges", false, "asset missing: tools/fetch_assets.py"); quit(1); return
	var flip := -1.0 if "winding" in OS.get_cmdline_user_args() else 1.0
	for s in LanternSponges.SHAPES:
		LanternSponges._load(s); var tall := 0.0
		for i in 3:
			var m: ArrayMesh = LanternSponges._meshes[s][i]; var a := m.surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var n := I.size() / 3; var top := m.get_aabb().end.y
			if i == 0: tall = top
			var wrong := 0
			for t in range(0, I.size(), 3):
				if (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).dot(N[I[t]] + N[I[t + 1]] + N[I[t + 2]]) * flip > 0.0: wrong += 1      # Godot's front face runs clockwise
			_res("%s level %d" % [s, i], n <= LIMIT[i] and absf(top - tall) < 0.03 * tall and wrong < 0.02 * n and m.get_surface_count() == 1, "%d triangles, %.2f m high, %d the wrong way round" % [n, top, wrong])
	var l := LanternSponges.new(); root.add_child(l)
	for i in 6: l.add(Transform3D(Basis(), Vector3(i, 0, 0)))
	l.grove(Vector3(2.5, 0.3, 0)); await physics_frame
	var mats := {}
	for m in l.find_children("*", "MeshInstance3D", true, false): mats[m.material_override] = 1
	_res("one material, one lamp", mats.size() == 1 and l.find_children("*", "OmniLight3D", true, false).size() == 1, "%d materials for %d sponges" % [mats.size(), l.count])
	var lamp: OmniLight3D = l.find_children("*", "OmniLight3D", true, false)[0]; var was := WorldRoot.live_exposure; l.tick(0.0); var a0 := lamp.light_intensity_lumens; WorldRoot.live_exposure = was * 4.0; l.tick(0.0); var a1 := lamp.light_intensity_lumens; WorldRoot.live_exposure = was; l.tick(0.0)
	_res("lamp follows the eye as the glow does", absf(a0 / a1 - 4.0) < 0.01, "%.2f lumens, %.2f once the eye is four times as open" % [a0, a1])
	var out := 0.0; var V0: PackedVector3Array = LanternSponges._meshes.a[1].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var space := root.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.03; q.shape = ball
	for i in range(0, V0.size(), 5):
		if V0[i].y < 0.03: continue
		q.transform.origin = V0[i]; if space.intersect_shape(q, 1).is_empty(): out += 1.0
	_res("touched where seen", out == 0.0, "%d points of the shell further than 3 cm from its hulls" % out)
	var ends := []
	for hz in [30, 120]:
		var g := LanternSponges.new(); root.add_child(g); g.daylight = 0.0; var ten := 0.0
		for i in 600 * hz / 10: g.tick(10.0 / hz)
		ten = g.lit
		for i in 4 * 3600 * hz / 100: g.tick(100.0 / hz)
		ends.append([ten, g.lit])
	_res("keeps its light", ends[1][0] > 0.5 and ends[1][1] > 0.2 and ends[1][1] < 0.3, "%.2f ten minutes after dark, %.2f at the end of the night" % ends[1])
	_res("same at any tick rate", absf(ends[0][0] - ends[1][0]) < 1e-3 and absf(ends[0][1] - ends[1][1]) < 1e-3, "%.4f apart" % absf(ends[0][0] - ends[1][0]))
	print("LANTERN SPONGE test: ", "all pass" if bad == 0 else "%d failed" % bad); quit(1 if bad else 0)
