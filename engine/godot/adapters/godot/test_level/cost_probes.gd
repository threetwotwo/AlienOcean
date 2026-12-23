## Cost probes 0.1.0 (perf thread, 29 Nov 2026; Gary: "more granular breakdown is needed"): measurement-only switches for the
## perf runner. Each one swaps every material of one shader for a cheaper stand-in, so the runner's per-pass deltas show what
## that material's shading costs. Off (the default) = today's materials, untouched. Never a look option.
##   plain_<shader>  the material drawn as a plain lit StandardMaterial3D (grey, roughness 0.8): its custom shading cost
##   ground_nonet    the ground keeps everything but the light net in its light() (sun_k = 1): the caustic net's cost on sand
##   ground_noblend  the ground keeps its lighting but skips GroundBlend (flat sand colour, the mesh normal): the texture
##                   blend's cost (sand, rock, turf, crust, grain, debris reads)
##   ground_noglit   the ground without its sun glints (far glitter and close jewels): their cost
##   ground_noripple the ground's sand without ripples (every pixel takes the far path): the ripple fields' cost
## (6 Dec: ground_nonet matched the old sun_under() call and did nothing since the light() moved to LIGHT_UNDER; fixed)

extends RefCounted

const PLAIN := {"plain_ground": "ground_surface", "plain_rock": "rock_surface", "plain_seabed": "seabed_surface",
	"plain_standin": "standin_lit", "plain_grass": "seagrass", "plain_fish": "creature_school", "plain_body": "body_surface"}
const NAMES := ["plain_ground", "plain_rock", "plain_seabed", "plain_standin", "plain_grass", "plain_fish", "plain_body",
	"ground_nonet", "ground_noblend", "ground_noglit", "ground_noripple"]

static var _on := {}
static var _split := true
static var _plain: ShaderMaterial
static var _variants := {}          # probe -> Shader

static func is_on(n: String) -> bool: return _on.get(n, false)

static func _target(n: String) -> String:
	if PLAIN.has(n): return PLAIN[n]
	return "ground_surface"

static func _variant_shader(n: String, src: Shader) -> Shader:
	if _variants.has(n): return _variants[n]
	var code := src.code
	var re := RegEx.new()
	if n == "ground_nonet":
		re.compile("vec3 sun_k = [^;]*;")   # LIGHT_UNDER or, since port view (PR 354), the directional/lamp split
		assert(re.search(code) != null, "ground_nonet: the light() call moved")
		code = re.sub(code, "vec3 sun_k = vec3(1.0);")
	elif n == "ground_noblend":
		re.compile("WsSurf S = GroundBlend\\([^;]*;")
		code = re.sub(code, "WsSurf S; S.alb = cSand; S.rough = 0.9; S.ao = 1.0; S.n = N; S.glint = 0.0; S.ghot = 0.0; S.pm = 0.0; S.fp = fp;")
	elif n == "ground_noglit":
		assert(code.contains("G.glit = glit;") and code.contains("jewel_k > 0.0 &&"), "ground_noglit: the glint hooks moved")
		code = code.replace("G.glit = glit;", "G.glit = 0.0;").replace("jewel_k > 0.0 &&", "false &&")
	elif n == "ground_noripple":   # the library inlined, its ripple gate forced to the far path
		var inc := '#include "res://look/world_surface.gdshaderinc"'
		var ws := FileAccess.get_file_as_string("res://look/world_surface.gdshaderinc")
		assert(code.contains(inc) and ws.contains("bool noRip = dust ||"), "ground_noripple: the ripple gate moved")
		code = code.replace(inc, ws.replace("bool noRip = dust ||", "bool noRip = true || dust ||"))
	var sh := Shader.new(); sh.code = code
	_variants[n] = sh
	return sh

static func _stand_in(n: String, m: Material) -> Material:
	if PLAIN.has(n):
		if _plain == null:
			var sh := Shader.new()   # plain grey, lit, with the screen AO like every game surface (tests/test_screen_ao_gate.gd G1/G2)
			sh.code = "shader_type spatial;\n#include \"res://look/screen_ao.gdshaderinc\"\nvoid fragment() { ALBEDO = vec3(0.5); ROUGHNESS = 0.8; AO = screen_ao(SCREEN_UV); }\n"
			_plain = ShaderMaterial.new(); _plain.shader = sh
		return _plain
	var sm := (m as ShaderMaterial).duplicate() as ShaderMaterial
	sm.shader = _variant_shader(n, (m as ShaderMaterial).shader)
	return sm

static func _matches(m: Material, target: String) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.get_file().get_basename() == target

## Flip probe n under root. Restores the exact materials it replaced.
static func set_probe(root: Node, n: String, on: bool) -> void:
	if on == is_on(n): return
	_on[n] = on
	var target := _target(n)
	if target == "ground_surface":      # the sand lies in smaller programs of that shader (GroundSplit): the whole one back while a probe looks for it
		if on: _split = GroundSplit.ON
		GroundSplit.ON = false if on else _split
		for g in root.find_children("*", "Node", true, false): if g is GroundSplit: g.pick()
	var key := "cost_probe_" + n
	var st: Array = [root]
	while not st.is_empty():
		var x: Node = st.pop_back()
		st.append_array(x.get_children())
		if not x is GeometryInstance3D: continue
		var g := x as GeometryInstance3D
		if on:
			var saved := {}
			if _matches(g.material_override, target):
				saved["override"] = g.material_override; g.material_override = _stand_in(n, g.material_override)
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				var mi := g as MeshInstance3D
				for s in mi.mesh.get_surface_count():
					var cur := mi.get_surface_override_material(s)
					var m := cur if cur else mi.mesh.surface_get_material(s)
					if _matches(m, target):
						saved[s] = cur; mi.set_surface_override_material(s, _stand_in(n, m))
			if g is MultiMeshInstance3D and not saved.has("override") and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
				var mm := (g as MultiMeshInstance3D).multimesh.mesh
				if mm.get_surface_count() > 0 and _matches(mm.surface_get_material(0), target):
					saved["override"] = g.material_override; g.material_override = _stand_in(n, mm.surface_get_material(0))
			if not saved.is_empty(): g.set_meta(key, saved)
		elif g.has_meta(key):
			var saved: Dictionary = g.get_meta(key)
			for k in saved:
				if k is String: g.material_override = saved[k]
				else: (g as MeshInstance3D).set_surface_override_material(k, saved[k])
			g.remove_meta(key)
