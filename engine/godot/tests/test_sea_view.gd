## The sea seen from the air (look/port_view.gdshaderinc sea_seen, look/sea_top.gdshader 0.12): a red ball under water, read back from drawn frames.
##   V1 without the surface drawn: the ball stands where Snell's law puts it (exact by bisection), within a pixel, from 3 cm to 8 m over the water
##   V2 through the drawn, rippling sea: one ball, not two, and within 1.5 degrees of that place (0.11.9 showed it bent and straight near the lens)
##   V3 an eye under water sees it straight
##   V4 an eye near the water: no far floor shows past the sea's own horizon (an orange line crept along it in the first real reef pictures), 7 heights from 2 cm up, 3 s each
##   V5 the lens at the water, 2 to 9 cm over it, on a calm sea: one ball, where the growing bend shows it (the surface used to bend fully there, the things
##      under it hardly: the picture's last row was drawn as streaks up to the horizon, the first real picture at the waterline, 23 Dec)
##   V6 the lens half in the lagoon's own waves, 6 heights: no bare line where the water meets the lens (between the drawn sea and the water under the lens a
##      few rows showed the scene without any water: an orange line across the sand, from two different wave heights)
##   V7 the lens 28 cm over the lagoon's waves, over a rippled floor: the picture's last rows hold the floor too, not its last row drawn out upright
##      (a ripple there bends the ray to a spot below the picture, which nothing holds: first seen in the look check's own waterline view, 23 Dec)
##   V8 in a 3 m swell, what a trough lays bare keeps its true place at every moment, also while the eye rides up and down (Gary, 2 Jan 2027: "The climbing water is morphing the target behind it")
##   V9 beside a body in clear water there is clear water: no dots of its colour off its own picture (Gary, 29 Dec 2026: "i see faint black thin hairlines too"; its outline was cast a hand away from it)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sea_view.gd [-- --fault]
##   --fault draws it straight (AO_SEA_VIEW=0): V1 must fail
extends SceneTree
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform vec3 paint;
void vertex() { PORT_VIEW((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() { ALBEDO = paint * water_exposure * 40000.0; }
"""
## eye over the water, ball under it, how far away (m)
const LOW := [[0.02, 1.0, 3.2], [0.04, 1.5, 2.6], [0.06, 1.5, 1.8], [0.09, 1.0, 1.0]]   # steep enough that the mirrored sky does not hide it
const AT := [[1.3, 2.3, 2.6], [1.3, 2.3, 4.0], [1.3, 1.2, 1.4], [0.3, 1.0, 3.0], [2.5, 2.3, 9.0], [8.0, 2.3, 6.0], [0.4, 2.3, 0.6], [0.2, 2.3, 12.0]]
var wr: WorldRoot; var cam: Camera3D; var ball: MeshInstance3D; var sea: Node3D; var n := 0; var i := 0; var part := 0; var bad := 0; var worst := 0.0; var note := []; var floor_far: MeshInstance3D; var reef_top: MeshInstance3D; var fresh := true   # fresh = a part's first frame

func _paint(c: Vector3) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = CODE; var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("paint", c); return m

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	if "--fault" in OS.get_cmdline_user_args(): WorldRoot.SEA_VIEW = 0.0
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); sea = wr.make_surface(); root.add_child(sea)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); pm.subdivide_width = 240; pm.subdivide_depth = 240
	sand.mesh = pm; sand.material_override = _paint(Vector3(0.002, 0.005, 0.005)); sand.position.y = wr.water.level - 2.4; root.add_child(sand)
	ball = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 32; s.rings = 16; ball.mesh = s; ball.material_override = _paint(Vector3(1.0, 0.0, 0.0)); root.add_child(ball)

func _n(a: float) -> float: return lerpf(1.0, 1.333, smoothstep(0.0, 0.12, a))   # port_view sea_n

func _snell(a: float, z: float, R: float) -> float:   # the crossing's distance: the ray that leaves the eye, bends at the level where the bend begins (under the troughs, WorldRoot.sea_bend) and meets the ball
	var lo := 0.0; var hi := R; var n := _n(a); var low := WorldRoot.sea_bend.x; a += low; z -= low
	for k in 60:
		var x := 0.5 * (lo + hi); var s := x / sqrt(x * x + a * a)
		if x + z * s / sqrt(n * n - s * s) > R: hi = x
		else: lo = x
	return 0.5 * (lo + hi)

func _put(a: float, z: float, R: float, size: float) -> float:   # -> where it should be seen, degrees under the horizon
	ball.position = Vector3(0, wr.water.level - z, -R); ball.scale = Vector3.ONE * size
	var down := rad_to_deg(atan2(a + WorldRoot.sea_bend.x, _snell(a, z, R))) if a > 0.0 else rad_to_deg(atan2(z + a, R))
	cam.position = Vector3(0, wr.water.level + a, 0); cam.rotation_degrees = Vector3(clampf(8.0 - down, -89.0, 0.0), 6, 0)
	return down

func _see() -> Array:   # [degrees under the horizon of the red's middle, how many separate reds of 6 pixels and a hundredth of all or more (a dotted hairline on an outline is no second ball)]
	var im := root.get_texture().get_image(); var w := im.get_width(); var red := {}
	for y in im.get_height():
		for x in w:
			var c := im.get_pixel(x, y); if c.r > 0.25 and c.r > 1.15 * maxf(c.g, c.b): red[y * w + x] = true
	var least := maxi(6, red.size() / 100); var sum := Vector2.ZERO; var cnt := 0; var spots := 0
	while not red.is_empty():
		var todo := [red.keys()[0]]; red.erase(todo[0]); var got := []
		while not todo.is_empty():
			var p: int = todo.pop_back(); got.append(p)
			for dy in range(-2, 3): for dx in range(-2, 3):
				var q := p + dy * w + dx; if red.has(q): red.erase(q); todo.append(q)
		if got.size() >= least:
			spots += 1
			for p in got: sum += Vector2(p % w + 0.5, p / w + 0.5); cnt += 1
	if cnt == 0: return [NAN, 0]
	var d := cam.project_ray_normal(sum / cnt); return [rad_to_deg(atan2(-d.y, Vector2(d.x, d.z).length())), spots]

func _strays() -> int:   # dots of the ball's colour that do not hang together with its largest piece
	var im := root.get_texture().get_image(); var w := im.get_width(); var red := {}; var all := 0; var most := 0
	for y in im.get_height():
		for x in w: var c := im.get_pixel(x, y); if c.r > 0.15 and c.r > maxf(c.g, c.b): red[y * w + x] = true; all += 1
	while not red.is_empty():
		var todo := [red.keys()[0]]; red.erase(todo[0]); var got := 0
		while not todo.is_empty():
			var p: int = todo.pop_back(); got += 1
			for dy in range(-1, 2): for dx in range(-1, 2): var q := p + dy * w + dx; if red.has(q): red.erase(q); todo.append(q)
		most = maxi(most, got)
	return all - most

func _far() -> void:   # a red floor, 2.5 km of it
	var pm := PlaneMesh.new(); pm.size = Vector2(5000, 5000); pm.subdivide_width = 500; pm.subdivide_depth = 500
	var f := MeshInstance3D.new(); f.mesh = pm; f.material_override = _paint(Vector3(1.0, 0.0, 0.0)); f.position.y = wr.water.level - 3.0; root.add_child(f); ball.visible = false; floor_far = f
	var top := PlaneMesh.new(); top.size = Vector2(36, 18); top.subdivide_width = 120; top.subdivide_depth = 60      # and a reef's flat top 25 cm under the water, 4 to 22 m off
	reef_top = MeshInstance3D.new(); reef_top.mesh = top; reef_top.material_override = f.material_override; reef_top.position = Vector3(0, wr.water.level - 0.25, -13); root.add_child(reef_top)

func _end(id: String, what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what, " ", note); if not yes: bad += 1
	note = []; worst = 0.0; i = 0; part += 1; fresh = true

func _process(_d: float) -> bool:
	n += 1
	if n == 1 and OS.get_environment("PART") != "": part = int(OS.get_environment("PART"))   # start at this part (V1 = 0), while working on it
	if n == 2: wr.apply(1.0); wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0
	if n < 4: return false
	var first := fresh; fresh = false
	match part:
		0:
			sea.visible = false; var a: Array = AT[i]; var want := _put(a[0], a[1], a[2], 0.03 * a[2] + 0.02)
			if n % 4 == 3:
				var g := _see(); var e := absf(g[0] - want); worst = maxf(worst, e if g[1] > 0 else 99.0); note.append("%.2f of %.2f" % [g[0], want]); i += 1
				if i == AT.size(): _end("V1", "the ball stands where the bent light shows it (degrees down, want), worst %.3f of 0.12" % worst, worst < 0.12)
		1:
			sea.visible = true; var a: Array = AT[i]; var want := _put(a[0], a[1], a[2], 0.25)
			if n % 8 == 7:
				if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/v2_%d.png" % i)
				var g := _see(); if a[0] > 0.25: worst = maxf(worst, absf(g[0] - want) if g[1] == 1 else 99.0)
				note.append("%d at %.2f of %.2f" % [g[1], g[0], want]); i += 1
				if i == AT.size() - 1: _end("V2", "through the rippling sea: one ball, near its place, worst %.2f of 1.5" % worst, worst < 1.5)
		2:
			var want := _put(-1.0, 2.0, 3.0, 0.1)
			if n % 8 == 7: var g := _see(); note.append("%.2f of %.2f" % [g[0], want]); _end("V3", "under water: straight", absf(g[0] - want) < 0.12)
		3:
			if first: _far()
			var a: float = [0.008, 0.03, 0.08, 0.2, 0.4, 1.3, 4.0][i]; cam.position = Vector3(0, wr.water.level + a, 0); cam.rotation_degrees = Vector3(0, 6, 0)
			reef_top.visible = a < 0.15; var under := 0 if a < 0.15 else 12     # from so low the reef's top lies right under the horizon, and may: only what stands over it counts
			if n % 16 == 15:
				var im := root.get_texture().get_image(); var got := 0
				for y in range(im.get_height() / 2 - 12, im.get_height() / 2 + under + 1): for x in im.get_width():
					var c := im.get_pixel(x, y); if c.r > 0.1 and c.r > 1.15 * maxf(c.g, c.b): got += 1
				if OS.get_environment("OUT") != "" and n % 48 == 47: im.save_png(OS.get_environment("OUT") + "/v4_%d.png" % i)
				worst = maxf(worst, got); note.append(got)
				if n % 48 == 47: i += 1
				if i == 7: _end("V4", "pixels of the far floor along the horizon, worst %d of 8 (sand drawn at the level sea's own edge: 337)" % worst, worst <= 8.0)
		4:
			if floor_far: floor_far.visible = false; reef_top.visible = false
			if first: ball.visible = true; var calm := SeaSpectrum.LAGOON.duplicate(); calm.merge({"U10": 0.5, "swell_hs": 0.004}, true); sea.fft.set_params(calm)
			var a: Array = LOW[i]; var want := _put(a[0], a[1], a[2], 0.25)
			if n % 16 == 15:
				if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/v5_%d.png" % i)
				var g := _see(); worst = maxf(worst, absf(g[0] - want) if g[1] == 1 else 99.0); note.append("%d at %.2f of %.2f" % [g[1], g[0], want]); i += 1
				if i == LOW.size(): _end("V5", "the lens at the water: one ball, near its place, worst %.2f of 1.5" % worst, worst < 1.5)
		5:
			if first:
				ball.visible = false; sea.fft.set_params(SeaSpectrum.LAGOON.duplicate()); cam.rotation_degrees = Vector3(-6, 6, 0)
				var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); pm.subdivide_width = 200; pm.subdivide_depth = 200; f.mesh = pm; f.material_override = _paint(Vector3(0.012, 0.006, 0.006)); f.position.y = wr.water.level - 2.3; root.add_child(f)
			cam.position = Vector3(0, wr.water.level + 0.012 * i - 0.012, 0)
			if n % 16 == 15:
				var im := root.get_texture().get_image(); if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/v6_%d.png" % i)
				var bare := 0
				for x in range(4, im.get_width(), 8): for y in range(int(im.get_height() * 0.46), im.get_height()):   # from 3 degrees under the horizon down (V4 holds the horizon itself)
					var c := im.get_pixel(x, y); if c.r > 1.35 * maxf(c.g, c.b): bare += 1
				worst = maxf(worst, bare); note.append(bare); i += 1
				if i == 6: _end("V6", "the lens half in a wave: pixels of bare floor along the water's edge, worst %d of 6" % worst, worst <= 6.0)
		6:
			if first:
				for c in root.get_children(): if c is MeshInstance3D: c.visible = false
				var m := _paint(Vector3(0.02, 0.06, 0.06)); m.shader = m.shader.duplicate(); m.shader.code = CODE.replace("void vertex() {", "varying vec3 at;\nvoid vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;").replace("ALBEDO = paint", "ALBEDO = paint * (1.0 + 0.8 * sin(at.x * 31.0) * sin(at.z * 47.0))")
				var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); pm.subdivide_width = 200; pm.subdivide_depth = 200; f.mesh = pm; f.material_override = m; f.position.y = wr.water.level - 1.6; root.add_child(f)
				cam.position = Vector3(0, wr.water.level + 0.28, 0); cam.rotation_degrees = Vector3(-14, 6, 0)
			if n % 8 == 7:
				var im := root.get_texture().get_image(); if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/v7_%d.png" % i)
				var h := im.get_height(); var same := 0      # columns whose last 8 rows are one colour
				for x in range(2, im.get_width(), 4):
					var lo := 9.0; var hi := 0.0
					for y in range(h - 8, h): var g := im.get_pixel(x, y).g; lo = minf(lo, g); hi = maxf(hi, g)
					if hi - lo < 0.006: same += 1
				worst += same / 14.0; note.append(same); i += 1      # the mean: at any one moment some columns are plain by chance
				if i == 14: _end("V7", "columns of 240 that end in a drawn-out stripe, mean of 14 moments %.0f of 15" % worst, worst <= 15.0)
		7:
			if first:
				for c in root.get_children(): if c is MeshInstance3D: c.visible = false
				ball.visible = true; sea.visible = false; var open := SeaSpectrum.LAGOON.duplicate(); open.merge({"U10": 12.0, "swell_hs": 3.0}, true); sea.fft.set_params(open); WaterlineEffect.hs = float(sea.fft.moments.mom_r.w)
			ball.position = Vector3(0, wr.water.level - 1.0, -8.0); ball.scale = Vector3.ONE * 0.3; cam.position = Vector3(0, wr.water.level + 3.0, 0); cam.rotation_degrees = Vector3(-20, 6, 0); wr.set_eye_wave(1.2 * sin(0.4 * n))
			if n % 8 == 7:
				var g := _see(); var want := rad_to_deg(atan2(4.0, 8.0)); worst = maxf(worst, absf(g[0] - want) if g[1] == 1 else 99.0); note.append("%.3f of %.3f" % [g[0], want]); i += 1
				if i == 6: wr.set_eye_wave(0.0); _end("V8", "in a 3 m swell what a trough lays bare, 1 m under the still level, is drawn where it truly stands at every moment, worst %.3f of 0.05 degrees (bent there, as until 2 Jan 2027: 2)" % worst, worst < 0.05)
		8:
			if first:
				for c in root.get_children(): if c is MeshInstance3D: c.visible = false
				ball.visible = true; sea.visible = true; var fair := SeaSpectrum.LAGOON.duplicate(); fair.merge({"U10": 6.0, "swell_hs": 0.09}, true); sea.fft.set_params(fair); WaterlineEffect.hs = float(sea.fft.moments.mom_r.w)
				var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); pm.subdivide_width = 200; pm.subdivide_depth = 200; f.mesh = pm; f.material_override = _paint(Vector3(0.002, 0.03, 0.03)); f.position.y = wr.water.level - 2.4; root.add_child(f)
			ball.position = Vector3(0, wr.water.level - 0.7, -2.2); ball.scale = Vector3(0.5, 1.2, 0.5); cam.position = Vector3(0, wr.water.level + 1.9, 0); cam.rotation_degrees = Vector3(-44, 6, 0)
			if n % 8 == 7:
				if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/v9_%d.png" % i)
				var g := _strays(); worst += g / 8.0; note.append(g); i += 1
				if i == 8: _end("V9", "dots of a body's colour in the clear water beside it, mean of 8 moments %.1f of 4 (until 3 Jan 2027: 40)" % worst, worst < 4.0)
		9: print("sea view: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
	return false
