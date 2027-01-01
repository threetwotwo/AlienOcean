## Own light 0.1.0 (speed thread, 29 Dec 2026): a coral's, rock's or sand's program without Godot's own light. Godot's lit program is 3,700 steps a pixel on the M1 before a line of ours (the lamps' lists, decals, probes, its shadow
## maps), of about 5,700 in all, and the garden by day needs none of it: one sun, whose shade is kept (adapters/godot/kept_shade.gd), and one even light all round. So the same text is worn "unshaded", its light() moved to the end of its
## fragment(), and the sum Godot would make is made there: what glows + the even light x paint x AO + the sun's light x paint + its gloss. Same picture (tests/test_own_light.gd).
## Only while no lamp shines on it and the kept shade is on: whoever wears it changes back to the whole program else.
extends RefCounted

static var _made := {}      # a shader's text -> its text without Godot's light

static func of(code: String) -> String:
	if not _made.has(code): _made[code] = _of(code)
	return _made[code]

static func _of(code: String) -> String:
	var f := _body(code, "void fragment()"); var l := _body(code, "void light()")
	if f.is_empty() or l.is_empty() or "return" in _bare(code.substr(l[1], l[2] - l[1])): return ""
	var frag := code.substr(f[1], f[2] - f[1]); var light := code.substr(l[1], l[2] - l[1])
	var map := ["", ""]      # the relief picture: Godot lays it on after fragment(), so here it is laid on before our light
	if "NORMAL_MAP" in _bare(frag):
		frag = RegEx.create_from_string("\\bNORMAL_MAP_DEPTH\\b").sub(frag, "own_deep", true); frag = RegEx.create_from_string("\\bNORMAL_MAP\\b").sub(frag, "own_map", true)
		map = ["\n	vec3 own_map = vec3(0.5, 0.5, 1.0); float own_deep = 1.0;", "\n	{ vec2 q = own_map.xy * 2.0 - 1.0; NORMAL = normalize(mix(NORMAL, TANGENT * q.x + BINORMAL * q.y + NORMAL * sqrt(max(1.0 - dot(q, q), 0.0)), own_deep)); }"]
	var out := code.substr(0, f[0]) + code.substr(f[2] + 1, l[0] - f[2] - 1) + code.substr(l[2] + 1)
	out += "\nglobal uniform vec3 own_sun;\nglobal uniform vec3 own_even;\nglobal uniform vec3 own_way;\n#define LIGHT_IS_DIRECTIONAL true\n#define ATTENUATION 1.0\n#define LIGHT own_l\n#define LIGHT_COLOR (own_sun * own_x)\n#define DIFFUSE_LIGHT own_d\n#define SPECULAR_LIGHT own_s\nvoid fragment() {" + map[0] + frag + """
	vec3 own_d = vec3(0.0), own_s = vec3(0.0); float own_x = (CAMERA_VISIBLE_LAYERS & 8u) == 0u && (CAMERA_VISIBLE_LAYERS & 532480u) != 0u ? 1.0 : water_exposure;      // (the sea's mirror and the floor map draw the world in nits, at exposure 1: cameras that see SeaMirror.MIRROR_LAYER or SeaFloorMap.MAP_LAYER and not the EYE_LAYER)
	NORMAL = normalize(NORMAL);      // (Godot does it after fragment(); a twig's normal, mixed from corners that look far apart, is a fifth too short)""" + map[1] + """
	vec3 own_l = normalize(mat3(VIEW_MATRIX) * own_way);
	{""" + light + """}
	ALBEDO = EMISSION * own_x + ALBEDO * (own_even * (own_x / max(water_exposure, 1e-12)) * AO + own_d) + own_s; EMISSION = vec3(0.0);
}
"""
	return RegEx.create_from_string("render_mode [^;]*;").sub(out, "render_mode unshaded, cull_back;")

static func _bare(t: String) -> String: return RegEx.create_from_string("//[^\n]*").sub(t, "", true)
## where a function begins, where its text begins, where it ends (its last brace); [] = it has none
static func _body(code: String, head: String) -> Array:
	var at := code.find(head)
	if at < 0: return []
	var from := code.find("{", at) + 1; var deep := 1; var i := from
	while deep > 0 and i < code.length():
		if code[i] == "/" and code[i + 1] == "/": i = code.find("\n", i)
		elif code[i] == "{": deep += 1
		elif code[i] == "}": deep -= 1
		i += 1
	return [at, from, i - 1]

static func declare_globals() -> void:
	if Engine.has_meta("own_light"): return
	Engine.set_meta("own_light", true); for q in ["own_sun", "own_even", "own_way"]: RenderingServer.global_shader_parameter_add(q, RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.UP if q == "own_way" else Vector3.ZERO)
## (LIGHT_COLOR reaches a light() in the picture's units, exposure and all, and what light() adds of its own is in them too, the water's milk in the shade: so the sun is brought into them before, never the sum after)
## The sun and the even light as Godot would hand them to a material. In lux Godot also tints a lamp by its temperature, 6,500 K when nobody set one: 6 % less green, not white. The sun is told without the eye's own
## opening (water_exposure, which changes from picture to picture); the even light is set in the picture's units and does not follow it
static func tell(sun: DirectionalLight3D, env: Environment) -> void:
	var c := sun.light_color.srgb_to_linear() * sun.get_correlated_color().srgb_to_linear() * (sun.light_energy * sun.light_intensity_lux if sun.visible else 0.0); var rs := RenderingServer
	var e := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy if env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR else Color.BLACK
	told = env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and not env.sdfgi_enabled
	rs.global_shader_parameter_set("own_sun", Vector3(c.r, c.g, c.b)); rs.global_shader_parameter_set("own_even", Vector3(e.r, e.g, e.b)); rs.global_shader_parameter_set("own_way", sun.global_basis.z if sun.is_inside_tree() else sun.basis.z)

## May this node leave Godot's light out just now? Only with the sun's shade kept, one even light, and no lamp that is on and reaches its box. Lamps are known from the moment they enter the tree
static var told := false
static var any_shade := false      # checks: also without the kept shade
static var _lamps := []; static var _tree: SceneTree = null
static func may(n: Node3D) -> bool:
	if not told or not (KeptShade.live or any_shade): return false
	if _tree != n.get_tree(): _watch(n.get_tree())
	for l in _lamps:
		if not is_instance_valid(l) or not (l as Node3D).is_visible_in_tree() or not _seen(l): continue
		var far: float = l.omni_range if "omni_range" in l else l.spot_range; var b: AABB = n.reach_box()
		if l.global_position.distance_to(l.global_position.clamp(b.position, b.end)) < far: return false
	return true
## (a lamp too weak to be seen against today's light does not count: the ship's cabin glow by day. Its light on a white wall .3 m away, in the picture's units)
const WEAK := 0.002
static func _seen(l: Node3D) -> bool: return l.light_energy * l.light_intensity_lumens * WorldRoot.live_exposure / (4.0 * PI * PI * 0.09) * (1.0 if "omni_range" in l else 4.0) > WEAK
static func _watch(t: SceneTree) -> void:
	_tree = t; _lamps = t.root.find_children("*", "OmniLight3D", true, false) + t.root.find_children("*", "RoundLamp", true, false) + t.root.find_children("*", "SpotLight3D", true, false)
	t.node_added.connect(func(q: Node) -> void: if q is OmniLight3D or q is RoundLamp or q is SpotLight3D: _lamps = _lamps.filter(func(l): return is_instance_valid(l) and l != q) + [q])
