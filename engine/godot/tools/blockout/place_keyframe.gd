## A place's key frame, shot in the game (Gary 24 Dec 2026: "Place will only be called finished when key frame is good, matching in quality of the blender key frames").
## The level stands as she swims it; only the camera is the picture's, and the picture's guests are put where the Blender scene has them.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/blockout/place_keyframe.gd -- --shot world_dress/keyframes/canyons.json --out DIR [--size W H] [--settle N]
## The shot (metres, the picture's own frame: x right, y away, z up from its floor):
##   level     the level's record                 origin, turn   where the picture's zero lies in the level (x east, y north, z up from the water) and the compass way it looks (90 = east)
##   camera    {"at", "look", "wide": view angle across, degrees, "lens", "focus": the film camera's lens, WorldRoot.LENS_MM and LENS_FOCUS_M; left out = none}
##   hour      the hour the level opens at; left out = its own
##   clock     the sea's clock at the picture, s: which lines of light lie where (tools/light_truth/net_moment.gd); left out = as it comes
##   giants    [{"species", "at", "face", "up", "span": tip to tip, "beat": where in its stroke, 0 to 1}]
##   girl      {"file": her posed form (.raw: tools/blockout/coral_trees_bake.gd's kind), "at", "up", "face"}: a stand-in for pictures, not the player's body
##   fish      [{"file": a fish, "tint": [r, g, b] or none, "at": [[x, y, z, the way its nose points x, y, z, length], ...]}]
##                "her", "lamp", "fish": the light on the --cast's girl and fish, see _cast_light
## --cast PACK: the picture's own girl and posed fish from a key frame pack (PACK/scene.json), stood as tools/keyframe_stage.gd stands them; needs GIRL=PACK/girl/girl.bin and LEVELS=0
##   guests    ["girl", "hero", "snaps", ...]: which of them (groups of the pack's scene); who lives in the level itself stays out
## --tries FILE: [{"name", "hour", "sun": {}, "water": {}, "ray": {shader value: number}, "global": {shader global: number or four}, "camera": {what differs from the picture's own}, "coral": {number of the corals' skin: value}}, ...]: the same picture again under other light, laid over the level's own, one file each after --again N frames (the bounced light needs about 50 to come to rest); no loading twice
## --live S: after the last try wait up to S seconds for <out>/next.json, more tries of the same form (write it under another name, then rename it)
extends SceneTree

var a := {"--shot": "", "--out": "/tmp/keyframe", "--settle": "40", "--tries": "", "--again": "50", "--cast": "", "--live": ""}; var size_ := Vector2i(960, 540)
var g: GameRoot; var m: KitPlay; var S: Dictionary; var n := 0; var F := Transform3D(); var tries := [{}]; var shot := 0; var rays: Array[GiantSwimmer] = []

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	root.size = size_; DirAccess.make_dir_recursive_absolute(a["--out"])
	S = JSON.parse_string(FileAccess.get_file_as_string(a["--shot"]))
	if a["--tries"] != "": tries = JSON.parse_string(FileAccess.get_file_as_string(a["--tries"]))
	m = KitPlay.new(); m.g = KitPlay.make_game(S.level); g = m.g; if S.get("girl", {}).has("swims"): g.input_source = _pad
	root.add_child.call_deferred(m)
	if S.has("hour"): g.start_hour = float(S.hour)      # the place opens at the picture's hour, so who lives there is where it is then (a jump of the clock moves only the light)
	var o: Array = S.origin; F = Transform3D(Basis(Vector3.UP, -deg_to_rad(float(S.turn))), Vector3(o[0], o[2] + LagoonWaterField.SURFACE_Y, -o[1]))

func p(q: Array) -> Vector3: return F * Vector3(q[0], q[2], -q[1])
func d(q: Array) -> Vector3: return (F.basis * Vector3(q[0], q[2], -q[1])).normalized()
func stand(front: Vector3, up: Vector3) -> Basis:      # -z looks to the front
	var z := -front.normalized(); var x := up.cross(z).normalized(); return Basis(x, z.cross(x), z)

func _coral(t: Dictionary) -> void:
	for k in t.get("coral", {}):
		for q in ReefCell._mats: ProgramFit.set_value(q, k, t.coral[k])
	var fs = g.level.get("forest")
	for k in t.get("skin", {}): if fs != null and fs._skin != null: fs._skin.set_shader_parameter(k, Vector2(t.skin[k][0], t.skin[k][1]) if t.skin[k] is Array else t.skin[k])      # the living skin of a place's own corals: "skin": {"life_k": 0}
	if t.has("life") and fs != null:      # "life": {"own": the level's life.res, "as": another file of the same corals, or the same one to go back}: the same places in another paint (tools/blockout/coral_depth.gd)
		if _was.is_empty():
			var k0: Dictionary = load(t.life.own).get_meta("kit")
			for k in k0:
				for c in k0[k].mesh.size(): _was[k0[k].mesh[c]] = [k, c]
		var kit: Dictionary = load(t.life.as).get_meta("kit")
		for b in fs._beds:
			for mi in b.draw:
				var who: Array = mi.get_meta("who", _was.get(mi.multimesh.mesh, [])); mi.set_meta("who", who)
				if not who.is_empty(): mi.multimesh.mesh = kit[who[0]].mesh[who[1]]
	if t.has("hers"):      # "hers": {"suit": {"form_k": 0.5}}: other values on the game's own girl, part by part (adapters/godot/girl_model.gd FINISH); they stay for the tries after it
		for w in root.find_children("*", "", true, false):
			if not w.has_method("put_finish"): continue
			var q := {}
			for part in t.hers:
				q[part] = {}
				for k in t.hers[part]: var v: Variant = t.hers[part][k]; q[part][k] = Vector3(v[0], v[1], v[2]) if v is Array else v
			w.put_finish(q); print("HERS ", w.name, q)
	if t.has("stone"):      # "stone": {"begins": "cave", "tile": path before _c.png, any value of look/rock_surface.gdshader}: another skin on the walls whose names begin so ("named": "v8_head_*" = the reusable rocks)
		var c := DressCell.new()
		for w in root.find_children(t.stone.named if t.stone.has("named") else "Rock_%s*" % t.stone.begins, "MeshInstance3D", true, false):
			var q := w.material_override as ShaderMaterial; if q == null: continue
			for k in t.stone:
				if k == "tile": q.set_shader_parameter("wide_c", _tex(c, t.stone.tile + "_c.png", false)); q.set_shader_parameter("wide_top", _tex(c, t.stone.tile + "_c.png", false)); q.set_shader_parameter("wide_n", _tex(c, t.stone.tile + "_n.png", true))
				elif not k in ["begins", "named"]: q.set_shader_parameter(k, t.stone[k])
		c.free()
var _texs := {}
var _was := {}
func _tex(c: DressCell, f: String, bent: bool) -> Texture2D:
	if not _texs.has(f): _texs[f] = c._image_tex(f, bent)
	return _texs[f]

func _process(_d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if n == 0: _cast(); root.use_taa = true; root.size = size_      # (the window opens at the project's own size)
	n += 1
	var c: Dictionary = S.camera.merged(tries[mini(shot, tries.size() - 1)].get("camera", {}), true); var fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(c.wide)) * 0.5) * size_.y / size_.x))
	WorldRoot.LENS_MM = float(c.get("lens", WorldRoot.LENS_MM)); WorldRoot.LENS_FOCUS_M = float(c.get("focus", WorldRoot.LENS_FOCUS_M))
	g.cam.fov = fov; g.world_root.set_fov(fov); g.cam.global_position = p(c.at); g.cam.look_at(p(c.look), Vector3.UP)
	if S.has("girl") and S.girl.has("swims"): _swim_her()
	elif S.has("girl"): var b = g.girl.body; b.global_position = p(S.girl.at); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.started = false      # who lives there asks how far off she is: 60 m away the sharks were not drawn
	if n == 1: _light(tries[0]); _coral(tries[0]); _cast_light.call_deferred(tries[0])      # (her maker's own numbers are laid at the end of this frame)
	var sea = tries[shot].get("clock", S.get("clock"))      # (a try may name another moment of the sea)
	if sea != null and g.world_root._surface: g.world_root._surface.fft.time_s = float(sea) - maxi(int(a["--settle"] if shot == 0 else a["--again"]) - n, 0) * _d      # so the picture falls on it
	if n == (16 if shot == 0 else 3): print("sky over the eye %.2f, silt %.2f" % [g.sky_share.seen if g.sky_share else 1.0, g.world_root.scat_k]); g.world_root.apply(_eye_y())      # as in play, where the clock runs on: what stands over her has its say in the water
	if n == 8 and shot == 0: g.world_root.apply(_eye_y())      # the clock stands here: the first light was worked out before the eye had come to its place (in play the clock runs on and does it)
	if n == (int(a["--settle"]) if shot == 0 else int(a["--again"])): RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
	if n > (int(a["--settle"]) if shot == 0 else int(a["--again"])) + 1:
		shot += 1
		if shot >= tries.size(): return true
		_light(tries[shot]); _coral(tries[shot]); _cast_light(tries[shot]); n = 1
	return false

## the eye's own height, as in play (game_root.gd _world_phase). Until 25 Dec a fixed -1 m: every picture had the light, haze and grade of an eye 3.4 m down
func _eye_y() -> float: return g.cam.global_position.y - (g.world_root._surface.fft.height_at(g.cam.global_position.x, g.cam.global_position.z) if g.world_root._surface else 0.0)

var she: MeshInstance3D
var guests: SceneTree      # the key frame stage, asked only for the cast it knows how to dress; it draws nothing itself
func _light(t: Dictionary) -> void:
	if she != null: var q: Dictionary = S.girl.duplicate(); q.merge(t.get("girl", {}), true); _stand_girl(q)      # a try may turn or move her: {"girl": {"at", "up", "face"}}
	var own: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/%s.json" % m.g.kit_level.light)) if m.g.kit_level.has("light") else {}
	var both := {}
	for k: String in ["sun", "water"]: both[k] = own.get(k, {}).duplicate(); both[k].merge(m.g.kit_level.get(k, {}), true); both[k].merge(t.get(k, {}), true)      # the light's file, over it the level's own, over it the try's
	both.rooms = own.get("rooms", []).duplicate(true); for q: Dictionary in both.rooms: q.water.merge(t.get("water", {}), true)      # what a try says counts in every room
	WorldRoot.set_light(both, BlockoutLevel.light_frame(LagoonWaterField.SURFACE_Y), m)
	if t.has("hour"): g.clock.set_hours(float(t.hour) + (g.clock.hours - fposmod(g.clock.hours, 24.0))); g.world_root.hours = g.clock.hours
	g.world_root.apply(_eye_y())      # the sun, the shade and the place's grid all follow at once: without it the next try kept part of the last one's light
	for k: String in t.get("global", {}): RenderingServer.global_shader_parameter_set(k, Vector4(t.global[k][0], t.global[k][1], t.global[k][2], t.global[k][3]) if t.global[k] is Array else t.global[k])
	if t.has("deep"):
		var roof := g.find_child("SkyShare", true, false)
		if roof != null: roof.deep = float(t.deep)
		if g.world_root.place_light != null: g.world_root.place_light.deep = float(t.deep)
	for r in rays:
		for k: String in t.get("ray", {}): r.skin.set_shader_parameter(k, Vector3(t.ray[k][0], t.ray[k][1], t.ray[k][2]) if t.ray[k] is Array else t.ray[k])
	if not g.world_root.state.is_empty(): var s := F.basis.inverse() * WorldRoot.to_godot(g.world_root.state.sun.dir); print("sun in the picture's frame, in the air: right %.2f, away %.2f, up %.2f" % [s.x, -s.z, s.y])

## a try's own light on the --cast's girl and fish: {"her": ["suit,jacket:own_fill 0.6", ...], "lamp": [energy of each lamp in her visor], "fish": ["hero all caustic_strength 2", ...]}: a line of hers as in her
## knobs.txt (pieces whose name begins so : value of their shader), a line of theirs as in FISH_LOOK (tools/keyframe_stage.gd). Every try names each number it means to change: what the last one set stays
func _cast_light(t: Dictionary) -> void:
	if guests == null: return
	for l: String in t.get("her", []):
		var w := l.split(" ", false); var who := w[0].get_slice(":", 0).split(","); var v: Variant = float(w[1]) if w.size() < 4 else Vector3(float(w[1]), float(w[2]), float(w[3])); var hit := 0
		for c in guests.her.get_children(): if c is MeshInstance3D and c.material_override is ShaderMaterial and Array(who).any(func(k: String) -> bool: return str(c.name).begins_with(k)): c.material_override.set_shader_parameter(w[0].get_slice(":", 1), v); hit += 1
		if hit == 0: push_error("no piece of hers for: " + l)
	for i in t.get("lamp", []).size(): var c = guests.her.find_children("*", "OmniLight3D", false, false)[i] as OmniLight3D; c.light_energy = float(t.lamp[i])
	for l: String in t.get("fish", []):
		var w := l.split(" ", false); var skins: Dictionary = guests.coats.get(guests.COATS.get(w[0], ""), {})
		for k: String in skins: if k == w[1] or w[1] == "all": ProgramFit.set_value(skins[k], w[2], float(w[3]) if w.size() < 6 else Vector3(float(w[3]), float(w[4]), float(w[5])))

func _pad(_t: float): var inp = preload("res://core/m01_input/input_packet.gd").new(); inp.move = Vector2(0, 1.0); return inp

## The girl of the game herself, swimming through the picture: "girl": {"swims": [x, y, z where she comes from], "at": [where she is when it is taken], "speed": m/s}; a try may name others.
## Her own strokes, hair and suit; only her way is given, so she is where the picture wants her at its last frame.
func _swim_her() -> void:
	var q: Dictionary = S.girl.merged(tries[mini(shot, tries.size() - 1)].get("girl", {}), true); var b = g.girl.body; var to := p(q.at); var way := (to - p(q.swims)).normalized(); var v := float(q.get("speed", 1.1))
	var left := maxi(int(a["--settle"] if shot == 0 else a["--again"]) - n, 0)
	if shot > 0 and tries[mini(shot, tries.size() - 1)].get("still", false): paused = true; return      # "still": true in a try: she keeps the pose of the try before it. Without it her pose differs from try to try, and a look compared so is not compared (2 Jan 2027)
	paused = left <= 12 and n > 20      # everybody holds still for the last frames: the picture is gathered over several, and what moves gets a ragged edge
	if paused: return
	b.global_position = to - way * v * maxi(left - 12, 0) / 30.0; b.velocity = way * v; b.motor.mode = b.motor.Mode.SWIM; b.motor.swimmer.vel = way * v; b.motor.swimmer.yaw = atan2(-way.x, -way.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw
	for k: String in ["pitch", "target_pitch"]: if k in b.motor.swimmer: b.motor.swimmer.set(k, asin(way.y))

func _stand_girl(q: Dictionary) -> void: she.global_transform = Transform3D(stand(-d(q.face), d(q.up)), p(q.at))

func _cast() -> void:
	g.mounts.set_mount("camera", false); g.girl.visible = S.get("girl", {}).has("swims")
	# her body stays where she is, out of the picture, so that the level's animals behave as when nobody is there
	for q in S.get("giants", []):
		var s := GiantSwimmer.new(); s.species = q.species; s.paused = true; g.add_child(s)
		s.scale_k = 1.0; var k := float(q.span) / float(s.prof.span); s.set_physics_process(false)
		s.global_transform = Transform3D(stand(d(q.face), d(q.up)).scaled_local(Vector3.ONE * k), p(q.at)); s._swim(TAU * float(q.get("beat", 0.0)) / s.omega); rays.append(s); SeaFloorMap.mark_mover(s)
	if S.has("girl") and not S.girl.has("swims"):
		var q: Dictionary = S.girl; var mi := MeshInstance3D.new(); mi.mesh = _raw(q.file); mi.material_override = _paint(); mi.material_override.set_shader_parameter("tier_tint", Vector3(q.tint[0], q.tint[1], q.tint[2]) if q.has("tint") else Vector3.ONE); g.add_child(mi)      # (not marked as a mover: her stand-in paint reads the movers' shade map, so she lay in her own shadow, never in the sun, 24 Dec)
		she = mi; _stand_girl(q)      # her maker lets her look to -y, that is to +z here
	for q in S.get("fish", []): _fish(q)
	if a["--cast"] != "":
		var h := Node3D.new(); g.add_child(h); h.global_transform = F; guests = load("res://tools/keyframe_stage.gd").new()
		var e: Array = S.camera.at; guests.guests(h, a["--cast"], Vector3(e[0], e[2], -e[1]), S.get("guests", ["girl", "hero"]))

func _raw(f: String) -> ArrayMesh:
	var h := FileAccess.open(f, FileAccess.READ); var nv := h.get_32(); var ni := h.get_32(); var b := []; b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = h.get_buffer(nv * 12).to_vector3_array(); b[Mesh.ARRAY_NORMAL] = h.get_buffer(nv * 12).to_vector3_array(); var c := h.get_buffer(nv * 16).to_color_array(); for k in c.size(): c[k].a = 0.6
	b[Mesh.ARRAY_COLOR] = c; b[Mesh.ARRAY_INDEX] = h.get_buffer(ni * 4).to_int32_array()
	var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); return o

func _paint() -> ShaderMaterial:
	var code := FileAccess.get_file_as_string("res://look/seabed_surface.gdshader").replace("cull_back", "cull_disabled"); var sh := Shader.new(); sh.code = code
	var o := ShaderMaterial.new(); o.shader = sh; o.set_shader_parameter("roughness_base", 0.7)
	for q: Array in [["sheet_k", 1.0], ["sheet_trans", 0.12], ["sheet_cov", 1.0], ["sheet_cov_far", 1.0]]: o.set_shader_parameter(q[0], q[1])      # her padded suit lets some of the light behind it through, as in the picture
	return o

func _fish(q: Dictionary) -> void:
	if String(q.file).ends_with(".res"):      # a body of the game, one unit long, nose to -z
		var body: Mesh = load(q.file); var skin := _paint(); var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = body; many.instance_count = q.at.size(); var it := MultiMeshInstance3D.new(); it.multimesh = many; it.material_override = skin; g.add_child(it)
		for i in q.at.size(): var f: Array = q.at[i]; many.set_instance_transform(i, Transform3D(stand(d([f[3], f[4], f[5]]), Vector3.UP).scaled_local(Vector3.ONE * float(f[6])), p([f[0], f[1], f[2]])))
		return
	if String(q.file).ends_with(".raw"):      # a stand-in form with its own paint, nose to +x, up +y, as tools/blockout/coral_trees_bake.gd reads it
		var form := _raw(q.file); var own_ := _paint()
		for f: Array in q.at:
			var one := MeshInstance3D.new(); one.mesh = form; one.material_override = own_; g.add_child(one)
			one.global_transform = Transform3D(stand(d([f[3], f[4], f[5]]), Vector3.UP).scaled_local(Vector3.ONE * float(f[6])), p([f[0], f[1], f[2]])) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		return
	var sc: Node = (load(q.file) as PackedScene).instantiate(); var size0 := 0.0; var L: Array = q.at
	for s in sc.find_children("*", "MeshInstance3D", true, false): size0 = maxf(size0, s.mesh.get_aabb().size[s.mesh.get_aabb().get_longest_axis_index()])
	for s in sc.find_children("*", "MeshInstance3D", true, false):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = s.mesh.duplicate(); mm.instance_count = L.size()
		for k in s.mesh.get_surface_count():
			var own: Material = s.mesh.surface_get_material(k)
			if q.has("tint") and own is BaseMaterial3D: own = own.duplicate(); own.albedo_texture = _plain(Color(q.tint[0], q.tint[1], q.tint[2])); own.metallic = 0.0; own.metallic_texture = null; own.roughness = 0.6
			mm.mesh.surface_set_material(k, load("res://fish/creature_school_mesh.gd").creature_material(own))
		var turn := Basis(Vector3.UP, PI * 0.5)      # the maker's fish swim to +x
		for i in L.size(): var f: Array = L[i]; mm.set_instance_transform(i, Transform3D(stand(d([f[3], f[4], f[5]]), Vector3.UP).scaled_local(Vector3.ONE * float(f[6]) / size0), p([f[0], f[1], f[2]])) * Transform3D(turn, Vector3.ZERO) * s.transform)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; g.add_child(mi); SeaFloorMap.mark_mover(mi)
	sc.free()
func _plain(c: Color) -> ImageTexture: var i := Image.create(4, 4, false, Image.FORMAT_RGBA8); i.fill(c); return ImageTexture.create_from_image(i)

func _save() -> void:
	var f := "%s/%s%s.png" % [a["--out"], String(a["--shot"]).get_file().get_basename(), "" if tries.size() == 1 else "_" + String(tries[shot].name)]; root.get_texture().get_image().save_png(f)
	var r := RenderingServer; print("key frame ", f, "  %d draw calls, %d thousand triangles" % [r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	if shot == tries.size() - 1 and a["--live"] != "":      # stay open: loading is minutes, one more try seconds
		var next := []; var t0 := Time.get_ticks_msec()
		while next.is_empty() and Time.get_ticks_msec() - t0 < 1000 * int(a["--live"]):
			OS.delay_msec(500)
			if FileAccess.file_exists(a["--out"] + "/next.json"): var got = JSON.parse_string(FileAccess.get_file_as_string(a["--out"] + "/next.json")); DirAccess.remove_absolute(a["--out"] + "/next.json"); next = got if got is Array else []
		tries.append_array(next)
	if shot == tries.size() - 1: OS.kill(OS.get_process_id())      # (leaving in good order can hang for minutes on a machine without a graphics card)
