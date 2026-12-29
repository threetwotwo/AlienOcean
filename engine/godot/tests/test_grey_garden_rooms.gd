## Grey garden rooms play test 0.1.0 (28 Dec 2026): the calm garden with its sand sunk between the corals, swum by script through the game's own
## input (tests/test_grey_garden.gd: the same visitor, another plan), measured against sandboxes/grey_garden_rooms/PASS.md.
##   high   over the west ledge to the stone wave, then over the bar      low   down through the pool and the room, up the shaft, then under the bar
##   crack  from the pool through the narrow gap to the run, past the garden      grotto   the hidden room, in by its door
##   drift  into the shaft, then hands off: the stream lifts her
##   today  the same way over today's ground (today.json)
## Run: godot --headless --fixed-fps 20 --path . --script res://tests/test_grey_garden_rooms.gd -- --who high|low|crack|grotto|drift|today --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_garden_rooms/%s.json" % ("gentle" if "gentle" in OS.get_cmdline_user_args() else "today" if "today" in OS.get_cmdline_user_args() else "profile")
func _row() -> Array:
	var s: Vector3 = g.world_root.water.flow.stream(g.girl.centre())
	var c: Vector3 = g.cam.global_position; return [snappedf(s.length(), 0.01), snappedf(c.x, 0.01), snappedf(-c.z, 0.01), snappedf(c.y - Y0, 0.01)]
func _live() -> Array: return []
func _cam_bad(c: Vector3) -> String:            # inside rock: a ray up meets the back of a face before its front
	var q := PhysicsRayQueryParameters3D.create(c, c + Vector3.UP * 40.0, 1); q.hit_back_faces = true; q.hit_from_inside = false
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(q)
	return "camera in rock at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0] if not hit.is_empty() and hit.normal.y > 0.05 else ""

const IN := [[-22, -40, -7.0], [-15, -31, -6.8]]
func _go(l: Array, push := 0.8, near := 1.3) -> Array: return l.map(func(q): return ["go", w(q[0], q[1], q[2]), push, near])
func _calm() -> Array: return _plan()
func _rushed() -> Array: return _plan()
func _plan() -> Array:
	var middle := _go([[-6.5, -1.0, -6.2], [-4, 3.5, -4.6], [-1, 9, -4.6], [2.5, 15.5, -5.5]]); var edge := [["mark", "edge"], ["look", w(-6, -18, -14), 1.5]]
	var over := [["mark", "fork"], ["look", w(22, 27, -11), 1.5]] + _go([[14, 22, -4.8], [26, 28, -3.0], [36, 28.4, -6.0], [43, 26, -7.0]]) + [["mark", "end"], ["end"]]
	var white := _go([[-22, -40, -7.0], [-17, -34.8, -7.0], [-9, -37.0, -8.0]]) + [["mark", "bare sand"]] + _go([[-1, -42, -10.0], [8, -48, -11.6], [15, -50, -11.4], [18, -45.5, -10.4]], 0.55) + [["mark", "rest"], ["look", w(3, -26, -9.0), 7.0], ["mark", "leaves it"]] + _go([[10, -40, -10.5]], 0.6)      # both ways cross the long sand first and rest at its far end
	match who:
		"gentle":      # gentle.json: along its own stream, hardly swimming: the water does the work; then up to the garden and the stone wave
			var at: Array = JSON.parse_string(FileAccess.get_file_as_string(_record())).water.streams[0].at; var l := []
			for i in range(3, at.size(), 3): l.append([at[i][0], at[i][1], at[i][2]])
			if "--drift" in OS.get_cmdline_user_args(): return _go(l.slice(0, 1), 0.5, 1.5) + [["mark", "lets go"], ["look", w(16, -52, -12), 30.0], ["mark", "carried"], ["end"]]      # hands off: does the water alone take her over the dunes?
			return _go(l.slice(0, 2), 0.7, 2.0) + [["mark", "bare sand"]] + _go(l.slice(2), 0.15, 2.2) + [["mark", "last crest"], ["look", w(-6, -10, -7.5), 4.0], ["mark", "leaves it"]] + _go([[3.0, -34.0, -9.0], [-3.0, -24.5, -8.0], [-7.5, -16.5, -7.6], [-13.8, -9, -7.0]]) + [["mark", "before the wave"], ["look", w(-9.5, -2.2, -7), 1.5]] + _go([[-14.5, -5.0, -7.2], [-11.8, -4.4, -7.3], [-9.6, -3.0, -6.9]], 0.6, 1.0) + [["mark", "wave"], ["look", w(-18.6, 0.7, -8), 1.5]] + middle + over
		"high": return white + _go([[1.5, -34, -7.5], [-2.5, -27.5, -5.8], [-8, -19, -5.0], [-14.5, -9.5, -6.0]]) + [["mark", "before the wave"], ["look", w(-9.5, -2.2, -5), 1.0]] + _go([[-14.5, -5.0, -7.2], [-11.8, -4.4, -7.3], [-9.6, -3.0, -6.9]], 0.6, 1.0) + [["mark", "wave"], ["look", w(-18.6, 0.7, -8), 1.5]] + middle + over
		"low": return white + _go([[2.0, -35.5, -12.5], [-1.4, -28.6, -14.8], [-3.6, -18, -15.8]]) + [["mark", "pool"], ["look", w(-8, -6, -13), 1.5]] + _go([[-4.6, -12.5, -16.2], [-7.8, -6.8, -15.8]], 0.7) + [["mark", "room"], ["look", w(-12.2, -2.6, -10), 1.5]] + _go([[-10.2, -2.0, -14.0], [-12.8, -3.2, -9.8], [-12.0, -3.9, -7.2]], 0.6, 1.0) + [["mark", "wave"], ["look", w(-18.6, 0.7, -8), 1.5]] + middle + [["mark", "fork"], ["look", w(22, 27, -11), 1.5]] + _go([[7, 20, -10.8], [14, 24, -14.6], [21, 27.3, -15.0], [27, 29.3, -14.0], [33, 29.4, -12.2], [38.5, 27.5, -9.0], [43, 26, -7.0]]) + [["mark", "end"], ["end"]]
		"crack": return _go(IN) + edge + _go([[-9, -26, -8.5], [-5, -20, -13], [-3.5, -13, -13.5], [-1, -11.5, -10.8], [3.2, -10.7, -11.2], [5, -10.9, -14.8], [8.6, -9, -14.6], [9, -4, -14.4], [10, -1.4, -13.6], [12.6, 1.8, -13.5], [14.4, 7, -13.6], [14.4, 14, -14.0], [13, 20.5, -14.6], [21, 27.3, -15.0]]) + [["mark", "end"], ["end"]]
		"drift": return _go(IN) + edge + _go([[-9, -26, -8.5], [-6.5, -22, -12.5], [-3.6, -18, -15.8], [-4.6, -12.5, -16.2], [-7.0, -8.0, -15.8]]) + _go([[-7.6, -6.6, -15.7], [-10.4, -2.7, -14.4]], 0.15, 0.7) + [["mark", "lets go"], ["look", w(-12.2, -2.6, -8), 10.0], ["mark", "carried"], ["end"]]
		"grotto": return _go(IN) + edge + _go([[-9, -26, -8.5], [-4, -19.5, -11], [0, -20, -9.5], [5.5, -20.5, -10], [7.5, -21.5, -13.8], [7.2, -26, -15], [8.6, -29.6, -15], [13.5, -32.5, -14.8], [17.4, -33.4, -14.4]]) + [["mark", "grotto"], ["look", w(18.2, -34.4, -8), 1.5], ["end"]]
	return _go(IN) + edge + _go([[-13, -17, -6.5], [-13.5, -9, -6.5]]) + [["mark", "before the wave"], ["look", w(-9.5, -2.2, -7), 1.0]] + _go([[-6.5, -1.0, -6.2], [-4, 3.5, -4.6], [-1, 9, -4.6], [2.5, 15.5, -5.5]]) + over
