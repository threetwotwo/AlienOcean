## Sky map look 0.1.0 (sky thread, 28 Dec 2026): the sky map alone, no sea and no world, seconds a mood: for shaping clouds and air before the sky lab (tools/sky_lab.gd) shows them in the game.
## MOODS=a,b   OUT=dir   VIEW=60 (degrees from the sun the picture looks), FOV=100. Writes <mood>.png, drawn by a plain film curve at an exposure that puts the sky's mean at middle grey.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan -s res://tools/sky/map_look.gd
extends SceneTree
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var todo := Array(_env("MOODS", "golden_hour").split(",")); var m: SkyMap; var n := 0; var name_ := ""
var rect := ColorRect.new(); var mat := ShaderMaterial.new()
func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1200")), int(_env("HH", "600"))); SkyMap.declare(); m = SkyMap.new(); m.setup()
	var s := Shader.new(); s.code = """shader_type canvas_item;
#include "res://look/sky_map.gdshaderinc"
uniform float turn; uniform float fov; uniform float expo; uniform float asp; uniform vec3 sun; uniform float up;
void fragment() { vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0 / asp) * tan(radians(fov) * 0.5); float e = up; vec3 f = vec3(cos(turn) * cos(e), sin(e), sin(turn) * cos(e)), r = vec3(-sin(turn), 0.0, cos(turn)), u = cross(r, f);
 vec3 v = normalize(f + p.x * r + p.y * u); vec3 c; vec3 w = v; if (v.y < 0.0) w.y = -v.y * 0.7 + 0.01; w = normalize(w); vec4 k = sky_clouds(w); c = sky_air_true(vec3(0.0), w) * k.a + k.rgb;
 c += k.a * smoothstep(0.0246, 0.0240, acos(clamp(dot(w, sun), -1.0, 1.0))) * 40.0 / expo; if (v.y < 0.0) c *= 0.55; c *= expo; c = c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14); COLOR = vec4(pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0); }"""
	mat.shader = s; rect.material = mat; rect.size = root.size; root.add_child(rect)
func _process(_d: float) -> bool:
	n += 1
	if n == 6 and name_ != "": root.get_texture().get_image().save_png("%s/%s.png" % [_env("OUT", "/tmp"), name_]); print("LOOK ", name_, " ", Time.get_ticks_msec() / 1000.0); _lux()
	if n < 6 and name_ != "": return false
	if n < 4: return false
	if todo.is_empty(): quit(); return true
	name_ = todo.pop_front(); n = 0; var mood := SkyMap.named(name_); var st := SkyClock.overcast(SkyClock.sky_state(24.0 * SkyClock.START_DAY + float(_env("HOUR", str(mood.hour)))), float(mood.get("cover", 0.0)))
	mood["true_air"] = 1.0; m.light(st, mood); m.still = true; m.now(); mat.set_shader_parameter("turn", m._sun_turn() + deg_to_rad(float(_env("VIEW", str(mood.get("view", 60)))))); mat.set_shader_parameter("fov", float(_env("FOV", "100"))); mat.set_shader_parameter("up", deg_to_rad(float(_env("UP", "14"))))
	mat.set_shader_parameter("asp", float(root.size.x) / root.size.y); mat.set_shader_parameter("expo", 0.55 * PI / (float(st.total) * .35 + float(st.skylux) * 1.2) * float(_env("EV", "1"))); mat.set_shader_parameter("sun", m._src[0][0])
	return false

func _lux() -> void:      # the map's light on level ground beside the clock's: the true air has to give what the clock says, or the exposure is off
	var im := Image.create_from_data(SkyMap.AIR.x, SkyMap.AIR.y, false, Image.FORMAT_RGBAH, m.rd.texture_get_data(m._air, 0)); var sum := Vector3.ZERO
	for y in SkyMap.AIR.y:
		var t := float(y) / (SkyMap.AIR.y - 1); var e := t * t * PI / 2; var de := t * PI / (SkyMap.AIR.y - 1)
		for x in range(0, SkyMap.AIR.x, 4): var c := im.get_pixel(x, y); sum += Vector3(c.r, c.g, c.b) * sin(e) * cos(e) * de * TAU / (SkyMap.AIR.x / 4)
	sum *= m._unit; var st := SkyClock.sky_state(24.0 * SkyClock.START_DAY + float(_env("HOUR", str(m.mood.hour)))); print("  sun %.1f deg, air gives %s = %.5f lux, clock's clear sky %.5f lux, clouds %d" % [st.sun.elev, sum, sum.dot(Vector3(.2126, .7152, .0722)), st.skylux, m._clouds().size() / 8])
