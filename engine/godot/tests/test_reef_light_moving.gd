## The reef light's grid under a fast eye (27 Dec 2026: seen from the moving ship, a hard zigzag of squares 0.7 m wide in the shade on the sand). The grid moves on with the eye and new rows come in
## empty; a round of light takes 16 pictures. PASS = R1: whatever the speed, no material reads a row that no light has reached yet; R2: round the eye the grid's own light stands, not the open
## water's; R3: once the eye rests, the whole grid is filled and read again.
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_reef_light_moving.gd
extends SceneTree
const PIX := 64
const SPEEDS := [0.03, 0.17, 0.34, 0.6]      # m a picture: she swims; the ship a little over full speed (9 m/s) at 60 pictures a second, at 30, and twice as fast as anything goes (only R1)
class Flat extends SeaFloorMap:      # level sand 2.4 m down, everywhere the same, and drawn anew every 40 pictures
	var maps := []; var k := 0
	func rd_maps() -> Array: return maps
	func changing() -> bool: return k % 40 < 4
	func refresh() -> void: pass
var L := ReefLight.new(); var fm: Flat; var bad := 0

func _tex(rd: RenderingDevice, c: Array, lay := 1) -> RID:
	var o := PackedFloat32Array(); o.resize(PIX * PIX * 4); for i in o.size(): o[i] = c[i % 4]
	var f := RDTextureFormat.new(); f.width = PIX; f.height = PIX; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	if lay > 1: f.array_layers = lay; f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	var d := []; for i in lay: d.append(o.to_byte_array())
	return rd.texture_create(f, RDTextureView.new(), d)

func _say(ok: bool, t: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", t]); if not ok: bad += 1

func _initialize() -> void:
	var w := WorldRoot.new(); root.add_child(w)      # (it names the shaders' numbers)
	L.setup(); fm = Flat.new(); var rd := RenderingServer.get_rendering_device()
	fm.maps = [_tex(rd, [9000.0, 9000.0, 9000.0, 1.0]), _tex(rd, [0.0, 1.0, 0.0, 1.0]), _tex(rd, [1e4, -1e4, 1e4, -1e4], 2)]
	fm.version = 1; fm.centre = Vector2.ZERO; fm.light_of = Vector3.ONE * 1e4; fm.mean_nits = Vector3.ONE * 9000.0; fm.mean_light = Vector3.ONE * 1e4
	_go.call_deferred()

## how many columns a material reads although nothing has reached them, and how far from the eye (m) the grid still stands whole
func _look(eye: Vector3) -> Array:
	var d := L.rd.texture_get_data(L.main_rid, 0); var N := ReefLight.NX; var r: Vector4 = L.get("rim") if L.get("rim") != null else Vector4.ZERO; var dark := 0
	for y in N: for x in N:      # w_fill_here lets go of the grid 1.5 points from where it ends
		if minf(minf(x + 0.5 - r.x, y + 0.5 - r.y), minf(N - r.z - x - 0.5, N - r.w - y - 0.5)) > 1.5 and d.decode_half((2 * N * N + y * N + x) * 8 + 6) < 0.5: dark += 1
	var g := Vector2(eye.x - L._centre.x, eye.z - L._centre.y) / L.spacing + Vector2.ONE * 0.5 * N
	return [dark, (minf(minf(g.x - r.x, g.y - r.y), minf(N - r.z - g.x, N - r.w - g.y)) - 6.0) * L.spacing]

func _go() -> void:
	while not L.ready: await process_frame
	var s := {"water_y": 2.4, "floor_y": 0.0, "sun": Vector3(-.156, .9878, 0).normalized(), "sun_e": Vector3.ONE * 9e4, "sun_loss": Vector3.ONE * .12, "sky_e": Vector3.ONE * 1e4, "loss": Vector3.ONE * .08, "glow": Vector3.ONE * .015, "glow_g": .47, "sand_nits": Vector3.ONE * 1e4}
	var eye := Vector3(0, 1, 0)
	for v: float in SPEEDS:
		for k in 60: fm.k += 1; L.step(fm, eye, s); await process_frame
		var most := 0; var near := INF
		for k in 130:
			eye += Vector3(v, 0, -0.6 * v); fm.k += 1; L.step(fm, eye, s); await process_frame
			var o := _look(eye); most = maxi(most, o[0]); near = minf(near, o[1])
		_say(most == 0, "R1 %.2f m a picture: %d columns read before any light reached them" % [v, most])
		if v < 0.5: _say(near > 5.0, "R2 %.2f m a picture: the grid's own light stands %.1f m round the eye (5)" % [v, near])
	for k in 60: fm.k += 1; L.step(fm, eye, s); await process_frame
	var e := _look(eye); _say(e[0] == 0 and e[1] > 14.0, "R3 at rest: %d dark, whole to %.1f m (14)" % e)
	L.free_rd(); fm.free(); quit(0 if bad == 0 else 1)
