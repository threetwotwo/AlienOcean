// Shell contact 0.4.0: the shade an animal of a few centimetres throws on the ground: what it keeps between its belly, its feet and the ground, and its shadow from the sun.
// Drawn on a small net that lies on the ground (fish/shell_animal.gd _contact), pixel by pixel: between the net's points a foot's shade got lost, and in the sun's own shadow map (5 mm a dot here) legs
// of half a millimetre came out as stairs. So the sun's shadow is worked out: from each point one looks along the beam and asks how near it passes to each limb and each part of the body.
// COLOR.r fades the net's edge out. The sun's own shadow (corals, stones) is asked in light(): where it lies the sun is gone already, and an animal's shadow there made the ground dark twice (calm lagoon, 28 Dec 2026).
shader_type spatial;
render_mode blend_mul, depth_draw_never, cull_disabled, specular_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
global uniform sampler2D god_rock_tex : filter_nearest, repeat_disable;      // what stands still, as the sun sees it (adapters/godot/rock_shade.gd)
global uniform mat4 god_rock_vp;
global uniform vec4 god_rock_o;
global uniform vec4 god_rock_t;
const int MOST = 40;
uniform vec4 feet[10];      // where each stands, and how much it stands
uniform vec4 from[MOST];    // every stiff piece as a rod with round ends: one end and its radius ..
uniform vec4 to[MOST];      // .. the other end and how dense it is (a tuft of fingers lets sun through and has no edge)
uniform int rods = 0;
uniform float unit = 0.03;
uniform vec3 mid;
uniform vec3 side;          // across and along the belly, each over its half width
uniform vec3 ahead;
uniform float soft = 0.055; // how fast the shadow's edge widens with height: the sun through waves
uniform vec3 near_top : source_color = vec3(0.54, 0.54, 0.58);      // what is left of the ground's colour in the sun's shadow near the surface (read off a coral's shadow on the lagoon's stone; .56 .66 .80 before was a blue patch beside it) ..
uniform vec3 deep_down : source_color = vec3(0.74, 0.79, 0.86);     // .. and 25 m down, where most of the light comes from all sides
varying float edge;
varying vec3 at;
varying float sunny;
varying vec3 lost;            // what the sun's shadow of the animal takes, where there is sun
float beam(vec3 p) {      // 1 = the sun reaches p past rock and coral
	if (god_rock_o.w < 0.5) return 1.0;
	vec4 c = god_rock_vp * vec4(p, 1.0); vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv), s = textureLod(god_rock_tex, uv, 0.0).rg;
	return min(r.x, r.y) > 0.02 && s.g > 0.5 ? 1.0 - smoothstep(0.0, 0.2, dot(p - god_rock_o.xyz, god_rock_t.xyz) - god_rock_t.w - 0.12 - s.r) : 1.0;
}
// The net has a point every one or two centimetres and the ground bends between them: it is tested for depth as if it lay 8 mm nearer to the eye, or it vanishes in every fold (sand against a root).
void vertex() {
	NORMAL = vec3(0.0, 1.0, 0.0); edge = COLOR.r; at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; sunny = water_sun_w.y > 0.05 ? beam(at) : 0.0;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.008 / length(v.xyz), 0.3)), 1.0); POSITION.z = near.z / near.w * POSITION.w;
}
void fragment() {
	vec3 d = at - mid; float a = dot(d, side), b = dot(d, ahead), light = 1.0 - 0.50 * exp(-(a * a + b * b) * 0.7), open = 1.0;
	for (int i = 0; i < 10; i++) {
		vec3 f = at - feet[i].xyz; float q = dot(f, f) / (unit * unit);
		light *= 1.0 - feet[i].w * (0.55 * exp(-q * 90.0) + 0.25 * exp(-q * 14.0));
	}
	if (sunny > 0.01) for (int i = 0; i < rods; i++) {      // seen along the beam a rod is a flat strip: how far from its middle line does this point lie
		vec3 p = from[i].xyz - at, q = to[i].xyz - at; float hp = dot(p, water_sun_w), hq = dot(q, water_sun_w); p -= water_sun_w * hp; q -= water_sun_w * hq; vec3 e = q - p; float k = clamp(-dot(p, e) / max(dot(e, e), 1e-12), 0.0, 1.0), h = mix(hp, hq, k), r = from[i].w, w = 0.0004 + soft * max(h, 0.0) + (1.0 - to[i].w) * r;
		open *= 1.0 - smoothstep(r + w, r - w, length(p + e * k)) * min(1.0, 1.3 * r / w) * to[i].w * smoothstep(-r, 0.0, h);
	}
	vec3 sun = mix(vec3(1.0), mix(near_top, deep_down, smoothstep(3.0, 25.0, water_y - at.y)), (1.0 - open) * sunny);
	vec3 stays = mix(vec3(1.0), mix(vec3(1.0), vec3(0.20, 0.18, 0.26), 1.0 - light), edge);      // of the light from all sides
	ALBEDO = vec3(1.0); ROUGHNESS = 1.0; SPECULAR = 0.0; RADIANCE = vec4(0.0, 0.0, 0.0, 1.0); IRRADIANCE = vec4(stays, 1.0);      // (not EMISSION: the camera's exposure would darken it)
	 lost = stays * (1.0 - sun) * edge;
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT -= lost * SUN_ATT(at); }
