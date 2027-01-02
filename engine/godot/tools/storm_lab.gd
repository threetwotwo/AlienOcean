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
var white: WhiteWater; var hullw: HullWave; var touch: SeaTouch; var beads: Array = []; var vel := Vector3.ZERO; var spin := Vector3.ZERO; var mass := 0.0; var inert := Vector3.ONE; var com := Vector3(0, 0.6, 0)
## SWAP=file.json: [["sea_foam_shade.gdshaderinc", "old text", "new text"], ..]: the same sea with a line of its shaders other than it is, to find what a fault comes from
func _swap() -> void:
	if tries > 1: RenderingServer.global_shader_parameter_add("sea_try", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	if _env("SWAP", "") == "": return
	for q: Array in JSON.parse_string(FileAccess.get_file_as_string(_env("SWAP", ""))):
		var r: Resource = load("res://look/" + q[0]); if not (r.code as String).contains(q[1]): print("SHADER ERROR: SWAP finds nothing in ", q[0]); continue
		r.code = (r.code as String).replace(q[1], q[2]); print("SWAP ", q[0], ": ", (q[2] as String).left(80))
var tries := int(_env("TRY", "1")); var try_ := 0
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	for q in _env("AT", "").split(",", false): at.append(float(q))
	every = int(_env("EVERY", "0")) if at.is_empty() else 0; from_ = float(_env("FROM", "0")); to_ = float(_env("TO", "8")); speed = float(_env("SPEED", "5")); step = int(_env("STEP", "4")); DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/storm"))
	wr = WorldRoot.new(); wr.floor_y = S - 4000.0; root.add_child(wr); wr.lagoon_radius = 0.0; wr.water_type = 1.0; wr.hours = float(_env("HOURS", "14")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.1; cam.far = 4000.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); fft = wr._surface.fft; sea.fft = fft; fft.readback_frames = 1; FftSea.wait = _env("GIRL", "") != ""      # (a swimmer stands in the water to a hand's width)
	var w := float(_env("WIND", "40")); var p := SeaSpectrum.young_storm(int(_env("SEA", "11")), w); if _env("YOUNG", "1") == "0": p = SeaSpectrum.tank_storm(int(_env("SEA", "10")), w); p.breakers = false      # (the Unreal tank's storm in the everyday sea's own dress)
	if _env("MOOD", "") != "" and wr.has_method("set_sky_mood"): wr.call("set_sky_mood", _env("MOOD", ""))
	_swap()
	if _env("WHITE", "") != "":      # WHITE=fair (or 1, the grey storm): the sea that breaks by itself, cloud foam and flown spray (adapters/godot/white_water.gd, spray_parcels.gd). SP={..}: its own numbers.
		p = SeaSpectrum.fair_gale(w) if _env("WHITE", "") == "fair" else (SeaSpectrum.tank_storm(int(_env("SEA", "10")), w) if _env("WHITE", "") == "tank" else SeaSpectrum.breaking_storm(w)); if _env("SP", "") != "": p.merge(JSON.parse_string(_env("SP", "{}")), true)
	if _env("OWN", "") != "": p = SeaSpectrum.beaufort(int(_env("OWN", "4"))); p.wind_deg = w; p.swell_deg = w + 20.0      # (OWN=4: an everyday open sea of that force instead of a storm)
	wr._surface.take(p); white = wr._surface.white; fft.time_s = 60.0 + float(_env("SHIFT", "0")); if _env("NOFOAM", "") != "": ShaderNumbers.put("sea_foam_on", 0.0)      # (to see the waves alone)
	course = -Vector3(cos(deg_to_rad(w)), 0, -sin(deg_to_rad(w)))      # into the wind (island x, y = x, -z)
	if _env("DIM", "") != "": wr.storm_dim = float(_env("DIM", "2.5"))
	if _env("THING", "ship") == "buoy": _buoy()
	elif _env("THING", "ship") == "rock": _rock()
	elif _env("THING", "ship") == "sub": _sub()
	else: _build()

## how wide the hull is (a share of its half width) at u (0 stern .. 1 bow) and h (0 keel .. 1 deck): full in the middle, a fine bow that flares out above the water, a stern cut square
static func half(u: float, h: float) -> float:
	var run := smoothstep(-0.30, 0.22, u); var bow := 1.0 - pow(smoothstep(0.52 + 0.20 * h, 1.0 + 0.02 * h, u), lerpf(1.1, 1.9, h)); var bilge := pow(clampf(h / 0.42, 0.0, 1.0), 0.45)
	return run * bow * lerpf(bilge, 1.0, smoothstep(0.35, 0.6, h))
static func sheer(u: float) -> float: return SIDE + 3.6 * pow(maxf(u - 0.45, 0.0) / 0.55, 2.0) + 0.6 * pow(maxf(0.35 - u, 0.0) / 0.35, 2.0)      # the deck rises to the bow

## the grey ship as it is drawn (tools/sky_lab.gd shows it far off, for a sky's size)
static func stand_in() -> Node3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var nu := 48; var nh := 14
	var at_ := func(i: int, k: int, side: float) -> Vector3:
		var u := float(i) / nu; var h := float(k) / nh; var y := lerpf(-DRAFT, sheer(u), h); var rake := 3.4 * maxf(h - 0.35, 0.0) * smoothstep(0.80, 1.0, u) - 2.6 * (1.0 - h) * smoothstep(0.86, 1.0, u)
		return Vector3(side * 0.5 * B * half(u, h), y, -((u - 0.5) * L + rake))
	for side: float in [-1.0, 1.0]:
		for i in nu: for k in nh:
			var q := [at_.call(i, k, side), at_.call(i + 1, k, side), at_.call(i + 1, k + 1, side), at_.call(i, k + 1, side)]; if side > 0.0: q.reverse()      # (30 Dec: it was inside out: one looked through the near wall at the far one, and a thing on deck stood before the hull)
			for j in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[j])
	for i in nu:      # deck, and the square stern
		var q := [at_.call(i, nh, -1.0), at_.call(i, nh, 1.0), at_.call(i + 1, nh, 1.0), at_.call(i + 1, nh, -1.0)]; for j in [0, 2, 1, 0, 3, 2]: st.add_vertex(q[j])
	for k in nh:
		var q := [at_.call(0, k, -1.0), at_.call(0, k, 1.0), at_.call(0, k + 1, 1.0), at_.call(0, k + 1, -1.0)]; for j in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[j])
	st.generate_normals(); var grey := ShaderMaterial.new(); grey.shader = load("res://look/body_surface.gdshader"); grey.set_shader_parameter("masks_in_color", false); grey.set_shader_parameter("tint", Vector3(0.62, 0.65, 0.68)); grey.set_shader_parameter("roughness_base", 0.45)
	var both: ShaderMaterial = grey.duplicate(); both.set_shader_parameter("tint", Vector3(0.10, 0.115, 0.13)); var ship := Node3D.new(); var hull := MeshInstance3D.new(); hull.mesh = st.commit(); hull.material_override = both; ship.add_child(hull)
	for q in [[Vector3(9.6, 3.0, 17.0), Vector3(0, 6.2, 9.0)], [Vector3(8.6, 2.8, 12.5), Vector3(0, 9.1, 8.0)], [Vector3(11.0, 2.7, 7.0), Vector3(0, 11.85, 5.2)], [Vector3(2.6, 3.6, 3.2), Vector3(0, 12.2, 13.0)], [Vector3(0.5, 9.0, 0.5), Vector3(0, 17.0, 7.0)], [Vector3(4.4, 0.35, 0.35), Vector3(0, 18.6, 7.0)], [Vector3(0.7, 5.5, 0.7), Vector3(0, 7.4, 23.0)], [Vector3(0.6, 0.6, 10.0), Vector3(0, 9.8, 26.0)], [Vector3(1.6, 1.3, 2.4), Vector3(0, 7.5, -21.0)]]:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[0]; m.mesh = b; m.position = q[1]; m.material_override = grey; ship.add_child(m)      # house, bridge, funnel, mast, crane, winch
	var lamp := StandardMaterial3D.new(); lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lamp.albedo_color = Color(1.0, 0.78, 0.46); lamp.disable_fog = true      # the bridge is manned: a row of lit windows and the light at the masthead give its size
	for q in [[Vector3(9.6, 0.8, 0.12), Vector3(0, 12.2, 1.66)], [Vector3(0.12, 0.8, 5.2), Vector3(5.54, 12.2, 5.2)], [Vector3(0.12, 0.8, 5.2), Vector3(-5.54, 12.2, 5.2)], [Vector3(0.6, 0.6, 0.6), Vector3(0, 21.7, 7.0)]]:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[0]; m.mesh = b; m.position = q[1]; m.material_override = lamp; ship.add_child(m)
	return ship
func _build() -> void:
	ship = stand_in()
	root.add_child(ship); SeaFloorMap.mark_mover(ship); ship.visible = _env("NOSHIP", "") == ""
	if white:      # in a sunny gale its shaded side came out bright blue (body_surface belongs under water): plain paint in sun and sky
		var sh := Shader.new(); sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled;\n#include \"res://look/sky_dome.gdshaderinc\"\nglobal uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_exposure;\nuniform vec3 tint = vec3(0.6); varying vec3 n_; varying vec3 w_;\n#include \"res://look/rock_sheet.gdshaderinc\"\nvoid vertex() { n_ = mat3(MODEL_MATRIX) * NORMAL; w_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() { vec3 n = normalize(n_) * (FRONT_FACING ? 1.0 : -1.0), sheet = rock_sheet(w_, n), c_ = mix(tint * mix(1.0, 0.55, sheet.y), vec3(0.86, 0.89, 0.90), sheet.x), L = normalize(water_sun_air), sky = sky_dome_nits(normalize(n + vec3(0.0, 0.8, 0.0))); sky = mix(sky, vec3(dot(sky, vec3(0.2126, 0.7152, 0.0722))), 0.5);\n	ALBEDO = c_ * (vec3(1.0, 0.96, 0.88) * water_sun_lux * max(dot(n, L), 0.0) / PI + sky * (0.55 + 0.45 * n.y) + dot(sky, vec3(0.3333)) * vec3(0.10, 0.22, 0.26) * (0.5 - 0.5 * n.y)) * water_exposure; }"
		for m: MeshInstance3D in ship.get_children():
			if m.material_override is ShaderMaterial: var pm := ShaderMaterial.new(); pm.shader = sh; pm.set_shader_parameter("tint", Vector3(0.150, 0.145, 0.140) if m == ship.get_child(0) else Vector3(0.42, 0.33, 0.22)); m.material_override = pm
	for i in 9: for j in 3: for k in 5:      # what floats it: its own shape in lumps, each with the volume it stands for
		var u := (i + 0.5) / 9.0; var h := (k + 0.5) / 5.0; var hw := 0.5 * B * half(u, h); var dy := (sheer(u) + DRAFT) / 5.0; var v := 2.0 * hw / 3.0 * dy * L / 9.0; if v < 0.5: continue
		buoy.points.append({"p": Vector3((j - 1) * hw * 0.66, lerpf(-DRAFT, sheer(u), h), -(u - 0.5) * L), "v": v, "r": pow(v * 0.2387, 1.0 / 3.0), "a": pow(v, 2.0 / 3.0) * 0.35}); buoy.total_volume += v
	# what the water feels of it: balls along its waterline, two abreast, and a stack of them up the bow
	for i in 11:
		var u := (i + 0.4) / 11.0; var hw := 0.5 * B * half(u, 0.55); var r := clampf(hw * 0.62, 2.0 if u > 0.7 else 1.0, 2.8)
		for y: float in ([-0.6] if u < 0.70 else [-1.6, 1.2, 4.0]): for sd: float in ([-1.0, 1.0] if hw > 1.7 else [0.0]): beads.append([Vector3(sd * (hw - r * 0.85), y, -((u - 0.5) * L + (2.2 * maxf(y / 5.0, 0.0) if u > 0.85 else 0.0))), r])
	for i in 7: for sd: float in [-1.0, 1.0]:      # and along the rail of the fore deck: a crest that comes over it wets them, and it pours off again
		var u := 0.62 + 0.055 * i; beads.append([Vector3(sd * maxf(0.5 * B * half(u, 1.0) - 0.5, 0.0), sheer(u) - 0.3, -((u - 0.5) * L + 2.6 * smoothstep(0.8, 1.0, u))), 1.15])
	if _env("TOUCH", "1") != "0": touch = SeaTouch.new(); root.add_child(touch); touch.log_on = true; touch.pool.depth = 200.0
	if white and _env("HULL", "1") != "0": hullw = HullWave.new(fft, HullWave.table((ship.get_child(0) as MeshInstance3D).mesh)); root.add_child(hullw); if hullw.wake: hullw.wake.past = float(_env("PAST", "26"))      # the water its hull throws, one joined sheet
	buoy.heave_damp = 500.0; var still := buoy.forces(Basis.IDENTITY, Vector3(0, S, 0), Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ZERO, Still.new(), 0.0); mass = still.submerged * buoy.rho
	var sw := 0.0; var sz := 0.0; for q in buoy.points: var in_ := float(q.v) * clampf((float(q.r) - float(q.p.y)) / (2.0 * float(q.r)), 0.0, 1.0); sw += in_; sz += in_ * float(q.p.z)
	com = Vector3(0, 0.6, sz / sw + 0.6); print("STORM its weight lies %.1f m behind the middle" % com.z)      # (30 Dec: over the middle of the water it displaces, and a little aft: with its weight amidships it hung 5 degrees by the bow, and its fore deck was under water all the time: no bow wave can be seen on that)
	inert = Vector3(pow(0.25 * L, 2.0), pow(0.26 * L, 2.0), pow(0.36 * B, 2.0)) * mass * 1.35      # (with the water that turns along with it)
	var dir := Basis.looking_at(course, Vector3.UP); ship.global_transform = Transform3D(dir, Vector3(0, S, 0)); vel = course * speed; print("STORM ship %.0f t, sea %s" % [mass / 1000.0, SeaSpectrum.BEAUFORT[int(_env("SEA", "11"))]])
## THING=buoy: a mooring buoy of 2.6 m instead of the ship. It lies still and the sea goes by: what foam does round a thing that floats
func _buoy() -> void:
	ship = Node3D.new(); var red := ShaderMaterial.new(); red.shader = load("res://look/body_surface.gdshader"); red.set_shader_parameter("masks_in_color", false); red.set_shader_parameter("tint", Vector3(0.55, 0.16, 0.05)); red.set_shader_parameter("roughness_base", 0.5); var grey: ShaderMaterial = red.duplicate(); grey.set_shader_parameter("tint", Vector3(0.25, 0.27, 0.30))
	for q in [[1.30, 1.30, 1.10, 0.05, red], [1.30, 0.80, 0.35, 0.775, red], [0.80, 1.30, 0.45, -0.72, grey], [0.10, 0.10, 2.3, 2.0, grey], [0.26, 0.26, 0.30, 3.2, red]]: var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.bottom_radius = q[0]; c.top_radius = q[1]; c.height = q[2]; c.radial_segments = 48; m.mesh = c; m.position.y = q[3]; m.material_override = q[4]; ship.add_child(m)
	root.add_child(ship); SeaFloorMap.mark_mover(ship); ship.position = Vector3(0, S, 0); beads = [[Vector3(0, -0.25, 0), 1.35]]; for k in 6: var a := k * TAU / 6.0; beads.append([Vector3(cos(a) * 0.80, 0.0, sin(a) * 0.80), 0.55])
	touch = SeaTouch.new(); root.add_child(touch); touch.log_on = true; touch.pool.depth = 200.0; print("STORM a buoy, sea ", SeaSpectrum.BEAUFORT[int(_env("SEA", "11"))])
## THING=rock: a rock that stands in the sea, TALL (6) m wide, its top OVER (1.6) m out of it: the white water round its foot. TOLD=balls: the sea knows it as one ball, as before 2 Jan
func _rock() -> void:
	ship = (load("res://assets/world/lagoon_baked/SB_Bommie_2.glb") as PackedScene).instantiate(); root.add_child(ship); var k := float(_env("TALL", "6")) / 3.3; var m := ShaderMaterial.new(); m.shader = load("res://tools/storm_rock.gdshader"); m.set_shader_parameter("bumps", load("res://assets/world/lagoon_baked/T_SB_Bommie_2_N.png")); m.set_shader_parameter("orm", load("res://assets/world/lagoon_baked/T_SB_Bommie_2_ORM.png")); m.set_shader_parameter("stone", load("res://assets/world/worldtex/T_Rock_Stone_BC.png")); m.set_shader_parameter("wet_y", S + 0.5)
	for q: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		if q.name == &"SB_Bommie_2": q.material_override = m; q.lod_bias = 16.0
		else: q.free()      # (the pieces it is bumped into)
	for j in 2: var foot := (ship.get_node("SB_Bommie_2") as MeshInstance3D).duplicate() as MeshInstance3D; ship.add_child(foot); foot.scale = Vector3.ONE * [1.7, 2.8][j]; foot.position.y = [-1.9, -5.4][j]; foot.rotation.y = [1.3, 2.9][j]      # (it stands on more of its kind: alone it hung in the blue)
	SeaFloorMap.mark_mover(ship); ship.scale = Vector3.ONE * k; ship.position = Vector3(0, S + float(_env("OVER", "1.6")) - 1.6 * k, 0); beads = [[Vector3(0, 0.70, 0), 1.45 * k]]
	touch = SeaTouch.new(); root.add_child(touch); touch.log_on = true; touch.pool.depth = 200.0; print("STORM a rock")
## THING=sub: the game's own small sub, afloat with its lid out of the water, under way at SPEED. The sea climbs it and pours off (SeaTouch.deck; DECK=0 = as before 2 Jan)
var hull_balls := []
func _sub() -> void:      # (dressed as tools/rain_lab.gd dresses it: glass one sees through, and the wet film of adapters/godot/wet_body.gd)
	ship = Node3D.new(); root.add_child(ship); var n := VesselRig._scene(0); ship.add_child(n); var skin := ShaderMaterial.new(); skin.shader = load("res://look/painted_shell.gdshader"); VesselRig._skin(skin, 0); var inner_ := ShaderMaterial.new(); inner_.shader = skin.shader; inner_.set_shader_parameter("dry_r", 1.13)
	var ball := ShaderMaterial.new(); ball.shader = load("res://look/ship_ball.gdshader"); ball.render_priority = 2; ball.set_shader_parameter("inner", 1.0 - VesselRig.WALL * VesselRig.SHOWN / VesselRig.WINDOW); ball.set_shader_parameter("ball_r", VesselRig.WINDOW); var within := ShaderMaterial.new(); within.shader = load("res://look/ship_ball_within.gdshader"); within.render_priority = 2; ball.next_pass = within; var lamp := ShaderMaterial.new(); lamp.shader = load("res://look/ship_lamp.gdshader")
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 << (SeaFloorMap.HERS_LAYER - 1); mi.set_instance_shader_parameter("part_at", mi.position)
		for k in mi.mesh.get_surface_count(): var nm := String(mi.mesh.surface_get_material(k).resource_name); mi.set_surface_override_material(k, {"hull": skin, "glass": ball, "lamp": lamp}.get(nm, inner_)); if nm in ["bubble", "pool", "halo", "line", "pulse"] or nm.begins_with("on_"): mi.visible = mi.mesh.get_surface_count() > 1
	(WetBody.of(ship, [skin, inner_], 0.11).drops()); (WetBody.ball(ship, [ball, within], 0.10, VesselRig.WINDOW))
	SeaFloorMap.mark_mover(ship); hull_balls = JSON.parse_string(FileAccess.get_file_as_string("res://core/m09_vessel/small_sub.json")).hull_balls; ship.global_transform = Transform3D(Basis.looking_at(course, Vector3.UP), Vector3(0, S, 0)); touch = SeaTouch.new(); root.add_child(touch); touch.log_on = true; touch.pool.depth = 200.0
func _floats(dt: float) -> void:      # it rides the waves it is small beside, a little late and softer than they are steep
	var p := ship.position; var y := sea.water_y(p.x, p.z) + float(_env("FLOAT", "0.15")); var e := 1.1; var up := Vector3(sea.water_y(p.x - e, p.z) - sea.water_y(p.x + e, p.z), 2.0 * e, sea.water_y(p.x, p.z - e) - sea.water_y(p.x, p.z + e)).normalized()
	if spin.z == 0.0: spin.z = y; p.y = y
	vel = course * speed + Vector3(0, vel.y, 0); vel.y += (22.0 * (y - p.y) - 4.0 * (vel.y - spin.y)) * dt; spin.y += ((y - spin.z) / maxf(dt, 1e-3) - spin.y) * minf(dt / 0.15, 1.0); spin.z = y; p += vel * dt; var now_ := ship.basis.y; var to := (now_ + (up - now_) * minf(dt * 2.2, 1.0)).normalized(); var ahead := (course - to * course.dot(to)).normalized(); ship.global_transform = Transform3D(Basis(ahead.cross(to), to, -ahead), p); RenderingServer.global_shader_parameter_set("ship_lens", Vector4(p.x, p.y, p.z, VesselRig.WINDOW))
func _bob(dt: float) -> void:
	var p := ship.position; var y := sea.water_y(p.x, p.z); var e := 0.9; var up := Vector3(sea.water_y(p.x - e, p.z) - sea.water_y(p.x + e, p.z), 2.0 * e, sea.water_y(p.x, p.z - e) - sea.water_y(p.x, p.z + e)).normalized()
	vel.y += (26.0 * (y - p.y) - 5.0 * (vel.y - spin.y)) * dt; spin.y += ((y - spin.z) / maxf(dt, 1e-3) - spin.y) * minf(dt / 0.15, 1.0); spin.z = y; p.y += vel.y * dt; ship.position = p
	var now_ := ship.basis.y; var to := (now_ + (up - now_) * minf(dt * 2.6, 1.0)).normalized(); ship.basis = Basis(Quaternion(Vector3.UP, to))
class Still:
	func water_y(_x: float, _z: float, _t := 0.0) -> float: return S
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

func _sail(dt: float) -> void:      # it floats as it likes; the helm holds course and speed
	var b := ship.global_basis; var f := buoy.forces(b, ship.global_position, com, vel, spin, sea, t); var acc: Vector3 = f.force / (mass * 1.15) + Vector3(0, -9.81 / 1.15, 0)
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

var view := _env("CAM", "bow")
func _aim() -> void:
	if view == "pin":      # an eye that stands still: what moves in its film is the water
		var q := _env("PIN", "0,14,0,18,0,-18,36").split_floats(","); cam.look_at_from_position(Vector3(q[0], S + q[1], q[2]), Vector3(q[3], S + q[4], q[5]), Vector3.UP); wr.set_fov(q[6])
		if wait > 0: wr.apply(cam.global_position.y)
		return
	if view.begins_with("close") and _env("CLOSE", "") != "" and t < float(_env("FROM", "0")) - 0.05: view = "trail"; _aim(); view = _env("CAM", ""); return
	if view.begins_with("close"): _close(closes[int(view.substr(5))]); return
	var c := ship.global_position; var side := course.cross(Vector3.UP); var y := maxf(sea.water_y(c.x, c.z), S - 3.0)
	var o: Array = {"bow": [course * 58.0 + side * 34.0, 13.0, course * 6.0, 3.0, 42.0], "side": [side * 74.0 + course * 8.0, 12.0, course * 6.0, 3.0, 48.0], "high": [side * 70.0 - course * 50.0, 48.0, course * 8.0, 0.0, 48.0], "low": [side * 40.0 + course * 34.0, 5.0, course * 10.0, 5.0, 60.0],
		"deck": [-course * 2.0 + side * 2.4, 14.2, course * 40.0, 4.0, 62.0], "far": [side * 210.0 + course * 60.0, 22.0, Vector3.ZERO, 6.0, 40.0], "tele": [side * 150.0 + course * 120.0, 5.0, course * 4.0, 5.0, 19.0], "long": [side * 270.0 + course * 150.0, 3.0, course * 6.0, 6.0, 12.5], "sub": [side * 6.0 + course * 4.6, 1.5, course * 0.3, 0.25, 40.0], "subback": [side * 5.0 - course * 5.6, 1.9, course * 0.3, 0.2, 40.0], "near": [side * 6.4 + course * 3.0, 3.0, Vector3.ZERO, 0.35, 46.0], "under": [-course * 84.0 + side * 20.0, -13.0, -course * 44.0, -1.0, 68.0], "wake": [-course * 78.0 + side * 16.0, 26.0, -course * 6.0, 0.0, 46.0], "trail": [-course * 165.0 + side * 52.0, 58.0, -course * 52.0, 0.0, 44.0], "bridge": [side * 60.0 + course * 60.0, 11.0, -course * 30.0 - side * 30.0, 0.0, 36.0], "swell": [side * 95.0 + course * 150.0, 5.0, course * 8.0, 7.0, 26.0], "trough": [side * 78.0 + course * 104.0, 3.2, course * 8.0, 7.0, 36.0], "trough2": [side * 95.0 + course * 150.0, 2.6, course * 8.0, 8.0, 28.0]}[view]
	var from: Vector3; var to: Vector3
	if view == "deck": from = ship.global_transform * Vector3(2.4, 14.4, 1.0); to = ship.global_transform * Vector3(0, 5.0, -60.0)
	else: from = Vector3(c.x, S, c.z) + o[0] + Vector3(0, o[1], 0); from.y = from.y if view == "under" else maxf(from.y, sea.water_y(from.x, from.z) + 0.35 * o[1]) if not view in ["long", "swell", "trough", "trough2"] else maxf((0.90 if view.begins_with("trough") else 0.55) * (sea.water_y(from.x, from.z) - S) + S + o[1], sea.water_y(from.x, from.z) + 0.6 * o[1]); to = Vector3(c.x, S, c.z) + o[2] + Vector3(0, o[3], 0)
	if _env("TURN", "") != "" and view != "deck": var mid := Vector3(c.x, 0, c.z); from = (from - mid).rotated(Vector3.UP, deg_to_rad(float(_env("TURN", "0")))) + mid; to = (to - mid).rotated(Vector3.UP, deg_to_rad(float(_env("TURN", "0")))) + mid; from.y = maxf(from.y, sea.water_y(from.x, from.z) + 0.35 * o[1])      # (round the ship, to have a bright piece of sky behind it)
	cam.look_at_from_position(from, to, Vector3.UP); wr.set_fov(o[4]); if wait > 0: wr.apply(cam.global_position.y)

## a look from close by at a spot one has seen in the trail's picture: [across, down (0..1 of that picture), m away, m over the water there, degrees round it, width of view]. In LIVE: "close": [[...], ...] and "cams": ["close0", ...]. In a film: CLOSE='[[...]]' CAM=close0; the eye then rides the sea there as a gull would, a little late
var closes: Array = JSON.parse_string(_env("CLOSE", "[]")); var spot := {}; var ride := Vector2.INF
func _find(q: Array) -> void:
	if not spot.has([q[0], q[1]]):
		var was := view; view = "trail"; _aim(); view = was; var sz := Vector2(root.size); var o := cam.project_ray_origin(Vector2(q[0], q[1]) * sz); var d := cam.project_ray_normal(Vector2(q[0], q[1]) * sz); var r := 5.0
		while r < 900.0 and (o + d * r).y > sea.water_y((o + d * r).x, (o + d * r).z): r += 0.25
		spot[[q[0], q[1]]] = [o + d * r, Vector3(-d.x, 0, -d.z).normalized()]
## GIRL=1 (GIRL=over: from above and behind her; JETS=1 her jets) (with CLOSE, CAM=close0): she swims there, over the sea's own hills, seen by the game's camera behind her. Her way: the first close spot's degrees. AO_GIRL_BODY=girl
class GirlSea:
	var level := LagoonWaterField.SURFACE_Y; var of: Object
	func water_y(x: float, z: float, _t := 0.0) -> float: return of.water_y(x, z)
	var v := Vector3.ZERO
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
	## a wave carries the water round, up its back and down its front, and whoever lies in it (FftSea.drift_at; asked once a step). Still water under great waves let them wash over her, two metres deep
	func carry(p: Vector3) -> void: var f := FftSea._published as FftSea; if f != null: v = f.drift_at(p.x, p.z)
var rig: ActorRig; var gcam: Camera3D; var gsea := GirlSea.new(); var gyaw := 0.0
func _girl(dt: float) -> void:
	var q: Array = closes[0]
	if rig == null:
		_find(q); var p: Vector3 = spot[[q[0], q[1]]][0]; var b: Vector3 = (spot[[q[0], q[1]]][1] as Vector3).rotated(Vector3.UP, deg_to_rad(q[4])); gsea.of = sea; gyaw = atan2(b.x, b.z)
		p += b * float(q[2]); rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(p.x, sea.water_y(p.x, p.z) - 1.3, p.z), true); gcam = load("res://adapters/godot/camera_rig.gd").new(); gcam.probe_enabled = false; gcam.body = rig.body; gcam.current = false; root.add_child(gcam); cam.current = true
	gsea.carry(rig.body.global_position); if rig.body.started: rig.body.motor.swimmer.pos += gsea.v * dt; rig.body.global_position += gsea.v * dt      # (her own swimming goes on in water that moves. The motor's current is a gentle push, and too weak for this)
	var k = load("res://core/m01_input/input_packet.gd").new(); k.cam_yaw = gyaw; k.cam_pitch = -0.10; k.move = Vector2(0, float(_env("STICK", "0.6"))); k.thrust = float(_env("JETS", "0")); rig.tick(dt, k, gsea, t)
	if t < float(_env("FROM", "0")) - 0.25: var s_ = rig.body.motor.swimmer; var up := sea.water_y(s_.pos.x, s_.pos.z) + 0.10 - float(s_.pos.y); s_.pos.y += up; rig.body.global_position.y += up; s_.vel.y = 0.0      # (the sea's height is known only once a picture is drawn: until shortly before the film she is set on it, then she is left to herself)
	gcam.lie = rig.lie_share(); gcam.lie_line = rig.lie_line(); gcam.stand = rig.stand_share(); gcam.yaw = gyaw; gcam.pitch = -0.10; gcam.tick(dt, rig.eye_point(), Vector2.ZERO, sea.water_y(gcam.global_position.x, gcam.global_position.z)); rig.draw(1.0)      # (the water where the lens is: told the still level, it was pushed aside each time it passed that height in the air)
	if touch and not rig.pose.is_empty(): touch.her(rig.pose, dt, t, sea.water_y)      # (as the game does: rings and foam round her, and the light bends at the water she lies in. Untold, it bent metres lower and her pack was seen twice)
	if tick % 20 == 0: var e := rig.eye_point(); var hd: Vector3 = (rig.pose.headMat as Transform3D).origin; var g := gcam.global_position; print("GIRL t %.2f eye %s, %.2f over the water, her drawn head %.2f, her feet %.2f; the eye behind her %.2f m off, %.2f over the water there, pitch %.0f, step %s" % [t, e.snappedf(0.01), e.y - sea.water_y(e.x, e.z), hd.y - sea.water_y(hd.x, hd.z), rig.capsule.centre.y - rig.capsule.half_len - sea.water_y(hd.x, hd.z), Vector2(g.x - e.x, g.z - e.z).length(), g.y - sea.water_y(g.x, g.z), rad_to_deg(cam.global_rotation.x), fft.time_s])

func _close(q: Array) -> void:
	if rig != null and _env("GIRL", "") == "over":      # from above and behind her: the trail she leaves
		var e := rig.eye_point(); var f_ := -Vector3(sin(gyaw), 0, cos(gyaw)); var c_ := e - f_ * 6.5 + f_.cross(Vector3.UP) * 2.2 + Vector3(0, 4.6, 0); c_.y = maxf(c_.y, sea.water_y(c_.x, c_.z) + 2.2); cam.look_at_from_position(c_, e - f_ * 1.5, Vector3.UP); wr.set_fov(55.0); return
	if rig != null:
		var g := gcam.global_transform; var over := sea.water_y(g.origin.x, g.origin.z) + 0.45; var low_ := smoothstep(0.35, 0.0, g.origin.y - over); g.origin.y = maxf(g.origin.y, over); g = g.interpolate_with(g.looking_at(rig.eye_point() + Vector3(0, 0.1, 0), Vector3.UP), low_)
		cam.global_transform = g; wr.set_fov(gcam.fov); return
	_find(q)
	var p: Vector3 = spot[[q[0], q[1]]][0]; if _env("CLOSE", "") != "": p.y = sea.water_y(p.x, p.z)
	var b: Vector3 = (spot[[q[0], q[1]]][1] as Vector3).rotated(Vector3.UP, deg_to_rad(q[4])); var f := p + b * float(q[2]); f.y = maxf(sea.water_y(f.x, f.z), p.y - 1.5) + float(q[3])
	if _env("CLOSE", "") != "": ride = Vector2(f.y, p.y) if ride == Vector2.INF else ride.lerp(Vector2(f.y, p.y), float(_env("RIDE", "0.05"))); f.y = maxf(ride.x, sea.water_y(f.x, f.z) + 0.5 * float(q[3])); p.y = ride.y; cam.look_at_from_position(f, p, Vector3.UP); wr.set_fov(q[5])
	else: cam.look_at_from_position(f, p, Vector3.UP); wr.set_fov(q[5]); print("LIVE close %s: at %s, the water there %.1f, the eye %s" % [q, p.snappedf(0.1), p.y - S, f.snappedf(0.1)])
	if wait > 0: wr.apply(cam.global_position.y)

## LIVE=folder: one sea held still and looked at again and again while its shaders are being written (seconds instead of a minute each time). Put a line of JSON in folder/go: {"name": "a", "cams": ["bridge", "swell"],
## "sea": {changes to the sea's record}, "at": seconds of sea before it is held, "foam": 0|1, "spray": 0..1}; its pictures are folder/a_bridge.png. {"quit": 1} ends it
const LIVE_FILES := ["sea_waves.gdshaderinc", "shader_numbers_sea.gdshaderinc", "sea_foam_shade.gdshaderinc", "sea_foam_lace.gdshaderinc", "spray_shreds.gdshaderinc", "sea_touch_white.gdshaderinc", "sea_top.gdshader", "sea_spray.gdshader", "sea_spray_haze.gdshader", "splash_mist.gdshader", "splash_drops.gdshader", "splash_sheet.gdshader", "white_water.gdshaderinc", "spray_parcels.gdshader", "spray_haze_air.gdshaderinc", "hull_wave.gdshader", "sea_touch.gdshaderinc", "boil_foam.gdshaderinc", "foam_cloud.gdshaderinc"]
var hold := float(_env("HOLD", "0"))      # with a ship: it sails until then and is held with its water in the air. {"run": 1.5} lets it go on so long
var seen_ := {}; var job := {}; var jobs: Array = []; var idle := 0
func _live() -> bool:
	var dir := _env("LIVE", ""); var go := dir + "/go"
	if job.is_empty() and jobs.is_empty():
		RenderingServer.render_loop_enabled = false; OS.delay_msec(300); if not FileAccess.file_exists(go): return false
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(go)); DirAccess.remove_absolute(go); if not o is Dictionary: print("LIVE cannot read that"); return false
		if o.has("quit"): quit(); return true
		if hullw and o.has("jet"): var j_: Array = o.jet; hullw.jet = Vector4(j_[0], j_[1], j_[2], j_[3])      # the hull's sheet: its numbers, and "remake" reads its program anew
		if hullw and o.has("more"): var m_: Array = o.more; hullw.more = Vector4(m_[0], m_[1], m_[2], m_[3])
		if hullw and hullw.wake and o.has("law"): var w_: Array = o.law; hullw.wake.law = Vector4(w_[0], w_[1], w_[2], w_[3]); hullw.wake.law2 = Vector4(w_[4], w_[5], w_[6], w_[7])      # the wake's: goes for what is sailed from here on
		if SeaWater.now and o.has("sealaw"): var w_: Array = o.sealaw; var s_ := SeaWater.now; s_.law = Vector4(w_[0], w_[1], w_[2], w_[3]); s_.law2 = Vector4(w_[4], w_[5], w_[6], w_[7]); s_.rolls = w_[8]      # the open sea's water, the same way; "again" reads its program anew
		if SeaWater.now and o.has("again"): SeaWater.now.again()
		if hullw and o.has("dump"): hullw.dump(o.dump)
		if o.has("close"): closes = o.close
		if o.has("skin"): WhiteWater._skin.erase(o.skin); for m: ShaderMaterial in [wr._surface.top_mat, wr._surface.under_mat, wr._surface.under_map_mat]: m.set_shader_parameter("ww_skin", WhiteWater.skin(o.skin))      # (the close foam's tile, read anew)
		if hullw and o.has("remake"): hullw._pipe = RID(); hullw.on = true; hullw._first = true
		if o.has("run"): hold = t + float(o.run); print("LIVE saved nothing: runs to %.1f" % hold); return false
		for f: String in LIVE_FILES:
			var path := "res://look/" + f; if not FileAccess.file_exists(path): continue
			var c := FileAccess.get_file_as_string(path); if seen_.get(path, "") == c: continue
			if seen_.has(path) or bool(o.get("all", false)): load(path).code = c
			if (seen_.has(path) or bool(o.get("all", false))) and SeaTouch._wet.has(load(path)): SeaTouch._wet[load(path)].code = c.replace("shader_type spatial;", "shader_type spatial;\n#define SEA_TOUCH")      # (its second program too, the one worn while a body breaks the surface)
			seen_[path] = c
		if white: white.like.shader = SeaTouch.coat(WhiteWater.coat("WHITE_HOLE"))      # (what the fair gale wears is made out of the file)
		if o.has("hide"): for k in 3: (touch.get_child(k) as Node3D).layers = 0 if (o.hide as String).contains("dsm"[k]) else 1 << 3      # hide: "d" drops, "s" sheet, "m" mist of what a body throws
		var sp: Node = wr._surface.get("spray") if "spray" in wr._surface else null; if sp == null: for q in wr._surface.get_children(): if q is SeaSpray: sp = q
		if sp: sp.amount = float(o.get("spray", 1.0)); sp.haze_amount = float(o.get("haze", o.get("spray", 1.0)))
		if o.has("sea") or o.has("at"): var p := fft.params.duplicate(); p.merge(o.get("sea", {}), true); fft.set_params(p); fft.foam.jt2 = 1.0 - (1.0 - fft.foam.jt2) * float(o.get("bar", 1.0)); fft.foam.jt = 1.0 - (1.0 - fft.foam.jt) * float(o.get("bar", 1.0)); fft.time_s = 60.0 + float(o.get("shift", 0.0)); fft.preroll(float(o.get("at", 16.0)), 1.0 / 8.0); fft.step_now(); _cover()
		ShaderNumbers.put("sea_foam_on", float(o.get("foam", 1.0)))
		for v: String in o.get("cams", [view]): jobs.append({"file": "%s/%s_%s.png" % [dir, o.get("name", "a"), v], "view": v})
	if job.is_empty(): job = jobs.pop_front(); idle = 0; view = job.view; root.scaling_3d_scale = 1.0; _aim(); RenderingServer.render_loop_enabled = true; return false
	idle += 1; if idle < 4: return false
	root.get_texture().get_image().save_png(job.file); print("LIVE saved ", job.file); job = {}; return false

func _cover() -> void:      # how much of the sea is white, how much breaks now (Monahan: some .45 with the old foam; Brumer: .047 breaking)
	var f := fft.read_foam(); var a := 0.0; var b := 0.0; var y := 0; var c := 0
	for i in range(0, f.size(), 4 * 7): a += f[i]; b += f[i + 1]; c += 1; y += 1 if f[i + 2] < 2.5 else 0
	print("LIVE sea Hs %.1f, foam %.2f, breaking %.3f, broke in the last 2.5 s %.3f" % [fft.moments.hs, a / c, b / c, float(y) / c])

func _process(_d: float) -> bool:
	if _env("LIVE", "") != "" and wait <= 0:
		if tick % 10 == 0 and FileAccess.file_exists(_env("LIVE", "") + "/now"): DirAccess.remove_absolute(_env("LIVE", "") + "/now"); hold = t; print("LIVE held at %.1f" % t)      # (an empty file folder/now holds her where she is, before HOLD)
		if t >= hold: return _live()
		if at.is_empty(): at.append(1e9)
	if wait > 0:
		wait -= 1; root.scaling_3d_scale = 1.0 if wait < 2 else 0.2      # (thirty pictures nobody sees: small ones, a minute and more each start)
		if wait == 10: var sun: Vector3 = wr.agx_fx.sun_dir; var look := -cam.global_basis.z; print("STORM looks at %.0f deg, the sun is at %.0f" % [rad_to_deg(atan2(look.z, look.x)), rad_to_deg(atan2(sun.z, sun.x))]); print("STORM sun %.0f lux on the key light, cloud lets %s of the beam through" % [wr.light.light_intensity_lux, wr.sky_mat.get_shader_parameter("sky_oc_beam")])
		root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); if wait == 20: fft.set_process(false); fft.preroll(float(_env("PRE", "14")), 1.0 / 8.0); fft.step_now()
		if wait == 20 and _env("SPRAY", "") != "": for q in wr._surface.get_children(): if q is SeaSpray: q.amount = float(_env("SPRAY", "1")); q.haze_amount = q.amount
		_aim(); return false
	if shown and tries > 1:      # TRY=n: every picture n times, with sea_try 0 .. n - 1 (a number SWAP's text reads): what a line does, seen in the very same water
		if try_ == 0 and n == 0: for k in tries: DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/storm") + str(k))
		root.get_texture().get_image().save_png("%s%d/s%04d.png" % [_env("OUT", "/tmp/storm"), try_, n]); try_ = (try_ + 1) % tries; RenderingServer.global_shader_parameter_set("sea_try", float(try_)); if try_ > 0: return false
	if shown:
		root.get_texture().get_image().save_png("%s/s%04d.png" % [_env("OUT", "/tmp/storm"), n]); if touch and touch.wash and _env("POOL", "") != "": touch.wash.dump("%s/p%04d.bin" % [_env("OUT", "/tmp/storm"), n])
		n += 1; shown = false; print(hullw.told() if hullw else "", " rows %d fly %d " % [touch.thrown, touch._fly] if touch else "", "STORM t %.2f after %d s, ship %s nose %.1f deg over %.1f deg" % [t, Time.get_ticks_msec() / 1000, ship.global_position.snappedf(0.1), rad_to_deg(asin(-ship.global_basis.z.y)), rad_to_deg(asin(ship.global_basis.x.y))]); if every == 0: at.pop_front()
		if (every == 0 and at.is_empty()) or (every > 0 and t > to_): _told(); quit(); return true
	var due: float = at[0] if every == 0 else from_ + n * every / 60.0; var soon := due - t < (1.5 if _env("LEAN", "") != "" else 2.5) / 60.0; var draw := soon or (tick + 1) % step < 2; SeaSurface.plain = due - t > 0.35; RenderingServer.render_loop_enabled = draw; root.scaling_3d_scale = 1.0 if soon else 0.2      # (the height the ship floats on comes back only with a drawn picture: with none drawn before FROM it rode a sea that stood still, 4 m too high and heeled over by 17 degrees. Those before are small)
	if tick % 30 == 0 and _env("CLOCK", "") != "": print("CLOCK t %.1f after %.1f s" % [t, Time.get_ticks_msec() / 1000.0])
	if hullw and tick % 30 == 0: print("t %.1f nose %.1f " % [t, rad_to_deg(asin(-ship.global_basis.z.y))], hullw.told())
	tick += 1; fft.time_s = fmod(fft.time_s + 1.0 / 60.0, SeaSpectrum.T_REPEAT); fft.foam_eye = Vector2(cam.global_position.x, -cam.global_position.z)
	if tick % step == 0 or due - t < 1.5 / 60.0: fft.step_now(); RenderingServer.force_sync()      # (the sea is worked out on the CPU here, most of a second a step: every STEP ticks, and for each picture saved)
	if _env("THING", "ship") == "buoy": _bob(1.0 / 60.0)
	elif _env("THING", "ship") == "sub": _floats(1.0 / 60.0)
	elif _env("THING", "ship") == "rock": pass
	else: _sail(1.0 / 60.0)
	t += 1.0 / 60.0
	if hullw: hullw.move(ship.global_transform, vel, spin)
	if _env("GIRL", "") != "" and t > from_ - 1.5: _girl(1.0 / 60.0)
	if touch and _env("THING", "ship") == "rock" and _env("TOLD", "") != "balls": touch.stone("ship", ship, 1.0 / 60.0, t, sea.water_y); touch.tick(1.0 / 60.0, t)
	elif touch and _env("THING", "ship") == "sub":
		touch.hull("ship", ship.global_transform, hull_balls, 1.0 / 60.0, t, sea.water_y); if _env("DECK", "1") != "0": touch.deck("ship", ship, vel, sea.water_y, hull_balls)
		touch.tick(1.0 / 60.0, t)
	elif touch:
		var p := PackedVector3Array(); var r := PackedFloat32Array(); var v := PackedFloat32Array(); for q in beads: p.append(ship.global_transform * (q[0] as Vector3)); r.append(q[1]); v.append(4.18879 * pow(q[1], 3.0) * 0.30)
		touch.move("ship", p, r, v, 1.0 / 60.0, t, sea.water_y); if _env("THING", "ship") == "ship" and _env("DECK", "1") != "0": touch.deck("ship", ship, vel, sea.water_y)
		touch.tick(1.0 / 60.0, t)
	var up_ := rad_to_deg(asin(-ship.global_basis.z.y)); nose = Vector2(minf(nose.x, up_), maxf(nose.y, up_)); _aim(); if due - t < 0.5 / 60.0: shown = true
	return false
