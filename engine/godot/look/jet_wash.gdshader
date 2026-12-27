// THE WASH OF A DUCTED JET (27 Dec 2026, 2.0.0): the water a fan throws behind it, seen by the air in it. One puff a quad (adapters/godot/jet_wash.gd writes it once, when it leaves the nozzle):
// it runs into still water and slows, swells, tears into wisps and is gone. Between the fine air, which is a pale haze, the larger bubbles are drawn one by one.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert, skip_vertex_transform;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float now = 0.0;       // s
uniform float life = 0.62;     // s
uniform float slows = 6.0;     // 1/s: how soon the water about it takes its speed
uniform float strong = 1.0;    // how much air is in it
varying vec2 v_at; varying float v_age; varying float v_seed; varying float v_on; varying float v_size; varying vec3 v_up;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	float t = now - INSTANCE_CUSTOM.x, k = clamp(t / life, 0.0, 1.0), seed = INSTANCE_CUSTOM.y;
	vec3 u = MODEL_MATRIX[0].xyz, run = MODEL_MATRIX[1].xyz; float gap = MODEL_MATRIX[2].x;
	vec3 stray = vec3(h1(vec2(seed, 1.3)), h1(vec2(seed, 2.7)), h1(vec2(seed, 4.1))) - 0.5;
	vec3 c = MODEL_MATRIX[3].xyz + (u + stray * length(u) * 0.34) * (1.0 - exp(-slows * t)) / slows + vec3(0.0, 0.10 * t, 0.0);
	float r = INSTANCE_CUSTOM.w * (1.1 + 5.6 * sqrt(k) * (0.75 + 0.5 * seed));                // m
	vec3 cv = (VIEW_MATRIX * vec4(c, 1.0)).xyz; vec2 along = (VIEW_MATRIX * vec4(run, 0.0)).xy; float l = length(along); along = l > 1e-4 ? along / l : vec2(0.0, 1.0);
	float long_ = r + gap * 1.15 * (l / max(length(run), 1e-4)) * (1.0 - smoothstep(0.05, 0.75, k));      // just out of the nozzle it is a streak, then a ball
	vec2 q = VERTEX.xy; VERTEX = cv + vec3(vec2(-along.y, along.x) * q.x * r + along * q.y * long_, 0.0) + normalize(-cv) * r * 0.3;
	if (t < 0.0 || t > life) VERTEX = vec3(0.0);
	v_at = q * vec2(1.0, long_ / r); v_age = k; v_seed = seed * 57.0; v_size = r; v_on = INSTANCE_CUSTOM.z * smoothstep(0.0, 0.03, k) * pow(1.0 - k, 1.3);
	v_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; NORMAL = v_up; vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; UV = q; PORT_VIEW(w);
}
// bubbles: one in most cells of a grid laid on the puff, bright at the rim and with the sky's point of light on it
float bubbles(vec2 p, float keep) {
	vec2 i = floor(p), f = p - i; vec2 o = vec2(h1(i), h1(i + 9.1)) * 0.5 + 0.25; float s = mix(0.09, 0.24, pow(h1(i + 3.7), 2.0)), d = length(f - o) / s;
	return step(1.0 - keep, h1(i + 5.3)) * (smoothstep(1.0, 0.72, d) * (0.30 + 0.60 * smoothstep(0.3, 0.8, d)) + 0.7 * smoothstep(0.38, 0.0, length((f - o) / s - vec2(-0.2, 0.35))));
}
void fragment() {
	float d = length(vec2(UV.x, UV.y)); float ball = 1.0 - smoothstep(0.0, 1.0, d);                 // thick in its middle, no edge at all
	vec2 p = v_at * 1.5 + v_seed; float a = n2(p * 1.3) * 0.34 + n2(p * 3.1 + 7.0) * 0.38 + n2(p * 7.3 + 3.0) * 0.28;
	float torn = smoothstep(mix(0.0, 0.36, v_age * v_age), 0.84, a + 0.38 * ball - 0.10);                  // whole at first, then only its thickest parts are left
	float haze = ball * torn * mix(0.26, 0.44, smoothstep(0.0, 0.2, v_age));
	float cell = 0.032 / v_size;                                                                     // cells of 32 mm: bubbles of 6 to 15 mm across, smaller ones are not seen from the player's camera
	float air = bubbles(v_at / cell + v_seed, 0.34) * smoothstep(0.95, 0.55, d) * smoothstep(0.02, 0.15, v_age);
	ALBEDO = mix(vec3(0.40, 0.60, 0.65), vec3(0.70, 0.82, 0.84), clamp(air, 0.0, 1.0)); ROUGHNESS = 1.0; NORMAL = normalize(v_up + vec3(UV, 0.4) * 0.7);      // lit from above, a little darker below
	ALPHA = clamp(v_on * strong * (haze + air * 0.62), 0.0, 0.6);
	if (ALPHA < 0.004) discard;
}
