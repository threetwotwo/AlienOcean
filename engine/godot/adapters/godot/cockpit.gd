## The driver's place in the small sub, Godot adapter 0.3.0 (thread "Design and build the ships", 28 Dec 2026): what tells her something. Before her the glass ball: the ship in small, the ground and rock round it, how near the nearest is, what the
## sonar found, doors and friends (sea_ball.gd). On her left what Atlas's camera sees, with the distance to it. On her right how deep she is, one needle on a painted face. Few things, each a real one; the sea stays the picture.
## Gary, 28 Dec 2026: "What about the diegetic display on the right does it read speed or depth? Those can be more minimal. What is useful is the one that shows how close the ship is to a surface, like in thalassa"; "Also one more display for Atlas camera feed".
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js and kora-feed.js. Before this: a flat map on the left screen, shared with Atlas's picture, and a gauge with two needles (0.2.0). This file feels what is round the ship; the displays read it.
##   var c := Cockpit.new(); c.setup(vessel_rig); a tick: c.step(dt, on)      c.ping() sends the sonar out
## A tick feels 48 rays of floor and 3 of the ring; the page with the depth gauge's face and the words for who climbs in is drawn when it changes.
class_name SubCockpit
extends Node3D

const CELLS := 64; const SPAN := 80.0; const RAYS := 48; const ROOM := 8.0      # the map's cells, m across, rays a tick; m up to which room is shown
const PAGE := Vector2i(876, 334); const LEFT := 542.0; const EVERY := 5; const NEAR := 9.0      # the page: the words, as wide as the left screen, then the gauge's face
const REACH := 34.0      # m: so far the sonar shows what it meets
const DIRS := 24; const FEEL := 3; const FIST := 0.45      # directions of the ring, how many a tick, m: the ball that is pushed out there
const CLOSE := 2.0; const LOW := 0.7      # m: from here it is worth a warning; the ground under her may be nearer, she sees it and glides over it
const SONAR_V := 26.0; const SONAR_R := 62.0; const SONAR_KEEP := 9.0; const SONAR_WAIT := 2.4      # m/s of the ring on the map, m it reaches, s its finds stay, s until the next
const TOP := 1.32      # m from the ball's middle to the top of the hull
const REST := 0.55; const REST_AFTER := 5.0      # how bright the screens stay when nothing needs her, s until then
const INK := Color("efe6d2"); const SOFT := Color("a59c86"); const LINE := Color("2c4a4c"); const BACK := Color("08191c"); const OCHRE := Color("f5a83a")

var v = null
var ring := PackedFloat32Array()      # m of free water beyond the hull, DIRS ways round, from ahead clockwise
var depth := 0.0; var under := 60.0; var over := ROOM; var glow := 0.0; var open := 0.0; var knock := 0.0; var lit := 1.0
var trail := PackedVector3Array(); var found := []      # where it came along; what the sonar met: {pos, r, age}
var sonar := -1.0      # m the sonar's ring has gone; below 0 = none out
var axis := Vector3.BACK      # the gauge's own, toward her eye
var card := []; var _card := 0.0      # what the sub tells who climbs in: [key, word]; s it has stood there
const CARD := 9.0
var _near := PackedFloat32Array(); var _calm := 0.0; var _wait := 0.0; var _met := {}; var _d := 0; var _ball := SphereShape3D.new(); var _side := PhysicsShapeQueryParameters3D.new()
var _h := PackedFloat32Array(); var _img: Image; var _tex: ImageTexture; var _i := 0; var _n := 0; var _down := PhysicsRayQueryParameters3D.new()
var lens: AtlasLens = null      # Atlas is the ship's eyes: what his camera sees stands on the left screen (atlas_lens.gd)
var feed := {}      # what he shows and what he looks at (core/m39_companion/atlas_feed.gd)
var ball: SeaBall = null      # the main display
var _page: SubViewport; var _dial: Control; var _mats: Array[ShaderMaterial] = []; var _font: Font; var _far: Label3D; var _screen: MeshInstance3D; var _drawn := false; var _up := PhysicsRayQueryParameters3D.new()

## how display i lies in its case (0 = the picture, 1 = the depth): turned to the point the cases were built to look at (record "eye", tools/small_sub/cabin.py EYE), so far before its middle
static func lies(s: Dictionary, i: int) -> Transform3D:
	var at := Vector3(s.at[i][0], s.at[i][1], s.at[i][2]); var z := (Vector3(s.eye[0], s.eye[1], s.eye[2]) - at).normalized(); var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at + z * float(s.before[i]))

func setup(rig) -> void:
	v = rig; name = "Cockpit"; _h.resize(CELLS * CELLS); _h.fill(-1000.0); _img = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex = ImageTexture.create_from_image(_img)
	ring.resize(DIRS); ring.fill(ROOM); _near.resize(DIRS); _ball.radius = FIST; _side.shape = _ball; _side.collision_mask = 1
	var fv := FontVariation.new(); fv.base_font = ThemeDB.fallback_font; fv.variation_embolden = 0.5; _font = fv
	_page = SubViewport.new(); _page.size = PAGE; _page.disable_3d = true; _page.msaa_2d = Viewport.MSAA_4X; _page.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_page)
	_dial = Control.new(); _dial.size = PAGE; _dial.draw.connect(_draw_page); _page.add_child(_dial)
	var s: Dictionary = v.rec.screens
	for i in 2:
		var q := MeshInstance3D.new(); var pl := QuadMesh.new(); pl.size = Vector2(s.size[0], s.size[1]) if i == 0 else Vector2.ONE * float(s.gauge) * 2.0; q.mesh = pl
		q.transform = lies(s, i); q.visibility_range_end = 14.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/sub_screen.gdshader" if i == 0 else "res://look/sub_dial.gdshader"); sm.set_shader_parameter("page", _page.get_texture()); q.material_override = sm; _mats.append(sm); add_child(q)
		if i == 0: _screen = q; sm.set_shader_parameter("part", Vector2(0.0, LEFT / PAGE.x)); sm.set_shader_parameter("size", pl.size)
		else: axis = q.basis.z; sm.set_shader_parameter("part", Vector2(LEFT, PAGE.y) / float(PAGE.x))
	_far = Label3D.new(); _far.font = _font; _far.font_size = 48; _far.pixel_size = 0.00034; _far.outline_size = 12; _far.shaded = false; _far.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _far.position = Vector3(float(s.size[0]) * 0.5 - 0.014, float(s.size[1]) * -0.5 + 0.020, 0.001); _far.visibility_range_end = NEAR; _far.render_priority = 2; _far.outline_render_priority = 1; _screen.add_child(_far)
	ball = SeaBall.new(); add_child(ball); ball.setup(self, Vector3(s.ball[0], s.ball[1], s.ball[2]), s.ball[3]); _up.collision_mask = 1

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
	_up.exclude = v._wq.exclude; _up.from = f.origin + Vector3.UP * TOP; _up.to = _up.from + Vector3.UP * ROOM; var roof := get_world_3d().direct_space_state.intersect_ray(_up); over = (roof.position as Vector3).y - _up.from.y if not roof.is_empty() else ROOM
	knock = maxf(knock * exp(-2.2 * dt), clampf(v.sub.shake * 2.5, 0.0, 1.0)); var here := f.origin
	if trail.is_empty() or trail[-1].distance_to(here) > 1.6: trail.append(here); if trail.size() > 40: trail.remove_at(0)
	var least := _least()
	if under < LOW: least = under
	_calm = 0.0 if least < CLOSE or knock > 0.05 or sonar >= 0.0 or not found.is_empty() or open < 1.0 else _calm + dt
	lit += ((REST if _calm > REST_AFTER else 1.0) - lit) * (1.0 - exp(-(1.2 if _calm > 0.0 else 9.0) * dt))
	_mats[0].set_shader_parameter("glow", glow); _mats[1].set_shader_parameter("glow", glow * lit); ball.step(dt)      # his picture does not dim: it is there to be looked at
	_card += dt; _n += 1; var words := not card.is_empty() and _card < CARD; _mats[0].set_shader_parameter("words", 1.0 if words else 0.0)
	if _n % EVERY == 0: _img.set_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex.update(_img)
	if (words and _n % EVERY == 0 or not _drawn) and cam != null and cam.global_position.distance_to(f.origin) < NEAR: _drawn = true; _dial.queue_redraw(); _page.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(_dt: float) -> void: if ball != null: ball.draw()

## what his camera sees, on the left screen while she sits before it: he says what and when (Atlas.feed), atlas_lens.gd draws it, and only while the screen itself is in her picture
func _see(dt: float, on: bool) -> void:
	var a = v.atlas if is_instance_valid(v.atlas) and v.atlas.has_method("feed") else null; feed = a.feed(dt, on) if a != null else {}
	if lens == null:
		if a == null or not on: return
		lens = AtlasLens.new(); add_child(lens); lens.setup(v.game.world_root); _mats[0].set_shader_parameter("seen", lens.picture())
	var cam := get_viewport().get_camera_3d(); var at := _screen.global_position
	lens.show_feed(dt, feed if not feed.is_empty() else {"lit": 0.0, "live": false}, cam != null and cam.is_position_in_frustum(at) and cam.global_position.distance_to(at) < NEAR and _screen.global_basis.z.dot(cam.global_position - at) > 0.0)
	_mats[0].set_shader_parameter("iris", smoothstep(0.0, 1.0, lens.k)); _mats[0].set_shader_parameter("shut", float(feed.get("shut", 0.0)))
	var m := float(feed.get("far", -1.0)); _far.visible = m >= 0.0 and lens.k > 0.5 and glow > 0.0 and (card.is_empty() or _card > CARD)
	if _far.visible: var t := _m(m); _far.modulate = Color(INK.r * glow, INK.g * glow, INK.b * glow, 1.0); _far.outline_modulate = Color(0, 0.02, 0.025, 0.7); if t != _far.text: _far.text = t
func _least() -> float:
	var m := ROOM
	for q in ring: m = minf(m, q)
	return m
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

func _draw_page() -> void:
	_draw_gauge()
	if not card.is_empty(): _draw_card()

func _draw_card() -> void:
	var x := 236.0; var k := smoothstep(0.6, 1.2, _card) * (1.0 - smoothstep(CARD - 0.5, CARD, _card)); _dial.draw_rect(Rect2(0, 0, LEFT, PAGE.y), BACK)
	var row := minf(74.0, 300.0 / card.size())
	for i in card.size():
		var y := 19.0 + (row - 60.0) * 0.5 + row * i; var w := maxf(_font.get_string_size(card[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 30.0, 60.0)
		_dial.draw_style_box(_box(Color(LINE, k), 14), Rect2(x - w - 14, y, w, 60)); _say(card[i][0], Vector2(x - 14 - w * 0.5, y + 44), 38, Color(INK, k), 0.5); _say(card[i][1], Vector2(x + 14, y + 44), 42, Color(INK, k))

## The depth gauge on her right (Gary: "Those can be more minimal"): a few figures painted on a dark face, one needle (a part of the model, turned by vessel_rig.gd). Nought is on top, and the needle sinks to the right as she goes down;
## the first ten metres get the most room. The rim is ochre from where the glass has had enough.
const FULL := 200.0; const SAFE := 180.0; const SWEEP := 300.0; const FIRST := 5.0      # m at the end of the scale, m from which the rim is ochre (the glass is good for 200 m), degrees it goes round, m: nearer the surface than this the scale is even
static func turn_of(m: float) -> float: return deg_to_rad(SWEEP) * log(1.0 + clampf(m, 0.0, FULL * 1.05) / FIRST) / log(1.0 + FULL / FIRST)      # rad from the top, clockwise
func _draw_gauge() -> void:
	var d := _dial; var r := PAGE.y * 0.5; var o := Vector2(LEFT + r, r); d.draw_circle(o, r, Color("0a1719"))
	for m in [0, 2, 5, 10, 20, 30, 50, 75, 100, 150, 200]:
		var big: bool = m in [0, 10, 50, 100, 200]; var u := Vector2.UP.rotated(turn_of(m)); d.draw_line(o + u * r * 0.93, o + u * r * (0.77 if big else 0.85), INK if big else SOFT, 9.0 if big else 4.0, true)
		if big: _say(str(m), o + u * r * 0.55 + Vector2(0, 16), 46, INK, 0.5)
	d.draw_arc(o, r * 0.93, turn_of(SAFE) - PI * 0.5, turn_of(FULL) - PI * 0.5, 12, OCHRE, 9.0, true)
	_say("m", o + Vector2(-r * 0.34, r * -0.02), 32, SOFT, 0.5)
func _box(c: Color, r: int) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); return s
