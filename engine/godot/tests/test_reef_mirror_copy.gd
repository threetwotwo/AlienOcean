## Reef mirror copy 0.1.0 (60 fps thread, 23 Dec 2026): the water's mirror sees every coral the eye sees (ReefCell._mirror_copy, lever mirror_light).
##   RM1 the reef drawn flat white from eyes close to it, once with the layers the eye sees and once with the mirror's: the coarser copies cover what the
##       drawn levels cover. Counted in tiles of 32 x 32 pixels: at most 2 of 100 that the eye's reef fills may be empty in the
##       mirror's (two levels coarser takes about 1 in 100 at the rims, from half a metre away; the fault below 9).
##   RM2 planted fault, the one the pictures of 23 Dec showed: the copies keep the distance windows of the kit while the drawn levels' are made for the
##       screen's pixels (ReefCell._set_fpx), so the corals nearest to the eye are missing. Must be caught.
##   RM3, RM4 (25 Dec) the maps from above have batches of their own (ReefCell._map_draw): every coral once, and each camera sees only its own.
## Needs a renderer (lavapipe will do), a minute. Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_reef_mirror_copy.gd
extends SceneTree

const CELLS := TestLevel.DEFAULT_REEF_DIR      # the game's own reef, whichever it is
const MAT := TestLevel.DEFAULT_REEF_LIB + "/reef.tres"
const TILE := 32
var fails := 0
var cells: Array[ReefCell] = []
var vp := SubViewport.new()
var cam := Camera3D.new()

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void: _run.call_deferred()

func _seen(layers: int) -> Image:
	cam.cull_mask = layers
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_L8); im.resize(im.get_width() / TILE, im.get_height() / TILE, Image.INTERPOLATE_BILINEAR); return im      # (halved again and again: a tile's mean)

## [tiles the eye's reef fills, of these empty in the mirror's]
func _compare() -> Array:
	var a := await _seen(1 | 1 << (SeaMirror.SUN_LAYER - 1) | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)); var b := await _seen(1 | 1 << (SeaMirror.MIRROR_LAYER - 1)); var full := 0; var gone := 0
	for y in a.get_height(): for x in a.get_width():
		if a.get_pixel(x, y).r > 0.9: full += 1; gone += int(b.get_pixel(x, y).r < 0.3)
	return [full, gone]

func _run() -> void:
	if not DirAccess.dir_exists_absolute(CELLS): print("SKIP no reef cells (tools/fetch_assets.py)"); quit(0); return
	if not ResourceLoader.exists(MAT): print("FAIL  the cells are here but their library is not: %s" % MAT); quit(1); return      # (a library the game had left behind hung the whole nightly, 24 Dec)
	var flat := ShaderMaterial.new(); flat.shader = load("res://look/reef_mask.gdshader"); flat.set_shader_parameter("c", Vector3.ONE); flat.set_shader_parameter("reef_tier", 0)
	ReefCell.MATS = [MAT]; ReefCell.set_mirror(root, true)
	vp.size = Vector2i(1280, 736); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp); vp.add_child(cam); cam.fov = 60.0; cam.near = 0.05; cam.make_current()
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; cam.environment = env
	for f in DirAccess.get_files_at(CELLS):
		if not f.ends_with(".scn"): continue
		var c := (load(CELLS.path_join(f)) as PackedScene).instantiate() as ReefCell; vp.add_child(c); cells.append(c)
	var big: ReefCell = cells[0]
	for c in cells: if c.seat.size() > big.seat.size(): big = c
	var ok := await _tour(big, flat, false)
	check("RM1 the mirror's copies cover what the eye's corals cover", ok[0] > 200 and ok[1] <= ok[0] * 0.02, "%d of %d tiles empty" % [ok[1], ok[0]])
	var bad := await _tour(big, flat, true)
	check("RM2 planted fault: copies with the kit's own windows are caught", bad[1] > bad[0] * 0.05, "%d of %d tiles empty" % [bad[1], bad[0]])
	# RM3
	var seats := 0; var once := true; var all := 0
	for c in cells:
		var had := {}; c.make_draws(-1.0)
		for i in c._ma_rids.size(): if c._ma_rids[i].is_valid(): for j: int in c.draw_ids[i]: once = once and not had.has(j); had[j] = 1
		seats += c.seat.size(); all += had.size()
	check("RM3 the maps have every coral of a cell once, at its last level", once and all == seats and seats > 0, "%d of %d corals" % [all, seats])
	# RM4: the sun's layer in a look costs a set of shadow maps, the eye's levels millions of triangles; RockShade's quad would write over the heights
	SeaFloorMap.UNDER_ON = true; var fm := SeaFloorMap.new(); var bit := func(l: int) -> int: return 1 << (l - 1)
	var good := true
	for k in fm._cams.size():
		var see: int = fm._cams[k].cull_mask; good = good and see & bit.call(SeaFloorMap.MAP_LAYER) and not see & (bit.call(SeaFloorMap.FINE_MOVER_LAYER) | bit.call(RockShade.LAYER) | bit.call(SeaMirror.MIRROR_LAYER) | (bit.call(SeaMirror.SUN_LAYER) if k > 0 else 0))
	var eye := Camera3D.new(); SeaFloorMap.hide_from(eye); good = good and not eye.cull_mask & bit.call(SeaFloorMap.MAP_LAYER)
	check("RM4 the floor map's cameras see the maps' corals and not the eye's, its height looks no sun; an eye sees no map copy", good, "%d cameras" % fm._cams.size()); eye.free(); fm.free()
	print("REEF MIRROR COPY %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails]); quit(1 if fails > 0 else 0)

func _tour(big: ReefCell, flat: ShaderMaterial, fault: bool) -> Array:
	var tot := [0, 0]
	for q in 8:
		var at := big.seat[(q * 7919) % big.seat.size()]; cam.look_at_from_position(at + Vector3(0.5, 0.9, 0.4).rotated(Vector3.UP, q * 1.1), at, Vector3.UP); await _at(flat)
		if fault: for c in cells: for i in c._mi_rids.size(): if c._mi_rids[i].is_valid(): RenderingServer.instance_geometry_set_shader_parameter(c._mi_rids[i], "reef_win", c.draw_win[i])
		var r := await _compare(); tot[0] += r[0]; tot[1] += r[1]; print("  eye %d%s: %d tiles full, %d of them empty in the mirror's" % [q, ", fault" if fault else "", r[0], r[1]])
	return tot

func _at(flat: ShaderMaterial) -> void:
	flat.set_shader_parameter("morph_eye", cam.global_position)
	for c in cells:
		c.pick_now(cam.global_position, ReefCell.view_of(cam, ReefCell.TURN_DEG))
		for i in c._rids.size():
			for rid: RID in [c._rids[i], c._mi_rids[i]]: if rid.is_valid(): RenderingServer.instance_geometry_set_material_override(rid, flat.get_rid())
	await process_frame
