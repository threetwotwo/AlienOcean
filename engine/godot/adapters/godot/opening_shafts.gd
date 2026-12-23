class_name OpeningShafts
extends MultiMeshInstance3D
## Opening shafts 0.1.0 (look thread, v8 brief 13 Dec: "5-9 soft shafts at 10-15 % contrast, only in openings (the gate, the
## lane)", real-time path "shafts half-res additive cone cards"). A lever beside the marched god rays (which fill all the water):
## a few soft beams AUTHORED in the layout records, each a card hung along the refracted sun through a point of an opening, turned
## to face the eye round its own axis (look/opening_shafts.gdshader). Records (key-frame frame, as world_dress manifests:
## placed by world_dress/dress_cell.gd's own anchor, incl. match_sun_hour): "shafts": [{"at": [x, y], "r": m, "n": count, "w": [min, max] m, "depth": m}], read
## from AO_SHAFTS=<json> or, with AO_SHAFTS=1, from the AO_DRESS manifest. AO_SHAFT_K = contrast (0.12 = 12 % over the water).

static var SHAFT_K := float(OS.get_environment("AO_SHAFT_K")) if OS.get_environment("AO_SHAFT_K") != "" else 0.12
var water_y := 0.0

static func records_path(env := "AO_SHAFTS") -> String:
	var s := OS.get_environment(env)
	if s == "" or s == "0": return ""
	return OS.get_environment("AO_DRESS") if s == "1" else s

## Caustic pools (same records file, v8 lever AO_POOLS): "pools": [{"at": [x, y], "r": m}] (first two), "pool_outside": the net's
## strength elsewhere (0.5), "pool_inside": its gain inside (1.35; AO_POOL_OUTSIDE / AO_POOL_INSIDE override). Sets the globals water_caus_pool0/1 read by look/sun_under.gdshaderinc caus_pool().
static func apply_pools(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: push_warning("OpeningShafts: no pool records at %s" % path); return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has("pools"): push_warning("OpeningShafts: %s has no \"pools\"" % path); return
	var dc := DressCell.new(); dc.setup(path, "")
	var out := float(d.get("pool_outside", 0.5))
	if OS.get_environment("AO_POOL_OUTSIDE") != "": out = float(OS.get_environment("AO_POOL_OUTSIDE"))
	var gin := float(d.get("pool_inside", 1.35))
	if OS.get_environment("AO_POOL_INSIDE") != "": gin = float(OS.get_environment("AO_POOL_INSIDE"))
	var ps: Array = d["pools"]
	for k in 2:
		var v := Vector4.ZERO
		if k < ps.size():
			var p := dc.to_world(ps[k].get("at", [0.0, 0.0]))
			v = Vector4(p.x, p.z, float(ps[k].get("r", 2.0)), out if k == 0 else gin)
		elif k == 1: v.w = gin
		RenderingServer.global_shader_parameter_set("water_caus_pool%d" % k, v)
	dc.free()
	print("OpeningShafts: %d caustic pools from %s (outside %.2f)" % [mini(ps.size(), 2), path, out])

static func _h(i: int, k: int) -> float:
	var v := sin(float(i) * 127.1 + float(k) * 311.7) * 43758.5453
	return v - floor(v)

## Beams through the openings of a cave (23 Dec 2026, open world map thread), for a level with a roof (adapters/godot/sky_share.gd): holes =
## [{"at": [x, y, z] the middle of the hole (record frame: x east, y north, z up from the water), "r": m, "foot": z the light lands on, "n": count,
## "w": [min, max] m}]. Each card hangs along today's sun THROUGH its hole down to its foot; the rock itself hides the part above the roof. The light in
## a beam is the open water's, however dark the room (shader: through_roof).
static var ROOF_K := float(OS.get_environment("AO_ROOF_SHAFT_K")) if OS.get_environment("AO_ROOF_SHAFT_K") != "" else 1.6      # the beam over the open water's own light. GUESS, by eye in grey
var holes := []
var _sun := Vector3.ZERO

func setup_holes(h: Array) -> void:
	holes = h
	var i := 0; var cs: Array[Color] = []
	for q in holes:
		var wr: Array = q.get("w", [0.5, 1.3])
		for k in int(q.get("n", 5)):
			cs.append(Color(lerpf(float(wr[0]), float(wr[1]), _h(i, 3)), maxf(-float(q.at[2]), 0.0), _h(i, 4) * 6.283, (0.7 + 0.6 * _h(i, 5)) * float(q.get("k", 1.0)))); i += 1
	_build(cs, ROOF_K); (material_override as ShaderMaterial).set_shader_parameter("through_roof", 1.0)

## sun = the refracted sun under water, toward the sun; cheap: nothing is done until it has moved
func aim(sun: Vector3) -> void:
	if holes.is_empty() or sun.distance_to(_sun) < 0.003: return
	_sun = sun; var i := 0
	for q in holes:
		var n := int(q.get("n", 5)); var foot := float(q.foot); var down: float = float(q.at[2]) - foot
		for k in n:
			var a := float(k) * 2.39996 + _h(i, 1) * 0.6; var rr := float(q.get("r", 2.0)) * sqrt((float(k) + 0.5) / float(n)) * (0.75 + 0.2 * _h(i, 2))
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(float(q.at[0]) + cos(a) * rr - sun.x / sun.y * down, foot + water_y, -float(q.at[1]) + sin(a) * rr - sun.z / sun.y * down))); i += 1

func setup(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("OpeningShafts: no records at %s" % path); return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has("shafts"):
		push_warning("OpeningShafts: %s has no \"shafts\"" % path); return
	var dc := DressCell.new(); dc.setup(path, "")      # the manifest's own anchor (incl. match_sun_hour's turn), as the dress is placed
	var xs: Array[Transform3D] = []; var cs: Array[Color] = []
	var i := 0
	for r in d["shafts"]:
		var at: Array = r.get("at", [0.0, 0.0])
		var rad := float(r.get("r", 1.0)); var n := int(r.get("n", 5))
		var wr: Array = r.get("w", [0.35, 0.9])
		var depth := float(r.get("depth", 2.4))
		for k in n:
			# spread over the opening on a sunflower spiral (even, not clumped), jittered
			var a := float(k) * 2.39996 + _h(i, 1) * 0.6
			var rr := rad * sqrt((float(k) + 0.5) / float(n)) * (0.8 + 0.4 * _h(i, 2))
			var lx := float(at[0]) + cos(a) * rr; var ly := float(at[1]) + sin(a) * rr
			var p := dc.to_world([lx, ly, 0.0]); p.y = water_y - depth
			xs.append(Transform3D(Basis.IDENTITY, p))
			# x width m, y depth m (floor to surface), z phase, w gain
			cs.append(Color(lerpf(float(wr[0]), float(wr[1]), _h(i, 3)), depth, _h(i, 4) * 6.283, 0.7 + 0.6 * _h(i, 5)))
			i += 1
	dc.free()
	_build(cs, SHAFT_K)
	for j in xs.size(): multimesh.set_instance_transform(j, xs[j])
	print("OpeningShafts: %d shafts from %s" % [xs.size(), path])

func _build(cs: Array[Color], k: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = cs.size()
	for j in cs.size():
		mm.set_instance_custom_data(j, cs[j])
	multimesh = mm
	var m := ShaderMaterial.new(); m.shader = load("res://look/opening_shafts.gdshader")
	m.set_shader_parameter("shaft_k", k)
	m.render_priority = 2          # after the underwater view (0) and the sea's underside (1)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 64.0
	layers = 1 << 3                # the eye's own layer: the sea floor map's captures skip it
	top_level = true
