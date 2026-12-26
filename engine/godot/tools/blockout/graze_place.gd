## Graze place 0.1.0 (26 Dec 2026): where a grazing school can pick on the stones of a kit level built from a scene.json (the calm garden): up-facing, sunlit, bare rock. What graze_spots.gd is for the lagoon.
## The file holds the stones ({c: world metres, r}); this fills in "spots": every 6 cm a ray, kept where it meets a stone (no coral, no sand), the stone faces up, the sun reaches it, and no coral's foot covers it
## (most corals are drawn only and stop no ray: their places come from scene.json, their widths from their models). Run again when stones or corals move:
##   godot --headless --fixed-fps 60 --path . --script res://tools/blockout/graze_place.gd -- res://sandboxes/calm_garden/profile.json
extends SceneTree
const FACE_UP := 0.6      # the least up-share of a face they pick on (as blockout_graze.gd)
const MOST := 130         # spots a stone keeps
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var path: String = OS.get_cmdline_user_args()[0]; var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)); var out: String = level.graze.file; var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out))
	var corals := _corals(path.get_base_dir().path_join(level.place)); var kp := KitPlay.new(); kp.g = KitPlay.make_game(path); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame      # (rock may stand some ticks after the level is ready)
	var space: PhysicsDirectSpaceState3D = kp.g.get_world_3d().direct_space_state; var sun: Vector3 = kp.g.world_root.light.global_basis.z; var rng := RandomNumberGenerator.new(); rng.seed = 7
	for q in rec.stones:
		var c := Vector3(q.c[0], q.c[1], q.c[2]); var r := float(q.r); var near := corals.filter(func(k): return Vector2(k.x - c.x, k.y - c.z).length() < r + k.z); var got := []; var n := int(r / 0.06)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var x := c.x + i * 0.06; var z := c.z + j * 0.06
				if Vector2(i, j).length() * 0.06 > r or near.any(func(k): return Vector2(k.x - x, k.y - z).length() < k.z * 0.9 + 0.03): continue
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, -0.3, z), Vector3(x, -30, z), 1))
				if h.is_empty() or h.normal.y < FACE_UP or absf(h.position.y - c.y) > 0.7 or _grows(h.collider): continue
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(h.position + h.normal * 0.05, h.position + h.normal * 0.05 + sun * 20.0, 1)).is_empty(): continue
				got.append([snappedf(h.position.x, .001), snappedf(h.position.y, .001), snappedf(h.position.z, .001), snappedf(h.normal.x, .01), snappedf(h.normal.y, .01), snappedf(h.normal.z, .01)])
		for i in range(got.size() - 1, 0, -1): var k := rng.randi_range(0, i); var a = got[i]; got[i] = got[k]; got[k] = a
		q.spots = got.slice(0, MOST); print("stone ", q.c, " r ", r, ": ", got.size(), " places, corals near ", near.size())
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(rec) + "\n"); quit()

func _grows(n: Node) -> bool: var p := str(n.get_path()); return p.contains("/Reef") or p.contains("/Soft") or p.contains("/Sand") or p.contains("/Family")

## [x, z, half its width] of every coral.
func _corals(scene: String) -> Array:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scene)); var out := []
	for q in s.reef + s.soft:
		var wide := _wide("res://" + String(q.file)) if q.has("file") else 1.0
		for a in q.at:
			var b := Basis(Vector3(a[0], a[4], a[8]), Vector3(a[1], a[5], a[9]), Vector3(a[2], a[6], a[10])); out.append(Vector3(a[3], -float(a[7]), 0.5 * wide * pow(absf(b.determinant()), 1.0 / 3.0)))
	return out
## A model's width, from the numbers at the head of its file.
func _wide(glb: String) -> float:
	var f := FileAccess.open(glb, FileAccess.READ); f.seek(12); var n := f.get_32(); f.get_32(); var g: Dictionary = JSON.parse_string(f.get_buffer(n).get_string_from_utf8()); var lo := Vector3.INF; var hi := -Vector3.INF
	for m in g.meshes:
		for p in m.primitives: var a: Dictionary = g.accessors[int(p.attributes.POSITION)]; lo = lo.min(Vector3(a.min[0], a.min[1], a.min[2])); hi = hi.max(Vector3(a.max[0], a.max[1], a.max[2]))
	return maxf(hi.x - lo.x, hi.z - lo.z)
