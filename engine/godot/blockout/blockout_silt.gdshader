// Blockout silt 0.3.0 (26 Dec 2026): one soft ball of stirred sand. INSTANCE_CUSTOM.x = how thick it is, 0..1,
// .y = its own number, so no two billow alike, .z = how much it hangs in shade (0 = in the sun). Drawn after the
// underwater view, which repaints the whole screen, so it carries the water's part itself: lit like the floor it came from
// (w_floor_nits), dimmed by the water on the way, plus the water's own glow (as look/bubble.gdshader does).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float full = 0.32;               // how much one fresh ball hides in its middle
uniform vec3 grain = vec3(1.0);          // the colour of the sand of this spot beside the mean floor (a level that paints its own sand says so)
uniform float soft = 0.35;               // m: how far before what lies in it the ball fades out (a fish's mouthful: 0.02)
uniform vec2 near_by = vec2(0.25, 1.2);  // m from the eye: gone, whole
uniform vec2 lit = vec2(0.80, 1.02);   // how bright its underside and its top are beside the floor
uniform float fine = 2.6;                // how small its billows are
uniform float rough = 0.0;               // 1: grains still fly in it: torn edges, small clumps, its thin parts darker than its thick ones (0 = a smooth mist)
varying flat vec3 k;
varying vec3 own;
void vertex() { k = INSTANCE_CUSTOM.xyz; own = VERTEX; }
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD; vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float len = length(at - eye); vec3 dir = (at - eye) / max(len, 1e-3);
	float through = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);   // the way through a ball is longest in its middle
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float behind = length(vp.xyz / vp.w) - len;                                  // soft where it meets the sand or an animal in it
	vec3 nits = grain * w_floor_nits() * (1.0 - 0.72 * k.z) * mix(lit.x, lit.y, clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0)) * exp(-w_c_eye() * len) + w_glow(dir, max(water_y - eye.y, 0.0), len);
	ALBEDO = nits * water_exposure;
	vec3 q = own * fine + k.y * 40.0; q += 0.8 * sin(q.yzx * 1.7 + 1.3);
	float n = 0.5 + 0.25 * (sin(q.x) * sin(q.y + 0.7) + sin(q.z * 1.3) * sin(q.x * 1.9 + 2.0)) + 0.12 * sin(q.y * 3.7 + q.z * 2.9);
	float billow = smoothstep(0.18, 0.78, n + 0.35 * (through - 0.5));
	float clump = 0.5;
	if (rough > 0.0) {      // two finer sizes of billow, each bent by the one before: clumps of 10 and 4 cm in a ball of 30
		vec3 a = q * 2.3 + 1.7 * sin(q.zxy * 1.9 + k.y * 9.0); vec3 b = a * 2.6 + 1.9 * sin(a.yzx * 1.3);
		clump = 0.5 + 0.30 * sin(a.x) * sin(a.y + a.z * 0.6) + 0.26 * sin(b.x + b.z) * sin(b.y);
		billow *= mix(1.0, smoothstep(0.15, 0.75, clump + 0.25 * through), rough); ALBEDO *= mix(1.0, mix(0.62, 1.12, clump), rough);
	}
	ALPHA = full * k.x * pow(through, 1.6) * billow * clamp(behind / soft, 0.0, 1.0) * smoothstep(near_by.x, near_by.y, len);
}
