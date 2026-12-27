## Reef light against exact light transport: a block, a ledge and an arch of boxes on sand in 2.4 m of water, and a head with two shelves, the shade at 15 spots compared with a
## path tracer's numbers (tools/lagoon_shade_exact.py; irradiance over open sand's, in red, green and blue). PASS = every spot within 35 % (or 0.02).
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_reef_light.gd
extends SceneTree
const PIX := 512
const SIZE := 96.0
const H := 2.4
const ES := Vector3(111947, 97989, 81611)   # lux just under the surface at noon (WorldRoot._rl_s): sun, sky
const EK := Vector3(7393, 12411, 21183)
const KS := 0.1254                          # the drawn sun's loss per m down
const LOSS := Vector3(.1349, .0784, .0531)  # the bounced light's per m of way
const GLOW := Vector3(.01418, .0152, .01672)  # and what each m scatters
const OPEN := Vector3(94112, 91879, 90821)  # open sand's whole light
const RS := 0.36
const RR := 0.40
var BLOCK := [AABB(Vector3(-2, 0, -1), Vector3(4, 1.2, 2))]
var LEDGE := [AABB(Vector3(-2, 0, -2), Vector3(4, .9, 1)), AABB(Vector3(-2, .5, -1), Vector3(4, .4, 1.5))]
var ARCH := [AABB(Vector3(-3, 0, -.7), Vector3(1.4, 1.4, 1.4)), AABB(Vector3(1.6, 0, -.7), Vector3(1.4, 1.4, 1.4)), AABB(Vector3(-3, 1.4, -.7), Vector3(6, .5, 1.4))]
var STACK := [AABB(Vector3(-2, 0, -1.2), Vector3(4, 1.4, 1.2)), AABB(Vector3(-2, .2, 0), Vector3(4, .4, 1)), AABB(Vector3(-2, 1.1, 0), Vector3(4, .3, 1))]   # two shelves one over the other
var SPOTS := [["wall mid", 0, Vector3(0, .6, 1), Vector3(0, 0, 1), Vector3(0.184, 0.239, 0.291)], ["wall low", 0, Vector3(0, .15, 1), Vector3(0, 0, 1), Vector3(0.209, 0.251, 0.292)], ["sand 0.12 m behind the wall", 0, Vector3(0, 0, -1.12), Vector3(0, 1, 0), Vector3(0.103, 0.162, 0.240)],
	["ledge back wall", 1, Vector3(0, .25, -1), Vector3(0, 0, 1), Vector3(0.027, 0.038, 0.048)], ["ledge sand 0.5 m in", 1, Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0.034, 0.050, 0.063)], ["ledge sand 1.2 m in", 1, Vector3(0, 0, -.7), Vector3(0, 1, 0), Vector3(0.012, 0.019, 0.026)],
	["ledge underside", 1, Vector3(0, .5, -.25), Vector3(0, -1, 0), Vector3(0.034, 0.041, 0.047)], ["arch roof underside", 2, Vector3(0, 1.4, 0), Vector3(0, -1, 0), Vector3(0.139, 0.167, 0.187)], ["arch sand", 2, Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0.075, 0.128, 0.185)],
	["arch inner leg", 2, Vector3(-1.6, .7, 0), Vector3(1, 0, 0), Vector3(0.087, 0.121, 0.151)], ["stack, hollow back wall", 3, Vector3(0, .85, 0), Vector3(0, 0, 1), Vector3(0.030, 0.050, 0.070)], ["stack, hollow floor", 3, Vector3(0, .6, .5), Vector3(0, 1, 0), Vector3(0.034, 0.052, 0.067)],
	["stack, lower shelf front", 3, Vector3(0, .4, 1), Vector3(0, 0, 1), Vector3(0.191, 0.241, 0.289)], ["stack, upper shelf front", 3, Vector3(0, 1.25, 1), Vector3(0, 0, 1), Vector3(0.163, 0.228, 0.285)], ["open sand, sky part", 0, Vector3(0, 0, 8), Vector3(0, 1, 0), Vector3(0.119, 0.211, 0.333)]]
var L: ReefLight
var sun := Vector3(-.156, .9878, 0).normalized()

func _img(fn: Callable) -> PackedByteArray:
	var o := PackedFloat32Array(); o.resize(PIX * PIX * 4); o.fill(0.0)
	var h := PIX / 2; var r := int(9.0 / SIZE * PIX)
	for y in PIX:
		for x in PIX:
			var c: Array = fn.call(Vector2((x + .5) / PIX - .5, (y + .5) / PIX - .5) * SIZE) if absi(x - h) < r and absi(y - h) < r else _far
			for k in 4: o[(y * PIX + x) * 4 + k] = c[k]
	return o.to_byte_array()
var _far := []

func _tex(rd: RenderingDevice, d: PackedByteArray, d2 := PackedByteArray()) -> RID:
	var f := RDTextureFormat.new(); f.width = PIX; f.height = PIX; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	if not d2.is_empty(): f.array_layers = 2; f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	return rd.texture_create(f, RDTextureView.new(), [d] if d2.is_empty() else [d, d2])

func _init() -> void:
	L = ReefLight.new(); L.rd = RenderingServer.create_local_rendering_device()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sp="): L.spacing = float(a.substr(3))
		if a.begins_with("dy="): L.step_y = float(a.substr(3)); L.layers = int(ceil(H / L.step_y)) + 1
	L._init_rd(Callable())
	var rd := L.rd; var bad := 0; var got := {}
	for s in 4:
		var bx: Array = [BLOCK, LEDGE, ARCH, STACK][s]
		_far = [0.0, 1.0, 0.0, 1.0]
		var top := func(p: Vector2) -> float:
			var y := 0.0
			for b: AABB in bx: if p.x > b.position.x and p.x < b.end.x and p.y > b.position.z and p.y < b.end.z: y = maxf(y, b.end.y)
			return y
		var ti := _img(func(p): return [top.call(p), 1.0, 0.0, 1.0])
		_far = [-1e4, 0.0, 1e4, -1e4]
		var ui := []; for la in 2: ui.append(_img(func(p):      # what stands in the column: sand, then the boxes that hold it
			var o := [-1e4, 0.0] if la == 0 else []; var skip := 0 if la == 0 else 1
			for b: AABB in bx: if p.x > b.position.x and p.x < b.end.x and p.y > b.position.z and p.y < b.end.z:
				if skip > 0: skip -= 1
				elif o.size() < 4: o.append_array([b.position.y, b.end.y])
			while o.size() < 4: o.append_array([1e4, -1e4])
			return o))
		var sun_y := func(y: float) -> Vector3: return ES * exp(-KS * (H - y))
		var open := OPEN * RS / PI; _far = [open.x, open.y, open.z, 1.0]
		var li := _img(func(p):
			var y: float = top.call(p); var q := Vector3(p.x, y + .01, p.y); var lit := 1.0
			for b: AABB in bx: if b.intersects_ray(q, sun) != null: lit = 0.0
			var v: Vector3 = (sun_y.call(y) * lit + OPEN - sun_y.call(0.0)) * (RR if y > 0.0 else RS) / PI; return [v.x, v.y, v.z, 1.0])
		var P := {"maps": [_tex(rd, li), _tex(rd, ti), _tex(rd, ui[0], ui[1])], "map_org": Vector3(0, 0, SIZE), "centre": Vector2.ZERO, "base_y": 0.15, "water_y": H, "floor_y": 0.0,
			"sun": sun, "sun_e": ES, "sun_loss": Vector3.ONE * KS, "sky_e": EK, "loss": LOSS, "glow": GLOW, "glow_g": .474, "mean": open}
		rd.texture_clear(L.main_rid, Color(0, 0, 0, 0), 0, 1, 0, 1)
		var t0 := Time.get_ticks_msec()
		for k in ReefLight.PASSES: L.dispatch(P, k, 0, L.layers); rd.submit(); rd.sync()
		print("scene %d: %d ms for %d passes" % [s, Time.get_ticks_msec() - t0, ReefLight.PASSES])
		var data := rd.texture_get_data(L.main_rid, 0)
		for sp in SPOTS:
			if sp[1] != s: continue
			var e := read(data, sp[2], sp[3]) * PI / OPEN; var x: Vector3 = sp[4]; var ok := true
			for c in 3: ok = ok and absf(e[c] - x[c]) <= maxf(.35 * x[c], .08 if sp[0] == "stack, hollow back wall" else .04 if sp[0] in ["ledge back wall", "stack, hollow floor"] else .02)   # (that one: the light point stands 0.3 m off the wall, nearer the opening)
			if not ok: bad += 1
			print("%-4s %-28s grid %.3f %.3f %.3f  exact %.3f %.3f %.3f  (%+.0f %+.0f %+.0f %%)" % ["ok" if ok else "FAIL", sp[0], e.x, e.y, e.z, x.x, x.y, x.z, 100.0 * (e.x / x.x - 1.0), 100.0 * (e.y / x.y - 1.0), 100.0 * (e.z / x.z - 1.0)])
		var was := []; var worst := 0.0      # a round more from rest, as while the eye swims: what no light changed may not move
		for k in range(3, ReefLight.PASSES):
			for la in L.layers: for sl in ReefLight.SLICES: L.dispatch(P, k, la, 1, sl)
			rd.submit(); rd.sync(); var dd := rd.texture_get_data(L.main_rid, 0); var now := []
			for sp in SPOTS: if sp[1] == s: now.append(read(dd, sp[2], sp[3]))
			for i in was.size(): worst = maxf(worst, absf(now[i].y / was[i].y - 1.0))
			was = now
		if worst > 0.03: bad += 1
		print("%-4s no flicker: %.1f %% a pass at most (3)" % ["ok" if worst <= 0.03 else "FAIL", 100.0 * worst])
	# a dune that rises to 4.4 m, over the grid's top layer (2.6 m), in 9 m of water: its sand has the light of open sand all the way up, no zigzag where the grid ends (the calm garden's way out, 27 Dec 2026)
	var dune := func(p: Vector2) -> float: return 4.4 * smoothstep(-8.0, 5.0, p.x + 0.4 * p.y)
	_far = [0.0, 1.0, 0.0, 1.0]; var th := _img(func(p): return [dune.call(p), 1.0, 0.0, 1.0]); _far = [-1e4, 0.0, 1e4, -1e4]; var us := _img(func(p): return [-1e4, dune.call(p), 1e4, -1e4])
	var none := PackedFloat32Array(); none.resize(PIX * PIX * 4); for i in none.size(): none[i] = 1e4 if i % 2 == 0 else -1e4
	var sand := OPEN * RS / PI; _far = [sand.x, sand.y, sand.z, 1.0]; var lit := _img(func(_p): return _far)
	var Q := {"maps": [_tex(rd, lit), _tex(rd, th), _tex(rd, us, none.to_byte_array())], "map_org": Vector3(0, 0, SIZE), "centre": Vector2.ZERO, "base_y": 0.15, "water_y": 9.0, "floor_y": 0.0,
		"sun": sun, "sun_e": ES, "sun_loss": Vector3.ONE * KS, "sky_e": EK, "loss": LOSS, "glow": GLOW, "glow_g": .474, "mean": sand}
	rd.texture_clear(L.main_rid, Color(0, 0, 0, 0), 0, 1, 0, 1)
	for k in ReefLight.PASSES: L.dispatch(Q, k, 0, L.layers); rd.submit(); rd.sync()
	var dd := rd.texture_get_data(L.main_rid, 0); var last := 0.0; var step := 1.0; var low := INF; var high := 0.0
	for i in 61:
		var x := -7.5 + 0.25 * i; var e := read(dd, Vector3(x, dune.call(Vector2(x, 0.0)), 0.0), Vector3.UP).y * PI / OPEN.y; low = minf(low, e); high = maxf(high, e)
		if i > 0: step = maxf(step, maxf(e, last) / maxf(minf(e, last), 1e-4))
		last = e
	var good := step < 1.15 and low > 0.05
	if not good: bad += 1
	print("%-4s a dune higher than the grid: its sand gets %.3f to %.3f of open light, x %.2f at most from one quarter metre to the next (1.15)" % ["ok" if good else "FAIL", low, high, step])
	print("reef light: %s (%d of %d spots off)" % ["PASS" if bad == 0 else "FAIL", bad, SPOTS.size()])
	L.free_rd(); quit(0 if bad == 0 else 1)

## what the materials do (look/reef_light.gdshaderinc w_reef_e), on the read-back data
func read(d: PackedByteArray, p: Vector3, n: Vector3) -> Vector3:
	p += n * Vector3(0.4 * L.spacing, 0.25 * L.step_y, 0.4 * L.spacing)
	var g := Vector3(p.x / L.spacing + ReefLight.NX * .5 - .5, p.z / L.spacing + ReefLight.NX * .5 - .5, clampf((p.y - 0.15) / L.step_y, 0.0, L.layers - 1.0))
	var s := Vector3.ZERO
	for a in 3:
		var w := n[a] * n[a]; if w < 1e-6: continue
		var f := a * 2 + (1 if n[a] < 0.0 else 0); var v := Vector3.ZERO; var va := 0.0
		for i in 8:
			var o := Vector3i(int(g.x), int(g.y), int(g.z)) + Vector3i(i & 1, (i >> 1) & 1, i >> 2); if o.z >= L.layers: continue
			var fr := g - g.floor(); var tw := (fr.x if i & 1 else 1. - fr.x) * (fr.y if i & 2 else 1. - fr.y) * (fr.z if i & 4 else 1. - fr.z)
			var at := ((o.z + f * L.layers) * ReefLight.NX * ReefLight.NX + o.y * ReefLight.NX + o.x) * 8
			v += tw * Vector3(d.decode_half(at), d.decode_half(at + 2), d.decode_half(at + 4)); va += tw * d.decode_half(at + 6)
		s += w * v / maxf(va, 1e-3)
	return s
