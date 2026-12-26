## The driver's place in the small sub, Godot adapter 0.2.0 (thread "Design and build the ships", 26 Dec 2026): two screens and a sight on the glass. Left, the sea round the sub from above: ground,
## the way it came, the way it is turning, doors and friends, and what the sonar found. Right, the sub from the side between surface and ground, and the free water round it. Few things, large; the sea stays the picture.
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js (Gary: "Check thalassa and improve upon that"). Kept from it: heading up, a bright line at the sub's own depth, ochre above it, marks that wait on the rim
## with their distance, a flash on a knock. Changed: 24 directions instead of 6, felt with the hull's own width on whatever is there; a path behind and ahead; a side view instead of four numbers;
## one number where it matters; no key hints, codes or headings; the screens rest when nothing needs her.
##   var c := Cockpit.new(); c.setup(vessel_rig); a tick: c.step(dt, on)      c.ping() sends the sonar out
## Drawn only while someone is aboard and the camera is near: 12 pictures a second on one page of 1152 x 334; a tick feels 48 rays of floor, 6 of room and 3 of the ring.
class_name SubCockpit
extends Node3D

const CELLS := 64; const SPAN := 80.0; const RAYS := 48; const ROOM := 8.0      # the map's cells, m across, rays a tick; m up to which room is shown
const PAGE := Vector2i(1152, 334); const EVERY := 5; const NEAR := 9.0
const REACH := 34.0      # m from the sub to the map's upper rim
const DIRS := 24; const FEEL := 3; const FIST := 0.45      # directions of the ring, how many a tick, m: the ball that is pushed out there
const CLOSE := 2.0; const LOW := 0.7      # m: from here it is worth a warning; the ground under her may be nearer, she sees it and glides over it
const SONAR_V := 26.0; const SONAR_R := 62.0; const SONAR_KEEP := 9.0; const SONAR_WAIT := 2.4      # m/s of the ring on the map, m it reaches, s its finds stay, s until the next
const REST := 0.55; const REST_AFTER := 5.0      # how bright the screens stay when nothing needs her, s until then
const INK := Color("dff6f3"); const SOFT := Color("8fc3c8"); const LINE := Color("23505c"); const BACK := Color("06202b"); const OCHRE := Color("f5a83a"); const LIFE := Color("a6f0b4"); const WATER := Color("0d3a49"); const SAND := Color("d9c79a")

var v = null
var room := {"ahead": ROOM, "behind": ROOM, "left": ROOM, "right": ROOM, "above": ROOM, "below": ROOM}      # m of free water beyond the hull
var ring := PackedFloat32Array()      # m of free water beyond the hull, DIRS ways round, from ahead clockwise
var depth := 0.0; var under := 60.0; var glow := 0.0; var open := 0.0; var knock := 0.0; var lit := 1.0
var trail := PackedVector2Array(); var found := []      # where it came along; what the sonar met: {pos, r, age}
var sonar := -1.0      # m the sonar's ring has gone; below 0 = none out
var _calm := 0.0; var _wait := 0.0; var _met := {}; var _shown := PackedFloat32Array(); var _d := 0; var _ball := SphereShape3D.new(); var _side := PhysicsShapeQueryParameters3D.new()
var _h := PackedFloat32Array(); var _img: Image; var _tex: ImageTexture; var _i := 0; var _n := 0; var _down := PhysicsRayQueryParameters3D.new()
var _page: SubViewport; var _map: ColorRect; var _dial: Control; var _mats: Array[ShaderMaterial] = []; var sight: MeshInstance3D; var _font: Font

func setup(rig) -> void:
	v = rig; name = "Cockpit"; _h.resize(CELLS * CELLS); _h.fill(-1000.0); _img = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex = ImageTexture.create_from_image(_img)
	ring.resize(DIRS); ring.fill(ROOM); _shown.resize(DIRS); _shown.fill(ROOM); _ball.radius = FIST; _side.shape = _ball; _side.collision_mask = 1
	var fv := FontVariation.new(); fv.base_font = ThemeDB.fallback_font; fv.variation_embolden = 0.5; _font = fv
	_page = SubViewport.new(); _page.size = PAGE; _page.disable_3d = true; _page.msaa_2d = Viewport.MSAA_4X; _page.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_page)
	_map = ColorRect.new(); _map.size = Vector2(PAGE.x / 2, PAGE.y); var m := ShaderMaterial.new(); m.shader = load("res://look/sub_sea_map.gdshader"); m.set_shader_parameter("heights", _tex); m.set_shader_parameter("span", SPAN); m.set_shader_parameter("reach", REACH); m.set_shader_parameter("wide", Vector2(_map.size.x / _map.size.y, 1.0)); _map.material = m; _page.add_child(_map)
	_dial = Control.new(); _dial.size = PAGE; _dial.draw.connect(_draw_page); _page.add_child(_dial)
	var s: Dictionary = v.rec.screens; var seat: Dictionary = v.rec.seats[0]; var eye := Vector3(seat.at[0], seat.at[1] + 0.62, seat.at[2] - 0.06)
	for i in 2:
		var q := MeshInstance3D.new(); var pl := QuadMesh.new(); pl.size = Vector2(s.size[0], s.size[1]); q.mesh = pl; var at := Vector3(s.at[i][0], s.at[i][1], s.at[i][2]); var z := (eye - at).normalized(); var x := Vector3.UP.cross(z).normalized()
		q.transform = Transform3D(Basis(x, z.cross(x), z), at + z * float(s.before)); q.visibility_range_end = 14.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/sub_screen.gdshader"); sm.set_shader_parameter("page", _page.get_texture()); sm.set_shader_parameter("part", Vector2(0.5 * i, 0.5)); sm.set_shader_parameter("size", pl.size); q.material_override = sm; _mats.append(sm); add_child(q)
	# the sight: a fine ring on the glass where the nose points; its four sides light up toward what is close
	sight = MeshInstance3D.new(); var sq := QuadMesh.new(); sq.size = Vector2(0.17, 0.17); sight.mesh = sq; sight.position = Vector3(eye.x, eye.y, -1.12); var gm := ShaderMaterial.new(); gm.shader = load("res://look/sub_sight.gdshader"); gm.render_priority = 4; sight.material_override = gm; sight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sight.visible = false; add_child(sight)

func ping() -> bool:
	if _wait > 0.0 or glow <= 0.0: return false
	sonar = 0.0; _wait = SONAR_WAIT; _met.clear(); _calm = 0.0; return true

func step(dt: float, on: bool) -> void:
	glow = move_toward(glow, 1.0 if on else 0.0, dt / 0.35); open = move_toward(open, 1.0 if on else 0.0, dt / 1.5)      # lit at once, then the picture opens from the sub outward
	var cam := get_viewport().get_camera_3d(); var own: bool = v.game.cam != null and v.game.cam.shot == "first_person"
	sight.visible = on and own and v.act().phase == "seated"
	if glow <= 0.0: trail.clear(); found.clear(); sonar = -1.0; return
	var f: Transform3D = v.frame(); _feel_floor(f.origin); _feel_room(f); _feel_ring(f); _listen(dt, f.origin)
	knock = maxf(knock * exp(-2.2 * dt), clampf(v.sub.shake * 2.5, 0.0, 1.0)); var here := Vector2(f.origin.x, f.origin.z)
	if trail.is_empty() or trail[-1].distance_to(here) > 1.6: trail.append(here); if trail.size() > 40: trail.remove_at(0)
	var least := ROOM
	for k in room: least = minf(least, room[k] if k != "below" or room[k] < LOW else ROOM)
	_calm = 0.0 if least < CLOSE or knock > 0.05 or sonar >= 0.0 or not found.is_empty() or open < 1.0 else _calm + dt
	lit += ((REST if _calm > REST_AFTER else 1.0) - lit) * (1.0 - exp(-(1.2 if _calm > 0.0 else 9.0) * dt))
	for m in _mats: m.set_shader_parameter("glow", glow * lit)
	if sight.visible:
		var gm: ShaderMaterial = sight.material_override; gm.set_shader_parameter("near", Vector4(_warn(room.above), _warn(_sector(6)), _warn(room.below * CLOSE / LOW), _warn(_sector(18)))); gm.set_shader_parameter("ahead", _warn(room.ahead)); gm.set_shader_parameter("shown", open)
	_n += 1
	if _n % EVERY != 0: return
	if cam == null or cam.global_position.distance_to(f.origin) > NEAR: return
	_img.set_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex.update(_img)
	for i in DIRS: _shown[i] += (ring[i] - _shown[i]) * 0.45
	var m: ShaderMaterial = _map.material; m.set_shader_parameter("at", here); m.set_shader_parameter("yaw", v.sub.yaw); m.set_shader_parameter("keel", f.origin.y - 1.55); m.set_shader_parameter("open", open)
	_dial.queue_redraw(); _page.render_target_update_mode = SubViewport.UPDATE_ONCE

func _warn(m: float) -> float: return 1.0 - smoothstep(CLOSE * 0.35, CLOSE, m)
func _sector(i: int) -> float: return minf(ring[i], minf(ring[(i + 1) % DIRS], ring[(i + DIRS - 1) % DIRS]))

## one cell after the other, the whole map in 1.4 s; a cell belongs to the piece of ground nearest to the sub among those that share it
func _feel_floor(at: Vector3) -> void:
	var c := SPAN / CELLS; var ox := floori(at.x / c); var oz := floori(at.z / c); var half := CELLS / 2
	var sp: PhysicsDirectSpaceState3D = v.get_world_3d().direct_space_state; _down.collision_mask = 1; _down.hit_from_inside = true; _down.exclude = v._wq.exclude
	for k in RAYS:
		var a := _i % CELLS; var b := _i / CELLS; _i = (_i + 1) % (CELLS * CELLS)
		var x := ox + posmod(a - ox + half, CELLS) - half; var z := oz + posmod(b - oz + half, CELLS) - half
		var at_ := Vector3((x + 0.5) * c, at.y + 3.0, (z + 0.5) * c); _down.from = at_; _down.to = at_ + Vector3.DOWN * 70.0; var h := sp.intersect_ray(_down)      # from just over the hull, so a cave's roof does not hide its floor
		if h.is_empty() or (h.normal as Vector3).length_squared() < 0.25: _down.from = at_ + Vector3.UP * 25.0; h = sp.intersect_ray(_down)      # it began inside a rock taller than that: feel for its top
		_h[b * CELLS + a] = (h.position as Vector3).y if not h.is_empty() else -1000.0

const SIDES := {"ahead": [Vector3(0, -0.4, -1.95), Vector3.FORWARD], "behind": [Vector3(0, -0.5, 1.85), Vector3.BACK], "left": [Vector3(-1.9, -0.5, 0.2), Vector3.LEFT], "right": [Vector3(1.9, -0.5, 0.2), Vector3.RIGHT], "above": [Vector3(0, 1.4, 0), Vector3.UP], "below": [Vector3(0, -1.55, 0), Vector3.DOWN]}
func _feel_room(f: Transform3D) -> void:
	var sp: PhysicsDirectSpaceState3D = v.get_world_3d().direct_space_state
	for k in SIDES:
		var a: Vector3 = f * (SIDES[k][0] as Vector3); var q := PhysicsRayQueryParameters3D.create(f * ((SIDES[k][0] as Vector3) * 0.6), a + f.basis * (SIDES[k][1] as Vector3) * ROOM, 1, v._wq.exclude); var h := sp.intersect_ray(q)
		room[k] = clampf((h.position - a).dot(f.basis * (SIDES[k][1] as Vector3)), 0.0, ROOM) if not h.is_empty() else ROOM
	var top: float = v.sub.config.surface_y; depth = maxf(top - f.origin.y, 0.0) if top < 1e5 else 0.0; under = v.room_below()

const HULL := 1.9      # m from the middle to the hull's outside, near enough the same all round
## a ball pushed outward, a few directions a tick, the whole ring in 8 ticks: a branch or an edge beside a single ray is met too
func _feel_ring(f: Transform3D) -> void:
	var sp: PhysicsDirectSpaceState3D = v.get_world_3d().direct_space_state; var b := Basis(Vector3.UP, v.sub.yaw); _side.exclude = v._wq.exclude; var from := f.origin + Vector3(0, -0.45, 0)
	for k in FEEL:
		var way := b * Vector3.FORWARD.rotated(Vector3.UP, -TAU * _d / DIRS); _side.transform.origin = from + way * (HULL - FIST - 0.35); _side.motion = way * (ROOM + 0.35); var c := sp.cast_motion(_side)
		ring[_d] = clampf(c[0] * (ROOM + 0.35) - 0.35, 0.0, ROOM); _d = (_d + 1) % DIRS

## the sonar's ring goes out over the map; whatever lives where it passes shines for a while
func _listen(dt: float, at: Vector3) -> void:
	_wait = maxf(_wait - dt, 0.0)
	for q in found: q.age += dt
	found = found.filter(func(q) -> bool: return q.age < SONAR_KEEP)
	if sonar < 0.0: return
	sonar += SONAR_V * dt
	for a in v.game.actors.near(at, minf(sonar, REACH * 1.75), [], v.id):
		if a.kind == "player" or a.kind == "vessel" or a.kind == "companion" or _met.has(a.id): continue
		_met[a.id] = true; found.append({"id": a.id, "r": a.radius + a.half_len, "age": 0.0})
	if sonar > SONAR_R: sonar = -1.0

func _say(t: String, at: Vector2, size: int, col: Color, mid := 0.0) -> void:      # mid: 0 left, 0.5 in the middle, 1 right
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x; _dial.draw_string(_font, at - Vector2(w * mid, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
func _m(x: float) -> String: return "%.1f m" % x if x < 9.95 else "%d m" % roundi(x)
func _on_map(p: Vector2) -> Vector2:      # world x, z -> page
	var d := (p - Vector2(v.sub.pos.x, v.sub.pos.z)).rotated(v.sub.yaw) * (PAGE.y * 0.5 / REACH); return Vector2(PAGE.x * 0.25, PAGE.y * 0.5) + d

func _draw_page() -> void: _draw_map(); _draw_side(); _draw_ring()

func _draw_map() -> void:
	var d := _dial; var c := Vector2(PAGE.x * 0.25, PAGE.y * 0.5); var box := Rect2(8, 8, PAGE.x * 0.5 - 16, PAGE.y - 16); var k := PAGE.y * 0.5 / REACH
	for i in trail.size() - 1:      # where it came from
		var p := _on_map(trail[i]); if box.has_point(p) and p.distance_to(c) > 16.0: d.draw_circle(p, 2.6, Color(INK, 0.15 + 0.6 * i / trail.size()))
	var p0 := c; var yaw := 0.0; var sp: float = v.sub.vel.length()      # and where it is going: the next 3 s at this turn
	if sp > 0.4 and v.sub.throttle.z > -0.1:
		for i in 12:
			yaw += v.sub.yaw_rate * 0.25; p0 += Vector2(-sin(yaw), -cos(yaw)) * sp * 0.25 * k
			if i > 1 and box.has_point(p0): d.draw_circle(p0, 3.4 - 0.14 * i, Color(INK, 0.95 - 0.06 * i))
	if sonar >= 0.0: d.draw_arc(c, sonar * k, 0, TAU, 72, Color(LIFE, 0.85 * (1.0 - sonar / SONAR_R)), 4.0, true)
	for q in found:
		var a = v.game.actors.get_actor(q.id); if a == null: continue
		var p := _on_map(Vector2(a.pos.x, a.pos.z)); if not box.has_point(p): continue
		var al := smoothstep(0.0, 0.25, q.age) * (1.0 - smoothstep(SONAR_KEEP - 2.0, SONAR_KEEP, q.age)); var r := clampf(4.0 + q.r * 4.0, 5.0, 12.0); d.draw_circle(p, r + 5.0 + 3.0 * sin(q.age * 5.0), Color(LIFE, 0.22 * al)); d.draw_circle(p, r, Color(LIFE, al))
	d.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -19), c + Vector2(13, 14), c + Vector2(0, 7), c + Vector2(-13, 14)]), INK)
	var n := Vector2(sin(v.sub.yaw), -cos(v.sub.yaw)); var at := c + n * (PAGE.y * 0.5 - 28.0)
	for q in v.doors: if _on_map(Vector2(q.at.x, q.at.z)).direction_to(c).dot(n) < -0.5: at = c + n * 84.0      # north keeps clear of a mark on the rim
	d.draw_circle(at, 18.0, Color(BACK, 0.8)); _say("N", at + Vector2(0, 10), 28, INK, 0.5)
	for q in v.doors: _mark(Vector2(q.at.x, q.at.z), true, box)
	for a in v.game.actors.near(v.sub.pos, 400.0, ["companion", "vessel"], v.id): _mark(Vector2(a.pos.x, a.pos.z), false, box)

## a door (an arch) or a friend (a dot in a ring): on the map where it is, else waiting on the rim with its distance
func _mark(p: Vector2, door: bool, box: Rect2) -> void:
	var c := box.get_center(); var at := _on_map(p); var far := p.distance_to(Vector2(v.sub.pos.x, v.sub.pos.z)); var inner := box.grow(-22.0); var out := not inner.has_point(at)
	if out: var d := at - c; at = c + d * minf(inner.size.x * 0.5 / maxf(absf(d.x), 0.01), inner.size.y * 0.5 / maxf(absf(d.y), 0.01))
	_dial.draw_circle(at, 20.0, Color(BACK, 0.85))
	if door: _dial.draw_arc(at + Vector2(0, 2), 9.0, PI, TAU, 14, OCHRE, 5.0, true); for s in [-9.0, 9.0]: _dial.draw_line(at + Vector2(s, 1), at + Vector2(s, 12), OCHRE, 5.0)
	else: _dial.draw_circle(at, 6.0, OCHRE); _dial.draw_arc(at, 12.0, 0, TAU, 20, OCHRE, 3.0, true)
	if out:
		var t := "%d m" % roundi(far); var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x; var left := at.x > c.x; var x := at.x - 28.0 - w if left else at.x + 28.0
		_dial.draw_style_box(_pill(), Rect2(x - 8, at.y - 18, w + 16, 36)); _say(t, Vector2(x, at.y + 10), 28, INK)
func _pill() -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = Color(BACK, 0.85); s.set_corner_radius_all(18); return s

## the sub from the side: water over it, water under it
func _draw_side() -> void:
	var d := _dial; var x0 := PAGE.x * 0.5; var h := float(PAGE.y); d.draw_rect(Rect2(x0, 0, x0, h), BACK.lerp(OCHRE, 0.35 * knock)); var x := x0 + 22.0; var wide := 88.0; var all := maxf(depth + under, 0.5); var k := smoothstep(0.0, 1.0, open)
	var top := 26.0; var bot := h - 26.0; var y := clampf(lerpf(top, bot, depth / all), top + 22.0, bot - 22.0)
	d.draw_style_box(_box(WATER, 14), Rect2(x, top, wide, bot - top)); d.draw_rect(Rect2(x, bot - 18, wide, 18), SAND if under > LOW else OCHRE)
	var wave := PackedVector2Array()
	for i in 12: wave.append(Vector2(x + wide * i / 11.0, top + 3.0 * sin(i * 1.2 + v.game.clock.t * 2.0)))
	d.draw_polyline(wave, INK, 4.0, true)
	d.draw_line(Vector2(x + wide * 0.5, y + 16), Vector2(x + wide * 0.5, bot - 20), Color(OCHRE if under < LOW else INK, 0.7), 3.0)
	d.draw_set_transform(Vector2(x + wide * 0.5, y), v.sub.pitch, Vector2.ONE); d.draw_circle(Vector2(-8, -2), 13.0, INK); d.draw_style_box(_box(INK, 8), Rect2(-8, -4, 34, 16)); d.draw_circle(Vector2(-8, -3), 8.0, WATER); d.draw_set_transform(Vector2.ZERO)
	x += wide + 22.0
	_say(_m(depth), Vector2(x, 76), 60, INK); _say("deep", Vector2(x, 110), 31, SOFT)
	_say(_m(under), Vector2(x, 176), 42, OCHRE if under < LOW else INK); _say("below", Vector2(x, 208), 31, SOFT)
	_say("%.1f m/s" % (v.velocity as Vector3).length(), Vector2(x, 272), 36, INK)
	d.draw_style_box(_box(LINE, 7), Rect2(x, 290, 150, 14)); d.draw_style_box(_box(INK if v.sub.boost > 25.0 else OCHRE, 7), Rect2(x, 290, maxf(150.0 * clampf(v.sub.boost / 100.0, 0.0, 1.0) * k, 14.0), 14))
func _box(c: Color, r: int) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); return s

## the free water round the sub, as a shape: it closes in where something is; the closest thing gets the one number
func _draw_ring() -> void:
	var d := _dial; var o := Vector2(PAGE.x - 146.0, PAGE.y * 0.5); var r0 := 42.0; var r1 := 128.0; var k := smoothstep(0.0, 1.0, open); var pts := PackedVector2Array(); var fine := DIRS * 3; var low := 0
	var at := func(i: float) -> float: var a := int(i) % DIRS; var t := i - floorf(i); t = t * t * (3.0 - 2.0 * t); return lerpf(_shown[a], _shown[(a + 1) % DIRS], t)
	d.draw_circle(o, r1, LINE.lerp(BACK, 0.45))
	for i in fine: pts.append(o + Vector2.UP.rotated(TAU * i / fine) * lerpf(r0, r1, at.call(i / 3.0) / ROOM * k))
	d.draw_colored_polygon(pts, Color("1f7f86")); pts.append(pts[0])
	for i in fine:
		var m: float = at.call(i / 3.0); if m < ROOM * 0.98: var w := _warn(m); d.draw_line(pts[i], pts[i + 1], INK.lerp(OCHRE, smoothstep(0.0, 0.4, w)), 4.0 + 7.0 * w, true)
	for i in DIRS: if _shown[i] < _shown[low]: low = i
	d.draw_colored_polygon(_hull_shape(o), INK.lerp(OCHRE, knock))
	if knock > 0.05: d.draw_arc(o, r0 + (1.0 - knock) * 70.0, 0, TAU, 48, Color(OCHRE, knock), 7.0, true)
	if _shown[low] < ROOM * 0.6:
		var p := o + Vector2.UP.rotated(TAU * low / DIRS) * clampf(lerpf(r0, r1, _shown[low] / ROOM) + 34.0, 80.0, 112.0); var t := "%.1f" % _shown[low]; var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		d.draw_style_box(_pill(), Rect2(p.x - w * 0.5 - 9, p.y - 20, w + 18, 40)); _say(t, p + Vector2(0, 12), 34, OCHRE if _shown[low] < CLOSE else INK, 0.5)

func _hull_shape(o: Vector2) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in [[0, -8], [13, -34], [20, -34], [25, 8], [22, 30], [-22, 30], [-25, 8], [-20, -34], [-13, -34]]: p.append(o + Vector2(q[0], q[1]))
	return p
