## Viewfinder 0.1.0 (adapters/godot/ui, 22 Dec 2026): what she sees through the camera. Port of Thalassa v20.19
## style/hud-overlay.js section 2B (corner brackets that close in with the zoom, the subject's own bracket). Changed: no numbers and
## no species names on the glass; the subject's bracket fills as film is gathered, and one short word says what would make the shot
## better. Drawn only while the camera is up. The log line (what is in it) shows for a moment after something new goes in.
class_name Viewfinder
extends CanvasLayer

var kit                           # FieldKit
var _face: Control
var _fill := 0.0
var _box := Rect2()
var _box_a := 0.0

class Face extends Control:
	var v
	func _draw() -> void: v.paint(self)

func _ready() -> void:
	layer = 15
	_face = Face.new(); _face.v = self; _face.set_anchors_preset(Control.PRESET_FULL_RECT); _face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)

func _process(dt: float) -> void:
	if kit == null: return
	var cc = kit.cam_core
	var on: bool = cc.blend > 0.5 and not cc.subject.is_empty()
	_box_a = move_toward(_box_a, 1.0 if on else 0.0, dt * 5.0)
	if on:
		var cam: Camera3D = kit.game.cam
		if not cam.is_position_behind(cc.subject.pos):
			var c := cam.unproject_position(cc.subject.pos)
			var h: float = _face.size.y * clampf(cc.subject.fill, 0.10, 0.72) * 0.5 + 14.0
			var goal := Rect2(c - Vector2(h * 1.25, h), Vector2(h * 2.5, h * 2.0))
			var k := 1.0 - exp(-9.0 * dt)
			_box = goal if _box_a < 0.05 or _box.size == Vector2.ZERO else Rect2(_box.position.lerp(goal.position, k), _box.size.lerp(goal.size, k))
		_fill = lerpf(_fill, 1.0 if cc.subject.get("done", false) else cc.progress(), 1.0 - exp(-12.0 * dt))
	_face.queue_redraw()

static func corners(ci: Control, r: Rect2, l: float, col: Color, w: float) -> void:
	for q in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
		ci.draw_polyline(PackedVector2Array([q[0] + Vector2(0, q[2] * l), q[0], q[0] + Vector2(q[1] * l, 0)]), col, w, true)

func paint(ci: Control) -> void:
	if kit == null: return
	var cc = kit.cam_core
	var b: float = cc.blend
	if b < 0.02: return
	var s := ci.size; var k := maxf(0.5, s.y / 1080.0)
	var z: float = (cc.zoom - 1.0) / (Observe.ZOOM_MAX - 1.0)
	var pad := Vector2(lerpf(0.085, 0.135, z) * s.x, lerpf(0.095, 0.145, z) * s.y)
	corners(ci, Rect2(pad, s - pad * 2.0), 34.0 * k, Color(1, 1, 1, 0.75 * b), 3.0 * k)
	var font := ThemeDB.fallback_font; var fs := int(30 * k)
	if _box_a > 0.01:
		var done: bool = cc.subject.get("done", false)
		var a := _box_a * b
		corners(ci, _box, 22.0 * k, Color(1.0, 0.86, 0.45, a) if done or cc.q > 0.3 else Color(1, 1, 1, 0.8 * a), 4.0 * k)
		var y := _box.end.y + 16.0 * k                     # the film gathered so far: a line under the frame
		ci.draw_line(Vector2(_box.position.x, y), Vector2(_box.end.x, y), Color(0, 0, 0, 0.35 * a), 7.0 * k)
		ci.draw_line(Vector2(_box.position.x, y), Vector2(lerpf(_box.position.x, _box.end.x, _fill), y), Color(1.0, 0.86, 0.45, a), 7.0 * k)
	if cc.hint != "":
		var w := font.get_string_size(cc.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(s.x * 0.5 - w * 0.5, s.y - pad.y - 22.0 * k)
		ci.draw_string(font, p + Vector2(2, 2) * k, cc.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * b))
		ci.draw_string(font, p, cc.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, b))

const Observe := preload("res://core/m06_observe/observe_camera.gd")
