## Splash lab 1.0.0 (bubble and splash thread, 28 Dec 2026): what breaks the surface, filmed over plain sand in the game's own water: stand-ins for everyone who will (adapters/godot/sea_touch.gd).
##   WHO=dolphin   a grey dolphin of 2.6 m (blockout/blockout_rider.gd) comes up at SPEED (7 m/s), leaps, goes in again nose first; SLAP=1 it falls on its side
##   WHO=sub       the game's own small sub, its middle FLOAT (.15) m over the water, driving off to SPEED (3; 0 = it lies there)
##   WHO=ship      a grey hull of 4.4 x 2.3 m, half sunk, that drives off to SPEED (3 m/s)      WHO=ball  a ball of R (.25 m) dropped from DROP (1 m)
##   WHO=line      a small float drawn along the top at SPEED (2 m/s): its V
##   CAM=side|front|back|low|high|under   AT="0.9,1.2" the seconds to save, or FROM TO EVERY a film.   OUT W HH HOURS WIND
##   ONLY=sheet|drops  one layer alone, none = nobody tells the water (the game before)      POOL=s  writes what lies on the water at that second
## Times: the leap breaks out at 0.6 s. Run: OUT=/tmp/s WHO=dolphin AT="0.8" xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/splash_lab.gd
extends "res://tools/bubble_lab.gd"
const Rider := preload("res://blockout/blockout_rider.gd")
var who := "dolphin"; var speed := 7.0; var touch: SeaTouch; var beads: PackedVector3Array; var rad: PackedFloat32Array; var vol: PackedFloat32Array; var body: Node3D; var centre := Vector3.ZERO
var grey := ShaderMaterial.new(); var balls: Array = []; var shape: Array = []        # of each bead: where along the body (m behind the nose), its radius

func _initialize() -> void:
	OS.set_environment("DEEP", _env("DEEP", "8")); who = _env("WHO", "dolphin"); super._initialize(); speed = float(_env("SPEED", {"dolphin": "7", "ship": "3", "sub": "3", "line": "2"}.get(who, "0")))
	at.clear(); for s in _env("AT", "").split(",", false): at.append(float(s))
	wr._surface._drawn = 1000      # (as tools/wake_girl.gd: the first pictures of a sea know nothing of touched water)
	touch = SeaTouch.new(); root.add_child(touch); bub.queue_free(); bub = Bubbles.new(); root.add_child(bub); bub.services = sv; touch.log_on = true; touch.went_in.connect(bub.drag_in)
	if SeaTouch.CLOUD: wr._surface.add_child(SprayParcels.new(wr._surface.fft))      # AO_SPLASH_CLOUD=1: cloud foam and flown spray for everybody
	grey.shader = load("res://look/body_surface.gdshader"); grey.set_shader_parameter("masks_in_color", false); grey.set_shader_parameter("tint", Vector3(0.55, 0.47, 0.36) if _env("SAND", "") != "" else Vector3(0.30, 0.33, 0.37)); grey.set_shader_parameter("roughness_base", 0.35)
	match who:
		"dolphin":
			var rd = Rider.new(); rd.species = "dolphin"; rd.paused = true; root.add_child(rd); rd.set_physics_process(false); body = rd; SeaFloorMap.mark_mover(rd)
			for i in 9: var u := 0.06 + 0.11 * i; shape.append([u * 2.6, maxf(BlockoutSpecies.radius(BlockoutSpecies.PROFILES.dolphin, u) * 2.6, 0.05)])
		"ship":
			var m := MeshInstance3D.new(); var c := SphereMesh.new(); c.radius = 1.0; c.height = 2.0; m.mesh = c; m.scale = Vector3(1.15, 1.0, 2.2); m.material_override = grey; body = Node3D.new(); body.add_child(m); root.add_child(body); SeaFloorMap.mark_mover(body)
			for i in 7: var z := -1.85 + 0.62 * i; shape.append([z, 1.07 * sqrt(maxf(1.0 - z * z / (2.2 * 2.2), 0.1))])
		"sub":      # the game's own small sub, its lid out of the water
			body = Node3D.new(); root.add_child(body); var n := VesselRig._scene(0); body.add_child(n); var skin := ShaderMaterial.new(); skin.shader = load("res://look/painted_shell.gdshader"); VesselRig._skin(skin, 0); var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.10, 0.16, 0.18); glass.roughness = 0.12
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				mi.set_instance_shader_parameter("part_at", mi.position)
				for k in mi.mesh.get_surface_count(): var nm := String(mi.mesh.surface_get_material(k).resource_name); mi.set_surface_override_material(k, skin if nm == "hull" else glass); if nm in ["bubble", "pool", "halo", "line", "pulse"] or nm.begins_with("on_"): mi.visible = mi.mesh.get_surface_count() > 1
			SeaFloorMap.mark_mover(body); balls = JSON.parse_string(FileAccess.get_file_as_string("res://core/m09_vessel/small_sub.json")).hull_balls
		"ball", "line":
			var r := float(_env("R", "0.25" if who == "ball" else "0.16")); var m := MeshInstance3D.new(); var c := SphereMesh.new(); c.radius = r; c.height = 2.0 * r; m.mesh = c; m.material_override = grey; body = Node3D.new(); body.add_child(m); root.add_child(body); SeaFloorMap.mark_mover(body); shape = [[0.0, r]]
	for q in shape: beads.append(Vector3(0, -50, 0)); rad.append(q[1]); vol.append(4.18879 * pow(q[1], 3) * (0.42 if who == "dolphin" else 0.5 if who == "ship" else 1.0))      # (the balls lie over each other)

## the way of a leap: s metres after it breaks out, x along and y over the still water. Straight up to the surface, a throw through the air, straight down and levelling off
func _way(s: float) -> Vector2:
	var a := deg_to_rad(float(_env("STEEP", "48"))); var c := cos(a); var sn := sin(a); var T := 2.0 * speed * sn / 9.81; var L := T * speed * 0.86
	if s < 0.0: return Vector2(s * c, s * sn)
	if s < L: var t := s / L * T; return Vector2(speed * c * t, speed * sn * t - 4.905 * t * t)
	var g := s - L; var k := 2.6; return Vector2(speed * c * T + g * c + (1.0 - c) * maxf(g - k * (1.0 - exp(-g / k)), 0.0), -sn * k * (1.0 - exp(-g / k)))

func _put(t: float) -> void:
	match who:
		"dolphin":
			var lead := speed * (t - 0.6) if t < 1.6 else speed * 1.0 + (1.0 - exp(-(t - 1.6) * 0.8)) * speed / 0.8; var turn := 0.0
			if _env("SLAP", "") == "1": turn = smoothstep(0.6, 1.5, t) * 1.5
			for i in shape.size(): var w := _way(lead - shape[i][0]); beads[i] = Vector3(w.x - 2.6, S + w.y, 0.0)
			if turn > 0.0: var m := beads[4]; for i in shape.size(): var off := beads[i] - m; beads[i] = m + Vector3(lerpf(off.x, -shape[i][0] + shape[4][0], turn / 1.5), off.y * (1.0 - turn / 1.5), off.z)
			centre = beads[4]
			for q in body._segs: 
				var u: float = q[1]; var x := (u - 0.06) / 0.11; var i := clampi(floori(x), 0, shape.size() - 2); var p := beads[i].lerp(beads[i + 1], x - i); var f := (beads[i] - beads[i + 1]).normalized(); var side := f.cross(Vector3.UP).normalized().rotated(f, turn); q[0].global_transform = Transform3D(Basis(side, side.cross(f), -f), p)
		"ship", "sub":
			var v := speed * (1.0 - exp(-maxf(t - 0.4, 0.0) / 1.2)); var x := speed * (maxf(t - 0.4, 0.0) - 1.2 * (1.0 - exp(-maxf(t - 0.4, 0.0) / 1.2))); centre = Vector3(x - 3.0, S + float(_env("FLOAT", "-0.12" if who == "ship" else "0.15")) + 0.03 * sin(t * 1.7), 0); body.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, 0.02 * v), centre)
			for i in shape.size(): beads[i] = body.global_transform * Vector3(0, 0, shape[i][0])
		"ball":
			var h := float(_env("DROP", "1")); var tt := maxf(t - 0.3, 0.0); var hit := sqrt(2.0 * h / 9.81); var y := h + rad[0] - 4.905 * tt * tt if tt < hit else rad[0] - 9.81 * hit / 5.0 * (1.0 - exp(-5.0 * (tt - hit))); centre = Vector3(0, S + y, 0); beads[0] = centre; body.position = centre
		"line": centre = Vector3(speed * maxf(t - 0.4, 0.0) - 3.0, S - 0.05, 0); beads[0] = centre; body.position = centre

func _aim() -> void:
	var c := Vector3(clampf(centre.x, -1e3, 1e3) if who in ["ship", "sub", "line"] else 0.0, S, 0); var far := float(_env("FAR", {"dolphin": "6.5", "ship": "8.5", "sub": "8.5", "line": "6"}.get(who, "2.6")))
	var o: Vector3 = {"side": Vector3(0.12, 0.24, 1.0), "front": Vector3(0.95, 0.26, 0.45), "back": Vector3(-0.95, 0.30, 0.45), "low": Vector3(0.1, 0.07, 1.0), "high": Vector3(-0.5, 0.85, 0.5), "under": Vector3(0.2, -0.45, 1.0)}[_env("CAM", "side")]
	cam.look_at_from_position(c + o * far, c + Vector3(0, float(_env("LOOK", "0.25")), 0), Vector3.UP); if wait > 0: wr.set_fov(float(_env("FOV", "50"))); wr.apply(cam.global_position.y)      # (not every frame: each time the floor under the sea is taken anew)

func _feed(t: float, dt: float) -> void:
	if told == 0 and who != "sub": for q in body.find_children("*", "MeshInstance3D", true, false): q.material_override = grey
	_put(t)
	if who == "sub" and _env("ONLY", "") != "none": touch.hull("it", body.global_transform, balls, dt, t, sv.water_y)
	elif _env("ONLY", "") != "none": touch.move("it", beads, rad, vol, dt, t, sv.water_y)
	touch.tick(dt, t); _aim(); if _env("TELL", "") != "" and told % 5 == 0: print("TELL ", snappedf(t, 0.01), " rows ", touch.log.size(), " awake ", touch.awake, " until ", snappedf(touch.until, 0.1), " named ", touch._named, " steps ", touch.pool.steps, " at ", centre.snappedf(0.01), " drops ", touch._drops.visible, " eye ", touch._eye().snappedf(0.1), " fed ", touch._bodies.it.fed[0])
	told += 1; if _env("ONLY", "") == "sheet": touch._drops.layers = 0
	if _env("ONLY", "") == "drops": touch._sheet.layers = 0
	if _env("POOL", "") != "" and absf(t - float(_env("POOL", ""))) < 0.5 / 60.0:      # what lies on the water then, as pictures: height (grey = still, .1 m), its white
		for l in 3:
			var im := Image.create(256, 512, false, Image.FORMAT_RGB8); var h := touch.pool.read("top", l); var w := touch.pool.read("white", l); var hi := 0.0; var st := 0.0
			for i in 65536: var c := 0.5 + h[i * 4] * 5.0; hi = maxf(hi, absf(h[i * 4])); st = maxf(st, absf(h[i * 4 + 1])); im.set_pixel(i % 256, i / 256, Color(c, c, c)); im.set_pixel(i % 256, 256 + i / 256, Color(w[i * 4], w[i * 4 + 1], 0))
			im.save_png("%s/pool%d.png" % [_env("OUT", "/tmp"), l]); print("POOL ", l, " highest ", snappedf(hi, 0.0001), " steepest ", snappedf(st, 0.001), " middle ", touch.pool.middle[l], " fed ", touch._bodies.it.fed[0]);
