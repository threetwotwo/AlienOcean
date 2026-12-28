## Bubbles seen from over the water 1.0.0 (bubble thread, 28 Dec 2026): look/bubble.gdshader draws them over the sea's surface, on the ray their light arrives on.
##   A1 a bubble stands where a stone at the same place is drawn, from three heights of view     A2 a stone over it, under the water too, hides it
##   A3 it is there at all with the lens a hand over the water                                   A4 a dive's foam lies on the water, spreads, and is gone in under four seconds
## Planted faults: -- --fault straight (bubbles where they would be without the bend: A1), -- --fault bare (never hidden: A2)
## Needs a renderer (lavapipe will do), about a minute. Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 --script res://tests/test_bubbles_air.gd
extends SceneTree
const Lab := preload("res://tools/bubble_lab.gd")
const S := LagoonWaterField.SURFACE_Y
var wr: WorldRoot; var cam: Camera3D; var bub: Bubbles; var sv := Lab.Services.new(); var stone: MeshInstance3D; var lid: MeshInstance3D
var fails := 0; var plain: Image
const AT := Vector3(0.0, S - 0.6, 0.0)      # the bubble and the stone
const VIEWS := [[35.0, 1.6], [55.0, 1.2], [80.0, 1.0], [12.0, 0.12]]      # how steep the lens looks (degrees), how high it is over the water (m)

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _ball(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = r; sp.height = 2.0 * r; mi.mesh = sp
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.02, 0.02, 0.02)); mi.material_override = m; root.add_child(mi); mi.visible = false; return mi

func _initialize() -> void:
	root.size = Vector2i(480, 360); root.use_taa = false; wr = WorldRoot.new(); wr.floor_y = S - 4.0; root.add_child(wr); wr.hours = 11.0; wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.03; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	sv.water = sv; bub = Bubbles.new(); root.add_child(bub); bub.services = sv
	stone = _ball(0.014); stone.position = AT; lid = _ball(0.12)
	var fault := " ".join(OS.get_cmdline_user_args()); var sh := Shader.new(); sh.code = (bub.material_override as ShaderMaterial).shader.code
	if "straight" in fault: sh.code = sh.code.replace("sea_seen(vec3(c.x, min(c.y, water_y - 0.002), c.z), lens)", "c")
	if "bare" in fault: sh.code = sh.code.replace("< p_eye.w - 0.02) discard", "< 0.0) discard")
	(bub.material_override as ShaderMaterial).shader = sh
	_foam(); _run()

func _foam() -> void:
	var a := sv.clock.t; bub._splash_burst(Vector3(0, S, 0), 2.2, true, a); var last := 0.0; var lots := 0; var far := 0.0
	for i in Bubbles.SLOTS:
		var c := bub.multimesh.get_instance_color(i); var d := bub.multimesh.get_instance_custom_data(i); var x: Transform3D = bub._xf[i]
		if c.g > 1.5 and x.basis.y.x < 9.0 and d.g > 0.0 and absf(d.b - 0.02) < 0.001: lots += 1; last = maxf(last, x.basis.z.x + d.g - (a - bub.epoch)); far = maxf(far, Vector2(x.basis.x.x, x.basis.x.z).length() * d.a)
	check("A4 foam on the water", lots >= 10 and last < 4.0 and far > 0.25 and far < 1.2, "%d patches, the last gone after %.1f s, the farthest pushed out %.2f m" % [lots, last, far])
	for i in Bubbles.SLOTS: bub.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3.ZERO))

## the middle and the number of the pixels that differ from the plain water
func _mark(im: Image) -> Vector3:
	var sum := Vector2.ZERO; var w := 0.0
	for y in im.get_height():
		for x in im.get_width():
			var a := im.get_pixel(x, y); var b := plain.get_pixel(x, y); var d := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if d > 0.06: sum += Vector2(x, y); w += 1.0
	return Vector3(sum.x / maxf(w, 1.0), sum.y / maxf(w, 1.0), w)
func _bead(on: bool) -> void:      # a bubble of 14 mm held at AT: not rising
	bub.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.ZERO, bub.drift_at(sv.clock.t), Vector3(-0.2, 0.014 if on else 0.0, S)), AT)); bub.multimesh.set_instance_custom_data(0, Color(9.0, 99.0, 0.001, 0.2)); bub.multimesh.set_instance_color(0, Color(0.3, 0.0, 0.0, 1.0))


func _shot(st: bool, li: bool, be: bool) -> Image:      # what lies there, then five frames (the sea's own pictures are one behind)
	stone.visible = st; lid.visible = li; _bead(be)
	for i in 5: await process_frame
	return root.get_texture().get_image()

func _run() -> void:
	for i in 20: await process_frame
	wr._surface.fft.hold = true
	for i in VIEWS.size():
		var v: Array = VIEWS[i]; var a := deg_to_rad(v[0]); var over: float = v[1]
		cam.position = Vector3(0, S + over, 0.8 if over < 0.3 else over / tan(a) + 0.3); cam.look_at(AT + Vector3(0, 0.15, 0), Vector3.UP); wr.set_fov(40.0); wr.apply(cam.position.y)
		lid.position = AT + (cam.position - AT).normalized() * 0.16
		plain = await _shot(false, false, false); var o := _mark(await _shot(true, false, false)); var m := _mark(await _shot(false, false, true)); var off := Vector2(m.x - o.x, m.y - o.y).length()
		if over < 0.3: check("A3 a hand over the water", m.z > 8.0 and off < 6.0, "%d px of bubble, %.1f px off" % [m.z, off])
		else: check("A1 where the stone is, view %d" % (i + 1), m.z > 8.0 and off < 3.0, "%.1f px off, %d px of bubble, %d of stone" % [off, m.z, o.z])
		if i == 1: plain = await _shot(false, true, false); var h := _mark(await _shot(false, true, true)); check("A2 hidden behind a stone", h.z < 1.0, "%d px seen" % h.z)
	print("BUBBLES AIR ", "FAILED %d" % fails if fails else "all passed"); quit(1 if fails else 0)
