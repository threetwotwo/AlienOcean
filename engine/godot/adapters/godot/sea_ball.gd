## The driver's main display 0.1.0 (thread "Design and build the ships", 28 Dec 2026): a glass ball on the console with the ship in small, the rock, coral and sand round it, and how many metres it is to the nearest of them.
## Gary: "What is useful is the one that shows how close the ship is to a surface, like in thalassa"; "The glass ball can be holographic": it is drawn in see-through light that rises from the cup. Everything in it lies as it lies outside: ahead in the ball is ahead. It looks closer when something comes near.
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js (hero screen: the ship in the middle, six arcs, bars for roof and bottom). The ground is drawn by look/sea_ball.gdshader from the map the sea already keeps; walls and roofs the map can't know
## come from what the cockpit feels (ring, over, under).
##   var b := SeaBall.new(); cockpit.add_child(b); b.setup(cockpit, at, r)      a tick: b.step(dt)      a picture: b.draw()
## Costs: one grid of 9,216 squares, one MultiMesh, the ship in one piece; nothing while nobody sits before it.
class_name SeaBall
extends Node3D

const WIDE := 20.0; const TIGHT := 6.0; const EASE := 1.6      # m from the ship to the ball's wall in open water, and with rock near; s it takes to look closer
const FILL := 0.93; const CELLS := 96; const MARKS := 96      # the picture's share of the glass; squares along a side; how many small things there may be
const SHOWN := 7.9      # m: further off than this nothing is written
const INK := Color(0.78, 0.93, 0.90); const LIFE := Color(0.62, 1.0, 0.66); const OCHRE := Color(1.0, 0.66, 0.20); const PALE := Color(0.94, 0.97, 0.94)

var c: SubCockpit; var r := 0.1; var range_ := WIDE; var near := {"m": INF, "at": Vector3.ZERO}      # the nearest thing: m from the hull, where (world)
var _front: ShaderMaterial; var _sea: ShaderMaterial; var _beam: ShaderMaterial; var _toy: ShaderMaterial; var _dots: ShaderMaterial; var _glass: ShaderMaterial; var _back: ShaderMaterial; var _in: Node3D; var _ship: MeshInstance3D; var _many: MultiMesh; var _line: MeshInstance3D; var _says: Label3D; var _cone: MeshInstance3D; var _said := ""; var _at := Vector3.ZERO; var _says_new := true; var _shown := 0.0; var _m := 0.0; var _to := Vector3.ZERO

func setup(cockpit: SubCockpit, at: Vector3, radius: float) -> void:
	c = cockpit; name = "SeaBall"; position = at; r = radius; _in = Node3D.new(); _in.top_level = true; add_child(_in)
	var mat := func(path: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load(path); return m
	var put := func(mesh: Mesh, m: Material, to: Node3D) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = SubCockpit.NEAR; to.add_child(i); return i
	_sea = mat.call("res://look/sea_ball.gdshader"); _toy = mat.call("res://look/sea_ball_toy.gdshader"); _dots = _toy; _glass = mat.call("res://look/sea_ball_glass.gdshader"); 
	_front = mat.call("res://look/sea_ball_front.gdshader"); _front.render_priority = 5; _sea.render_priority = 6; _glass.render_priority = 7      # all of it after the big dome (2) and the lamps' cones (3), whose middles lie nearer to her eye than this ball
	for m: ShaderMaterial in [_front, _sea]: m.set_shader_parameter("ball", r * FILL); m.set_shader_parameter("cells", float(CELLS)); m.set_shader_parameter("heights", c._tex); m.set_shader_parameter("span", c.SPAN)
	_front.next_pass = _sea; var g := put.call(_grid(), _front, _in) as MeshInstance3D; g.custom_aabb = AABB(Vector3.ONE * -r, Vector3.ONE * 2.0 * r);
	_ship = put.call(null, _toy, _in)
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 10; s.rings = 5; _many = MultiMesh.new(); _many.transform_format = MultiMesh.TRANSFORM_3D; _many.use_colors = true; _many.mesh = s; _many.instance_count = MARKS; _many.visible_instance_count = 0
	var mm := MultiMeshInstance3D.new(); mm.multimesh = _many; mm.material_override = _dots; mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mm.custom_aabb = g.custom_aabb; _in.add_child(mm)
	var rod := CylinderMesh.new(); rod.top_radius = 1.0; rod.bottom_radius = 1.0; rod.height = 1.0; rod.radial_segments = 6; rod.rings = 0; _line = put.call(_tinted(rod, Color(OCHRE, 1.0)), _toy, _in)
	var fan := CylinderMesh.new(); fan.top_radius = 0.0; fan.bottom_radius = 0.5; fan.height = 1.0; fan.radial_segments = 12; fan.rings = 0; fan.cap_bottom = false; _cone = put.call(fan, mat.call("res://look/sea_ball_gaze.gdshader"), _in); (_cone.material_override as ShaderMaterial).render_priority = 5
	_says = Label3D.new(); _says.font = c._font; _says.font_size = 64; _says.pixel_size = 0.00042; _says.outline_size = 14; _says.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _says.no_depth_test = true; _says.render_priority = 9; _says.outline_render_priority = 8; _says.shaded = false; _says.visibility_range_end = SubCockpit.NEAR; _in.add_child(_says)
	_beam = mat.call("res://look/sea_ball_beam.gdshader"); _beam.render_priority = 5; var shaft := CylinderMesh.new(); shaft.top_radius = r * 0.90; shaft.bottom_radius = r * 0.42; shaft.height = r * 0.95; shaft.radial_segments = 32; shaft.rings = 4; shaft.cap_top = false; shaft.cap_bottom = false; (put.call(shaft, _beam, self) as MeshInstance3D).position.y = -r * 0.42
	var ball := SphereMesh.new(); ball.radius = r; ball.height = 2.0 * r; ball.radial_segments = 48; ball.rings = 24; put.call(ball, _glass, self)
	_back = mat.call("res://look/sea_ball_glass.gdshader"); _back.set_shader_parameter("behind", true); _back.render_priority = 4; put.call(ball, _back, self)
	_in.visible = false

func _grid() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var n := CELLS + 1
	for j in n:
		for i in n: v.append(Vector3(float(i) / CELLS - 0.5, 0, float(j) / CELLS - 0.5) * 2.0 * r); uv.append(Vector2(float(i), float(j)) / CELLS)
	for j in CELLS:
		for i in CELLS:
			if Vector2(i - CELLS * 0.5 + 0.5, j - CELLS * 0.5 + 0.5).length() > CELLS * 0.5 + 1.5: continue
			var k := j * n + i; ix.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

static func _tinted(m: PrimitiveMesh, col: Color) -> ArrayMesh:      # COLOR = the root of the colour, a = its own shine
	var a := m.get_mesh_arrays(); var k := PackedColorArray(); k.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); k.fill(Color(sqrt(col.r), sqrt(col.g), sqrt(col.b), col.a)); a[Mesh.ARRAY_COLOR] = k; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o

## The ship in small: the outer parts of its own far model in one piece, in metres; yellow stays yellow, and the clear ball is a pale one.
func wear(parts: Array) -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var k := PackedColorArray(); var ix := PackedInt32Array()
	var ball := SphereMesh.new(); ball.radius = 1.16; ball.height = 2.32; ball.radial_segments = 20; ball.rings = 10; var a := ball.get_mesh_arrays(); ix.append_array(a[Mesh.ARRAY_INDEX]); v.append_array(a[Mesh.ARRAY_VERTEX]); n.append_array(a[Mesh.ARRAY_NORMAL]); k.resize(v.size()); k.fill(Color(0.72, 0.90, 0.92, 0.35))
	for mi: MeshInstance3D in parts:
		for q in mi.mesh.get_surface_count():
			var s := mi.mesh.surface_get_arrays(q); var at := v.size(); v.append_array(mi.transform * (s[Mesh.ARRAY_VERTEX] as PackedVector3Array)); n.append_array(s[Mesh.ARRAY_NORMAL]); for i: int in s[Mesh.ARRAY_INDEX]: ix.append(i + at)
			for q_: Color in s[Mesh.ARRAY_COLOR]: k.append(Color(q_.r, q_.g, q_.b, 0.30))
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_NORMAL] = n; o[Mesh.ARRAY_COLOR] = k; o[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o); _ship.mesh = m

## what is nearest: all round at the height of its lap, over it, under it
func _nearest() -> void:
	var f: Transform3D = c.v.cabin(); near.m = INF
	for i in c.DIRS:
		if c.ring[i] < near.m and c.ring[i] < c.ROOM - 0.05: near.m = c.ring[i]; near.at = f.origin + Vector3(0, -0.45, 0) + Vector3.FORWARD.rotated(Vector3.UP, c.v.sub.yaw - TAU * i / c.DIRS) * (c.HULL + c.ring[i])
	if c.over < near.m: near.m = c.over; near.at = f.origin + Vector3.UP * (c.TOP + c.over)
	if c.under < near.m: near.m = maxf(c.under, 0.0); near.at = f.origin + Vector3.DOWN * (1.41 + near.m)

func step(dt: float) -> void:
	_nearest(); var side := minf(c._least(), c.over); var close := minf(side, c.under * 1.5 + 0.3); var want := lerpf(TIGHT, WIDE, smoothstep(1.4, c.ROOM - 0.2, close)); range_ = want if _in.visible == false else range_ + (want - range_) * (1.0 - exp(-dt / EASE))      # as she looks at it first it is already set to what is round her
	var there: bool = near.m < SHOWN; _shown = move_toward(_shown, 1.0 if there else 0.0, dt / 0.25)
	if there: _m += (near.m - _m) * (1.0 - exp(-10.0 * dt)); _to = _to.lerp(near.at - c.v.sub.pos, 1.0 - exp(-9.0 * dt)) if _shown > 0.3 else near.at - c.v.sub.pos
	var t := "%.1f" % maxf(_m, 0.001) if _m < 9.95 else "%d" % roundi(_m)
	if t != _said: _said = t; _says.text = t

func _dot(i: int, at: Vector3, size: float, col: Color, shine := 0.9) -> int:      # at: from the ship, in the ball's own metres
	if i >= MARKS: return i
	_many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at)); _many.set_instance_color(i, Color(sqrt(col.r), sqrt(col.g), sqrt(col.b), shine)); return i + 1

## once a picture: everything where the ship is drawn, not where the tick left it
func draw() -> void:
	_in.visible = c.glow > 0.0
	var g := c.glow * lerpf(0.75, 1.0, c.lit); _glass.set_shader_parameter("glow", c.glow); _back.set_shader_parameter("glow", c.glow)
	if not _in.visible: return
	var v = c.v; var f: Transform3D = v.body.global_transform; var k := r * FILL / range_; _in.global_transform = Transform3D(Basis.IDENTITY, global_position)
	for m: ShaderMaterial in [_sea, _toy, _beam, _cone.material_override]: m.set_shader_parameter("glow", g)
	for m: ShaderMaterial in [_front, _sea]: m.set_shader_parameter("at", f.origin); m.set_shader_parameter("range", range_); m.set_shader_parameter("open", smoothstep(0.0, 1.0, c.open))
	_sea.set_shader_parameter("turned", v.sub.yaw); _sea.set_shader_parameter("sonar", c.sonar)
	_ship.transform = Transform3D(f.basis.scaled(Vector3.ONE * k), Vector3.ZERO); var R := r * FILL; var n := 0; var w := r * 0.012
	for i in c.trail.size():      # where it came along, and where it is going: the next 3 s at this turn
		var d: Vector3 = (c.trail[i] - f.origin) * k
		if d.length() < R * 0.96 and d.length() > k * 2.4: n = _dot(n, d, w * 0.75, INK * (0.15 + 0.55 * i / c.trail.size()))
	var p := Vector3.ZERO; var yaw: float = v.sub.yaw; var sp: float = v.sub.vel.length(); var up: float = v.sub.vel.y
	if sp > 0.5:
		var way: Vector3 = v.sub.vel / sp
		for i in 12:
			p += way * sp * 0.25; way = way.rotated(Vector3.UP, v.sub.yaw_rate * 0.25)
			if p.length() > 2.6 and p.length() * k < R * 0.95: n = _dot(n, p * k, w * (1.25 - 0.05 * i), PALE * (1.0 - 0.06 * i))
	for q in c.found:      # what the sonar met
		var a = v.game.actors.get_actor(q.id)
		if a == null: continue
		var d: Vector3 = (a.pos - f.origin) * k; var al := smoothstep(0.0, 0.25, q.age) * (1.0 - smoothstep(c.SONAR_KEEP - 2.0, c.SONAR_KEEP, q.age))
		if d.length() < R: n = _dot(n, d, clampf(q.r * k, w * 1.4, w * 5.0) * (1.0 + 0.12 * sin(q.age * 5.0)), LIFE * al)
	for q in v.doors: n = _far(n, q.at, f.origin, k, R, w * 2.6, OCHRE)
	for a in v.game.actors.near(v.sub.pos, 400.0, ["companion", "vessel"], v.id): n = _far(n, a.pos, f.origin, k, R, w * 2.2, PALE)
	_many.visible_instance_count = n
	var e: Dictionary = c.feed; _cone.visible = not e.is_empty() and e.lit > 0.0
	if _cone.visible:      # where Atlas looks: his picture on her left comes from there
		var o: Vector3 = (e.eye.origin - f.origin) * k; _cone.visible = o.length() < R * 0.92
		var l := R * 0.38; var wide := 2.0 * l * tan(deg_to_rad(e.wide) * 0.5); var b: Basis = (e.eye as Transform3D).basis.orthonormalized(); _cone.transform = Transform3D(Basis(b.x * wide, b.z * l, -b.y * wide), o - b.z * l * 0.5)
	var to := _to * k; var a0 := to.normalized() * minf(k * 1.5, to.length()); var gap := to - a0; _line.visible = _shown > 0.0 and to.length() < R
	if _line.visible: var y := gap.normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized(); _line.transform = Transform3D(Basis(x * w * 0.35, y * maxf(gap.length(), 1e-4), x.cross(y) * w * 0.35), a0 + gap * 0.5)
	_says.visible = _shown > 0.0; _says_new = _says_new or not _says.visible; var cam := get_viewport().get_camera_3d()
	if _says.visible and cam != null:      # the number stands beside its line, never on the ship: over a line that goes sideways, to the right of one that goes up or down
		var x_ := cam.global_basis.x; var y_ := cam.global_basis.y; var flat := Vector2(to.dot(x_), to.dot(y_)); var q := flat.normalized().orthogonal() if flat.length() > r * 0.05 else Vector2.RIGHT; if q.y < -0.35 or (absf(q.y) <= 0.35 and q.x < 0.0): q = -q
		var goal := to.limit_length(R * 0.62) * 0.75 + (x_ * q.x * 0.36 + y_ * q.y * 0.26) * r; _at = goal if _says_new else _at.lerp(goal, 0.15); _says_new = false; _says.position = _at
		var h := OCHRE.lerp(PALE, smoothstep(0.8, 2.6, _m)); _says.modulate = Color(h.r * g, h.g * g, h.b * g, _shown); _says.outline_modulate = Color(0.0, 0.015, 0.02, 0.85 * _shown)

## a door or a friend: where it is, or on the ball's wall in its direction
func _far(n: int, at: Vector3, from: Vector3, k: float, R: float, size: float, col: Color) -> int: var d := (at - from) * k; return _dot(n, d.limit_length(R * 0.97), size, col)
