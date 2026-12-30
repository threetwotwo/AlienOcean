// Marine snow, one small quad a mote (23 Dec 2026, 60 fps thread; adapters/godot/motes.gd). The same motes as look/marine_snow.gdshader, from the same
// hashes, with the same shapes and light (look/marine_snow_mote.gdshaderinc); that one asks at every pixel of the screen which of up to 17 cells holds
// one, this one asks each cell once, in the vertex shader, and only the pixels a mote covers do the rest.
// Each instance's place is its cell's offset from the eye's own cell (whole numbers); what the walk works out per pixel and is the same all over a mote
// (the water's glow behind it, its sunlight) is worked out once a mote here. The drift's share too: the walk asked for it at every pixel, so a big
// thread, there only just (the biggest are the ones at the share's edge), could be cut off in its middle; now it is there whole and comes and goes softly.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/still_lens.gdshaderinc"      // before the water overhead no smoothing over time evens out TAA's little moves
#include "res://look/caustics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/sun_speck.gdshaderinc"
#include "res://look/marine_snow_mote.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// as in look/marine_snow.gdshader; motes.gd hands on what is set there
uniform float density = 20.0;
uniform float size_mm = 6.0;
uniform float focus_m = 2.0;
uniform float snow_k = 1.0;
uniform float fwd_g = 0.8;
uniform vec3 drift = vec3(0.0);
uniform float reach_m = 2.5;
uniform float near_m = 0.05;       // m: none nearer to the lens; whole from twice as far. A clump at arm's length is a bright blot, and costs the most pixels (30 Dec 2026, kelp)
uniform vec4 dry = vec4(0.0);      // a place with air in it, a ship's cabin: its middle, m round it. No specks drift in there (28 Dec 2026: one hung before the driver's buttons as a blue dot)

varying flat vec4 v_h4;
varying flat vec4 v_h2;
varying flat vec4 v_at;      // from the eye (m), how far it shows (m)
varying flat vec3 v_what;    // its lobe's size, its kind, the blur's square
varying flat vec3 v_light;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz, o = cam - drift, cell = floor(o / MOTE_C) + MODEL_MATRIX[3].xyz;
	float t = TIME, occ = clamp(density * MOTE_C * MOTE_C * MOTE_C, 0.0, 1.0), smax = 0.5 * clamp(size_mm, 0.6, 20.0) * 0.001, large = MOTE_LARGE * min(1.0, 20.0 / density);      // more specks, not more clumps
	vec4 h4 = hash44(cell.xyzx);
	POSITION = vec4(2.0, 2.0, 0.5, 1.0);     // no mote here: outside the picture
	v_h4 = h4; v_h2 = vec4(0.0); v_at = vec4(0.0); v_what = vec3(0.0); v_light = vec3(0.0);
	if (cam.y < water_y && h4.w < 1.75 * occ) {
		// how thick the drift is on the way to it: first by where a middling mote of this cell would be, then by where it is
		Mote m = mote_at(cell, h4, max(occ, h4.w), smax, t, large);
		float occL = mote_share(o + normalize(m.sp - o), occ, t);
		m = mote_at(cell, h4, max(occL, h4.w), smax, t, large);
		occL = mote_share(o + normalize(m.sp - o), occ, t);
		vec3 rel = m.sp + mote_wander(m, t) - o; float d = length(rel); vec3 dir = rel / max(d, 1e-4), wp = cam + rel;
		float zd = water_y - wp.y;
		if (h4.w < occL && m.life > 0.0 && zd > 0.02 && d > near_m && distance(wp, dry.xyz) >= dry.w) {
			m = mote_at(cell, h4, occL, smax, t, large); rel = m.sp + mote_wander(m, t) - o; d = length(rel); dir = rel / d; wp = cam + rel; zd = water_y - wp.y;
			float pix = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), tq = max(length(m.sp - o), 0.05), px = 0.7 * pix * tq;
			float blur = 0.004 * abs(1.0 - tq / max(focus_m, 0.2)), sb2 = blur * blur + px * px, R = m.ext + 2.5 * sqrt(sb2);
			if (d < reach_m + R) {
				v_h2 = m.h2; v_at = vec4(rel, R); v_what = vec3(m.s, m.typ, sb2);
				vec3 lvl = normalize(vec3(dir.x, 0.0, dir.z) + vec3(1e-4, 0.0, 0.0)), watercol = w_glow(lvl, water_y - cam.y, 50.0);
				float caus = caustic_net(wp, zd, water_sun_w, px, t) * sun_speck(wp, zd, water_sun_w);
				v_light = place_speck(wp) * watercol * 2.1 * snow_k * 2.0 * m.life * clamp((occL - h4.w) / 0.006, 0.0, 1.0) * (near_m > 0.05 ? smoothstep(near_m, 2.0 * near_m, d) : 1.0) * caus * exp(-water_a * (zd + d) - w_c_eye() * d) * mote_tint(m.typ, m.h2.w) * water_exposure;
				if (d > 1.25 * R) {      // a square across the way to it that holds the whole ball, moved out along the same rays so that the lens's near plane never cuts it
					vec3 rt = normalize(cross(dir, abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), up = cross(rt, dir);
					vec3 c = rel + (rt * VERTEX.x + up * VERTEX.y) * 2.02 * R * d / sqrt(d * d - R * R);
					POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(cam + c * (5.0 / d), 1.0)).xyz);
				} else POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);     // the lens is all but in it
			}
		}
	}
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz), rel = v_at.xyz;
	float tmax = min(length(vp.xyz), reach_m), tc = dot(rel, dir);
	if (tc <= 0.05 || tc >= tmax || dot(rel, rel) - tc * tc >= v_at.w * v_at.w) discard;
	float fade = clamp((tc - 0.05) / 0.1, 0.0, 1.0) * clamp((tmax - tc) / 0.5, 0.0, 1.0);
	ALBEDO = v_light * mote_phase(fwd_g, dot(water_sun_w, dir)) * mote_shape(v_h4, v_h2, v_what.x, v_what.y, rel, dir, v_what.z, TIME) * fade;
	ALPHA = 1.0;
}
