## The deep light net (look/caustics_deep.gdshader, adapters/godot/caustics_map.gd) against sunlight followed ray by ray through the same sea, 8 m down
## (24 Dec 2026: the net knew only the lagoon's short waves; the calm garden's sand lay in soft bands with a third of the true swing).
##   D1 no light is made or lost: the net's mean is plain sun's        D2 its lines lie where the traced light gathers      D3 they are as bright
##   D4 the shallow lagoon draws no deep net, a level 9 m deep does
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_deep_net.gd [-- --fault]      --fault: the waves over 2.56 m left out, as before: D2 and D3 must fail
extends SceneTree
const N := 128                # squares of 8 cm along half the tile, where the two are compared
const RAYS := 4               # along a square's side

func _initialize() -> void: _go()

func _go() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args(); var fails := 0
	CausticsMap.DEEP = true; WorldRoot.declare_globals(); var sea := FftSea.new(); root.add_child(sea)
	var p: Dictionary = SeaSpectrum.LAGOON.duplicate(); p.U10 = 12.0; p.fetch_km = 150.0; p.calm_k = 12.0; sea.set_params(p); sea.hold = true      # the calm garden's
	var net := CausticsMap.new(); root.add_child(net)
	for i in 4: await process_frame
	net.deep_step(2.4, sea); var shallow := net.deep_vp == null
	net.deep_step(9.0, sea); var deep := net.deep_vp != null
	if fault:
		var sh := Shader.new(); sh.code = FileAccess.get_file_as_string("res://look/caustics_deep.gdshader").replace("textureLod(sea_deriv, vec3(x / sea_patch.y, 1.0), 0.0).rg +", "")
		for c in net.deep_raw.get_children():
			if c is MeshInstance2D: (c.material as ShaderMaterial).shader = sh
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var img := net.deep_vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBF)
	var slopes := []
	RenderingServer.call_on_render_thread(func() -> void:
		for l in [1, 2]: slopes.append(sea.read_layer("deriv", l)))
	while slopes.size() < 2: await process_frame
	var tile := sea.patch.y; var fine := tile / roundf(tile / sea.patch.z); var step_m := tile / (2 * N * RAYS); var h := 0.24981 * 8.0
	var got := PackedFloat32Array(); got.resize(N * N); var want := got.duplicate(); var k := img.get_width() / (2 * N); var mean := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var v := img.get_pixel(x, y).g; mean += v / (img.get_width() * img.get_height())
			if x < N * k and y < N * k: got[(y / k) * N + x / k] += v / (k * k)
	var out := ceili(1.5 / step_m)      # rays that come in from beside it
	for y in range(-out, N * RAYS + out):
		for x in range(-out, N * RAYS + out):
			var at := Vector2(x + 0.5, y + 0.5) * step_m
			var to := (at + h * (_slope(slopes[0], at / tile) + _slope(slopes[1], at / fine))) / tile * 2.0 * N
			if to.x >= 0.0 and to.y >= 0.0 and to.x < N and to.y < N: want[int(to.y) * N + int(to.x)] += 1.0 / (RAYS * RAYS)
	var a := _stats(got); var b := _stats(want); var both := 0.0
	for i in got.size(): both += (got[i] - a.x) * (want[i] - b.x) / got.size()
	var alike := both / (a.y * b.y); var bright := a.y / b.y
	fails += _say(absf(mean - 1.0) < 0.03, "D1 the net's mean is %.3f of plain sun (1 within .03)" % mean)
	fails += _say(alike > 0.85, "D2 its lines lie where the traced light gathers: %.2f alike (over .85)" % alike)
	fails += _say(bright > 0.75 and bright < 1.1, "D3 its swing is %.2f of the traced light's, in squares of 8 cm (.75 to 1.1: the sun's disc and the finest ripples soften it)" % bright)
	fails += _say(shallow and deep, "D4 drawn for a level 9 m deep (%s), not for the lagoon at 2.4 m (%s)" % [deep, shallow])
	quit(mini(fails, 1))

func _say(ok: bool, what: String) -> int:
	print("%s %s" % ["PASS" if ok else "FAIL", what]); return 0 if ok else 1

func _stats(v: PackedFloat32Array) -> Vector2:      # mean, root mean square swing
	var m := 0.0; var s := 0.0
	for f in v: m += f / v.size()
	for f in v: s += (f - m) * (f - m) / v.size()
	return Vector2(m, sqrt(s))

func _slope(px: PackedFloat32Array, uv: Vector2) -> Vector2:      # a sea patch's slope, read as the card does (256 px, wrapped, linear)
	var q := uv * 256.0 - Vector2(0.5, 0.5); var i := Vector2i(floori(q.x), floori(q.y)); var f := q - Vector2(i); var out := Vector2.ZERO
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var o := (posmod(i.y + c.y, 256) * 256 + posmod(i.x + c.x, 256)) * 4
		out += Vector2(px[o], px[o + 1]) * (f.x if c.x else 1.0 - f.x) * (f.y if c.y else 1.0 - f.y)
	return out
