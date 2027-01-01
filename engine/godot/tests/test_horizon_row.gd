## The line between sea and sky (29 Dec 2026). Gary: "There is a very fine hairline at the horizon". Two rows of dark far sea stood over the curved sea's edge, and a pale row under them by night and at dusk.
## HR1..HR3: from the sky down over the edge no row gets brighter again, at night, at blue hour and at noon (three rows into the sea: farther down the waves have bands of their own).
## HR4: with the eye half a metre over the sea, as when she comes up, the stars are there (the view under water painted the sky without them back over the picture: 29 Dec).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_horizon_row.gd
extends SceneTree
const MOODS := ["moon_night", "blue_hour", "noon"]
const MOST := 3.0      # of 255
var wr: WorldRoot; var cam := Camera3D.new(); var at := -1; var wait := 4; var bad := 0
func _initialize() -> void:
	root.size = Vector2i(640, 360); root.use_taa = true
	wr = WorldRoot.new(); wr.floor_y = -6.6; root.add_child(wr); wr.tide_on = false; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if at >= 0: _look()
	at += 1
	if at == MOODS.size():
		SkyMap.DRAFTS = true; wr.set_sky_mood("star_night"); var low := wr.water.level + 0.5; wr.apply(low); cam.look_at_from_position(Vector3(0, low, 0), Vector3(0.3, low + 0.45, 0.9), Vector3.UP); wr.apply(low); wait = 12; return false
	if at > MOODS.size(): print("horizon row: ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true
	wr.hours = 24.0 * SkyClock.START_DAY + 14.6; wr.set_sky_mood("" if MOODS[at] == "noon" else MOODS[at]); wr.apply(1.8)
	var from := Vector3(0, wr.water.level + 1.8, 0); var s := WorldRoot.to_godot(wr.state.sun.dir); var a := atan2(s.z, s.x) + 1.6      # beside the sun: no path of light there
	cam.look_at_from_position(from, from + Vector3(cos(a), 0.05, sin(a)), Vector3.UP); wr.set_fov(42.0); wr.apply(from.y); wait = 30; return false
func _stars(im: Image) -> void:
	var n := 0
	for y in range(2, im.get_height() / 2, 2): for x in range(2, im.get_width() - 2, 2):
		var c := maxf(im.get_pixel(x, y).get_luminance(), im.get_pixel(x + 1, y + 1).get_luminance()); if c > im.get_pixel(x - 2, y).get_luminance() + 0.08 and c > im.get_pixel(x + 2, y - 2).get_luminance() + 0.08: n += 1
	if n < 60: bad += 1
	print("%s HR4 star_night, the eye half a metre over the sea: %d points of light in the sky (60 or more)" % ["PASS" if n >= 60 else "FAIL", n])
func _look() -> void:
	var im := root.get_texture().get_image(); if at == MOODS.size(): _stars(im); return
	var rows: Array[float] = []
	for y in im.get_height():
		var sum := 0.0; for x in range(0, im.get_width(), 4): sum += im.get_pixel(x, y).get_luminance()
		rows.append(sum * 255.0 / (im.get_width() / 4))
	var edge := 0; for y in range(im.get_height() / 3, im.get_height() - 12): if rows[y] - rows[y + 1] > rows[edge] - rows[edge + 1] or edge == 0: edge = y
	var up := 0.0; var low := INF
	for y in range(edge - 6, edge + 4): up = maxf(up, rows[y] - low); low = minf(low, rows[y])
	if OS.get_environment("SHOW") != "": im.save_png("%s/%s.png" % [OS.get_environment("SHOW"), MOODS[at]]); print("ROWS ", rows.slice(edge - 9, edge + 9).map(func(v: float) -> int: return roundi(v)), " edge ", edge)
	var ok := up < MOST and rows[edge - 6] > rows[edge + 6] + 5.0; if not ok: bad += 1
	print("%s HR%d %s: down over the horizon a row gets %.1f of 255 brighter (under %.0f), sky %.0f, sea %.0f" % ["PASS" if ok else "FAIL", at + 1, MOODS[at], up, MOST, rows[edge - 6], rows[edge + 6]])
