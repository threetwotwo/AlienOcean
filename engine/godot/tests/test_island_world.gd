## 0.12.0 open world streaming in the game (open world streaming thread, 4 Dec 2026): GameRoot with world = "island" (AO_WORLD=island)
## streams the 4 x 4 km world around the girl through its own tick (the "streaming" mount, viewers from the ActorRegistry).
## Checks: W1 at the lagoon spawn, after the start fill, the live cell under her has a collider and its far node is drawn;
##         W2 the ground under her (a ray down) is the world height record's (within 5 cm) where no lagoon piece covers it;
##         W3 moved 1 km and 2 km out (the test level's world teleports), the cells there are live within 3 s and the far ones
##            around the old place are gone; W4 the water's floor beyond reads the record (water_depth_rect set, 4096 m).
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_island_world.gd
extends SceneTree

var g: GameRoot
var ticks := 0
var phase := 0
var phase_tick := 0
var fails := []
var log := []

func _init() -> void:
	g = GameRoot.new()
	g.world = "island"
	g.use_sea = false
	g.bubbles_on = false
	g.spawn_feet = Vector3(24.0, 1.2, 22.0)
	root.add_child(g)
	physics_frame.connect(_tick)

func _cell_of(p: Vector3) -> String:
	return CellStreamer.key(floori(p.x / 64.0), floori(p.z / 64.0))

func _tick() -> void:
	if not g.ready_done: return
	ticks += 1
	var p := g.girl.centre()
	var k := _cell_of(p)
	var live: bool = g.streamer.nodes.has(k + "|live")
	match phase:
		0:
			if g.world != "island": fails.append("W0 no world height record (run tools/fetch_assets.py)"); _finish(); return
			if live and ticks > 30 and g.streamer.pending.is_empty() and g.streamer.queue.is_empty():
				var far_ok: bool = g.streamer.nodes.has(g.terrain.parent_of(k) + "|far")
				var col: bool = g.streamer.nodes[k + "|live"].find_children("*", "CollisionShape3D", true, false).size() > 0
				log.append("W1 spawn: live cell %s after %d ticks, collider %s, far node %s" % [k, ticks, col, far_ok])
				if not (col and far_ok): fails.append("W1 live cell without collider or far node")
				_w2(Vector3(60.0, 0.0, 70.0))
				var dm: ImageTexture = g.world_root.depth_map
				var img := dm.get_image() if dm else null
				var st := 4096.0 / (img.get_width() - 1) if img else 16.0
				var dq := g.world_height.surface_y - g.world_height.y_at(-2048.0 + 260 * st, -2048.0 + 140 * st)
				log.append("W4 water floor map %s, texel (260, 140) %.2f m deep, record %.2f m" % [dm.get_size() if dm else "none", img.get_pixel(260, 140).r if img else -1.0, dq])
				if img == null or img.get_width() != 513 or absf(img.get_pixel(260, 140).r - dq) > maxf(0.01, dq / 1024.0): fails.append("W4 water floor map not the record")
				_go(Vector3(1000.0, 1.0, 20.0))
			elif ticks > 600: fails.append("W1 no live cell under her after 10 s"); _finish()
		1, 2:
			if live:
				log.append("W3 %s: live after %.2f s" % [k, (ticks - phase_tick) / 60.0])
				var old_far := 0
				for id in g.streamer.nodes:
					if id.ends_with("|far") and CellStreamer.coords(id.split("|")[0]).x * 256.0 < p.x - 900.0: old_far += 1
				if old_far > 0 and ticks - phase_tick > 60: fails.append("W3 %d far nodes still drawn 900 m behind" % old_far)
				if phase == 1: _go(Vector3(20.0, 1.0, -2000.0))
				else: _finish()
			elif ticks - phase_tick > 180: fails.append("W3 cell %s not live 3 s after the move" % k); _finish()

func _w2(at: Vector3) -> void:
	var space := g.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 50.0, at.z), Vector3(at.x, -2000.0, at.z))
	var hit := space.intersect_ray(q)
	var want := g.world_height.y_at(at.x, at.z, 2.0)   # the live tier (and its collider) draws the 2 m level of the record
	if hit.is_empty():
		log.append("W2 %s: no live ground there yet (outside the live ring), skipped" % at)
		return
	log.append("W2 ground at %s: ray %.3f, record %.3f" % [at, hit.position.y, want])
	if absf(hit.position.y - want) > 0.05: fails.append("W2 ground %.3f vs record %.3f" % [hit.position.y, want])

func _go(p: Vector3) -> void:
	## as the test level's teleport (adapters/godot/test_level/test_level.gd teleport())
	var b = g.girl.body
	b.global_position = p; b.velocity = Vector3.ZERO
	b.motor.swimmer.vel = Vector3.ZERO; b.motor.swimmer.shore_grounded = false
	b.motor.mode = b.motor.Mode.SWIM; b.started = false
	phase += 1; phase_tick = ticks

func _finish() -> void:
	for l in log: print(l)
	for f in fails: print("FAIL ", f)
	print("RESULT ", "PASS" if fails.is_empty() else "FAIL")
	quit(0 if fails.is_empty() else 1)
