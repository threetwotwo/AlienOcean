## Cave story 1.0.0 (sound thread, 2 Jan 2027): she swims out of the Canyons into the First Cave, hangs still under its roof and looks up at her air gathering there, then goes on to the way out. What a cave does to the sound.
## The sound's track: AO_SOUND=1 AO_SOUND_TRACK=file AO_GIRL_BODY=girl godot --headless --fixed-fps 24 --path . --script res://tools/sound/cave_story.gd -- --record res://sandboxes/canyons/profile.json --way cave --skip 99999
## The film: the same with GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --rendering-driver vulkan and --out DIR --size 960 540 in place of --skip. AT=metres of the way where she stops, REST=seconds
extends "res://tools/rock_cast/way_film.gd"
var at_ := float(OS.get_environment("AT")) if OS.get_environment("AT") != "" else 21.0; var rest := float(OS.get_environment("REST")) if OS.get_environment("REST") != "" else 9.0
var still := 0.0; var t_ := 0.0; var told := -1.0
func _pad(t: float):
	var c: Vector3 = g.girl.centre() if g.ready_done else Vector3.ZERO
	if OS.get_environment("SAY") != "" and g.ready_done and g.clock.t > told: told = g.clock.t + 0.5; var N: Dictionary = g.sound.ear.numbers; var b = g.get("bubbles"); print("CAVE t %.2f at %s way %.1f cave %.2f hall %.1f door %.1f reef %.2f speed %.1f deep %.1f pools %d door %s" % [g.clock.t, Vector3(c.x, c.y - Y0, c.z).snappedf(0.1), her, N.get("cave", -1.0), N.get("hall", -1.0), N.get("door", -1.0), N.get("reef", -1.0), N.get("speed", 0.0), N.get("deep", 0.0), b.roof.pools.size() if b != null and b.get("roof") != null else -1, ((g.sound.ear.her.door as Vector3) - g.cam.global_position).snappedf(0.1)])
	if m.kit == null or not g.ready_done or n < SETTLE or her - 7.0 < at_ or still > rest: return super._pad(t)
	still += 1.0 / 60.0; var inp = Packet.new(); var up := smoothstep(1.5, 4.0, still) * (1.0 - smoothstep(rest - 2.5, rest, still)); var to := _at(her) - c      # she lets herself glide out, looks up after her air, and turns to the way again
	var e := Vector2(wrapf(atan2(-to.x, -to.z) - g.cam.yaw, -PI, PI), lerpf(0.05, 0.75, up) - g.cam.pitch)
	turn_ = turn_.lerp((e * 1.6).limit_length(0.8), 0.06); inp.look = turn_ / maxf(0.2, m.kit.cam_core.look_scale()) * Vector2(-1, 1); return inp
func _process(d: float) -> bool:
	var r: bool = super._process(d)
	if n == SETTLE: print("FILM FROM %.4f" % g.clock.t)
	return r
