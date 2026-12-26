## The two screens of the small sub, Godot adapter 0.1.0 (thread "Design and build the ships", 26 Dec 2026): left the sea floor round the sub, right what the driver needs at a glance:
## how deep, how fast, how much room on each side, how much boost is left. Few things, large, so a child reads them in one look and the sea stays the picture.
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js (terrain scan and hull clearance); its flight numbers, link strip and buttons are left out.
##   var c := Cockpit.new(); c.setup(vessel_rig); a tick: c.step(dt, on)
## They are drawn only while someone is aboard and the camera is near: 12 pictures a second on one page of 1152 x 334; the floor is felt with 48 rays a tick, the room with 6.
class_name SubCockpit
extends Node3D

const CELLS := 64; const SPAN := 80.0; const RAYS := 48; const ROOM := 8.0      # the map's cells, m across, rays a tick; m up to which room is shown
const PAGE := Vector2i(1152, 334); const EVERY := 5; const NEAR := 9.0
const INK := Color("dff6f3"); const SOFT := Color("7fb6bd"); const LINE := Color("2f6470"); const BACK := Color("06202b"); const OCHRE := Color("f0a63c")

var v = null
var room := {"ahead": ROOM, "behind": ROOM, "left": ROOM, "right": ROOM, "above": ROOM, "below": ROOM}      # m of free water beyond the hull
var depth := 0.0; var under := 60.0; var glow := 0.0
var _h := PackedFloat32Array(); var _img: Image; var _tex: ImageTexture; var _i := 0; var _n := 0; var _down := PhysicsRayQueryParameters3D.new()
var _page: SubViewport; var _map: ColorRect; var _dial: Control; var _mats: Array[ShaderMaterial] = []

func setup(rig) -> void:
	v = rig; name = "Cockpit"; _h.resize(CELLS * CELLS); _h.fill(-1000.0); _img = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex = ImageTexture.create_from_image(_img)
	_page = SubViewport.new(); _page.size = PAGE; _page.disable_3d = true; _page.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_page)
	_map = ColorRect.new(); _map.size = Vector2(PAGE.x / 2, PAGE.y); var m := ShaderMaterial.new(); m.shader = load("res://look/sub_sea_map.gdshader"); m.set_shader_parameter("heights", _tex); m.set_shader_parameter("span", SPAN); m.set_shader_parameter("wide", Vector2(_map.size.x / _map.size.y, 1.0)); _map.material = m; _page.add_child(_map)
	_dial = Control.new(); _dial.size = PAGE; _dial.draw.connect(_draw_page); _page.add_child(_dial)
	var s: Dictionary = v.rec.screens; var seat: Dictionary = v.rec.seats[0]; var eye := Vector3(seat.at[0], seat.at[1] + 0.62, seat.at[2] - 0.06)
	for i in 2:
		var q := MeshInstance3D.new(); var pl := QuadMesh.new(); pl.size = Vector2(s.size[0], s.size[1]); q.mesh = pl; var at := Vector3(s.at[i][0], s.at[i][1], s.at[i][2]); var z := (eye - at).normalized(); var x := Vector3.UP.cross(z).normalized()
		q.transform = Transform3D(Basis(x, z.cross(x), z), at + z * float(s.before)); q.visibility_range_end = 14.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/sub_screen.gdshader"); sm.set_shader_parameter("page", _page.get_texture()); sm.set_shader_parameter("part", Vector2(0.5 * i, 0.5)); sm.set_shader_parameter("size", pl.size); q.material_override = sm; _mats.append(sm); add_child(q)

func step(dt: float, on: bool) -> void:
	glow = move_toward(glow, 1.0 if on else 0.0, dt / 0.8)
	for m in _mats: m.set_shader_parameter("glow", glow)
	if glow <= 0.0: return
	var f: Transform3D = v.frame(); _feel_floor(f.origin); _feel_room(f)
	_n += 1
	if _n % EVERY != 0: return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(f.origin) > NEAR: return
	_img.set_data(CELLS, CELLS, false, Image.FORMAT_RF, _h.to_byte_array()); _tex.update(_img)
	var m: ShaderMaterial = _map.material; m.set_shader_parameter("at", Vector2(f.origin.x, f.origin.z)); m.set_shader_parameter("yaw", v.sub.yaw); m.set_shader_parameter("keel", f.origin.y - 1.55)
	_dial.queue_redraw(); _page.render_target_update_mode = SubViewport.UPDATE_ONCE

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

func _say(t: String, at: Vector2, size: int, col: Color, mid := false) -> void:
	var font := ThemeDB.fallback_font; var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x; _dial.draw_string(font, at - Vector2(w * 0.5 if mid else 0.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_page() -> void:
	var w := PAGE.x * 0.5; var h := float(PAGE.y); var d := _dial
	# left: the sub in the middle of the map, north on its rim
	var c := Vector2(w, h) * 0.5; d.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(12, 13), c + Vector2(0, 7), c + Vector2(-12, 13)]), INK)
	var n := Vector2(sin(v.sub.yaw), -cos(v.sub.yaw)); var at := c + n * (h * 0.5 - 26.0); d.draw_circle(at, 17.0, Color(BACK, 0.75)); _say("N", at + Vector2(0, 9), 25, INK, true)
	# right: depth and speed large, the room round the hull, the boost
	d.draw_rect(Rect2(w, 0, w, h), BACK); var x := w + 34.0
	_say("DEPTH", Vector2(x, 52), 24, SOFT); _say("%.1f m" % depth if depth < 100.0 else "%d m" % roundi(depth), Vector2(x, 116), 62, INK)
	_say("SPEED", Vector2(x, 168), 24, SOFT); _say("%.1f m/s" % (v.velocity as Vector3).length(), Vector2(x, 220), 46, INK)
	d.draw_rect(Rect2(x, 268, 236, 24), LINE); d.draw_rect(Rect2(x, 268, 236 * clampf(v.sub.boost / 100.0, 0.0, 1.0), 24), INK if v.sub.boost > 25.0 else OCHRE)
	var o := Vector2(w + 420, h * 0.5 - 4.0); d.draw_colored_polygon(_hull_shape(o), SOFT)
	for q in [["ahead", -PI * 0.5], ["right", 0.0], ["behind", PI * 0.5], ["left", PI]]:
		var m: float = room[q[0]]; var near := 1.0 - m / ROOM
		for k in 3: d.draw_arc(o, 66.0 + 21.0 * k, q[1] - 0.56, q[1] + 0.56, 20, (OCHRE if m < 2.0 else INK) if m < ROOM * (k + 1) / 3.0 and near > 0.0 else LINE, 11.0, true)
	for q in [["above", -1.0], ["below", 1.0]]:
		var m: float = room[q[0]]; var y: float = h * 0.5 - 4.0 + 78.0 * float(q[1]); var top := y - 42.0; d.draw_rect(Rect2(w + 548, top, 11, 84), LINE); var full := 84.0 * (1.0 - m / ROOM)
		if full > 0.5: d.draw_rect(Rect2(w + 548, top if q[1] < 0.0 else top + 84.0 - full, 11, full), OCHRE if m < 2.0 else INK)

func _hull_shape(o: Vector2) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in [[0, -8], [13, -34], [20, -34], [25, 8], [22, 30], [-22, 30], [-25, 8], [-20, -34], [-13, -34]]: p.append(o + Vector2(q[0], q[1]))
	return p
