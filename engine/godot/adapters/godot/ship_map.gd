## The ship's map 0.1.0 (thread "Design and build the ships", 29 Dec 2026): what stands on the left display unless Atlas has something to show. Drawn by look/ship_map.gdshaderinc on the display's own glass, once a picture, so it turns as smoothly as the ship.
## Gary, 29 Dec: "Good to have the older world map / minimap too in the left display, as the primary feed. Switch to atlas feed only when something important catches her eye."; "What makes a good minimap ? Refine."; "Minimap tracks positions of other ships and companion."
## Prior work: this ship's first map (cockpit.gd 0.2.0, 26 Dec) and Thalassa v20.19 src/style/cockpit-mfd.js. The ground comes from the sea floor map, which is drawn anyway (sea_floor_map.gd: tops of rock and coral, 96 m round the eye);
## the map keeps a square of 256 m of it, half a metre a dot, and writes the newest look into it: it fills in as she travels.
##   var m := ShipMap.new(); cockpit.add_child(m); m.setup(cockpit, screen, material)      a tick: m.step(dt, on)      a picture: m.draw()
## Costs: 512 x 512 dots written once every 12 m of way, four short words; nothing while nobody sits before it.
class_name ShipMap
extends Node3D

const HERE := Vector2(0.0, -0.040)      # m on the glass from its middle: where the ship stands (MAP_SHIP in the shader)
const NEAR_M := 46.0; const FAR_M := 64.0; const FAST := 6.0; const EASE := 2.5      # m of sea from the display's foot to its top, standing and at FAST m/s; s to go over
const RIM := 0.021; const FRIENDS := 400.0      # m from the glass's edge to a sign that waits there; m: so far friends are followed
const MARKS := 8; const WORDS := 3; const WAY := 30; const BACK := 24; const STEP := 2.6      # signs, distances, dots: behind her, m apart
const ATLAS := 1; const SHIP := 2; const DOOR := 3; const LIFE := 4
const WORD := 0.0205      # m: a figure's height
const INK := Color(1.0, 0.98, 0.92)

var c: SubCockpit; var mat: ShaderMaterial; var half := Vector2(0.205, 0.114); var across := NEAR_M; var trail := PackedVector2Array(); var signs: Array = []      # signs: what stands on it now {kind, at (glass), out, far}
var _vp: SubViewport; var _pen: ShaderMaterial; var _seen := 0; var _at := Vector2(INF, INF); var _words: Array[Label3D] = []; var _marks := PackedVector4Array(); var _way := PackedVector3Array(); var _on := false

func setup(cockpit: SubCockpit, screen: MeshInstance3D, m: ShaderMaterial) -> void:
	c = cockpit; mat = m; name = "ShipMap"; half = (screen.mesh as QuadMesh).size * 0.5
	_vp = SubViewport.new(); _vp.size = Vector2i(512, 512); _vp.use_hdr_2d = true; _vp.transparent_bg = true; _vp.disable_3d = true; _vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var all_ := ColorRect.new(); all_.size = Vector2(512, 512); _pen = ShaderMaterial.new(); _pen.shader = load("res://look/ship_map_keep.gdshader"); all_.material = _pen; _vp.add_child(all_); add_child(_vp)
	mat.set_shader_parameter("known", _vp.get_texture()); mat.set_shader_parameter("felt", c._tex); _marks.resize(MARKS); _way.resize(WAY)
	for i in WORDS:
		var l := Label3D.new(); l.font = c._font; l.font_size = 96; l.pixel_size = WORD / (96 * SmallSea.CAP); l.outline_size = 22; l.outline_modulate = Color(0.0, 0.012, 0.020, 0.85); l.shaded = false; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.visibility_range_end = SubCockpit.NEAR
		l.render_priority = 2; l.outline_render_priority = 1; l.visible = false; screen.add_child(l); _words.append(l)

## a tick: the newest look at the sea floor goes in; where she came along
func step(dt: float, on: bool) -> void:
	_on = on
	if not on: trail.clear(); return
	var p := Vector2(c.v.sub.pos.x, c.v.sub.pos.z)
	if trail.is_empty() or trail[-1].distance_to(p) > STEP: trail.append(p); if trail.size() > BACK: trail.remove_at(0)
	across += (lerpf(NEAR_M, FAR_M, smoothstep(0.5, FAST, c.v.sub.vel.length())) - across) * (1.0 - exp(-dt / EASE))
	var sea = c.v.game.world_root.get("_surface") if c.v.game != null and c.v.game.world_root != null else null; var m: SeaFloorMap = sea.floor_map if is_instance_valid(sea) else null
	if m == null or m.version == _seen or not m._todo.is_empty(): return
	_seen = m.version; _take(m._vp_h.get_texture(), m.org_now, m.size_m)

## the newest look goes into the map, round its middle (x, z). It is laid over what was known, so the first one, and one after a jump, wipes the picture's memory first: what a fresh start leaves in there is not a number, and would stay for ever
func _take(tops: Texture2D, at: Vector2, size_m: float) -> void:
	_pen.set_shader_parameter("tops", tops); _pen.set_shader_parameter("org", Vector4(at.x, at.y, size_m, 1.0))
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE if _at.distance_to(at) > 24.0 else SubViewport.CLEAR_MODE_NEVER
	_at = at; _vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func scale_() -> float: return across / (half.y * 2.0)
## a place of the sea (x, z) on the glass, m from its middle
func on_glass(p: Vector2, at: Vector2, yaw: float) -> Vector2:
	var d := p - at; var s := sin(yaw); var k := cos(yaw); return HERE + Vector2(k * d.x - s * d.y, -s * d.x - k * d.y) / scale_()

## where a sign stands: at its place, or at the rim in its direction
func _sign(kind: int, p: Vector3, turned: float, at: Vector2, yaw: float) -> void:
	if signs.size() >= MARKS: return
	var g := on_glass(Vector2(p.x, p.z), at, yaw); var o := g - HERE; var far := Vector2(p.x, p.z).distance_to(at); var room := half - Vector2.ONE * RIM; var k := 1.0
	if absf(o.x) > 1e-5: k = minf(k, (room.x - signf(o.x) * HERE.x) / absf(o.x))
	if absf(o.y) > 1e-5: k = minf(k, (room.y - signf(o.y) * HERE.y) / absf(o.y))
	var out := k < 1.0
	if kind == LIFE and out: return
	if kind != LIFE and o.length() * k < 0.030: o = (o if o.length() > 1e-4 else Vector2(0, 1e-3)).normalized() * 0.030 / k      # he swims right beside her: the two signs stand side by side
	signs.append({"kind": kind, "at": HERE + o * k, "out": out, "far": far, "turned": turned if not out or kind == SHIP else 0.0})

func draw() -> void:
	if c.shine <= 0.0 or c.tube.x <= 0.0:
		for l in _words: l.visible = false
		return
	var v = c.v; var f: Transform3D = v.body.global_transform; var at := Vector2(f.origin.x, f.origin.z); var yaw: float = v.sub.yaw; signs.clear(); var k := scale_()
	if is_instance_valid(v.atlas) and v._perch() != "sits": _sign(ATLAS, v.atlas.global_position, 0.0, at, yaw)      # (while he sits on the lid he is part of her own ship)
	for a in v.game.actors.near(v.sub.pos, FRIENDS, ["companion", "vessel"], v.id):
		var way := atan2(-a.vel.x, -a.vel.z) if Vector2(a.vel.x, a.vel.z).length() > 0.2 else 0.0
		if a.kind == "vessel": for q in get_tree().get_nodes_in_group("vessels"): if q.id == a.id: way = q.sub.yaw
		_sign(ATLAS if a.kind == "companion" else SHIP, a.pos, yaw - way if a.kind == "vessel" else 0.0, at, yaw)      # (Atlas's sign stands upright, as on his key)
	for q in v.doors: _sign(DOOR, q.at, 0.0, at, yaw)
	_part(); var his := HERE
	for q in signs: if q.kind == ATLAS: his = q.at
	mat.set_shader_parameter("iris_at", his)
	for q in c.found:
		var a = v.game.actors.get_actor(q.id); if a != null and q.age < c.SONAR_KEEP - 0.5: _sign(LIFE, a.pos, 0.0, at, yaw)
	for i in MARKS: _marks[i] = Vector4(signs[i].at.x, signs[i].at.y, signs[i].turned, signs[i].kind) if i < signs.size() else Vector4.ZERO
	_way.fill(Vector3.ZERO)
	for i in trail.size(): var g := on_glass(trail[i], at, yaw); _way[i] = Vector3(g.x, g.y, 0.55 * float(i + 1) / BACK if g.distance_to(HERE) > 0.016 else 0.0)
	var sp: float = v.sub.vel.length()
	if sp > 0.5:      # the next 3 s at this turn; its size is told by the sign (the shader)
		var p := at; var way := Vector2(v.sub.vel.x, v.sub.vel.z)
		for i in WAY - BACK: p += way * 0.5; way = way.rotated(-v.sub.yaw_rate * 0.5); var g := on_glass(p, at, yaw); _way[BACK + i] = Vector3(g.x, g.y, -(1.0 - 0.13 * i)) if g.distance_to(HERE) > 0.019 else Vector3.ZERO
	var env = v.game.world_root.env if v.game.world_root != null else null; mat.set_shader_parameter("map_rich", clampf(1.30 / maxf(env.adjustment_saturation, 0.5), 1.0, 1.6) if env != null else 1.0)
	for q in [["map_at", f.origin], ["map_yaw", yaw], ["map_scale", k], ["map_keel", f.origin.y - 1.45], ["map_ping", c.sonar], ["map_open", c.open.x], ["map_marks", _marks], ["map_way", _way]]: mat.set_shader_parameter(q[0], q[1])
	var n := 0; var up: float = 1.0 - (c.lens.k if c.lens != null else 0.0)
	for q in signs:
		if not q.out or q.kind == LIFE or n >= WORDS: continue
		var l := _words[n]; n += 1; var t := "%d m" % roundi(q.far); if l.text != t: l.text = t
		var left: bool = q.at.x > 0.0; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT; l.position = Vector3(q.at.x + (-0.020 if left else 0.020), q.at.y, 0.001); l.visible = up > 0.5 and c.open.x > 0.8 and c.tube.x >= 1.0; var g: float = c.shine; l.modulate = Color(INK.r * g, INK.g * g, INK.b * g, up)
	for i in range(n, WORDS): _words[i].visible = false

## two signs never cover each other at the rim, nor their distances: the later one goes to the nearest free place beside, up or down first
const APART := Vector2(0.095, 0.034)      # m a sign with its figure takes
func _part() -> void:
	var room := half - Vector2.ONE * RIM
	for i in signs.size():
		if not signs[i].out: continue
		for n in 26:      # 0, then one step up, down, right, left, then two ...
			var g: Vector2 = signs[i].at + ([Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT][(n - 1) % 4] as Vector2) * APART * float((n + 3) / 4) * float(n > 0)
			if absf(g.x) > room.x + 1e-5 or absf(g.y) > room.y + 1e-5: continue
			var free := true
			for j in i: if signs[j].out and absf(g.x - signs[j].at.x) < APART.x - 1e-4 and absf(g.y - signs[j].at.y) < APART.y - 1e-4: free = false
			if free: signs[i].at = g; break
