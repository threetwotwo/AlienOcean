// The motes from 2 m to the box's edge (0.2.0, 2 Jan 2027; 0.1.0 look thread, 13 Dec; adapters/godot/snow_far.gd): the same dust as look/marine_snow_quads.gdshader, each a soft dot. Each one's home is
// wrapped into a box round the eye (so the field never ends), carried and rolled by the same water, lit by the same light (look/mote_light.gdshaderinc), never under 1.2 dots wide, and behind what stands before it.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/still_lens.gdshaderinc"      // before the water overhead no smoothing over time evens out TAA's little moves
#include "res://look/caustics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/sun_speck.gdshaderinc"
#include "res://look/mote_light.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float box = 12.0;
uniform float share = 1.0;      // of them that are there
uniform float size_k = 1.0;
uniform vec3 drift = vec3(0.0);
uniform float churn = 1.0;
uniform float roll_s = 0.0;
uniform float sink_s = 0.0;
uniform vec3 streak = vec3(0.0);
uniform vec4 dry = vec4(0.0);

varying vec2 v_uv;
varying flat float v_long;
varying flat float v_far;
varying flat vec4 v_light;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz; POSITION = vec4(2.0, 2.0, 0.5, 1.0); v_uv = VERTEX.xy * 2.0; v_light = vec4(0.0); v_far = 0.0; v_long = 0.0;
	vec3 o = cam - drift, home = MODEL_MATRIX[3].xyz - vec3(0.0, INSTANCE_CUSTOM.w * sink_s, 0.0), at = o + mod(home - o, vec3(box)) - 0.5 * box;      // in the water's own frame
	float here = clamp((share * mote_veil(at, roll_s) - INSTANCE_CUSTOM.z) / 0.06, 0.0, 1.0); vec3 p = at + drift + mote_roll(at, roll_s, churn), tv = p - cam; float d = length(tv), zd = water_y - p.y;
	float seen = here * smoothstep(1.9, 2.6, d) * (1.0 - smoothstep(0.3 * box, 0.46 * box, d));
	if (cam.y < water_y && zd > 0.03 && seen > 0.0 && distance(p, dry.xyz) >= dry.w) {
		float pix = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), own = 0.0005 * INSTANCE_CUSTOM.x * size_k, w = sqrt(own * own + 0.45 * pix * pix);
		vec3 dir = tv / d, st = streak - dir * dot(streak, dir); float sl = length(st);
		vec3 up = sl > 1e-5 ? st / sl : normalize(cross(dir, abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), rt = cross(up, dir);
		float half_ = 2.2 * w; v_long = 0.5 * sl / half_; v_uv.y *= 1.0 + v_long; v_far = d;
		v_light = mote_lit(cam, p, zd, dir, d, pix, TIME); v_light.a *= seen * INSTANCE_CUSTOM.y * (own / w) / sqrt(1.0 + 0.5 * sl * sl / (w * w));
		POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(p + (rt * v_uv.x + up * v_uv.y) * half_, 1.0)).xyz);
	}
}

void fragment() {
	vec2 q = vec2(v_uv.x, max(abs(v_uv.y) - v_long, 0.0)); float r2 = dot(q, q);
	if (r2 > 1.0) discard;
	float d = texture(depth_tex, SCREEN_UV).r; vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); float scene = d <= 1e-7 ? 1e9 : length(vp.xyz / vp.w);
	if (scene < v_far) discard;
	float tip = min(abs(v_uv.y) / max(v_long, 1.0), 1.0);      // thin at both ends, where it is a line
	float a = v_light.a * (1.0 - 0.8 * tip * tip * smoothstep(0.5, 2.0, v_long)) * exp(-4.84 * r2) * clamp((scene - v_far) / 0.3, 0.0, 1.0); ALBEDO = v_light.rgb * a; ALPHA = MOTE_HIDES * a;
}
