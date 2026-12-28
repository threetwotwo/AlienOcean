## Storm lab 0.1.0 (bubble and splash thread, 28 Dec 2026): a big grey ship in the game's own open sea near the top of the Beaufort scale. Gary, 28 Dec: "How about stormy weather/seas too. Almost maximum
## Beaufort. Use big ship stand in. Foam work sprays etc".
##   SEA=11 (Beaufort)   SPEED=5 (m/s, into the wind)   WIND=40 (degrees, where wind and swell come from: the same as the storm sky's)   HOURS=14   MOOD=storm (a sky mood, where the game has them)
##   CAM=bow|side|high|deck|low|far   AT="6,8.5" the seconds to save, or FROM TO EVERY (in sixtieths) a film   PRE=14 s of sea before it starts (foam needs a past)   NOSHIP=1   SHIFT=s another moment of the sea
##   The ship is 62 m long and 13 m wide and floats by itself: core/m29_water_physics/buoyancy.gd on 7 x 3 x 3 points, held to its course.
## Run: OUT=/tmp/s AT="6" GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/storm_lab.gd
extends SceneTree

const S := LagoonWaterField.SURFACE_Y
const Buoy := preload("res://core/m29_water_physics/buoyancy.gd")
const L := 62.0; const B := 13.0; const DRAFT := 4.6; const SIDE := 5.2      # m: length, width, how deep it sits, how high its side stands amidships

class Sea:      # the water the ship floats on: the waves that are drawn
	var fft: FftSea
	func water_y(x: float, z: float, _t := 0.0) -> float: return S + fft.height_at(x, z)
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

var wr: WorldRoot; var cam: Camera3D; var ship: Node3D; var sea := Sea.new(); var buoy := Buoy.new(); var fft: FftSea
var t := 0.0; var wait := 30; var n := 0; var at: Array = []; var every := 0; var from_ := 0.0; var to_ := 0.0; var shown := false; var tick := 0; var step := 4; var course := Vector3.FORWARD; var speed := 5.0
var touch: SeaTouch; var beads: Array = []; var vel := Vector3.ZERO; var spin := Vector3.ZERO; var mass := 0.0; var inert := Vector3.ONE
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	for q in _env("AT", "").split(",", false): at.append(float(q))
	every = int(_env("EVERY", "0")) if at.is_empty() else 0; from_ = float(_env("FROM", "0")); to_ = float(_env("TO", "8")); speed = float(_env("SPEED", "5")); step = int(_env("STEP", "4")); DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/storm"))
	wr = WorldRoot.new(); wr.floor_y = S - 4000.0; root.add_child(wr); wr.lagoon_radius = 0.0; wr.water_type = 1.0; wr.hours = float(_env("HOURS", "14")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.1; cam.far = 4000.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); fft = wr._surface.fft; sea.fft = fft; fft.readback_frames = 1
	var w := float(_env("WIND", "40")); var p := SeaSpectrum.young_storm(int(_env("SEA", "11")), w); if _env("YOUNG", "1") == "0": p = SeaSpectrum.beaufort(int(_env("SEA", "11"))); p.wind_deg = w; p.swell_deg = w
	fft.set_params(p); fft.time_s = 60.0 + float(_env("SHIFT", "0"))
	course = -Vector3(cos(deg_to_rad(w)), 0, -sin(deg_to_rad(w)))      # into the wind (island x, y = x, -z)
	if _env("MOOD", "") != "" and wr.has_method("set_sky_mood"): wr.call("set_sky_mood", _env("MOOD", ""))
	if _env("DIM", "") != "": wr.storm_dim = float(_env("DIM", "2.5"))
	_build()

## how wide the hull is (a share of its half width) at u (0 stern .. 1 bow) and h (0 keel .. 1 deck): full in the middle, a fine bow that flares out above the water, a stern cut square
static func half(u: float, h: float) -> float:
	var run := smoothstep(-0.30, 0.22, u); var bow := 1.0 - pow(smoothstep(0.52 + 0.20 * h, 1.0 + 0.02 * h, u), lerpf(1.1, 1.9, h)); var bilge := pow(clampf(h / 0.42, 0.0, 1.0), 0.45)
	return run * bow * lerpf(bilge, 1.0, smoothstep(0.35, 0.6, h))
static func sheer(u: float) -> float: return SIDE + 3.6 * pow(maxf(u - 0.45, 0.0) / 0.55, 2.0) + 0.6 * pow(maxf(0.35 - u, 0.0) / 0.35, 2.0)      # the deck rises to the bow

func _build() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var nu := 48; var nh := 14
	var at_ := func(i: int, k: int, side: float) -> Vector3:
		var u := float(i) / nu; var h := float(k) / nh; var y := lerpf(-DRAFT, sheer(u), h); var rake := 3.4 * maxf(h - 0.35, 0.0) * smoothstep(0.80, 1.0, u) - 2.6 * (1.0 - h) * smoothstep(0.86, 1.0, u)
		return Vector3(side * 0.5 * B * half(u, h), y, -((u - 0.5) * L + rake))
	for side: float in [-1.0, 1.0]:
		for i in nu: for k in nh:
			var q := [at_.call(i, k, side), at_.call(i + 1, k, side), at_.call(i + 1, k + 1, side), at_.call(i, k + 1, side)]; if side < 0.0: q.reverse()
			for j in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[j])
	for i in nu:      # deck, and the square stern
		var q := [at_.call(i, nh, -1.0), at_.call(i, nh, 1.0), at_.call(i + 1, nh, 1.0), at_.call(i + 1, nh, -1.0)]; for j in [0, 2, 1, 0, 3, 2]: st.add_vertex(q[j])
	for k in nh:
		var q := [at_.call(0, k, -1.0), at_.call(0, k, 1.0), at_.call(0, k + 1, 1.0), at_.call(0, k + 1, -1.0)]; for j in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[j])
	st.generate_normals(); var grey := ShaderMaterial.new(); grey.shader = load("res://look/body_surface.gdshader"); grey.set_shader_parameter("masks_in_color", false); grey.set_shader_parameter("tint", Vector3(0.62, 0.65, 0.68)); grey.set_shader_parameter("roughness_base", 0.45)
	var both: ShaderMaterial = grey.duplicate(); both.set_shader_parameter("tint", Vector3(0.10, 0.115, 0.13)); ship = Node3D.new(); var hull := MeshInstance3D.new(); hull.mesh = st.commit(); hull.material_override = both; ship.add_child(hull)
	for q in [[Vector3(9.6, 3.0, 17.0), Vector3(0, 6.2, 9.0)], [Vector3(8.6, 2.8, 12.5), Vector3(0, 9.1, 8.0)], [Vector3(11.0, 2.7, 7.0), Vector3(0, 11.85, 5.2)], [Vector3(2.6, 3.6, 3.2), Vector3(0, 12.2, 13.0)], [Vector3(0.5, 9.0, 0.5), Vector3(0, 17.0, 7.0)], [Vector3(4.4, 0.35, 0.35), Vector3(0, 18.6, 7.0)], [Vector3(0.7, 5.5, 0.7), Vector3(0, 7.4, 23.0)], [Vector3(0.6, 0.6, 10.0), Vector3(0, 9.8, 26.0)], [Vector3(1.6, 1.3, 2.4), Vector3(0, 7.3, -21.0)]]:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[0]; m.mesh = b; m.position = q[1]; m.material_override = grey; ship.add_child(m)      # house, bridge, funnel, mast, crane, winch
	var lamp := StandardMaterial3D.new(); lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lamp.albedo_color = Color(1.0, 0.78, 0.46); lamp.disable_fog = true      # the bridge is manned: a row of lit windows and the light at the masthead give its size
	for q in [[Vector3(9.6, 0.8, 0.12), Vector3(0, 12.2, 1.66)], [Vector3(0.12, 0.8, 5.2), Vector3(5.54, 12.2, 5.2)], [Vector3(0.12, 0.8, 5.2), Vector3(-5.54, 12.2, 5.2)], [Vector3(0.6, 0.6, 0.6), Vector3(0, 21.7, 7.0)]]:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[0]; m.mesh = b; m.position = q[1]; m.material_override = lamp; ship.add_child(m)
	root.add_child(ship); SeaFloorMap.mark_mover(ship); ship.visible = _env("NOSHIP", "") == ""
	for i in 9: for j in 3: for k in 5:      # what floats it: its own shape in lumps, each with the volume it stands for
		var u := (i + 0.5) / 9.0; var h := (k + 0.5) / 5.0; var hw := 0.5 * B * half(u, h); var dy := (sheer(u) + DRAFT) / 5.0; var v := 2.0 * hw / 3.0 * dy * L / 9.0; if v < 0.5: continue
		buoy.points.append({"p": Vector3((j - 1) * hw * 0.66, lerpf(-DRAFT, sheer(u), h), -(u - 0.5) * L), "v": v, "r": pow(v * 0.2387, 1.0 / 3.0), "a": pow(v, 2.0 / 3.0) * 0.35}); buoy.total_volume += v
	# what the water feels of it: balls along its waterline, two abreast, and a stack of them up the bow
	for i in 11:
		var u := (i + 0.4) / 11.0; var hw := 0.5 * B * half(u, 0.55); var r := clampf(hw * 0.62, 2.0 if u > 0.7 else 1.0, 2.8)
		for y: float in ([-0.6] if u < 0.70 else [-1.6, 1.2, 4.0]): for sd: float in ([-1.0, 1.0] if hw > 1.7 else [0.0]): beads.append([Vector3(sd * (hw - r * 0.85), y, -((u - 0.5) * L + (2.2 * maxf(y / 5.0, 0.0) if u > 0.85 else 0.0))), r])
	if _env("TOUCH", "1") != "0": touch = SeaTouch.new(); root.add_child(touch); touch.log_on = true; touch.pool.depth = 200.0
	buoy.heave_damp = 500.0; var still := buoy.forces(Basis.IDENTITY, Vector3(0, S, 0), Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ZERO, Still.new(), 0.0); mass = still.submerged * buoy.rho
	inert = Vector3(pow(0.25 * L, 2.0), pow(0.26 * L, 2.0), pow(0.36 * B, 2.0)) * mass * 1.35      # (with the water that turns along with it)
	var dir := Basis.looking_at(course, Vector3.UP); ship.global_transform = Transform3D(dir, Vector3(0, S, 0)); vel = course * speed; print("STORM ship %.0f t, sea %s" % [mass / 1000.0, SeaSpectrum.BEAUFORT[int(_env("SEA", "11"))]])
class Still:
	func water_y(_x: float, _z: float, _t := 0.0) -> float: return S
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

func _sail(dt: float) -> void:      # it floats as it likes; the helm holds course and speed
	var b := ship.global_basis; var com := Vector3(0, 0.6, 0); var f := buoy.forces(b, ship.global_position, com, vel, spin, sea, t); var acc: Vector3 = f.force / (mass * 1.15) + Vector3(0, -9.81 / 1.15, 0)
	var along := vel.dot(course); acc -= course * acc.dot(course) * 0.75; acc += course * (speed - along) * 0.35; var over := course.cross(Vector3.UP); acc -= over * (acc.dot(over) * 0.8 + vel.dot(over) * 0.4); vel += acc * dt
	var tq: Vector3 = b.inverse() * (f.torque as Vector3); var turn := (tq / inert) - (b.inverse() * spin) * Vector3(0.35, 1.2, 0.30); var nose := -b.z; var off := nose.cross(course).y; turn.y += off * 0.6; spin += b * turn * dt
	var ang := spin.length(); if ang > 1e-5: b = Basis(spin / ang, ang * dt) * b
	var from_com := ship.global_position + ship.global_basis * com + vel * dt; ship.global_transform = Transform3D(b.orthonormalized(), from_com - b * com)

func _told() -> void:      # PASS.md ST2, ST3
	var hi := 0.0; var who := {}
	if touch:
		for q in touch.log:
			for j in 24:
				var d := SplashFlight.drop(q, j); if d.v.y <= 0.0: continue
				for k in 12: var y := SplashFlight.fly(d.p, d.v, d.k, 0.2 * k, d.air).y - float(q.at.y); if y > hi: hi = y; who = q
	var ys := 0.0; var y2 := 0.0; var top := -99.0; var low := 99.0; var c := 0
	for i in range(-40, 41): for j in range(-40, 41): var w := sea.water_y(i * 6.0, j * 6.0) - S; ys += w; y2 += w * w; top = maxf(top, w); low = minf(low, w); c += 1
	print("STORM WAVES %.1f m high (4 times their spread), from %.1f to %.1f m; %s says %.1f" % [4.0 * sqrt(y2 / c - pow(ys / c, 2.0)), low, top, "the spectrum", fft.moments.get("hs", 0.0)])
	print("STORM the highest: ", who)
	print("STORM HIGHEST %.1f m over the water, nose from %.1f to %.1f deg" % [hi, nose.x, nose.y])
var nose := Vector2(90, -90)

func _aim() -> void:
	var c := ship.global_position; var side := course.cross(Vector3.UP); var y := maxf(sea.water_y(c.x, c.z), S - 3.0)
	var o: Array = {"bow": [course * 58.0 + side * 34.0, 13.0, course * 6.0, 3.0, 42.0], "side": [side * 74.0 + course * 8.0, 12.0, course * 6.0, 3.0, 48.0], "high": [side * 70.0 - course * 50.0, 48.0, course * 8.0, 0.0, 48.0], "low": [side * 40.0 + course * 34.0, 5.0, course * 10.0, 5.0, 60.0],
		"deck": [-course * 2.0 + side * 2.4, 14.2, course * 40.0, 4.0, 62.0], "far": [side * 210.0 + course * 60.0, 22.0, Vector3.ZERO, 6.0, 40.0], "tele": [side * 150.0 + course * 120.0, 5.0, course * 4.0, 5.0, 19.0], "long": [side * 270.0 + course * 150.0, 3.0, course * 6.0, 6.0, 12.5], "swell": [side * 95.0 + course * 150.0, 5.0, course * 8.0, 7.0, 26.0]}[_env("CAM", "bow")]
	var from: Vector3; var to: Vector3
	if _env("CAM", "bow") == "deck": from = ship.global_transform * Vector3(2.4, 14.4, 1.0); to = ship.global_transform * Vector3(0, 5.0, -60.0)
	else: from = Vector3(c.x, S, c.z) + o[0] + Vector3(0, o[1], 0); from.y = maxf(from.y, sea.water_y(from.x, from.z) + 0.35 * o[1]) if not _env("CAM", "bow") in ["long", "swell"] else maxf(0.55 * (sea.water_y(from.x, from.z) - S) + S + o[1], sea.water_y(from.x, from.z) + 0.6 * o[1]); to = Vector3(c.x, S, c.z) + o[2] + Vector3(0, o[3], 0)
	if _env("TURN", "") != "" and _env("CAM", "bow") != "deck": var mid := Vector3(c.x, 0, c.z); from = (from - mid).rotated(Vector3.UP, deg_to_rad(float(_env("TURN", "0")))) + mid; to = (to - mid).rotated(Vector3.UP, deg_to_rad(float(_env("TURN", "0")))) + mid; from.y = maxf(from.y, sea.water_y(from.x, from.z) + 0.35 * o[1])      # (round the ship, to have a bright piece of sky behind it)
	cam.look_at_from_position(from, to, Vector3.UP); wr.set_fov(o[4]); if wait > 0: wr.apply(cam.global_position.y)

func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1; if wait == 10: var sun: Vector3 = wr.agx_fx.sun_dir; var look := -cam.global_basis.z; print("STORM looks at %.0f deg, the sun is at %.0f" % [rad_to_deg(atan2(look.z, look.x)), rad_to_deg(atan2(sun.z, sun.x))])
		root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); if wait == 20: fft.set_process(false); fft.preroll(float(_env("PRE", "14")), 1.0 / 8.0); fft.step_now()
		_aim(); return false
	if shown:
		root.get_texture().get_image().save_png("%s/s%04d.png" % [_env("OUT", "/tmp/storm"), n]); n += 1; shown = false; print("rows %d fly %d " % [touch.thrown, touch._fly] if touch else "", "STORM t %.2f after %d s, ship %s nose %.1f deg over %.1f deg" % [t, Time.get_ticks_msec() / 1000, ship.global_position.snappedf(0.1), rad_to_deg(asin(-ship.global_basis.z.y)), rad_to_deg(asin(ship.global_basis.x.y))]); if every == 0: at.pop_front()
		if (every == 0 and at.is_empty()) or (every > 0 and t > to_): _told(); quit(); return true
	var due: float = at[0] if every == 0 else from_ + n * every / 60.0; var soon := due - t < 2.5 / 60.0; var draw := soon or (tick + 1) % step < 2; RenderingServer.render_loop_enabled = draw; root.scaling_3d_scale = 1.0 if soon else 0.2      # (the height the ship floats on comes back only with a drawn picture: with none drawn before FROM it rode a sea that stood still, 4 m too high and heeled over by 17 degrees. Those before are small)
	tick += 1; fft.time_s = fmod(fft.time_s + 1.0 / 60.0, SeaSpectrum.T_REPEAT); fft.foam_eye = Vector2(cam.global_position.x, -cam.global_position.z)
	if tick % step == 0 or due - t < 1.5 / 60.0: fft.step_now(); RenderingServer.force_sync()      # (the sea is worked out on the CPU here, most of a second a step: every STEP ticks, and for each picture saved)
	_sail(1.0 / 60.0); t += 1.0 / 60.0
	if touch:
		var p := PackedVector3Array(); var r := PackedFloat32Array(); var v := PackedFloat32Array(); for q in beads: p.append(ship.global_transform * (q[0] as Vector3)); r.append(q[1]); v.append(4.18879 * pow(q[1], 3.0) * 0.30)
		touch.move("ship", p, r, v, 1.0 / 60.0, t, sea.water_y); touch.tick(1.0 / 60.0, t)
	var up_ := rad_to_deg(asin(-ship.global_basis.z.y)); nose = Vector2(minf(nose.x, up_), maxf(nose.y, up_)); _aim(); if due - t < 0.5 / 60.0: shown = true
	return false
