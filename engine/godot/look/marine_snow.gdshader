// Marine snow 0.2.0 (look thread, 28 Nov 2026): PORTED from the Unreal lagoon's marine snow (ocean_v34.py MOTES_PP_HLSL,
// MoteVariety 2 = v19's lean walk; v16's shapes after the imaging surveys; v20/v21 settings: MoteDensity 20 /m3, MoteSize 6 mm,
// MoteFocus 2 m, ShaftForward 0.8; Gary 28 Nov "check thalassa and ue5 marine snow work"). Replaces 0.1.0's billboards.
// Each pixel walks its view ray through the first 2.5 m of water in 25 cm cells; a cell holds at most one mote (where, what and
// whether it is there come from hashes of the cell). Kinds and shares (motes over 0.6 mm): floc 32%, mucus thread 24%, diatom
// chain 8%, larvacean-house flake 12%, comet 10%, coil 8%, spined star 6%; smaller ones are specks, 15% of them dense brown
// pellets. Sizes: a power law 0.15 mm .. MoteSize / 2, plus 1 in 30 large aggregates of 2-6 mm. Each sinks at its kind's speed
// (pellets 1-2 mm/s, mucus barely, a few gas-holding mucus pieces rise), turns slowly, is swirled by small eddies, and the snow
// is thicker in some patches than others (veils that pass like clouds). Every piece is a soft blob whose width already includes
// the lens blur (focus MoteFocus) and the pixel, so it blurs off focus as a camera would. Hidden behind geometry (depth).
// Godot changes: y up, metres. The light is Unreal's: WaterColour x MoteBrightness x phase x 2 x coverage x the light net x
// exp(-a (depth + t) - c t); WaterColour (Unreal's haze colour) is this world's water glow seen level at the eye's depth
// (w_glow over 50 m). A physical version (albedo 0.5 x the beam and fill) was tried first: the snow vanished against the sand
// (40 pixels in the key frame view), as Unreal v15's did before Gary asked for snow you watch "like clouds" (v16).
// snow_k = MoteBrightness / 2.1 (1 = Unreal v20's 2.1, Gary's "Trim to 2.1").
// The cloud's drift (current + the swell's orbit at the eye's depth) comes from adapters/godot/motes.gd as `drift`, as the
// Unreal plugin pushed Drift. Drawn as a full-screen quad after the underwater view (render_priority 1), additive.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_speck.gdshaderinc"
#include "res://look/marine_snow_mote.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float density = 20.0;      // MoteDensity: motes per m3 (v21: a third of v16's 60, look contract rule 9)
uniform float size_mm = 6.0;       // MoteSize: the largest ordinary mote, mm (half of it is the largest lobe)
uniform float focus_m = 2.0;       // MoteFocus: the lens's focus distance, m
uniform float snow_k = 1.0;        // art lever: x Unreal's MoteBrightness 2.1
uniform float fwd_g = 0.8;         // ShaftForward: the forward lobe's HG g
uniform vec3 drift = vec3(0.0);    // m: the water's displacement since start (current + swell orbit), from Motes
uniform float reach_m = 2.5;       // the walk's length

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

void fragment() {
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 col = vec3(0.0);
	if (cam.y < water_y && density > 0.0) {
		float depth = texture(depth_tex, SCREEN_UV).r;
		vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		vp.xyz /= vp.w;
		float len = length(vp.xyz);
		vec3 dir = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz);
		float pix = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);   // radians per pixel
		float tmax = min(len, reach_m);
		vec3 o = cam - drift;                                   // the eye in the water's own frame
		const float C = 0.25;                                   // m per cell
		float occ = clamp(density * C * C * C, 0.0, 1.0);       // chance a cell holds a mote
		vec3 q = o / C;
		vec3 cell = floor(q);
		vec3 st = vec3(dir.x >= 0.0 ? 1.0 : -1.0, dir.y >= 0.0 ? 1.0 : -1.0, dir.z >= 0.0 ? 1.0 : -1.0);
		vec3 inv = 1.0 / max(abs(dir), vec3(1e-5));
		vec3 tn = (cell + 0.5 + 0.5 * st - q) * st * inv;
		float tcell = tmax / C;
		float t = TIME;
		float F = max(focus_m, 0.2);
		float smax = 0.5 * clamp(size_mm, 0.6, 20.0) * 0.001;
		float occL = mote_share(o + dir, occ, t);
		float phase = mote_phase(fwd_g, dot(water_sun_w, dir));
		vec3 lvl = normalize(vec3(dir.x, 0.0, dir.z) + vec3(1e-4, 0.0, 0.0));
		vec3 watercol = w_glow(lvl, water_y - cam.y, 50.0);       // Unreal's WaterColour: the water's own glow, seen level
		vec3 cwat = w_c_eye();
		vec3 acc = vec3(0.0);
		float tc0 = 0.0;
		for (int i = 0; i < 40; i++) {
			if (tc0 > tcell) break;
			vec4 h4 = hash44(cell.xyzx);
			if (h4.w < occL) {
				Mote m = mote_at(cell, h4, occL, smax, t, MOTE_LARGE);
				vec4 h2 = m.h2; vec3 sp = m.sp; float s = m.s, typ = m.typ, ext = m.ext, life = m.life;
				vec3 rel = sp - o;
				float tq = dot(rel, dir);
				float tqc = max(tq, 0.05);
				float blur = 0.004 * abs(1.0 - tqc / F), px = 0.7 * pix * tqc;
				float sb2 = blur * blur + px * px;
				float RBm = 0.0347 + ext + 2.5 * sqrt(sb2);
				if (life > 0.0 && dot(rel, rel) - tq * tq < RBm * RBm) {
					rel = sp + mote_wander(m, t) - o;
					float tc = dot(rel, dir);
					vec3 wp = cam + rel;                              // where it is in the world
					float zd = water_y - wp.y;                        // its depth
					float RT = ext + 2.5 * sqrt(sb2);
					if (tc > 0.05 && tc < tmax && zd > 0.02 && dot(rel, rel) - tc * tc < RT * RT) {
						float fade = clamp((tc - 0.05) / 0.1, 0.0, 1.0) * clamp((tmax - tc) / 0.5, 0.0, 1.0);
						float sum = mote_shape(h4, h2, s, typ, rel, dir, sb2, t);
						vec3 tint = mote_tint(typ, h2.w);
						// Unreal: twinkling as it crosses the light net; sunlight down to it, then on to the lens
						float caus = caustic_net(wp, zd, water_sun_w, px, t) * sun_speck(wp, zd, water_sun_w);   // and lit by the beam it drifts through (the sun map, 23 Dec)
						vec3 lit = exp(-water_a * (zd + tc) - cwat * tc);
						acc += 2.0 * sum * fade * life * caus * lit * tint;
					}
				}
			}
			if (tn.x < tn.y && tn.x < tn.z) { cell.x += st.x; tc0 = tn.x; tn.x += inv.x; }
			else if (tn.y < tn.z)           { cell.y += st.y; tc0 = tn.y; tn.y += inv.y; }
			else                            { cell.z += st.z; tc0 = tn.z; tn.z += inv.z; }
		}
		col = watercol * 2.1 * snow_k * phase * acc * water_exposure;
	}
	ALBEDO = col;
	ALPHA = 1.0;
}
