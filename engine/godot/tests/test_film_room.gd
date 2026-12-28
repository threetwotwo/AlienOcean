## Room above middle grey 1.0.0 (28 Dec 2026, Gary: "In some scenes/conditions the light is blown out"): the look's film (look/agx_post.glsl look_film, run here as it stands) must keep a step
## between bright and brighter in every place that wears it, whatever stops and contrast its light asks for.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_film_room.gd      (5 s; AO_FILM_ROOM=0 = the planted fault: the shoulder of 23 Dec)
##   F1 up to middle tones nothing has changed        F2 grey light from middle grey to FILM_TOP (a room's own "film_top") rises all the way, by 2 of 255 or more each half stop
##   F3 sunlit cream sand keeps its warmth, and is not white (where a place names its own top: sand as bright as its sun makes it, .8 of that top)      F4 bright turquoise still pales      F5 the film never turns back
extends SceneTree
const BARE := """#version 450
layout(local_size_x = 1) in;
layout(set = 0, binding = 0, std430) buffer B { vec4 v[]; } b;
layout(set = 0, binding = 1, std140) uniform U { vec4 f0; vec4 f1; vec4 r0; } P;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
%s
void main() { uint i = gl_GlobalInvocationID.x; b.v[i].rgb = look_film(b.v[i].rgb); }
"""
var rd: RenderingDevice; var pipe: RID; var sh: RID; var bad := 0

func film(x: Array, ev: float, con: float, sat: float, room: Array) -> Array:      # -> [display 0..255 sRGB as Vector3]
	var d := PackedFloat32Array(); for c: Vector3 in x: d.append_array([c.x, c.y, c.z, 0.0])
	var u := PackedFloat32Array([1.0, ev, con, sat, AgxEffect.FILM_WHITE.x, AgxEffect.FILM_WHITE.y, AgxEffect.FILM_WHITE.z, 0.35] + room)
	var sb := rd.storage_buffer_create(d.size() * 4, d.to_byte_array()); var ub := rd.uniform_buffer_create(48, u.to_byte_array())
	var a := RDUniform.new(); a.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; a.binding = 0; a.add_id(sb)
	var b := RDUniform.new(); b.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; b.binding = 1; b.add_id(ub)
	var s := rd.uniform_set_create([a, b], sh, 0); var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipe); rd.compute_list_bind_uniform_set(cl, s, 0); rd.compute_list_dispatch(cl, x.size(), 1, 1); rd.compute_list_end(); rd.submit(); rd.sync()
	var o := rd.buffer_get_data(sb).to_float32_array(); var out := []
	for i in x.size(): var c := Color(o[4 * i], o[4 * i + 1], o[4 * i + 2]).linear_to_srgb(); out.append(Vector3(c.r, c.g, c.b) * 255.0)
	return out

func say(ok: bool, t: String) -> void: print("PASS " if ok else "FAIL ", t); bad += int(not ok)

func _initialize() -> void:
	var code := FileAccess.get_file_as_string("res://look/agx_post.glsl"); var from := code.find("vec3 look_film("); var src := RDShaderSource.new()
	src.source_compute = BARE % code.substr(from, code.find("vec3 to_srgb(") - from)
	rd = RenderingServer.create_local_rendering_device(); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": print("FAIL ", sp.compile_error_compute); quit(1); return
	sh = rd.shader_create_from_spirv(sp); pipe = rd.compute_pipeline_create(sh); var fx := AgxEffect.new(); var seen := 0
	for f in DirAccess.get_files_at("res://world_dress/light"):
		if not f.ends_with(".json"): continue
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/" + f)); var waters := [["", rec.get("water", {})]]
		for r: Dictionary in rec.get("rooms", []): waters.append([" in " + String(r.what).left(14), (rec.water as Dictionary).merged(r.water, true)])
		for q: Array in waters:
			var w: Dictionary = q[1]; if float(w.get("film", 0.0)) <= 0.0: continue
			seen += 1; var ev := float(w.get("film_ev", WorldRoot.LOOK_FILM_EV)); var con := float(w.get("film_contrast", WorldRoot.LOOK_FILM_CON)); var sat := float(w.get("film_strength", WorldRoot.LOOK_FILM_SAT)); var top := float(w.get("film_top", AgxEffect.FILM_TOP))
			fx.film = 1.0; fx.film_ev = ev; fx.film_con = con; fx.film_top = top; var room: Array = fx._film_room(); var who: String = f.get_basename() + q[0]
			var ramp := []; for i in 33: ramp.append(Vector3.ONE * 0.005 * pow(2.0, i * 0.3))
			var now := film(ramp, ev, con, sat, room); var was := film(ramp, ev, con, sat, [0.0, 0.0, 0.0, 0.0]); var off := 0.0; var back := 0.0
			for i in ramp.size():
				if AgxEffect.film_light(ramp[i].x * 1.12, ev, con) < 0.42: off = maxf(off, (now[i] - was[i]).length())
				if i > 0: back = maxf(back, now[i - 1].y - now[i].y)
			say(off < 0.6, "F1 %s: shade and middle tones moved by %.2f of 255 at most" % [who, off])
			var up := []; var x := 0.18
			while x <= top: up.append(Vector3.ONE * x); x *= sqrt(2.0)
			var lit := film(up, ev, con, sat, room); var least := 1e9
			for i in range(1, up.size()): least = minf(least, lit[i].y - lit[i - 1].y)
			say(least >= 2.0, "F2 %s: half a stop more light shows as %.1f of 255 or more" % [who, least])
			var sand := film([Vector3(1.0, 0.83, 0.62) * minf(1.6, top * 0.8)], ev, con, sat, room)[0] as Vector3
			say(sand.z < 246.0 and sand.x - sand.z > 6.0, "F3 %s: sunlit sand comes out %d %d %d" % [who, sand.x, sand.y, sand.z])
			var sky := film([Vector3(0.15, 1.0, 1.4) * 0.6, Vector3(0.15, 1.0, 1.4) * 2.4], ev, con, sat, room)
			say(sky[1].x > sky[0].x + 10.0, "F4 %s: bright turquoise pales, red %d to %d" % [who, sky[0].x, sky[1].x])
			say(back < 0.05, "F5 %s: never darker for more light (%.2f)" % [who, back])
	say(seen >= 4, "F0 %d lights wear the film" % seen); print("film room: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(int(bad > 0))
