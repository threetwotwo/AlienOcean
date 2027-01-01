## Plankton at the skin 1.0.0 (29 Dec 2026): points on a swimmer's own mesh that shine where the water shears at them (look/plankton_skin.gdshader), so its outline is told by its fins, edges and tail.
## A modifier as Atlas's hologram is (adapters/godot/atlas_light.gd sample(), Gary: "Reuse the modifier that atlas uses for fish hologram ? Modify for shear points"): any MeshInstance3D takes it.
##   var s := PlanktonSkin.put(mesh_instance, plankton, points)     s.bend = Callable() -> phase, with the numbers of fish/giant_lift.gdshaderinc in `law`, for a body bent on the GPU
## It hangs on the mesh, moves with it, and is asleep whenever the plankton is.
class_name PlanktonSkin
extends MeshInstance3D
const AtlasLight := preload("res://adapters/godot/atlas_light.gd")
var sea: Plankton; var m := ShaderMaterial.new(); var mo := ShaderMaterial.new(); var over: MeshInstance3D      # over: the body as a dark shape in the glow, for an eye over the sea (look/plankton_over.gdshader)
var bend := Callable(); var _was := Transform3D(); var _ph := 0.0; var _new := true; var who := ""; var ml: ShaderMaterial = null
const LAYER_M := 0.046       # m of water that a body of 2.6 m drags along; it grows with the root of the length
const FULL := 2.3           # m/s of slip that lights all, on a body of 2.6 m
const SMALL := 0.35         # the smaller the animal, the faster it must go for the same light (Gary, 29 Dec 2026)
const EDGES := 5.0      # how much thicker the points lie on an edge
static var _kept := {}      # mesh -> its points: a school shares them

static func put(on: MeshInstance3D, plankton: Plankton, points: int, law := {}, phase := Callable(), size := 0.0) -> PlanktonSkin:
	var s := PlanktonSkin.new(); s.sea = plankton; s.bend = phase; s.mesh = points_of(on.mesh, points); s.m.set_shader_parameter("bends", phase.is_valid())
	s.over = MeshInstance3D.new(); s.over.mesh = on.mesh; s.over.material_override = s.mo; s.over.cast_shadow = SHADOW_CASTING_SETTING_OFF; s.over.gi_mode = GI_MODE_DISABLED; s.over.layers = Plankton.LAYER; s.over.extra_cull_margin = 3.0; s.over.visible = false
	s.mo.set_shader_parameter("bends", phase.is_valid())
	for k in law: s.m.set_shader_parameter(k, law[k]); s.mo.set_shader_parameter(k, law[k])
	s.ml = light(on, plankton, law); if s.ml: s.ml.set_shader_parameter("bends", phase.is_valid())
	on.add_child(s); on.add_child(s.over); var k3 := on.scale.x; var long := on.mesh.get_aabb().get_longest_axis_size() * k3
	if size > 0.0: long = size
	s.m.set_shader_parameter("share_m2", float(s.mesh.get_meta("share")) * (1.0 + EDGES * 0.1) * k3 * k3 * 0.5); s.m.set_shader_parameter("more_at_edges", EDGES); s.m.set_shader_parameter("layer_m", LAYER_M * sqrt(long / 2.6))
	s.m.set_shader_parameter("full", FULL * pow(2.6 / long, SMALL)); return s

## the same on a body moved by a skeleton: how fast its skin goes is asked of the parts it swims with (Plankton.parts_fn[id]: arms, legs, trunk), each point of the one it lies on
static func put_boned(on: MeshInstance3D, plankton: Plankton, id: String, points: int) -> PlanktonSkin:
	var s := put(on, plankton, points, {}, Callable(), 1.6); s.who = id; s.skin = on.skin; s.skeleton = s.get_path_to(on.get_node(on.skeleton)); s.over.skin = on.skin; s.over.skeleton = s.skeleton; plankton.rows_of[id] = PackedVector4Array(); return s

func _init() -> void:
	name = "PlanktonSkin"; m.shader = load("res://look/plankton_skin.gdshader"); m.render_priority = 7; mo.shader = load("res://look/plankton_over.gdshader"); mo.render_priority = 6; material_override = m; cast_shadow = SHADOW_CASTING_SETTING_OFF; gi_mode = GI_MODE_DISABLED; layers = Plankton.LAYER; extra_cull_margin = 3.0; visible = false; process_priority = 60

static func points_of(from: Mesh, points: int) -> Mesh:
	if _kept.has(from): return _kept[from]
	var parts := []; for i in from.get_surface_count(): var a := from.surface_get_arrays(i); a[Mesh.ARRAY_TEX_UV2] = edges(a); parts.append(a)
	var am := ArrayMesh.new(); var got := AtlasLight.sample(parts, points, 1, EDGES); var of: Array = got.arrays; am.set_meta("share", got.area / maxf(of[Mesh.ARRAY_VERTEX].size(), 1)); am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, of, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if of[Mesh.ARRAY_BONES] != null and of[Mesh.ARRAY_BONES].size() == 8 * of[Mesh.ARRAY_VERTEX].size() else 0); _kept[from] = am; return am

## its skin in the light of the glow round it (look/plankton_lit.gdshader), only while the water glows (Plankton.lights)
static func light(on: MeshInstance3D, plankton: Plankton, law := {}) -> ShaderMaterial:
	for q in plankton.lights: if q[0] == on: return q[1]
	if on.material_overlay != null: return null
	var l := ShaderMaterial.new(); l.shader = load("res://look/plankton_lit.gdshader"); l.render_priority = 4; l.set_shader_parameter("reach", clampf(on.mesh.get_aabb().get_longest_axis_size() * on.scale.x * 0.1, 0.12, 0.5) if on.mesh else 0.2)
	for k in law: l.set_shader_parameter(k, law[k])
	plankton.lights.append([on, l]); return l

## how sharply the skin turns at each corner of the mesh: 0 flat .. 1 a fin's edge or tip. An edge's own direction is the mean of the faces that meet there (a fin's front edge looks forward and stays dark,
## its back edge looks back and shines; so does a ray's lip against the corner of its mouth): it takes the place of the corner's normal
static func edges(a: Array) -> PackedVector2Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var sum := {}; var n := {}; var o := PackedVector2Array(); o.resize(v.size()); var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in range(0, ix.size(), 3):
		var c := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]); if c.length() < 1e-12: continue
		c = -c.normalized()      # (a face Godot shows runs clockwise)
		for j in 3: var k := Vector3i((v[ix[i + j]] * 2000.0).round()); sum[k] = sum.get(k, Vector3.ZERO) + c; n[k] = n.get(k, 0) + 1
	for i in v.size(): var k := Vector3i((v[i] * 2000.0).round()); if n.has(k): o[i].x = smoothstep(0.03, 0.4, 1.0 - (sum[k] as Vector3).length() / float(n[k])); if (sum[k] as Vector3).length() > 0.05: nn[i] = nn[i].lerp((sum[k] as Vector3).normalized(), smoothstep(0.1, 0.5, o[i].x)).normalized()
	a[Mesh.ARRAY_NORMAL] = nn; return o

func _process(dt: float) -> void:
	visible = sea != null and is_instance_valid(sea) and sea.awake > 0.0 and sea.fx != null and sea.fx.active
	over.visible = visible and sea.eye != null and sea.eye.global_position.y > sea.water_y
	var x := get_parent_node_3d().global_transform; var ph: float = bend.call() if bend.is_valid() else 0.0
	if _new: _was = x; _ph = ph; _new = false
	if over.visible: mo.set_shader_parameter("phase", ph); mo.set_shader_parameter("sea_y", sea.water_y)
	if ml and visible: ml.set_shader_parameter("phase", ph)
	if visible and dt > 0.0:
		m.set_shader_parameter("was", Projection(_was)); m.set_shader_parameter("phase", ph); m.set_shader_parameter("phase_was", ph + wrapf(_ph - ph, -TAU, TAU)); m.set_shader_parameter("step_s", dt)
		m.set_shader_parameter("water", sea.water_tex); m.set_shader_parameter("sea_y", sea.water_y); m.set_shader_parameter("box_mid", sea.middle); m.set_shader_parameter("box", Vector3(Plankton.WATER) * Plankton.CELL); m.set_shader_parameter("level", sea.see_ * sea.skin_gain)
		if who != "": var q: PackedVector4Array = sea.rows_of[who]; visible = not q.is_empty(); m.set_shader_parameter("parts", mini(q.size() / 4, 24)); q.resize(96); m.set_shader_parameter("part", q)
	_was = x; _ph = ph
