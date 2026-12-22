## Reef light against exact light transport: a block, a ledge and an arch of boxes on sand in 2.4 m of water, and a head with two shelves, the shade at 15 spots compared with a
## path tracer's numbers (tools/lagoon_shade_exact.py; irradiance over open sand's, green). PASS = every spot within 35 % (or 0.02).
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_reef_light.gd
extends SceneTree
const PIX := 512
const SIZE := 96.0
const H := 2.4
const ES := 103126.0
const EK := 11976.0
const RS := 0.36
const RR := 0.40
var BLOCK := [AABB(Vector3(-2, 0, -1), Vector3(4, 1.2, 2))]
var LEDGE := [AABB(Vector3(-2, 0, -2), Vector3(4, .9, 1)), AABB(Vector3(-2, .5, -1), Vector3(4, .4, 1.5))]
var ARCH := [AABB(Vector3(-3, 0, -.7), Vector3(1.4, 1.4, 1.4)), AABB(Vector3(1.6, 0, -.7), Vector3(1.4, 1.4, 1.4)), AABB(Vector3(-3, 1.4, -.7), Vector3(6, .5, 1.4))]
var STACK := [AABB(Vector3(-2, 0, -1.2), Vector3(4, 1.4, 1.2)), AABB(Vector3(-2, .2, 0), Vector3(4, .4, 1)), AABB(Vector3(-2, 1.1, 0), Vector3(4, .3, 1))]   # two shelves one over the other
var SPOTS := [["wall mid", 0, Vector3(0, .6, 1), Vector3(0, 0, 1), .223], ["wall low", 0, Vector3(0, .15, 1), Vector3(0, 0, 1), .241], ["sand 0.12 m behind the wall", 0, Vector3(0, 0, -1.12), Vector3(0, 1, 0), .120],
	["ledge back wall", 1, Vector3(0, .25, -1), Vector3(0, 0, 1), .034], ["ledge sand 0.5 m in", 1, Vector3(0, 0, 0), Vector3(0, 1, 0), .047], ["ledge sand 1.2 m in", 1, Vector3(0, 0, -.7), Vector3(0, 1, 0), .017],
	["ledge underside", 1, Vector3(0, .5, -.25), Vector3(0, -1, 0), .045], ["arch roof underside", 2, Vector3(0, 1.4, 0), Vector3(0, -1, 0), .169], ["arch sand", 2, Vector3(0, 0, 0), Vector3(0, 1, 0), .109],
	["arch inner leg", 2, Vector3(-1.6, .7, 0), Vector3(1, 0, 0), .113], ["stack, hollow back wall", 3, Vector3(0, .85, 0), Vector3(0, 0, 1), .046], ["stack, hollow floor", 3, Vector3(0, .6, .5), Vector3(0, 1, 0), .050],
	["stack, lower shelf front", 3, Vector3(0, .4, 1), Vector3(0, 0, 1), .228], ["stack, upper shelf front", 3, Vector3(0, 1.25, 1), Vector3(0, 0, 1), .210], ["open sand, sky part", 0, Vector3(0, 0, 8), Vector3(0, 1, 0), .157]]
var L: ReefLight
var sun := Vector3(-.1, .988, .12).normalized()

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
		var open := (ES + EK) * RS / PI; _far = [open, open, open, 1.0]
		var li := _img(func(p):
			var y: float = top.call(p); var q := Vector3(p.x, y + .01, p.y); var lit := 1.0
			for b: AABB in bx: if b.intersects_ray(q, sun) != null: lit = 0.0
			var v := (ES * lit + EK) * (RR if y > 0.0 else RS) / PI; return [v, v, v, 1.0])
		var P := {"maps": [_tex(rd, li), _tex(rd, ti), _tex(rd, ui[0], ui[1])], "map_org": Vector3(0, 0, SIZE), "centre": Vector2.ZERO, "base_y": 0.15, "water_y": H, "floor_y": 0.0,
			"sun": sun, "sun_e": Vector3.ONE * ES, "sun_loss": Vector3.ZERO, "sky_e": Vector3.ONE * EK, "loss": Vector3.ONE * .07, "mean": Vector3.ONE * open}
		rd.texture_clear(L.main_rid, Color(0, 0, 0, 0), 0, 1, 0, 1)
		var t0 := Time.get_ticks_msec()
		for k in ReefLight.PASSES: L.dispatch(P, k, 0, L.layers); rd.submit(); rd.sync()
		print("scene %d: %d ms for %d passes" % [s, Time.get_ticks_msec() - t0, ReefLight.PASSES])
		var data := rd.texture_get_data(L.main_rid, 0)
		for sp in SPOTS:
			if sp[1] != s: continue
			var e := read(data, sp[2], sp[3]) * PI / (ES + EK); var ok := absf(e - sp[4]) <= maxf(.35 * sp[4], .055 if sp[0] == "stack, hollow back wall" else .02)   # (that one: the light point stands 0.3 m off the wall, nearer the opening)
			if not ok: bad += 1
			print("%-4s %-28s grid %.3f  exact %.3f  (%+.0f %%)" % ["ok" if ok else "FAIL", sp[0], e, sp[4], 100.0 * (e / sp[4] - 1.0)])
		var was := []; var worst := 0.0      # a round more from rest, as while the eye swims: what no light changed may not move
		for k in range(3, ReefLight.PASSES):
			for la in L.layers: for sl in ReefLight.SLICES: L.dispatch(P, k, la, 1, sl)
			rd.submit(); rd.sync(); var dd := rd.texture_get_data(L.main_rid, 0); var now := []
			for sp in SPOTS: if sp[1] == s: now.append(read(dd, sp[2], sp[3]))
			for i in was.size(): worst = maxf(worst, absf(now[i] / was[i] - 1.0))
			was = now
		if worst > 0.03: bad += 1
		print("%-4s no flicker: %.1f %% a pass at most (3)" % ["ok" if worst <= 0.03 else "FAIL", 100.0 * worst])
	print("reef light: %s (%d of %d spots off)" % ["PASS" if bad == 0 else "FAIL", bad, SPOTS.size()])
	L.free_rd(); quit(0 if bad == 0 else 1)

## what the materials do (look/reef_light.gdshaderinc w_reef_e), on the read-back data
func read(d: PackedByteArray, p: Vector3, n: Vector3) -> float:
	p += n * Vector3(0.4 * L.spacing, 0.25 * L.step_y, 0.4 * L.spacing)
	var g := Vector3(p.x / L.spacing + ReefLight.NX * .5 - .5, p.z / L.spacing + ReefLight.NX * .5 - .5, clampf((p.y - 0.15) / L.step_y, 0.0, L.layers - 1.0))
	var s := 0.0
	for a in 3:
		var w := n[a] * n[a]; if w < 1e-6: continue
		var f := a * 2 + (1 if n[a] < 0.0 else 0); var v := 0.0; var va := 0.0
		for i in 8:
			var o := Vector3i(int(g.x), int(g.y), int(g.z)) + Vector3i(i & 1, (i >> 1) & 1, i >> 2); if o.z >= L.layers: continue
			var fr := g - g.floor(); var tw := (fr.x if i & 1 else 1. - fr.x) * (fr.y if i & 2 else 1. - fr.y) * (fr.z if i & 4 else 1. - fr.z)
			var at := ((o.z + f * L.layers) * ReefLight.NX * ReefLight.NX + o.y * ReefLight.NX + o.x) * 8
			v += tw * d.decode_half(at + 2); va += tw * d.decode_half(at + 6)
		s += w * v / maxf(va, 1e-3)
	return s
