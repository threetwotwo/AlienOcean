## Atlas scans a new species, played 0.1.0 (28 Dec 2026, companions thread): the slow visitor's own visit from before the garden up to her first film of a snapper, through the game's input and the player's own camera.
## Nothing is staged: field_kit.gd's finished clip starts it (core/m39_companion/atlas_meets.gd). Once he shows her the fish of light she looks at it, as a player would.
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/atlas_meets_film.gd -- --who calm --film /tmp/g --every 1 --size 1280 720 --cut 32 56
extends "res://tests/test_calm_garden.gd"
const Find := preload("res://core/m39_companion/atlas_find.gd")
var comp_ = null; var seen_beat := -1
func _calm() -> Array:
	return [["mark", "start"], ["go", w(0.1, -4.0, -8.0), 0.7, 0.9], ["mark", "garden"], ["stay", func(): return _told("greet"), 60.0], ["film", "snapper", 12.0], ["stay", _shown, 26.0], ["mark", "end"], ["end"]]
func _meets(): return comp_.atlas.meets if comp_ != null and comp_.atlas != null else null
func _shown() -> bool: return _meets() != null and _meets().events.any(func(e): return e[0] == "shown")
## She starts near the garden, not at the way in: half a minute less to wait for.
var placed := false
func _pad(t: float):
	if not placed and m.kit != null and g.ready_done:
		var b = g.girl.body; placed = true; b.global_position = w(-3.4, -13.0, -7.9); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.started = false      # as TestLevel.teleport
	return super._pad(t)
## what she turns her eyes to
func _one() -> Vector3:
	var k = _meets(); return k.find.cast_at if k != null and k.find != null and k.find.beat == Find.SHOW and k.find.t > 0.6 else super._one()
func _physics_process(dt: float) -> bool:
	if comp_ == null: for n in get_nodes_in_group("companions"): comp_ = n
	var k = _meets()
	if k != null and k.find != null and k.find.beat != seen_beat: seen_beat = k.find.beat; print("BEAT %d at %.1f" % [seen_beat, g.clock.t])
	return super._physics_process(dt)
var _tell := 0.0
func _process(d: float) -> bool:
	if OS.get_environment("TELL") == "1" and Time.get_ticks_msec() / 1000.0 > _tell: _tell = Time.get_ticks_msec() / 1000.0 + 5.0; print("TELL real %.0f s, game %.2f s, own %.0f MB, video %.0f MB, drawn %d, 3d %s" % [Time.get_ticks_msec() / 1000.0, g.clock.t if g != null and g.get("clock") != null else -1.0, OS.get_static_memory_usage() / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6, Engine.get_frames_drawn(), not root.disable_3d])
	return super._process(d)
