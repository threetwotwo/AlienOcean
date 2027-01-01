// The motes within 2.5 m of the eye, one small quad each (23 Dec 2026, 60 fps thread; made anew 2 Jan 2027, thread "Make the water's motes 10/10"; adapters/godot/motes.gd).
// Each instance's place is its cell's offset from the eye's own cell (whole numbers); a cell of 25 cm holds at most one mote: where, what and whether come from hashes of the cell, in the water's own frame.
// What a mote is the same all over (its light) is worked out once, in the vertex shader. Most are a dot a few hundredths of a degree wide and are drawn as one; only what is large enough on the screen
// to have a shape is given one (floc, thread, chain, flake ...; look/marine_snow_mote.gdshaderinc). Farther out: look/snow_far.gdshader, the same light and the same water.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/still_lens.gdshaderinc"      // before the water overhead no smoothing over time evens out TAA's little moves
#include "res://look/caustics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/sun_speck.gdshaderinc"
#include "res://look/marine_snow_mote.gdshaderinc"
#include "res://look/mote_light.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float density = 20.0;      // to a cubic metre
uniform float size_mm = 6.0;       // the largest; most are nearer to small_mm
uniform float small_mm = 1.1;
uniform float focus_m = 1.8;       // the lens's focus: what is nearer or farther is a little softer
uniform vec3 drift = vec3(0.0);    // m: where the water has carried them since the start
uniform float reach_m = 2.5;
uniform float near_m = 0.3;        // m: none nearer to the lens, whole from twice as far. A clump at arm's length is a bright blot (kelp, 30 Dec 2026)
uniform float churn = 1.0;         // how far the water rolls them about
uniform float roll_s = 0.0;        // s: how long it has been rolling (motes.gd)
uniform float sink_s = 0.0;        // s: how long they have been sinking
uniform vec3 streak = vec3(0.0);   // m: how far the water went past the eye while the picture was taken: a speck she hurries past is a short line
uniform vec4 dry = vec4(0.0);      // a place with air in it, a ship's cabin: its middle, m round it. No specks drift in there (28 Dec 2026: one hung before the driver's buttons as a blue dot)

varying flat vec4 v_h4;
varying flat vec4 v_h2;
varying flat vec4 v_at;      // from the eye (m), how far it shows (m)
varying flat vec4 v_what;    // its lobe's size, its kind (-1 = a dot), the blur's square, how much a small one is held up against its blur
varying flat vec4 v_light;      // a: how much of it is there

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz, o = cam - drift, cell = floor(o / MOTE_C) + MODEL_MATRIX[3].xyz;
	float occ = clamp(density * MOTE_C * MOTE_C * MOTE_C, 0.0, 1.0);
	vec4 h4 = hash44(cell.xyzx);
	POSITION = vec4(2.0, 2.0, 0.5, 1.0);     // no mote here: outside the picture
	v_h4 = h4; v_h2 = vec4(0.0); v_at = vec4(0.0); v_what = vec4(0.0); v_light = vec4(0.0);
	float occL = min(occ * mote_veil((cell + 0.5) * MOTE_C, roll_s), 1.0);
	if (cam.y < water_y && h4.w < occL) {
		Mote m = mote_at(cell, h4, occL, 0.001 * small_mm, 0.0005 * max(size_mm, small_mm + 0.1), sink_s);
		vec3 rel = m.sp + mote_roll(m.sp, roll_s, churn) + 0.007 * sin(roll_s * (0.21 + 0.25 * h4.yzx) + 6.2832 * h4.zxy) - o; float d = length(rel); vec3 dir = rel / max(d, 1e-4), wp = cam + rel;
		float zd = water_y - wp.y;
		if (m.life > 0.0 && zd > 0.02 && d > near_m && d < reach_m && distance(wp, dry.xyz) >= dry.w) {
			float pix = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), px = 0.62 * pix;      // (a softness of .62 dots: a speck on two dots is as bright as on one, so it does not flicker as it drifts)
			float blur = 0.0022 * abs(1.0 - d / max(focus_m, 0.2)), sb2 = blur * blur + px * px, s2 = m.s * m.s;
			bool dot_ = m.ext < 2.2 * pix || m.typ > 6.5;
			float R = dot_ ? 2.3 * sqrt(s2 + sb2) : m.ext + 2.5 * sqrt(sb2);
			v_h2 = m.h2; v_at = vec4(rel, R); v_what = vec4(m.s, dot_ ? -1.0 : m.typ, sb2, min(sqrt((s2 + sb2) / s2), 5.0));
			float seen = smoothstep(near_m, 2.0 * near_m, d) * (1.0 - smoothstep(0.8, 1.0, d / reach_m)) * m.life * clamp((occL - h4.w) / (0.06 * occ), 0.0, 1.0);
			v_light = mote_lit(cam, wp, zd, dir, d, pix, TIME) * vec4(mote_tint(m.typ, m.h2.w), seen * (0.12 + 0.88 * m.h2.w * m.h2.w * m.h2.w));
			// a square across the way to it that holds the whole ball and the whole line it draws
			vec3 st = streak - dir * dot(streak, dir); float sl = length(st);
			vec3 up = sl > 1e-5 ? st / sl : normalize(cross(dir, abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), rt = cross(up, dir);
			vec3 c = rel + rt * VERTEX.x * 2.05 * R + up * VERTEX.y * (2.05 * R + sl);
			POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(cam + c, 1.0)).xyz);
		}
	}
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz), rel = v_at.xyz;
	float far = length(vp.xyz), tc = dot(rel, dir);
	if (tc >= far) discard;
	// the nearest point of the line it drew
	vec3 st = streak - dir * dot(streak, dir), off = rel - dir * tc; float l2 = dot(st, st), w2 = v_what.x * v_what.x + v_what.z;
	float along = l2 > 1e-10 ? clamp(-dot(off, st) / l2, -0.5, 0.5) : 0.0; rel += streak * along; off += st * along;
	float a = v_what.y < 0.0 ? v_what.x * v_what.x / w2 * exp(-dot(off, off) / w2) : mote_shape(v_h4, v_h2, v_what.x, v_what.y, rel, dir, v_what.z, TIME);
	a *= v_what.w * inversesqrt(1.0 + 0.5 * l2 / w2) * clamp((far - tc) / 0.15, 0.0, 1.0);      // (a line is fainter than the dot that drew it, by the root: art, or a hurried speck is gone)
	a *= 1.0 - 3.2 * along * along * l2 / (l2 + 4.0 * w2);      // thin at both ends
	a *= mix(0.15, 1.0, smoothstep(1.2, 3.0, far));      // before something close, her hair above all, a speck is a fault; before open water it is depth
	a = min(a, 1.4) * v_light.a; ALBEDO = v_light.rgb * a; ALPHA = MOTE_HIDES * min(a, 1.0);
}
