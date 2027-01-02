## The right display 0.4.0 (thread "Design and build the ships", 28 and 29 Dec 2026): the sea round the ship drawn in light on a black stage: the ship in small, rock, coral and sand round it, and on which side they are how near.
## Gary: "What is useful is the one that shows how close the ship is to a surface, like in thalassa"; "can be holographic"; of its first form, a small glass ball: "Can hardly see hologram"; "Instead of showing a big number 2.0 m try to indicate it visually via the hologram. Do it how smart cars do"; "The model in the hologram doesn't need to be yellow too": all light in it is cool, and warm means one thing, rock is near (look/small_sea_near.gdshader). Everything in it lies as it lies outside: ahead in the picture is ahead. It looks closer when something comes near.
## Prior work: Thalassa v20.19 src/style/cockpit-mfd.js (hero screen: the ship in the middle, six arcs, bars for roof and bottom). The ground is drawn by look/small_sea.gdshader from the map the sea already keeps; walls and roofs the map can't know
## come from what the cockpit feels (ring, over, under). In the upper corner, small: how deep, and what is left of the boost.
##   var b := SmallSea.new(); cockpit.add_child(b); b.setup(cockpit, record.screens)      a tick: b.step(dt)      a picture: b.draw()
## Costs: one grid of 9,216 squares, one MultiMesh, the ship in one piece; nothing while nobody sits before it.
class_name SmallSea
extends Node3D

const WIDE := 17.0; const TIGHT := 10.2; const EASE := 1.6      # m from the ship to where the ground ends, in open water and with rock near; s it takes to look closer
const R := 0.40; const LOW := Vector3(0.0, -0.012, -0.078); const CELLS := 96; const MARKS := 96      # m from the small ship to where the ground ends; where it floats, from the display's middle: behind the glass, or the near ground would be cut off at it; squares along a side; how many small things there may be
const CAP := 0.70      # a capital letter is so high, of its type's size
const DIM := 0.80      # how bright it stays while nothing is near. It was 0.35 ("Player should spend time looking at the ocean not the displays"), and by day nothing could be read on it (Gary, 29 Dec: "how to improve readability"): one glance that tells it keeps her eyes on the sea better than a dim picture she has to study
const BOOST_S := 2.5      # s the boost's line stays once it is full again
const PANE_Z := -0.0045; const TEXT_Z := -0.0062      # where the glass lies, and the words behind it, from the display's own plane
const INK := Color(0.78, 0.93, 0.90); const LIFE := Color(0.62, 1.0, 0.66); const OCHRE := Color(1.0, 0.66, 0.20); const PALE := Color(0.94, 0.97, 0.94)

var c: SubCockpit; var half := Vector3(0.2, 0.11, 0.12); var range_ := WIDE; var near := {"m": INF, "at": Vector3.ZERO}      # the nearest thing: m from the hull, where (world)
var _front: ShaderMaterial; var _sea: ShaderMaterial; var _toy: ShaderMaterial; var _hull: ShaderMaterial; var _dots: ShaderMaterial; var _in: Node3D; var _ship: MeshInstance3D; var _many: MultiMesh; var _round: ShaderMaterial; var _roof: ShaderMaterial; var _bands: Array[MeshInstance3D] = []; var gap := PackedFloat32Array(); var _arc := PackedFloat32Array(); var roof := 9.0; var _deep: Label3D; var _wave: MeshInstance3D; var _pane: ShaderMaterial; var _boost_is: Label3D; var _left: MeshInstance3D; var _all: MeshInstance3D; var _full := BOOST_S; 

func setup(cockpit: SubCockpit, rec: Dictionary) -> void:
	c = cockpit; name = "SmallSea"; transform = SubCockpit.lies(rec, 1); half = Vector3(float(rec.size[0]) * 0.5, float(rec.size[1]) * 0.5, rec.deep); _in = Node3D.new(); _in.top_level = true; add_child(_in)
	var mat := func(path: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load(path); return m
	var put := func(mesh: Mesh, m: Material, to: Node3D) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = SubCockpit.NEAR; to.add_child(i); return i
	_sea = mat.call("res://look/small_sea.gdshader"); _toy = mat.call("res://look/small_sea_toy.gdshader"); _hull = mat.call("res://look/small_sea_toy.gdshader"); _dots = _toy
	_front = mat.call("res://look/small_sea_front.gdshader"); _front.render_priority = 5; _sea.render_priority = 6      # all of it after the big dome (2) and the lamps' cones (3), whose middles lie nearer to her eye than this display
	for m: ShaderMaterial in [_front, _sea]: m.set_shader_parameter("wide", R); m.set_shader_parameter("stage", Vector2(half.x, half.y)); m.set_shader_parameter("cells", float(CELLS)); m.set_shader_parameter("heights", c._tex); m.set_shader_parameter("span", c.SPAN)
	_front.next_pass = _sea; var g := put.call(_grid(), _front, _in) as MeshInstance3D; g.custom_aabb = AABB(Vector3.ONE * -R, Vector3.ONE * 2.0 * R)
	_ship = put.call(null, _hull, _in)
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 10; s.rings = 5; _many = MultiMesh.new(); _many.transform_format = MultiMesh.TRANSFORM_3D; _many.use_colors = true; _many.mesh = s; _many.instance_count = MARKS; _many.visible_instance_count = 0
	var mm := MultiMeshInstance3D.new(); mm.multimesh = _many; mm.material_override = _dots; mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mm.custom_aabb = g.custom_aabb; _in.add_child(mm)
	_round = mat.call("res://look/small_sea_near.gdshader"); _roof = mat.call("res://look/small_sea_near.gdshader"); _roof.set_shader_parameter("roof", 1.0); gap.resize(c.DIRS); gap.fill(c.ROOM); _arc = gap.duplicate()
	for m: ShaderMaterial in [_round, _roof]: m.render_priority = 7; m.set_shader_parameter("wide", R); m.set_shader_parameter("stage", Vector2(half.x, half.y)); var b := put.call(_belt(), m, _in) as MeshInstance3D; b.custom_aabb = g.custom_aabb; _bands.append(b)
	for m: ShaderMaterial in [_toy, _hull]: m.set_shader_parameter("stage", Vector2(half.x, half.y))
	var word := func(at: Vector2, high: float, side: int, col: Color, t := "") -> Label3D:      # at: the foot of its letters; high: m of a capital letter
		var l := Label3D.new(); var size := 96; var px := high / (size * CAP); l.font = c._font; l.font_size = size; l.pixel_size = px; l.outline_size = 20; l.outline_modulate = Color(0.0, 0.015, 0.030, 0.8); l.outline_render_priority = 8; l.shaded = false; l.horizontal_alignment = side as HorizontalAlignment; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; l.modulate = col; l.render_priority = 9; l.visibility_range_end = SubCockpit.NEAR; l.text = t
		l.position = Vector3(at.x, at.y - c._font.get_descent(size) * px, TEXT_Z); add_child(l); return l
	var top := half.y - 0.024      # one glance: warm bands say where rock is near; the only number is how deep she is, under a drawn wave (no word: 1 cm of letters could not be read)
	_wave = put.call(_waves(0.050, 0.0032), _toy, self); _wave.position = Vector3(-half.x + 0.028, top - 0.0060, TEXT_Z); _deep = word.call(Vector2(-half.x + 0.028, top - 0.0470), 0.0290, HORIZONTAL_ALIGNMENT_LEFT, PALE)
	_boost_is = word.call(Vector2(BOOST_X, top - 0.0135), 0.0135, HORIZONTAL_ALIGNMENT_LEFT, INK, "BOOST"); var bar := BoxMesh.new(); bar.size = Vector3(1, 1, 0.0004); _all = put.call(_tinted(bar, Color(INK, 1.0)), _toy, self); _left = put.call(_all.mesh, _toy, self)
	var pane := QuadMesh.new(); pane.size = Vector2(half.x, half.y) * 2.0; var pm := mat.call("res://look/display_pane.gdshader") as ShaderMaterial; pm.set_shader_parameter("size", pane.size); pm.render_priority = 10; var glass := put.call(pane, pm, c) as MeshInstance3D; glass.transform = transform.translated_local(Vector3(0, 0, PANE_Z)); _pane = pm      # it stays when the display is dark
	_in.visible = false

const BOOST_X := 0.090
func _waves(long: float, thick: float) -> ArrayMesh:      # a wave as one draws it: the top of the sea; what stands under it is how deep she is
	var v := PackedVector3Array(); var k := PackedColorArray(); var ix := PackedInt32Array(); var n := 36
	for i in n + 1:
		var x := float(i) / n; var y := 0.0036 * sin(x * TAU * 2.0); var s := 0.0036 * TAU * 2.0 / long * cos(x * TAU * 2.0); var o := Vector3(-s, 1.0, 0.0).normalized() * thick * 0.5
		for j in 2: v.append(Vector3(x * long, y, 0.0) + (o if j == 0 else -o)); k.append(Color(sqrt(INK.r), sqrt(INK.g), sqrt(INK.b), 1.0))
	for i in n: ix.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = k; a[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, v); var nn := PackedVector3Array(); nn.resize(v.size()); nn.fill(Vector3.BACK); a[Mesh.ARRAY_NORMAL] = nn; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func _grid() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var n := CELLS + 1
	for j in n:
		for i in n: v.append(Vector3(float(i) / CELLS - 0.5, 0, float(j) / CELLS - 0.5) * 2.0 * R); uv.append(Vector2(float(i), float(j)) / CELLS)
	for j in CELLS:
		for i in CELLS:
			if Vector2(i - CELLS * 0.5 + 0.5, j - CELLS * 0.5 + 0.5).length() > CELLS * 0.5 + 1.5: continue
			var k := j * n + i; ix.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, v); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func _belt() -> ArrayMesh:      # one strip round the ship; its shader says where each point lies
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var n := 96
	for i in n + 1:
		for j in 2: v.append(Vector3.ZERO); uv.append(Vector2(float(i) / n, float(j)))
	for i in n: ix.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, v); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

static func _tinted(m: PrimitiveMesh, col: Color) -> ArrayMesh:      # COLOR = the root of the colour, a = its own shine
	var a := m.get_mesh_arrays(); var k := PackedColorArray(); k.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); k.fill(Color(sqrt(col.r), sqrt(col.g), sqrt(col.b), col.a)); a[Mesh.ARRAY_COLOR] = k; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o

const HULL_ := Color(0.26, 0.60, 1.00, 0.12)
const OUTER := ["body", "tail", "pod_l", "pod_r", "lamp_l", "lamp_r"]      # what makes its outline; of the rest only specks would be left
## The ship in small: the outer parts of its own far model in one piece, in metres; one blue light all over, whatever paint it wears outside, and the clear ball a dark one with a bright edge.
func wear(parts: Array) -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var k := PackedColorArray(); var ix := PackedInt32Array()
	var ball := SphereMesh.new(); ball.radius = 1.16; ball.height = 2.32; ball.radial_segments = 20; ball.rings = 10; var a := ball.get_mesh_arrays(); ix.append_array(a[Mesh.ARRAY_INDEX]); v.append_array(a[Mesh.ARRAY_VERTEX]); n.append_array(a[Mesh.ARRAY_NORMAL]); k.resize(v.size()); k.fill(Color(0.62, 0.88, 1.00, 0.0))
	for mi: MeshInstance3D in parts:
		if not String(mi.name) in OUTER: continue
		for q in mi.mesh.get_surface_count():
			var s := mi.mesh.surface_get_arrays(q); var at := v.size(); v.append_array(mi.transform * (s[Mesh.ARRAY_VERTEX] as PackedVector3Array)); n.append_array(s[Mesh.ARRAY_NORMAL]); for i: int in s[Mesh.ARRAY_INDEX]: ix.append(i + at)
			var c_ := PackedColorArray(); c_.resize(v.size() - at); c_.fill(HULL_); k.append_array(c_)
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_NORMAL] = n; o[Mesh.ARRAY_COLOR] = k; o[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, v); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o); _ship.mesh = m

## what is nearest: all round at the height of its lap, over it, under it
func _nearest() -> void:
	var f: Transform3D = c.v.cabin(); near.m = INF
	for i in c.DIRS:
		if c.ring[i] < near.m and c.ring[i] < c.ROOM - 0.05: near.m = c.ring[i]; near.at = f.origin + Vector3(0, -0.45, 0) + Vector3.FORWARD.rotated(Vector3.UP, c.v.sub.yaw - TAU * i / c.DIRS) * (c.HULL + c.ring[i])
	if c.over < near.m: near.m = c.over; near.at = f.origin + Vector3.UP * (c.TOP + c.over)
	if c.under < near.m: near.m = maxf(c.under, 0.0); near.at = f.origin + Vector3.DOWN * (1.41 + near.m)

const BELT := 4.0      # m from the hull: further off no shield stands (look/small_sea_near.gdshader)
func _least_gap() -> float:
	var m := INF
	for q in gap: m = minf(m, q)
	return m

func step(dt: float) -> void:
	_full = 0.0 if c.v.sub.boost < 99.5 or c.waking.bars < 3 else _full + dt; _nearest(); var side := minf(c._least(), c.over); var close := minf(side, c.under * 1.5 + 0.3); var want := lerpf(TIGHT, WIDE, smoothstep(1.4, c.ROOM - 0.2, close)); range_ = want if _in.visible == false else range_ + (want - range_) * (1.0 - exp(-dt / EASE))      # as she looks at it first it is already set to what is round her
	for i in c.DIRS: gap[i] += (c.ring[i] - gap[i]) * (1.0 - exp(-12.0 * dt))      # each way is felt ten times a second: the bands glide between
	for i in c.DIRS: _arc[i] = minf(gap[i], minf(gap[(i + 1) % c.DIRS], gap[(i + c.DIRS - 1) % c.DIRS]) + 0.15)      # drawn a little wider than the rock: whole arcs, not crumbs
	roof += (c.over - roof) * (1.0 - exp(-12.0 * dt))
	var deep := "%d m" % roundi(c.depth * c.waking.counts()); if deep != _deep.text: _deep.text = deep

func _dot(i: int, at: Vector3, size: float, col: Color, shine := 0.9) -> int:      # at: from the ship, in the ball's own metres
	if i >= MARKS: return i
	_many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at)); _many.set_instance_color(i, Color(sqrt(col.r), sqrt(col.g), sqrt(col.b), shine)); return i + 1

const EYE_M := 0.78      # m from the display to her eye (tools/small_sub/cabin.py EYE)
func _on(d: Vector3) -> bool: var q := _turn * d + LOW; var k := EYE_M / maxf(EYE_M - q.z, 0.1); return absf(q.x) * k < half.x * 0.94 and absf(q.y) * k < half.y * 0.92 and q.z < -0.006 and d.length() < R
var _turn := Basis.IDENTITY      # the world seen in the display's axes

## once a picture: everything where the ship is drawn, not where the tick left it
func draw() -> void:
	var g := c.shine * c.night * lerpf(DIM, 1.0, c.lit); visible = g > 0.0 and c.tube.y > 0.0; _in.visible = visible
	_pane.set_shader_parameter("glow", g); _pane.set_shader_parameter("tube", c.tube.y)
	if not visible: return
	g *= smoothstep(0.55, 0.95, c.tube.y); var opened := smoothstep(0.0, 0.5, c.open.y)      # as the ship wakes: the glass first, then the small ship, then the sea round it (core/m09_vessel/ship_start.gd)
	var v = c.v; var f: Transform3D = v.body.global_transform; var k := R / range_; var x := global_transform.orthonormalized(); _in.global_transform = Transform3D(Basis.IDENTITY, x * LOW); _turn = x.basis.inverse()
	var rich := clampf(1.30 / maxf(v.game.world_root.env.adjustment_saturation, 0.5), 1.0, 1.6) if v.game != null and v.game.world_root != null and v.game.world_root.env != null else 1.0
	for m: ShaderMaterial in [_sea, _toy, _hull, _round, _roof]: m.set_shader_parameter("glow", g * (opened if m in [_toy, _round, _roof] else 1.0)); m.set_shader_parameter("rich", rich)
	var pane := Projection(x.affine_inverse())
	for m: ShaderMaterial in [_front, _sea, _toy, _hull, _round, _roof]: m.set_shader_parameter("pane", pane)
	for m: ShaderMaterial in [_front, _sea]: m.set_shader_parameter("at", f.origin); m.set_shader_parameter("range", range_); m.set_shader_parameter("open", c.open.y * (2.0 - c.open.y))
	_round.set_shader_parameter("gap", _arc); var up_ := PackedFloat32Array(); up_.resize(c.DIRS); up_.fill(roof); _roof.set_shader_parameter("gap", up_)
	for m: ShaderMaterial in [_round, _roof]: m.set_shader_parameter("turned", v.sub.yaw); m.set_shader_parameter("range", range_)
	_bands[0].visible = _least_gap() < BELT; _bands[1].visible = roof < BELT
	_sea.set_shader_parameter("turned", v.sub.yaw); _sea.set_shader_parameter("sonar", c.sonar)
	_ship.transform = Transform3D(f.basis.scaled(Vector3.ONE * k), Vector3.ZERO); _ship.visible = c.waking.drawn > 0.0; _hull.set_shader_parameter("cut", lerpf(-1.5, 1.9, c.waking.drawn) * k if c.waking.drawn < 1.0 else 9.0); var n := 0; var w := 0.0016
	# only where it is going, the next 3 s at this turn; what lies behind her is over
	var p := Vector3.ZERO; var yaw: float = v.sub.yaw; var sp: float = v.sub.vel.length(); var up: float = v.sub.vel.y
	if sp > 0.5:
		var way: Vector3 = v.sub.vel / sp
		for i in 6:
			p += way * sp * 0.5; way = way.rotated(Vector3.UP, v.sub.yaw_rate * 0.5)
			if p.length() > 2.6 and _on(p * k): n = _dot(n, p * k, w * (1.25 - 0.10 * i), PALE * (1.0 - 0.12 * i))
	for q in c.found:      # what the sonar met
		var a = v.game.actors.get_actor(q.id)
		if a == null: continue
		var d: Vector3 = (a.pos - f.origin) * k; var al := smoothstep(0.0, 0.25, q.age) * (1.0 - smoothstep(c.SONAR_KEEP - 2.0, c.SONAR_KEEP, q.age))
		if _on(d): n = _dot(n, d, clampf(q.r * k, w * 1.4, w * 5.0) * (1.0 + 0.12 * sin(q.age * 5.0)), LIFE * al)
	# (Atlas and other ships are not here: a white dot said nothing. The map on the left has them, each with its own sign: ship_map.gd)
	_many.visible_instance_count = n
	_deep.modulate = Color(PALE.r * g, PALE.g * g, PALE.b * g, 0.92 * opened); _deep.outline_modulate.a = 0.8 * opened; _boost_is.outline_modulate.a = 0.8 * opened
	var full: float = clampf(v.sub.boost / 100.0, 0.0, 1.0) * c.waking.filled; var seen := (1.0 - smoothstep(BOOST_S - 0.5, BOOST_S, _full)) * opened; _boost_is.visible = seen > 0.0; _all.visible = _boost_is.visible; _left.visible = _all.visible      # what is left of the boost: only while some of it is gone
	if seen > 0.0: _boost_is.modulate = Color(INK.r * g, INK.g * g, INK.b * g, 0.80 * seen); var from := Vector3(BOOST_X + 0.0005, half.y - 0.0610, TEXT_Z); _all.transform = Transform3D(Basis.from_scale(Vector3(0.080, 0.0012, 1.0)), from + Vector3(0.040, 0, 0)); _left.transform = Transform3D(Basis.from_scale(Vector3(maxf(0.080 * full, 1e-4), 0.0075, 1.0)), from + Vector3(0.040 * full, 0.0038, 0.0004))
