## The driver's place in the small sub, Godot adapter 0.2.0 (thread "Design and build the ships", 26 Dec 2026): a screen and a gauge. Left, the sea round the sub from above: ground,
## the way it came, the way it is turning, doors and friends, and what the sonar found. Right, a depth gauge with two needles, hers and the ground's. How near rock is, the line of light under the dashboard says. Few things, large; the sea stays the picture.
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js (Gary: "Check thalassa and improve upon that"). Kept from it: heading up, a bright line at the sub's own depth, ochre above it, marks that wait on the rim
## with their distance, a flash on a knock. Changed: 24 directions instead of 6, felt with the hull's own width on whatever is there; a path behind and ahead; a gauge instead of four numbers; no key hints, codes or headings; the screens rest when nothing needs her.
##   var c := Cockpit.new(); c.setup(vessel_rig); a tick: c.step(dt, on)      c.ping() sends the sonar out
## Drawn only while someone is aboard and the camera is near: 12 pictures a second on one page of 1152 x 334; a tick feels 48 rays of floor and 3 of the ring.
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
var ring := PackedFloat32Array()      # m of free water beyond the hull, DIRS ways round, from ahead clockwise
var depth := 0.0; var under := 60.0; var glow := 0.0; var open := 0.0; var knock := 0.0; var lit := 1.0
var trail := PackedVector2Array(); var found := []      # where it came along; what the sonar met: {pos, r, age}
var sonar := -1.0      # m the sonar's ring has gone; below 0 = none out
var axis := Vector3.BACK      # the gauge's own, toward her eye
var card := []; var _card := 0.0      # what the sub tells who climbs in: [key, word]; s it has stood there
const CARD := 9.0
var _near := PackedFloat32Array(); var _calm := 0.0; var _wait := 0.0; var _met := {}; var _d := 0; var _ball := SphereShape3D.new(); var _side := PhysicsShapeQueryParameters3D.new()
var _h := PackedFloat32Array(); var _img: Image; var _tex: ImageTexture; var _i := 0; var _n := 0; var _down := PhysicsRayQueryParameters3D.new()
var lens: AtlasLens = null      # Atlas is the ship's eyes: what he looks at comes up on the left screen for a while (atlas_lens.gd)
var _page: SubViewport; var _map: ColorRect; var _dial: Control; var _mats: Array[ShaderMaterial] = []; var _font: Font

func setup(rig) -> void:
	v = rig; name = "Cockpit"; _h.resize(CELLS * CELLS); _h.fill(-1000.0); _img = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex = ImageTexture.create_from_image(_img)
	ring.resize(DIRS); ring.fill(ROOM); _near.resize(DIRS); _ball.radius = FIST; _side.shape = _ball; _side.collision_mask = 1
	var fv := FontVariation.new(); fv.base_font = ThemeDB.fallback_font; fv.variation_embolden = 0.5; _font = fv
	_page = SubViewport.new(); _page.size = PAGE; _page.disable_3d = true; _page.msaa_2d = Viewport.MSAA_4X; _page.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_page)
	_map = ColorRect.new(); _map.size = Vector2(PAGE.x / 2, PAGE.y); var m := ShaderMaterial.new(); m.shader = load("res://look/sub_sea_map.gdshader"); m.set_shader_parameter("heights", _tex); m.set_shader_parameter("span", SPAN); m.set_shader_parameter("reach", REACH); m.set_shader_parameter("wide", Vector2(_map.size.x / _map.size.y, 1.0)); _map.material = m; _page.add_child(_map)
	_dial = Control.new(); _dial.size = PAGE; _dial.draw.connect(_draw_page); _page.add_child(_dial)
	var s: Dictionary = v.rec.screens; var seat: Dictionary = v.rec.seats[0]; var eye := Vector3(seat.at[0], seat.at[1] + 0.62, seat.at[2] - 0.06)
	for i in 2:
		var q := MeshInstance3D.new(); var pl := QuadMesh.new(); pl.size = Vector2(s.size[0], s.size[1]) if i == 0 else Vector2.ONE * float(s.gauge) * 2.0; q.mesh = pl; var at := Vector3(s.at[i][0], s.at[i][1], s.at[i][2]); var z := (eye - at).normalized(); var x := Vector3.UP.cross(z).normalized()
		q.transform = Transform3D(Basis(x, z.cross(x), z), at + z * (float(s.before) if i == 0 else 0.007)); q.visibility_range_end = 14.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/sub_screen.gdshader" if i == 0 else "res://look/sub_dial.gdshader"); sm.set_shader_parameter("page", _page.get_texture()); q.material_override = sm; _mats.append(sm); add_child(q)
		if i == 0: sm.set_shader_parameter("part", Vector2(0.0, 0.5)); sm.set_shader_parameter("size", pl.size)
		else: axis = z; sm.set_shader_parameter("part", Vector2(0.75 - 0.5 * PAGE.y / PAGE.x, float(PAGE.y) / PAGE.x))

## how far the sonar has gathered itself, 1 = ready; how close rock is round the sub, 24 directions, 0 free .. 1 close
func ready() -> float: return 1.0 - _wait / SONAR_WAIT
func near_ring() -> PackedFloat32Array:
	for i in DIRS: _near[i] += (_warn(ring[i]) - _near[i]) * 0.2
	return _near

func ping() -> bool:
	if _wait > 0.0 or glow <= 0.0: return false
	sonar = 0.0; _wait = SONAR_WAIT; _met.clear(); _calm = 0.0; return true

func step(dt: float, on: bool) -> void:
	glow = move_toward(glow, 1.0 if on else 0.0, dt / 0.35); open = move_toward(open, 1.0 if on else 0.0, dt / 1.5)      # lit at once, then the picture opens from the sub outward
	var cam := get_viewport().get_camera_3d()
	var f: Transform3D = v.frame(); var top: float = v.sub.config.surface_y; depth = maxf(top - f.origin.y, 0.0) if top < 1e5 else 0.0; under = v.room_below()
	_see(dt, on)
	if glow <= 0.0: trail.clear(); found.clear(); sonar = -1.0; _card = 0.0; return
	_feel_floor(f.origin); _feel_ring(v.cabin()); _listen(dt, f.origin)
	knock = maxf(knock * exp(-2.2 * dt), clampf(v.sub.shake * 2.5, 0.0, 1.0)); var here := Vector2(f.origin.x, f.origin.z)
	if trail.is_empty() or trail[-1].distance_to(here) > 1.6: trail.append(here); if trail.size() > 40: trail.remove_at(0)
	var least := _least()
	if under < LOW: least = under
	_calm = 0.0 if least < CLOSE or knock > 0.05 or sonar >= 0.0 or not found.is_empty() or open < 1.0 else _calm + dt
	lit += ((REST if _calm > REST_AFTER else 1.0) - lit) * (1.0 - exp(-(1.2 if _calm > 0.0 else 9.0) * dt))
	for m in _mats: m.set_shader_parameter("glow", glow * lit)
	_card += dt; _n += 1
	if _n % EVERY != 0: return
	if cam == null or cam.global_position.distance_to(f.origin) > NEAR: return
	_img.set_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex.update(_img)
	var m: ShaderMaterial = _map.material; m.set_shader_parameter("at", here); m.set_shader_parameter("yaw", v.sub.yaw); m.set_shader_parameter("keel", f.origin.y - 1.55); m.set_shader_parameter("open", open)
	_dial.queue_redraw(); _page.render_target_update_mode = SubViewport.UPDATE_ONCE

## his lens on the left screen, while he looks at something worth it (not at her) and the map is not needed
func _see(dt: float, on: bool) -> void:
	var a = v.atlas if on and is_instance_valid(v.atlas) else null
	if lens == null:
		if a == null: return
		lens = AtlasLens.new(); add_child(lens); lens.setup(v.game.world_root); _mats[0].set_shader_parameter("seen", lens.picture())
	lens.step(dt, eye_of(a), a.mind.get("sees") if a != null and a.mind.gaze != "her" else null, knock > 0.05 or sonar >= 0.0 or _least() < CLOSE * 0.5 or _card < CARD and not card.is_empty())
	_mats[0].set_shader_parameter("iris", smoothstep(0.0, 1.0, lens.k)); if lens.k > 0.0: _calm = 0.0
func _least() -> float:
	var m := ROOM
	for q in ring: m = minf(m, q)
	return m
## where his lens is and looks, as he is drawn
static func eye_of(a) -> Variant:
	if a == null: return null
	if a.has_method("eye_drawn"): return a.eye_drawn()
	var e = a.lods[a.on][1].node.get("eye") if "lods" in a and not a.lods.is_empty() else null; return (e as Node3D).global_transform if e != null else null

func _warn(m: float) -> float: return 1.0 - smoothstep(CLOSE * 0.35, CLOSE, m)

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

func _draw_page() -> void:
	_draw_gauge()
	if card.is_empty() or _card > CARD: _draw_map()
	else: _draw_card()

func _draw_card() -> void:
	var x := 236.0; var k := smoothstep(0.6, 1.2, _card) * (1.0 - smoothstep(CARD - 0.5, CARD, _card)); _dial.draw_rect(Rect2(0, 0, PAGE.x * 0.5, PAGE.y), BACK)
	var row := minf(74.0, 300.0 / card.size())
	for i in card.size():
		var y := 19.0 + (row - 60.0) * 0.5 + row * i; var w := maxf(_font.get_string_size(card[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 30.0, 60.0)
		_dial.draw_style_box(_box(Color(LINE, k), 14), Rect2(x - w - 14, y, w, 60)); _say(card[i][0], Vector2(x - 14 - w * 0.5, y + 44), 38, Color(INK, k), 0.5); _say(card[i][1], Vector2(x + 14, y + 44), 42, Color(INK, k))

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

## The depth gauge on her right (Gary, 26 Dec 2026: "diegetic design ... Tactile"): figures painted on a dark face, two needles on one pin (parts of the model, turned by vessel_rig.gd). Nought is on top, and the needles sink to the
## right as she goes down; the first ten metres get the most room. Pale = the sub, ochre = the ground under it; between them the water she still has, ochre when there is hardly any.
const FULL := 200.0; const SAFE := 180.0; const SWEEP := 300.0; const FIRST := 5.0      # m at the end of the scale, m from which the rim is ochre (the glass is good for 200 m), degrees it goes round, m: nearer the surface than this the scale is even
static func turn_of(m: float) -> float: return deg_to_rad(SWEEP) * log(1.0 + clampf(m, 0.0, FULL * 1.05) / FIRST) / log(1.0 + FULL / FIRST)      # rad from the top, clockwise
func _draw_gauge() -> void:
	var d := _dial; var o := Vector2(PAGE.x * 0.75, PAGE.y * 0.5); var r := PAGE.y * 0.5; d.draw_circle(o, r, Color("0b1519")); var k := smoothstep(0.0, 1.0, open); var a0 := turn_of(depth); var a1 := turn_of(depth + under)
	if k > 0.0 and a1 > a0 + 0.01:      # the water under her
		var p := PackedVector2Array(); var n := 24
		for i in n + 1: p.append(o + Vector2.UP.rotated(lerpf(a0, lerpf(a0, a1, k), float(i) / n)) * r * 0.70)
		for i in n + 1: p.append(o + Vector2.UP.rotated(lerpf(lerpf(a0, a1, k), a0, float(i) / n)) * r * 0.36)
		d.draw_colored_polygon(p, OCHRE.darkened(0.25) if under < LOW else Color("1c5a66"))
	for m in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20, 25, 30, 35, 40, 45, 50, 60, 70, 80, 90, 100, 120, 140, 160, 180, 200]:
		var big: bool = m in [0, 5, 10, 20, 50, 100, 200]; var u := Vector2.UP.rotated(turn_of(m)); d.draw_line(o + u * r * 0.95, o + u * r * (0.80 if big else 0.88), INK if big else SOFT, 6.0 if big else 3.0, true)
		if big: _say(str(m), o + u * r * (0.60 if m > 5 else 0.62) + Vector2(0, 13), 38, INK, 0.5)
	d.draw_arc(o, r * 0.95, turn_of(SAFE) - PI * 0.5, turn_of(FULL) - PI * 0.5, 12, OCHRE, 9.0, true)      # as deep as she may go
	if knock > 0.05: d.draw_arc(o, r * 0.97, 0, TAU, 64, Color(OCHRE, knock), 7.0, true)
	_say("m", o + Vector2(-r * 0.34, r * 0.05) , 28, SOFT, 0.5)
func _box(c: Color, r: int) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); return s
