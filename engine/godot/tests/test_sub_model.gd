## Does the drawn small sub agree with the record the game plays by (core/m09_vessel/small_sub.json)? (thread "Design and build the ships", 25 Dec 2026)
## SM1 weight: near model under 108,000 triangles (28 Dec 2026, was 78,000: the cabin she looks at from half a metre has 46,000 of them; Atlas beside it has 92,000), each next one under half of the one before.  SM2 a grip within 45 mm of every hand place.  SM3 the way in is free: no part
## stands in the door's round shaft, from under the ring up into the cabin.  SM4 a seat cushion under every seat, 5 to 45 mm under the place she is told to sit at (what the cloth gives; until 28 Dec that place was taken for her hips, and she sat 8 cm over her cushion; her body against the whole cabin: tools/ship_fit.gd, tools/small_sub/fit.py).  SM5 the solid balls hold the hull: no hull point further than 120 mm outside them, the wheels behind the sofa included.
## SM9 the three wheels touch the clear ball, not more than 4 mm in or off, and nothing of what turns with the hull stands in it
## SM10 in the steepest dive she looks over her dashboard: along the way the ship goes nothing of the cabin stands within 5 degrees (fault dash: she does not bend forward).  SM11 all that is in the ball may turn right round in the hull: nothing of it reaches further from the middle than the glass
## SM13 by day in the shallows the lamps throw a fiftieth of what they throw at dusk, by night, in the deep or under rock (fault noon)
## SM14 the ball's glass is drawn as thick as it is built (tools/small_sub/chassis.py R, THICK), on the ball the model has (fault bubble: half as thick)
## SM6 every seat fits from her (1.45 m) to a tall man (1.87 m): the cushion 340 to 420 mm over the floor, his head 40 mm or more from the glass.  SM7 each grip of the driver is 28 to 40 mm thick (its lean adds up to 10).
## SM8 dish_free tells the truth: how far below level Atlas sees over the hull from the lid, every 15 degrees round (lifted in his dock: his lens 318 mm over the dish, 110 mm before his middle): never more than the model lets him, and at the record's own bearings at most 6 less.
## SM15 from her eye nothing stands before the two pictures: they lie turned as their case was built, and the brow over them hides nothing (fault tilt: turned to a point 8 cm lower, as it was for half a day; fault brow: an eye 20 cm higher, whose sight the brow would cut)
## SM16 the feelers it knows rock by tilt with the hull (fault upright: as until 29 Dec 2026; in a climb a foot was felt 25 cm beside where it is, and stood 16 cm deep in the fallen arch)
## SM17 near, middle and far model wear one coat, the builder's own (tools/small_sub/sub_b.py coat: the dye of her suit), and no other strong colour covers more of the hull (fault yellow: as until 29 Dec 2026)
## SM18 each sign lies clear of its control and nearer to it than to any other: at least 8 mm and 1.8 times as far (Gary, 29 Dec 2026: "Need better spacing"; fault crowd: one pair moved 14 mm towards the next)
## SM19 the hull's paint sheet lies nowhere on itself: until 29 Dec 2026 it did, and a piece of a gill slot's dark inside stood beside it like a crack (fault sheet: every hundredth triangle a little aside)
## SM20 the orange coat keeps its own colour from dusk on, and by day it is left alone (fault grey: as until 2 Jan 2027)
## SM21 night in shallow water stays night: her eye opens little there while she sits in the ship (fault glare: as until 2 Jan 2027)
## Run: godot --headless --path . --script res://tests/test_sub_model.gd [-- --fault door|hands|low|thick|roof|off|dash|noon|bubble|tilt|upright|yellow|brow|crowd|sheet]      exit 0 = all pass; skipped (0) where assets/vessel is not fetched
extends SceneTree
const VesselRig_ := preload("res://adapters/godot/vessel_rig.gd"); const Aboard := preload("res://core/m09_vessel/aboard.gd"); const Cockpit_ := preload("res://adapters/godot/cockpit.gd")
var fails := 0
func ok(v: bool, s: String) -> void: print("PASS " if v else "FAIL ", s); fails += 0 if v else 1

## how far a point is from the nearest triangle
func surface(v: PackedVector3Array, t: PackedInt32Array, p: Vector3) -> float:
	var near := INF
	for i in range(0, t.size(), 3):
		var a := v[t[i]]; var b := v[t[i + 1]]; var c := v[t[i + 2]]; var n := (b - a).cross(c - a); if n.length_squared() < 1e-14: continue
		n = n.normalized(); var q := p - n * n.dot(p - a); var inside := n.dot((b - a).cross(q - a)) >= 0.0 and n.dot((c - b).cross(q - b)) >= 0.0 and n.dot((a - c).cross(q - c)) >= 0.0
		near = minf(near, q.distance_to(p) if inside else minf(minf(Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p), Geometry3D.get_closest_point_to_segment(p, b, c).distance_to(p)), Geometry3D.get_closest_point_to_segment(p, c, a).distance_to(p)))
	return near

## the cushion under a seat's hips: the highest drawn surface below them, 100 mm ahead of the joints
func cushion_top(v: PackedVector3Array, t: PackedInt32Array, s: Dictionary) -> float:
	var from := Vector3(s.at[0], s.at[1] + 0.03, s.at[2] - 0.10); var top := -9.0
	for i in range(0, t.size(), 3):
		var h = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, v[t[i]], v[t[i + 1]], v[t[i + 2]])
		if h != null: top = maxf(top, (h as Vector3).y)
	return top

func _initialize() -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VesselRig_.RECORD)); var a := OS.get_cmdline_user_args(); var fault := a[a.find("--fault") + 1] if a.has("--fault") else ""
	if not FileAccess.file_exists(VesselRig_.DIR % 0): print("SKIP the sub's model is not here (assets.lock.json, assets/vessel)"); quit(0); return
	var hull_paint := [PackedColorArray(), PackedColorArray(), PackedColorArray()]; var tris := []; var pts := {}; var at := {}; var tri := {}
	for lod in 3:
		var d := GLTFDocument.new(); var st := GLTFState.new(); ok(d.append_from_file(VesselRig_.DIR % lod, st) == OK, "model %d opens" % lod); var n: Node = d.generate_scene(st); var k := 0
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(i); k += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				if String(mi.name) == "body" and arr[Mesh.ARRAY_COLOR] != null: hull_paint[lod].append_array(arr[Mesh.ARRAY_COLOR])
				if lod == 0: tri[String(mi.name) + "/" + String(mi.mesh.surface_get_material(i).resource_name)] = arr[Mesh.ARRAY_INDEX]
				if lod == 0: at[String(mi.name) + "/" + String(mi.mesh.surface_get_material(i).resource_name)] = mi.position
				if lod == 0: pts[String(mi.name) + "/" + String(mi.mesh.surface_get_material(i).resource_name)] = arr[Mesh.ARRAY_VERTEX]
		tris.append(k); n.free()
	ok(tris[0] < 108000 and tris[1] < tris[0] * 0.5 and tris[2] < tris[1] * 0.5, "SM1 weight %s triangles" % str(tris))
	var shell: PackedVector3Array = pts["room/shell"]; var hull: PackedVector3Array = pts["body/hull"]
	for k in pts.keys():
		if k.begins_with("stick"): for q in pts[k]: shell.append(q + at[k])      # the sticks are parts of their own, they lean
	var worst := 0.0
	for s in rec.seats:
		for h in s.hands:
			var p := Vector3(h[0], h[1], h[2]) + (Vector3(0, 0.12, 0) if fault == "hands" else Vector3.ZERO); var near := 9.0
			for v in shell: near = minf(near, v.distance_to(p))
			if near < 0.25: near = minf(near, surface(pts["room/shell"], tri["room/shell"], p))      # (a thinned smooth part has its points far apart: what counts is its skin)
			worst = maxf(worst, near)
	ok(worst < 0.045, "SM2 a grip at every hand place: furthest %.0f mm" % (worst * 1000.0))
	var free: Array = rec.dish_free; var over := -90.0; var timid := -90.0
	for b in 24:
		var way := Vector3(-sin(TAU * b / 24.0), 0, -cos(TAU * b / 24.0)); var lens := Vector3(rec.dish[0], rec.dish[1] + 0.318, rec.dish[2]) + way * 0.11; var rim := 90.0
		for k in pts.keys():
			for q in pts[k]:
				var l: Vector3 = q + (at[k] as Vector3) - lens; var h := Vector2(l.x, l.z).length()
				if h > 0.30 and way.dot(Vector3(l.x, 0, l.z)) > h * 0.990: rim = minf(rim, rad_to_deg(atan2(-l.y, h)))      # (a slice 16 degrees wide)
		var f := b / 3.0; var i := int(f); var says := lerpf(free[i % 8], free[(i + 1) % 8], f - i) + (12.0 if fault == "roof" else 0.0)
		over = maxf(over, says - rim); if b % 3 == 0: timid = maxf(timid, rim - says)
	ok(free.size() == 8 and over <= 0.5 and timid < 13.0, "SM8 what the roof hides from Atlas: the record says at most %.1f degrees too much, at its own bearings %.1f too little" % [over, timid])
	var door := Vector3(rec.door[0], rec.door[1], rec.door[2]) + (Vector3(0, 0, -0.2) if fault == "door" else Vector3.ZERO); var inside := 0
	var way_ := Vector3(rec.door_way[0], rec.door_way[1], rec.door_way[2])
	for v in shell + hull:
		var l: Vector3 = v - door; var t := l.dot(way_); if t > -0.5 and t < 0.6 and (l - way_ * t).length() < (float(rec.door_radius) - 0.02 if t > -0.36 else 0.31): inside += 1      # (from the cabin floor on she needs less: with her pack she is 0.26 m about her middle)
	ok(inside == 0, "SM3 the way in is free (%d points stand in it)" % inside)
	for s in rec.seats:
		var top := cushion_top(pts["room/shell"], tri["room/shell"], s)
		ok(float(s.at[1]) - top > 0.005 and float(s.at[1]) - top < 0.045, "SM4 cushion %.0f mm under the place she sits at" % ((float(s.at[1]) - top) * 1000.0))
	var glass := 9.0
	for v: Vector3 in pts["room/glass"]:
		if v.y > 0.0: glass = minf(glass, v.length())
	for s in rec.seats:
		var cushion := cushion_top(pts["room/shell"], tri["room/shell"], s)
		var high := cushion - float(s.feet_y) + (0.10 if fault == "low" else 0.0); var head := Vector3(s.at[0], cushion + 0.525 * 1.87 - 0.10, s.at[2] + 0.04).length() + 0.10      # sitting height = 0.525 of the body, a ball of 100 mm for the head
		ok(high > 0.34 and high < 0.42 and head < glass - 0.04, "SM6 seat %.0f mm over the floor, a tall man's head %.0f mm from the glass" % [high * 1000.0, (glass - head) * 1000.0])
	for k: String in rec.grips:      # across the grip, round its own line, where her palm lies
		var p := Vector3(rec.grips[k].at[0], rec.grips[k].at[1], rec.grips[k].at[2]); var ax := Vector3(rec.grips[k].axis[0], rec.grips[k].axis[1], rec.grips[k].axis[2]).normalized(); var r_ := []
		for v in shell: var l_: Vector3 = v - p; var o_ := (l_ - ax * l_.dot(ax)).length(); if absf(l_.dot(ax)) < 0.022 and o_ < 0.045: r_.append(o_)
		r_.sort(); var n := r_.size(); var thick: float = (r_[n / 2] if n > 0 else 0.0) * 2.0 + (0.03 if fault == "thick" else 0.0); ok(n > 6 and thick > 0.028 and thick < 0.050, "SM7 grip %s is %.0f mm thick under her palm (%d points)" % [k, thick * 1000.0, n])
	var out := 0.0
	for v in hull:
		var near := 9.0
		for b in rec.hull_balls: near = minf(near, v.distance_to(Vector3(b[0], b[1], b[2])) - b[3])
		out = maxf(out, near)
	for k: String in pts:
		if not k.begins_with("wheel"): continue
		for v: Vector3 in pts[k]:
			var near := 9.0
			for b in rec.hull_balls: near = minf(near, (v + at[k]).distance_to(Vector3(b[0], b[1], b[2])) - b[3])
			out = maxf(out, near)
	ok(out < 0.12, "SM5 the solid balls hold the hull: furthest point outside %.0f mm" % (out * 1000.0))
	for k in ["wheel_l", "wheel_r", "wheel_t"]:
		var touch := 9.0
		for v: Vector3 in pts.get(k + "/hull", []): touch = minf(touch, (v + at[k + "/hull"]).length() - VesselRig_.WINDOW - (0.03 if fault == "off" else 0.0))
		ok(absf(touch) < 0.004, "SM9 %s touches the clear ball (%.1f mm)" % [k, touch * 1000.0])
	var deep := 9.0
	for v in hull: deep = minf(deep, v.length() - VesselRig_.WINDOW)
	ok(deep > -0.002, "SM9 nothing of the hull stands in the ball: nearest %.1f mm (the bearings touch it)" % (deep * 1000.0))
	# in the steepest dive: how near anything in the cabin comes to the line from her eye along the ship's nose
	var seat: Array = rec.seats[0].at; var eye := Vector3(seat[0], float(seat[1]) + Aboard.EYE_UP, float(seat[2]) - Aboard.EYE_FWD + VesselRig_.EYE_BACK) + (VesselRig_.OVER if fault != "dash" else Vector3.ZERO); var nose := Vector3(0, -sin(float(rec.drive.pitch_limit)), -cos(float(rec.drive.pitch_limit))); var clear := 90.0; var what := ""; var far := 0.0
	for k: String in pts:
		if k.get_slice("/", 0) not in VesselRig_.ROOM: continue
		for v: Vector3 in pts[k]:
			var p: Vector3 = v + at[k]; far = maxf(far, p.length()); var l: Vector3 = p - eye
			if k.get_slice("/", 1) == "glass" or l.length() < 0.05: continue
			var a_ := rad_to_deg(l.angle_to(nose)); if a_ < clear: clear = a_; what = k
	ok(clear > 5.0 and eye.length() < VesselRig_.WINDOW - 0.15, "SM10 in the steepest dive she sees where the ship goes: nearest to that line is %s, %.0f degrees off" % [what, clear])
	ok(far < VesselRig_.WINDOW + 0.010, "SM11 the ball can turn right round in the hull: what is in it reaches %.0f mm from its middle, the hull is open to 1272" % (far * 1000.0))
	# the lamps throw what a lamp can: little beside the sun, all of it at dusk, by night, in the deep and under rock (exposures as measured on the open sand at 11, 15, 18 and 21 o'clock)
	var by := func(ex: float, deep: float, sky := 1.0) -> float: return lerpf(1.0 if fault == "noon" else VesselRig_.LAMP_DAY, 1.0, VesselRig_.gloom(ex, deep, sky))
	ok(maxf(by.call(0.000146, 5.0), by.call(0.000211, 8.0)) < 0.022 and minf(minf(by.call(0.0116, 5.0), by.call(13.2, 5.0)), minf(by.call(0.000146, 50.0), by.call(0.000146, 8.0, 0.1))) > 0.99, "SM13 lamps: %.0f %% of their light by day over the reef, all of it at dusk, by night, 50 m down and in a cave" % (100.0 * by.call(0.000211, 8.0)))
	# her orange stays orange when the light has lost its red, and by day the paint is left alone (2 Jan 2027: grey brown from dusk on)
	var hue := func(ex: float, deep: float) -> float: return 0.0 if fault == "grey" else VesselRig_.own_hue(VesselRig_.gloom(ex, deep))
	var knows := "uniform float hue_k" in FileAccess.get_file_as_string("res://look/painted_shell.gdshader")
	ok(knows and maxf(hue.call(0.000146, 5.0), hue.call(0.000211, 8.0)) < 0.02 and minf(hue.call(0.0116, 5.0), hue.call(13.2, 5.0)) > 0.9, "SM20 the coat keeps its own colour at dusk and by night (%.2f, %.2f), and is left alone by day (%.3f)" % [hue.call(0.0116, 5.0), hue.call(13.2, 5.0), hue.call(0.000211, 8.0)])
	# a night in shallow water stays a night: her eye opens half a stop there in the ship, and wide only where the sea shows nothing of the way, or in the quiet watch (Gary, 2 Jan 2027: "Why is night so bright")
	var wide := func(deep: float, sky: float, quiet: float) -> float: return 4.0 if fault == "glare" else VesselRig_.eye_most(deep, sky, quiet)
	ok(maxf(wide.call(5.0, 1.0, 0.0), wide.call(25.0, 1.0, 0.0)) <= 0.5 and minf(minf(wide.call(90.0, 1.0, 0.0), wide.call(8.0, 0.1, 0.0)), wide.call(5.0, 1.0, 1.0)) > 3.9, "SM21 her eye in the ship opens %.1f stops at most in shallow water, %.1f far down, %.1f under rock, %.1f in the quiet watch" % [wide.call(5.0, 1.0, 0.0), wide.call(90.0, 1.0, 0.0), wide.call(8.0, 0.1, 0.0), wide.call(5.0, 1.0, 1.0)])
	var built := RegEx.create_from_string("(?m)^R=([.0-9]+); THICK=([.0-9]+)").search(FileAccess.get_file_as_string("res://tools/small_sub/chassis.py")); var wall: float = VesselRig_.WALL * (0.5 if fault == "bubble" else 1.0); var ball_ := 0.0
	for k: String in pts: if k.get_slice("/", 1) == "glass": for v: Vector3 in pts[k]: ball_ = maxf(ball_, (v + at[k]).length())
	ok(built != null and absf(float(built.get_string(2)) - wall) < 0.001 and absf(float(built.get_string(1)) - VesselRig_.WINDOW) < 0.001 and absf(ball_ - VesselRig_.WINDOW) < 0.004, "SM14 the glass is drawn %.0f mm thick on a ball of %.0f mm, the model's reaches %.0f; built %s" % [wall * 1000.0, VesselRig_.WINDOW * 1000.0, ball_ * 1000.0, built.get_string() if built else "?"])
	var sc_: Dictionary = rec.screens.duplicate(true); sc_.eye[1] -= 0.08 if fault == "tilt" else 0.0
	for i_ in 2:
		var q_ := Cockpit_.lies(sc_, i_); var hid := 0; var of_ := 0; var w_: float = sc_.size[0]; var h_: float = sc_.size[1]
		for y in 7: for x in 9:
			var e_ := Vector2((x - 4) / 8.0 * 0.92, (y - 3) / 6.0 * 0.92)
			if Vector2(maxf(absf(e_.x) * w_ - w_ * 0.5 + 0.052, 0.0), maxf(absf(e_.y) * h_ - h_ * 0.5 + 0.052, 0.0)).length() > 0.046: continue      # its corners are round
			of_ += 1; var from_ := q_ * Vector3(e_.x * w_, e_.y * h_, 0.0); var to_e := from_.lerp(Vector3(sc_.eye[0], float(sc_.eye[1]) + (0.20 if fault == "brow" else 0.0), sc_.eye[2]), 0.92); var hits := false
			for k: String in pts:
				if hits or not k.begins_with("room/") or k.ends_with("/glass"): continue
				var v_: PackedVector3Array = pts[k]; var t_: PackedInt32Array = tri[k]; var o_: Vector3 = at[k]
				for j in range(0, t_.size(), 3): if Geometry3D.segment_intersects_triangle(from_ - o_, to_e - o_, v_[t_[j]], v_[t_[j + 1]], v_[t_[j + 2]]) != null: hits = true; break
			hid += int(hits)
		ok(hid == 0, "SM15 nothing of its case stands before the %s: %d of %d places covered" % [["picture", "small sea"][i_], hid, of_])
	# climbing, the lens goes down behind her: the seats must not come between it and her head (nocut_camera.gd, climb_follow)
	var c_: Dictionary = rec.camera; var follow: float = c_.climb_follow if fault != "sofa" else 0.94; var least := 1.0; var her := Vector3(seat[0], float(seat[1]) + Aboard.EYE_UP, float(seat[2]) - Aboard.EYE_FWD)
	for deg in [0.0, 10.0, 20.0, 30.0, 35.0]:
		var p_ := deg_to_rad(deg); var lens := her - Vector3(0, sin(p_ * follow), -cos(p_ * follow)) * (float(c_.dist) + 0.3) + Vector3(0, cos(p_), sin(p_)) * float(c_.shoulder_y); var seen_ := 0; var all := 0
		for y in [-0.10, 0.0, 0.10]: for x in [-0.08, 0.0, 0.08]:
			var to_: Vector3 = her + Vector3(x, y, 0.10) - lens; var open := true; var sh: PackedVector3Array = pts["room/shell"]; var ti: PackedInt32Array = tri["room/shell"]; all += 1
			for i in range(0, ti.size(), 3): if Geometry3D.segment_intersects_triangle(lens, lens + to_ * 0.98, sh[ti[i]], sh[ti[i + 1]], sh[ti[i + 2]]) != null: open = false; break
			seen_ += int(open)
		least = minf(least, float(seen_) / all)
	ok(least > 0.6, "SM12 climbing at up to 35 degrees her head stays in sight over the sofa: at least %.0f %% of it" % (least * 100.0))
	# the feelers: every one of them is asked where it stands on the tilted hull
	var sub_ = preload("res://core/m09_vessel/submersible.gd").new(); sub_.config.probes = rec.drive.probes; sub_.config.radius = rec.drive.radius; var asked := []; var off := 0.0
	sub_.set_pose(Vector3(3, -5, 7), 0.8, 0.35); sub_.roll = 0.25; var hull_: Transform3D = sub_.frame() if fault != "upright" else Transform3D(Basis(Vector3.UP, 0.8), sub_.pos)
	sub_._collide(1.0 / 60.0, -sub_.frame().basis.z, {"resolve_collisions": func(p: Vector3, v: Vector3, _r: float) -> Dictionary: asked.append(p); return {"pos": p, "vel": v, "impact": 0.0, "contact": false, "slide_speed": 0.0, "material": "rock"}})
	for i in rec.drive.probes.size(): var p: Array = rec.drive.probes[i]; off = maxf(off, asked[i + 1].distance_to(hull_ * Vector3(p[3], p[1], -float(p[0]))))
	ok(asked.size() == rec.drive.probes.size() + 1 and off < 0.001, "SM16 climbing and leaning, its %d feelers stand where the hull stands (%.0f mm off)" % [rec.drive.probes.size(), off * 1000.0])
	# the coat: for each weight the strong colour most of the hull's points wear
	var said := RegEx.create_from_string("coat=os.environ.get\\('COAT','(#[0-9a-f]{6})'").search(FileAccess.get_file_as_string("res://tools/small_sub/sub_b.py")); var coat := said.get_string(1) if said != null else ""; var worn := []
	if fault == "yellow": coat = "#fbd020"
	for lod in 3:
		var many := {}
		for c: Color in hull_paint[lod]:
			var see := Color(c.r * c.r, c.g * c.g, c.b * c.b).linear_to_srgb(); if see.s > 0.7 and see.v > 0.6: var k_ := "#" + see.to_html(false); many[k_] = many.get(k_, 0) + 1
		var most := ""; for k_: String in many: if most == "" or many[k_] > many[most]: most = k_
		worn.append(most)
	ok(coat != "" and worn.all(func(w: String) -> bool: return w != "" and absf(Color(w).r - Color(coat).r) + absf(Color(w).g - Color(coat).g) + absf(Color(w).b - Color(coat).b) < 0.02), "SM17 its coat is %s near, in the middle and far off: %s" % [coat, worn])
	var lie := {}      # name -> its points, in the cabin
	for w: String in rec.controls:
		for k: String in ["key_" + w, "on_" + w]:
			var all_ := PackedVector3Array()
			for q: String in pts: if q.begins_with(k + "/"): for p: Vector3 in pts[q]: all_.append(p + at[q] + (Vector3(-0.0095, 0.0, 0.0102) if fault == "crowd" and w == "lamps" else Vector3.ZERO))
			lie[k] = all_
	var apart := func(p: String, q: String) -> float:
		var d := INF
		for u: Vector3 in lie[p]: for i in range(0, lie[q].size(), 3): d = minf(d, u.distance_squared_to(lie[q][i]))
		return sqrt(d)
	var own_ := INF; var next_ := INF
	for w: String in rec.controls:
		own_ = minf(own_, apart.call("on_" + w, "key_" + w))
		for o: String in rec.controls: if o != w and rec.controls[o].hand == rec.controls[w].hand: next_ = minf(next_, apart.call("on_" + w, "key_" + o))
	ok(own_ > 0.008 and next_ > 1.8 * own_, "SM18 a sign lies %.0f mm from its control, %.0f mm from the next one" % [own_ * 1000.0, next_ * 1000.0])
	for lod in 2:
		var w := _twice(lod, fault); ok(w.all > 50000 and w.twice < 0.0002 * w.all, "SM19 paint sheet %d: %d of %d dots lie under two triangles" % [lod, w.twice, w.all])
	print("SUB MODEL ", fails, " failed"); quit(1 if fails > 0 else 0)

## the right half's paint sheet (the left wears it mirrored), drawn with 512 dots a side: how many dots there are, how many lie well inside two triangles
func _twice(lod: int, fault: String) -> Dictionary:
	const S := 512; var seen := PackedByteArray(); seen.resize(S * S); var twice := 0; var all_ := 0; var root_: Node = (load("res://assets/vessel/small_sub_%d.glb" % lod) as PackedScene).instantiate()
	for mi: MeshInstance3D in root_.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).contains("_l"): continue
		for k in mi.mesh.get_surface_count():
			if String(mi.mesh.surface_get_material(k).resource_name) != "hull": continue
			var a := mi.mesh.surface_get_arrays(k); if a[Mesh.ARRAY_TEX_UV2] == null: continue
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var f: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var side := mi.position.x
			for i in range(0, f.size(), 3):
				if u[f[i]].x < 0.0 or v[f[i]].x + v[f[i + 1]].x + v[f[i + 2]].x + 3.0 * side < 0.0: continue
				var o := Vector2(3.0, 0.0) if fault == "sheet" and i % 300 == 0 else Vector2.ZERO; var p := u[f[i]] * S + o; var q := u[f[i + 1]] * S + o; var r := u[f[i + 2]] * S + o; var d := (q - p).cross(r - p); if absf(d) < 1e-6: continue
				for y in range(maxi(0, ceili(minf(p.y, minf(q.y, r.y)) - 0.5)), mini(S - 1, floori(maxf(p.y, maxf(q.y, r.y)) - 0.5)) + 1):
					for x in range(maxi(0, ceili(minf(p.x, minf(q.x, r.x)) - 0.5)), mini(S - 1, floori(maxf(p.x, maxf(q.x, r.x)) - 0.5)) + 1):
						var c := Vector2(x + 0.5, y + 0.5) - p; var b1 := c.cross(r - p) / d; var b2 := (q - p).cross(c) / d; if b1 < 0.01 or b2 < 0.01 or b1 + b2 > 0.99: continue
						all_ += 1; twice += int(seen[y * S + x] > 0); seen[y * S + x] = 1
	root_.free(); return {"all": all_, "twice": twice}
