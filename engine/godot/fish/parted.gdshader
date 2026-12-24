// Parted 0.1.0: the skin of an animal whose fins each turn on their own joint (the coelacanth), lit as every creature is.
// fish/coelacanth.gd works out one turn at the joint and one at the tip per part, once a frame; collision hulls take the same turns on the CPU.
// Mesh: creatures/cave/cave_life.py (metres, head toward -z, y up). COLOR r = how far out along the fin, g = part number / 16 (0 = body), b = 1 on an eye.
// No fog here: the underwater view quad fogs every pixel along the view ray.
shader_type spatial;
render_mode depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 1.0;
uniform float roughness = 0.46;
uniform float rim = 0.35;             // how much of the water it mirrors at a grazing angle: a rough scaly coat, no polish
uniform float eye_k = 6.0;            // art gain: how strongly the clear eye mirrors the bright water above (the true 2 % is too faint to give it life)
uniform float len_m = 1.6;            // snout to tail
uniform vec3 part_root[16];           // the joint a part turns about (m)
uniform vec3 part_turn[16];           // its turn there: axis times angle (rad)
uniform vec3 part_tip[16];            // the turn its tip has: the soft edge trails the arm
uniform float sway = 0.0;             // m at the tail's end, right positive, this frame
uniform float sway_lag = 0.0;         // the same a quarter beat ago: the wave runs to the tail
#include "res://look/creature_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/port_view.gdshaderinc"

varying float eye_wet;

vec3 turned(vec3 v, vec3 w) {
	float a = length(w);
	if (a < 1e-5) return v;
	vec3 k = w / a;
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}
// how far the body is bent sideways at u (0 snout, 1 tail): fish/coelacanth.gd bent(), line for line
float bent(float u) {
	float s = clamp((u - 0.42) / 0.58, 0.0, 1.0);
	return s * s * mix(sway_lag, sway, s);
}

void vertex() {
	int id = int(COLOR.g * 16.0 + 0.5);
	float u = VERTEX.z / len_m + 0.5;
	if (id > 0) {
		vec3 w = mix(part_turn[id], part_tip[id], COLOR.r * COLOR.r);
		VERTEX = part_root[id] + turned(VERTEX - part_root[id], w);
		NORMAL = turned(NORMAL, w); TANGENT = turned(TANGENT, w); BINORMAL = turned(BINORMAL, w);
		u = part_root[id].z / len_m + 0.5;      // a fin rides the body where it is rooted
	}
	VERTEX.x += bent(u);
	float d = (bent(u + 0.004) - bent(u)) / (0.004 * len_m);
	NORMAL = normalize(NORMAL - vec3(0.0, 0.0, d) * NORMAL.x);     // the exact normal of a sideways shift
	TANGENT = normalize(TANGENT + vec3(d * TANGENT.z, 0.0, 0.0));
	BINORMAL = normalize(BINORMAL + vec3(d * BINORMAL.z, 0.0, 0.0));
	eye_wet = COLOR.b;
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}

void fragment() {
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(TANGENT * t.x * normal_scale + BINORMAL * t.y * normal_scale + NORMAL * t.z);
	NORMAL = n;
	cl_n = n;
	METALLIC = 0.0;
	float rough = mix(roughness, 0.08, eye_wet);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	cl_mir = vec4(0.0);
	cl_bl = 0.0;
	cl_fill = vec3(1.0);
	cl_dalb = texture(albedo_tex, UV).rgb;
	ALBEDO = vec3(0.0);     // the fill comes from the water model alone (cl_own_fill), never twice
	float ao = screen_ao(SCREEN_UV);
	AO = ao;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 fl = cl_wpos.y < water_y ? creature_fill_veiled(water_y - cl_wpos.y, 0.5 + 0.5 * wn.y) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, wn);
	if (bx.x >= 0.0) fl = bx;
	// wet skin in water: a weak mirror of the water, stronger at grazing (fish/giant.gdshader, same law)
	vec3 back = reflect(-vw, wn);
	float f = (0.02 + (max(1.0 - rough, 0.02) - 0.02) * mix(rim, 1.0, eye_wet) * pow(1.0 - clamp(dot(wn, vw), 0.0, 1.0), 5.0)) * 0.7 * cl_spec_own * mix(1.0, eye_k, eye_wet * smoothstep(0.5, 0.7, back.y));
	EMISSION = (cl_dalb * fl + f * creature_water_env(cl_wpos, back)) * ao;
}
