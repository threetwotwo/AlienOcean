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
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = xs.size()
	for j in xs.size():
		mm.set_instance_transform(j, xs[j]); mm.set_instance_custom_data(j, cs[j])
	multimesh = mm
	var m := ShaderMaterial.new(); m.shader = load("res://look/opening_shafts.gdshader")
	m.set_shader_parameter("shaft_k", SHAFT_K)
	m.render_priority = 2          # after the underwater view (0) and the sea's underside (1)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 64.0
	layers = 1 << 3                # the eye's own layer: the sea floor map's captures skip it
	top_level = true
	print("OpeningShafts: %d shafts from %s" % [xs.size(), path])
