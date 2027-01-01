## Does every speed-up of the game reach a place built from a record (the calm garden)? Most were made in the lagoon; three times one of them never reached what was built later, and nobody saw it, for the picture is the
## same: the sand's bake (PR 501 to 23 Dec 2026, and the garden until 28 Dec), the graphics presets (until 25 Dec), the smaller sand programs (28 Dec). Asked of the place as it stands, needs a graphics card (a software one will do):
##   PS1 every sand reads its noise from a bake where she swims close by     PS2 no plain sand is drawn with the one big ground program
##   PS3 whoever's shader names switches (//! fit:) wears a program without the parts it does not use      PS4 the sun is worked out once a picture, the light net's checking tool is in no program
##   PS5 every stone and coral throws its sun shadow from a light copy, none from its drawn mesh          PS6 no Godot light bounce and no second ambient shade on top of ours; the corals' fine pick is on
##   PS7 of the pictures of 1024 dots a side and more no more than LOOSE_MB lie unpacked on the card (28 Dec: 355, the ship's, the girl's, and the close fish's colours, whole on purpose; the ground's, rocks' and corals' are packed)
##   PS8 on a fine screen the picture is drawn at its share, with mesh detail for the pixels drawn
##   PS9 nothing that stands still is drawn as a moving thing (tests/test_still_programs.gd says what that costs)
##   PS10 corals far off have their short program (ReefCell.far_program)
##   PS13 the haze is drawn by its shortest program (HazeProgram)
##   PS14 the triangles of every mesh of HEAVY and more lie in the graphics chip's order (CornerOrder): no corner is worked out much oftener than it must
##   PS15 a ship that is 11 m off and more is drawn in few pieces (vessel_rig.gd _join; tests/test_ship_thrift.gd T5 says that nothing is missing)
##   PS16 of what sways the kept sun shade draws each thing once, in the shape it has at its way off (29 Dec: 647,000 triangles a picture at the ledge, all of it twice or as fine as from 2 m)
##   PS17 no lamp of some reach is on that is too faint to be seen (29 Dec: the ship's two headlights by day)
##   PS11 the kept sun shade (KeptShade) knows everything that throws and stands still; PS12 whatever the sun lights asks it (SUN_ATT), or it would stand without shade while Godot's own map is off
##   PS18 the kept sun shade that is drawn while the place loads is really there, and lies round her start (until 29 Dec 2026 its tiles were counted and never drawn: full shade; and they lay round 0, 0, 0)
##   PS19 corals, rock and sand can leave Godot's own light out (look/own_light.gd): no lamp that is on by day holds them back
##   PS21 a lamp that throws no shadow is a RoundLamp (adapters/godot/round_lamp.gd): one OmniLight3D anywhere gives every surface of the place one more program
##   PS20 one text, one program (look/program_of.gd): AO_ONE_PROGRAM=0 = the planted fault
##   AO_FINE_SCREEN=1 godot --path . --rendering-driver vulkan --windowed --resolution 320x180 --script res://tests/test_place_speed.gd [-- --record <profile.json>] [--list]      AO_PLACE_SAND=0 = the planted fault: PS1, PS2 must fail; AO_CORNER_ORDER=0: PS14 must fail; AO_LAMP_COUNTS=0: PS17 must fail; AO_SHIP_JOIN=0: PS15 must fail
extends SceneTree

const PLAIN := ["gM", "fC", "sandA", "sandB", "sandC"]      # the sand's marks and its ripples' turn (24 Dec), and the bake, which holds numbers
const CARD := ["normal_tex", "metallic_tex", "roughness_tex", "ao_tex"]
const LOOSE_MB := 400.0
const KNOWN := ["Rubble_"]      # fallen pieces throw with what is drawn: each picks its own far level (28 Dec, 86 pieces of 7,000 to 14,000 triangles in the whole garden)
const HEAVY := 3000      # triangles
const SWAYING := 300000
const STEEP := 0.03      # of a sand's triangles may lie on the whole program (its steep spots)
var bad := 0; var m: KitPlay; var g: GameRoot

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var at := u.find("--record"); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	m = KitPlay.new(); m.g = KitPlay.make_game(u[at + 1] if at >= 0 else "res://sandboxes/calm_garden/profile.json"); g = m.g; _run.call_deferred()

func _say(id: String, ok: bool, what: String) -> void:
	print("PLACE_SPEED %s %s %s" % [id, "ok  " if ok else "FAIL", what]); if not ok: bad += 1

func _mats(q: GeometryInstance3D) -> Array:      # what each of its surfaces is drawn with
	var mesh: Mesh = q.mesh if q is MeshInstance3D else q.multimesh.mesh if q is MultiMeshInstance3D and q.multimesh else null
	if q.material_override: return [q.material_override]
	if mesh == null: return []
	return range(mesh.get_surface_count()).map(func(i): return q.get_surface_override_material(i) if q is MeshInstance3D and q.get_surface_override_material(i) else mesh.surface_get_material(i))

func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	var early: KeptShade = g.world_root.kept_shade; var blank := 0; var ready_ := 0; var off_m := INF      # PS18, before she has moved
	if not early._at.is_empty() and early.tex.is_valid():
		off_m = absf(g.girl.eye_point().dot(early.t) - early.base - 0.5 * KeptShade.DEEP)
		for r in early._have.size():
			var pic := early.rd.texture_get_data(early.tex, r)
			for q: Vector2i in early._have[r]:
				var none := true; for i in 64: none = none and pic.decode_u16(2 * ((posmod(q.y, KeptShade.TILES) * KeptShade.PX + 4 * i) * KeptShade.N + posmod(q.x, KeptShade.TILES) * KeptShade.PX + (i * 37) % KeptShade.PX)) == 0
				ready_ += 1; blank += int(none)
	while Kept._busy >= 0 or not Kept._todo.is_empty(): await process_frame
	for i in 12: await process_frame
	var w := g.world_root; var all := root.find_children("*", "GeometryInstance3D", true, false); var used := {}      # material -> [names]
	for q: GeometryInstance3D in all:
		for x in _mats(q):
			if not x is ShaderMaterial or x.shader == null: continue
			if not used.has(x): used[x] = []
			used[x].append(q)
	for x in ReefCell._mats: if x is ShaderMaterial and x.shader and not used.has(x): used[x] = []
	# the sand
	var hashed := 0; var big := 0; var tris := 0; var no_bake := []
	for q: GeometryInstance3D in all:
		if not q is MeshInstance3D or q.mesh == null: continue
		var ms := _mats(q)
		for s in ms.size():
			if not ms[s] is ShaderMaterial or ms[s].shader == null or not "GroundBlend" in ms[s].shader.code: continue
			var n: int = q.mesh.surface_get_array_index_len(s) / 3 if q.mesh is ArrayMesh else 0; tris += n
			if not "WS_SAND_ONLY" in ms[s].shader.code: big += n
			var on = ms[s].get_shader_parameter("sand_on")
			if on == null or on < 0.5: hashed += n; no_bake.append(String(q.name))
	_say("PS1", hashed == 0, "%d of %d thousand triangles of sand make their noise anew for every pixel %s" % [hashed / 1000, tris / 1000, no_bake.slice(0, 4)])
	_say("PS2", big <= STEEP * tris, "%d of %d thousand triangles of sand are drawn with the whole ground program" % [big / 1000, tris / 1000])
	# programs
	var whole := {}; var net := {}
	for x: ShaderMaterial in used:
		if "//! fit:" in x.shader.code and not x.has_meta("fit_from"): var k: String = x.shader.resource_path.get_file(); whole[k] = whole.get(k, []) + used[x].map(func(q): return String(q.name))
		if "caustic_net_pixel" in x.shader.code: net[x.shader.resource_path] = 1
	_say("PS3", whole.is_empty(), "%d materials, whole programs: %s" % [used.size(), str(whole).left(600)])
	_say("PS4", w.sun_fx != null and w.sun_fx.active and not w.caustics.per_pixel and net.is_empty(), "sun once a picture: %s, checking tool in %s" % [w.sun_fx != null and w.sun_fx.active, net.keys()])
	# shadows
	var casts := {}
	for q: GeometryInstance3D in all:
		if q.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not q.is_visible_in_tree() or not q.layers & w.light.light_cull_mask: continue
		var mesh: Mesh = q.mesh if q is MeshInstance3D else q.multimesh.mesh if q is MultiMeshInstance3D and q.multimesh else null
		if mesh == null: continue
		var n := 0; for s in mesh.get_surface_count(): n += (mesh.surface_get_array_index_len(s) if mesh is ArrayMesh and mesh.surface_get_array_index_len(s) > 0 else mesh.get_faces().size() if not mesh is ArrayMesh else mesh.surface_get_array_len(s)) / 3
		var many: int = q.multimesh.instance_count if q is MultiMeshInstance3D else 1
		if q.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and n * many > 20000 and not KNOWN.any(func(k): return String(q.name).begins_with(k)): casts[String(q.name)] = [n, many]
	_say("PS5", casts.is_empty() and ReefCell.far_side, "throw their shadow with what is drawn, over 20,000 triangles: [each, how many] %s" % str(casts).left(900))
	_say("PS6", not w.env.sdfgi_enabled and not w.env.ssil_enabled and not w.env.ssao_enabled and not w.env.ssr_enabled and not w.env.volumetric_fog_enabled and ReefCell.fine_pick and ReefCell.eye_tight and SandTiles.on, "sdfgi %s, ssil %s, ssao %s, fine pick %s" % [w.env.sdfgi_enabled, w.env.ssil_enabled, w.env.ssao_enabled, ReefCell.fine_pick])
	# pictures
	var seen := {}; var mb := 0.0; var loose := {}; var later := 0.0
	for x: ShaderMaterial in used:
		for p in x.shader.get_shader_uniform_list():
			var t = x.get_shader_parameter(p.name)
			if not t is Texture2D or seen.has(t.get_rid()): continue
			seen[t.get_rid()] = 1; var f: int = RenderingServer.texture_get_format(t.get_rid()); var size: float = t.get_width() * t.get_height() * _bits(f) / 8.0 * 1.33 / 1048576.0; mb += size
			var fish: bool = p.name in ["knob_map", "tex_mark"] and Kept.PACK == "" or "creature_school" in x.shader.resource_path + String(x.shader.get_meta("made_from", "")) and p.name in CARD and Kept.PACK == ""      # (packed in the game, never in a test: Kept.packed)
			if fish: later += size; continue
			if f < Image.FORMAT_DXT1 and maxi(t.get_width(), t.get_height()) >= 1024 and not p.name in PLAIN: var who := "%s %s" % [(x.shader.resource_path + String(x.shader.get_meta("made_from", ""))).get_file(), p.name]; loose[who] = loose.get(who, 0.0) + size
	var sum := 0.0
	for k in loose: sum += loose[k]; loose[k] = roundi(loose[k])
	_say("PS7", sum <= LOOSE_MB, "%d pictures, %.0f MB (the fish's and the corals' bumps, the ship's wear, %.0f MB, are packed on a real card); %.0f MB of them unpacked: %s" % [seen.size(), mb, later, sum, str(loose).left(900)])
	var still := {}; const Still := preload("res://tests/test_still_programs.gd")
	for x: ShaderMaterial in used.keys() + ReefCell._mats:
		var n := (x.shader.resource_path + String(x.shader.get_meta("made_from", ""))).get_file().get_basename()
		if not Still.MOVES.has(n) and not (n == "seabed_surface" and WaterSway._mats.has(x)) and x.shader != SoftLife._pulsing and Still.names_time(x.shader.code): still[n] = still.get(n, 0) + 1
	_say("PS9", still.is_empty() and not ReefCell._mats.is_empty(), "%d materials, drawn as moving though they stand still: %s" % [used.size() + ReefCell._mats.size(), still])
	var cells := root.find_children("*", "ReefCell", true, false).filter(func(c): return range(c._fine_m.size()).any(func(k): return is_finite(c._fine_m[k].x) and k < c._eye_rows.size() and not c._eye_rows[k].is_empty()))      # (whose corals she sees: the moss on the way out is hidden from here)
	var short := cells.filter(func(c): return c._far_worn.has(1)).size()
	_say("PS10", short == cells.size() and short > 0, "%d of %d cells in view have corals in the short program" % [short, cells.size()])
	_say("PS18", ready_ > 0 and blank == 0 and off_m < 2.0, "%d tiles of the kept shade count as ready when she starts, %d of them never drawn; laid %.1f m along the beam from her" % [ready_, blank, off_m])
	# the kept sun shade
	var ks: KeptShade = w.kept_shade; if not ks.scenario.is_valid(): ks.scenario = RenderingServer.scenario_create()
	if ks._known.is_empty(): ks._gather()
	while not ks._jobs.is_empty(): ks._work()
	ks._ask_strangers(); var unknown := ks.strangers
	_say("PS11", unknown.is_empty() and ks.casters > 1000, "%d kept, %d sway; throw but are not known: %d %s" % [ks.casters, ks.sways, unknown.size(), str(unknown).left(900)])
	var most := 0; var twice := {}; var where := Vector3.ZERO      # from wherever something sways, a metre over it
	for i in range(0, ks._spans.size(), 3):
		var at: Vector3 = ks._spans[i][1] + Vector3.UP; ks._pick(at, ks._spans.size()); var thrown := 0; var there := {}
		for s: Array in ks._spans.filter(func(q): return q[4]):
			thrown += s[7]; var key := "%s %d" % [s[1].snapped(Vector3.ONE * 0.001), int(s[5] == null)]; if there.has(key): twice[key] = true
			there[key] = true
		if thrown > most: most = thrown; where = at
	_say("PS16", twice.is_empty() and ks._spans.size() > 0 and most < SWAYING, "the picture of what sways, drawn each time anew, has at most %d thousand triangles (at %s; limit %d); things that stand in it twice: %d" % [most / 1000, where.snapped(Vector3.ONE * 0.1), SWAYING / 1000, twice.size()])
	# lamps that nobody sees: each is asked at every pixel within its reach, however faint it is (29 Dec: the ship's two by day, over 2 ms on the Mac by all signs)
	var faint := []; var lamps := 0
	for q in root.find_children("*", "Light3D", true, false) + root.find_children("*", "RoundLamp", true, false):
		if not (q is SpotLight3D or q is OmniLight3D or q is RoundLamp) or not q.is_visible_in_tree(): continue
		var far: float = q.spot_range if q is SpotLight3D else q.omni_range; if far < 4.0: continue
		lamps += 1; if q.light_intensity_lumens * q.light_energy * WorldRoot.live_exposure < 0.5: faint.append("%s %.2f lm over %.0f m" % [q.get_path(), q.light_intensity_lumens * q.light_energy * WorldRoot.live_exposure, far])
	_say("PS17", faint.is_empty(), "lamps that reach 4 m or farther: %d; too faint to be seen, and on all the same: %s" % [lamps, faint])
	# nothing in the place holds our own light back by day (29 Dec: the ship's cabin lamps did, on with no light in them; every coral and stone kept Godot's program, and nobody saw it)
	const OwnLight := preload("res://look/own_light.gd"); OwnLight.any_shade = true; var held := []
	for q in root.find_children("*", "ReefCell", true, false) + root.find_children("OwnLight", "Node3D", true, false): if not OwnLight.may(q): held.append(q.get_path())
	OwnLight.any_shade = false
	_say("PS19", held.is_empty() and OwnLight.told and ReefCell.light_ours, "corals, rock and sand that cannot leave Godot's light out here: %s; one even light all round: %s" % [held, OwnLight.told])
	var texts := {}; var again := {}      # (a Shader object of its own is built in all its 22 kinds, also when another has the same text: 245 for 96 texts on 29 Dec 2026, most of a first start's wait on the Mac)
	for x in used.keys() + ReefCell._mats:
		if not x is ShaderMaterial or x.shader == null: continue
		if not texts.has(x.shader.code): texts[x.shader.code] = {}
		texts[x.shader.code][x.shader] = true
	for c: String in texts:
		if texts[c].size() < 2: continue
		var one: Shader = texts[c].keys()[0]; var who := String(one.get_meta("made_from", one.resource_path)).get_file(); again[who] = again.get(who, 0) + texts[c].size() - 1
	_say("PS20", again.is_empty(), "%d programs; built more than once with the same text: %s" % [texts.size(), again])
	var cubes := root.find_children("*", "OmniLight3D", true, false).filter(func(l): return not l.shadow_enabled)
	_say("PS21", cubes.is_empty(), "lamps without a shadow that ask every surface for one more program (RoundLamp does not): %s" % [cubes.map(func(l): return l.get_path())])
	var deaf := {}
	for q: GeometryInstance3D in all:
		if q.is_visible_in_tree(): for x in _mats(q): var why := _deaf(x); if why != "": deaf[why] = deaf.get(why, []) + [String(q.name)] if deaf.get(why, []).size() < 3 else deaf[why]
	_say("PS12", deaf.is_empty(), "lit by the sun without asking for the kept shade: %s" % str(deaf).left(900))
	_say("PS13", w.haze.now == HazeProgram.OPEN, "the haze over her picture is its shortest program: %d (0 = the whole one)" % w.haze.now)
	var jumbled := {}; var laid := {}
	for q: GeometryInstance3D in all: _order(q.mesh if q is MeshInstance3D else q.multimesh.mesh if q is MultiMeshInstance3D and q.multimesh else null, String(root.get_path_to(q)), laid, jumbled)
	for c: ReefCell in root.find_children("*", "ReefCell", true, false): for i in c.draw_mm.size(): _order(c.draw_mm[i].mesh, "%s level %d" % [c._file(i), c.draw_tier[i]], laid, jumbled)
	_say("PS14", jumbled.is_empty() and laid.size() > 300, "%d heavy meshes; their triangles lie jumbled in %d: %s" % [laid.size(), jumbled.size(), str(jumbled).left(900)])
	var ships := []; var loose_ship := false
	for v: VesselRig in get_nodes_in_group("vessels"):
		for lod in [1, 2]:
			var n := 0
			for q: MeshInstance3D in v.body.find_children("*", "MeshInstance3D", true, false):
				if q.mesh != null and q.visible and absf(q.visibility_range_begin - VesselRig.FAR[lod - 1]) < 0.01: n += q.mesh.get_surface_count()
			ships.append("%s from %.0f m on: %d" % [v.rec.id, VesselRig.FAR[lod - 1], n]); loose_ship = loose_ship or n > [20, 16][lod - 1]
	_say("PS15", not loose_ship, "pieces a ship is drawn in: %s" % str(ships))
	_say("PS8", not Graphics.fine_screen() or root.scaling_3d_scale < 0.6 and root.mesh_lod_threshold > 1.5, "drawn at %.2f, a level may be off by %.1f pixels of the window" % [root.scaling_3d_scale, root.mesh_lod_threshold])
	if "--list" in OS.get_cmdline_user_args():
		for x: ShaderMaterial in used: print("LIST %-34s %5d letters, on %d: %s" % [x.shader.resource_path.get_file() if x.shader.resource_path != "" else str(x.shader.get_meta("made_from", "made")).get_file(), x.shader.code.length(), used[x].size(), str(used[x].slice(0, 3).map(func(q): return String(q.name)))])
	print("PLACE_SPEED %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))

func _order(mesh: Mesh, who: String, seen: Dictionary, out: Dictionary) -> void:
	if not mesh is ArrayMesh or seen.has(mesh): return
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_array_index_len(s) < HEAVY * 3: continue
		var a := mesh.surface_get_arrays(s); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var n: int = a[Mesh.ARRAY_VERTEX].size(); var runs := CornerOrder.runs(ix, n); seen[mesh] = runs
		if runs > maxf(0.95, 1.25 * n * 3.0 / ix.size()): out[who.right(60)] = snappedf(runs, 0.01)

static func _deaf(x: Material) -> String:
	if x is BaseMaterial3D: return "" if x.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or x.disable_receive_shadows else "StandardMaterial3D"
	if not x is ShaderMaterial or x.shader == null: return ""
	var c: String = x.shader.code; if "unshaded" in c or "shadows_disabled" in c or not "shader_type spatial" in c or "SUN_ATT(" in c: return ""
	for inc in ["creature_light", "plain_body_light", "plain_light"]: if inc in c: return ""
	return (x.shader.resource_path + String(x.shader.get_meta("made_from", ""))).get_file() if x.shader.resource_path != "" or x.shader.has_meta("made_from") else c.left(60)

static func _bits(f: int) -> int:
	return {Image.FORMAT_L8: 8, Image.FORMAT_R8: 8, Image.FORMAT_RG8: 16, Image.FORMAT_RGBA8: 32, Image.FORMAT_RGB8: 24, Image.FORMAT_RH: 16, Image.FORMAT_RGH: 32, Image.FORMAT_RGBAH: 64, Image.FORMAT_RF: 32, Image.FORMAT_DXT1: 4, Image.FORMAT_RGTC_R: 4, Image.FORMAT_ETC2_RGB8: 4}.get(f, 8)
