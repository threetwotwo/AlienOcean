// Sea seen from below 0.4.2 (0.4.2: the mirror over open water sees the open water's light; water surface thread; 0.2.0 engine thread's stand-in): the ported lagoon underside,
// lagoonwater v98 WINDOW_HLSL with its saved settings (UnderPhys 1, SunPhys 1, SkyFree 1, Fringe 0, SunTrue 0,
// Mirror 1, FloorNet 8 = the net as its mean in the mirror), on the FFT sea (look/sea_waves.gdshaderinc).
//  Snell's window: the share of the pixel's wave facets inside the critical angle (their slope spread + the pixel),
//    Fresnel through their mean, the sky along the refracted ray x n^2 (radiance entering the water).
//  The sun through the facets: its disc in water widened by the facets' spread (energy kept).
//  Outside the window (total internal reflection) the mirror: the water's own glow along the reflected ray + the
//    floor where that ray lands (lit by sun and sky through the water, then the path back): ported PHYS_CODE / v67.
// Opaque (cull_front: the mesh's back faces are what the eye sees from below), so look/underwater_view.gdshader adds
// the eye's own water path to the surface as to everything else. Values in nits x exposure.
// The mirror's floor comes from adapters/godot/sea_floor_map.gd (colour and top height under the eye, from above).
// 0.3.1 (27 Nov, storm stress test): past the critical angle the refracted ray is held at the grazing ray instead of
// snapping to straight up (v98 did the same snap; on calm water it never showed, on storm waves it drew hard blobs).
// 0.4.0 (28 Nov, Gary's playtest 3: "from underwater, body turns invisible when breached"): the underside drew only the
// sky in Snell's window, so whatever stood above the water (her body breaching, a post, a rock) vanished behind it.
// It now reads the scene behind it: inside the window the refracted ray meets what stands above the water there
// (bent, x n^2 like the sky, its sun hidden behind it); outside the window (the mirror) such a thing shows faintly
// (sea_under_ghost, an art lever: 0 = physical, the mirror only). Reading the screen puts the underside in the
// transparent pass after the underwater view's quad, so it adds the eye's own water path itself (as the quad does
// for a ray that ends on geometry; keep the two in step) and writes depth for what draws after it.
shader_type spatial;
render_mode unshaded, cull_front, world_vertex_coords, fog_disabled, shadows_disabled, depth_draw_always;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
global uniform vec3 water_sun_air;      // toward the key body in air (Godot y-up)
global uniform float water_sun_lux;     // its beam, lux on a surface facing it
#include "res://look/sea_foam_shade.gdshaderinc"   // the whitecaps' look (after the lines above: it uses them)
#include "res://look/god_rays.gdshaderinc"
#include "res://look/sea_march.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform float sea_eye_wave;      // the wave over the still level at the eye (WorldRoot.set_eye_wave; underwater_view's eye_wave)
global uniform vec4 sea_god;            // god rays on (1/0), frame mod 8, frames averaged 1/0 (WorldRoot, as underwater_view's god_k / god_frame)
uniform float sea_under_ghost = 0.0;    // art lever: what stands above the water shows this much through the mirror (0 = physical, the default)
uniform float max_path = 400.0;
uniform float nq = 32.0;                // quads per ring (the mesh's)
uniform float fine3 = 1.0;              // v89: the finest cascade, underside only
uniform float sun_size = 1.0;           // x the real sun's disc (0.533 deg)
uniform float mirror_k = 1.0;
#include "res://look/sea_floor_map.gdshaderinc"
// the planar mirror (adapters/godot/sea_mirror.gd, lever AO_MIRROR_PLANAR): radiance and water path seen from the eye mirrored in the level
global uniform sampler2D water_mirror_tex : filter_linear;
global uniform sampler2D water_mirror_path : filter_linear;
global uniform mat4 water_mirror_vp;
global uniform float water_mirror_fe;   // AO_MIRROR_FLOOR_E=1 (look thread 21 Dec): the energy-correct object term (r6) on the base floor-map mirror, no planar capture
global uniform float water_mirror_r2;   // AO_MIRROR_PLANAR=2 (1) / =3 (2: + rough-mirror spread): r2 reading (soft coverage, edge fade, true radiance)
vec2 mirror_uv(vec3 g) { vec4 c = water_mirror_vp * vec4(g, 1.0); vec2 n = c.xy / max(c.w, 1e-5); return vec2(n.x * 0.5 + 0.5, 0.5 - n.y * 0.5); }
#include "res://look/hot_probe.gdshaderinc"
varying vec2 still;
varying vec3 wi;                        // island world point

void vertex() {
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec2 lp = vec2(VERTEX.x, -VERTEX.z);
	vec2 st;
	wi = sea_vertex_world(lp, cam, water_y, nq, st);
	still = st;
	VERTEX = sea_gdt(wi);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if ((sea_prof & 1) != 0) { ALBEDO = vec3(0.02, 0.08, 0.12) * water_exposure; } else {   // profiling: flat (the whole shading below is the else branch)
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec3 sj0, sj1; vec2 sjl;
	vec3 S = sea_slope_j(wi.xy, still, wi, cam, fine3, sj0, sj1, sjl);   // + cascades 0-1's squeeze for the foam (sea speed thread)
	vec3 I = normalize(wi - cam);                          // eye -> surface, upward (island)
	if (water_style > 0.5 && water_style < 1.5) S.xy *= mix(1.0, 0.35, smoothstep(12.0, 50.0, length(wi - cam)));   // style A: far ripples calm (no pixel-size detail at grazing)
	vec3 Ls = sea_isl(normalize(water_sun_air));
	vec3 Nm = normalize(vec3(S.x, S.y, -1.0));            // the mean wave normal, down at the diver
	float cim = clamp(dot(I, -Nm), 0.0, 1.0);
	float fm = fwidth(1.0 - 1.7689 * (1.0 - cim * cim)) + 1e-5;
	vec3 acc = vec3(0.0);
	// v24: the sun's size in water
	float cz_s = max(Ls.z, 0.05);
	float sz_s = sqrt(clamp(1.0 - cz_s * cz_s, 0.0, 1.0)) / 1.33;
	float Rw_s = 0.0046514 * sun_size * 1.33 * sqrt(clamp(1.0 - sz_s * sz_s, 0.0, 1.0)) / cz_s;
	// v71: one evaluation at the mean normal for the facets (0.496 a^2 of slope spread per axis); m = distance to the
	// critical angle (m > 0 inside the window)
	float lenN = sqrt(S.x * S.x + S.y * S.y + 1.0);
	float m0 = 1.0 - 1.7689 * (1.0 - cim * cim);
	vec2 gm = 3.5378 * cim * (-I.xy - cim * S.xy / lenN) / lenN;
	float sg = sqrt(0.496 * max(S.z, 0.0) * dot(gm, gm) + 0.0833 * fm * fm) + 1e-6;
	if (water_style > 0.5 && water_style < 1.5) sg = sg * 2.5 + 0.02;   // style A: a soft Snell's window edge, no hard bright blobs at its rim
	float cov = 1.0 / (1.0 + exp(-clamp(1.702 * m0 / sg, -30.0, 30.0)));
	float mp = clamp(0.5 * (m0 + sqrt(m0 * m0 + 0.6366 * sg * sg)) / max(cov, 1e-4), 0.0, 1.0);
	float cie = sqrt(clamp(1.0 - (1.0 - mp) / 1.7689, 0.0, 1.0));
	float ctp = sqrt(mp);
	float rs = (1.33 * cie - ctp) / (1.33 * cie + ctp + 1e-6);
	float rp = (1.33 * ctp - cie) / (1.33 * ctp + cie + 1e-6);
	float tr = clamp(1.0 - 0.5 * (rs * rs + rp * rp), 0.0, 1.0) * cov;
	// the refracted ray; past the critical angle at the mean normal it stays at the grazing ray (refract with k held at
	// 0) instead of jumping to straight up: on storm waves the jump drew hard posterised blobs at the window's edge
	// (critique 27 Nov). Inside the window this is refract() exactly; the window's own edge is still cov's.
	float cni = dot(Nm, I);
	vec3 Tn = normalize(1.33 * I - (1.33 * cni + sqrt(max(1.0 - 1.7689 * (1.0 - cni * cni), 0.0))) * Nm);
	float tok = 1.0;
	// 0.4.0: what stands above the water along the refracted ray: the ray marched up out of the water through the screen's
	// depth (look/sea_march.gdshaderinc, the same march the top side uses), inside Snell's window only (outside it Tn is
	// the held grazing ray). A miss is the sky, which is right there: an occluded miss too (what hides the ray is under the
	// water, the wrong medium). The screen copy predates the underwater view, so what it shows is unfogged; the eye's path
	// is added once, below
	float obj = 0.0;
	vec3 obj_c = vec3(0.0);
	if (cov > 0.02 && (sea_prof & 8) == 0) {
		vec2 ou; vec3 oocc;
		// 0.5.0: deterministic steps; hits only on what stands above the water (sea_march 0.3.0)
		float to = sea_march(wi, Tn, min(4.0 / max(Tn.z, 0.1), 30.0), 8, 0.5, PROJECTION_MATRIX * VIEW_MATRIX, INV_PROJECTION_MATRIX, depth_tex, cam, -1.0, 0.05, ou, oocc);
		if (to > 0.0) { obj = 1.0; obj_c = textureLod(screen_tex, ou, 0.0).rgb / max(water_exposure, 1e-6); }
	}
	// art lever (sea_under_ghost, 0 = physical): outside the window what stands just above the water shows faintly
	float ghost = 0.0;
	vec3 ghost_c = vec3(0.0);
	if (sea_under_ghost > 0.0) {
		float d0 = textureLod(depth_tex, SCREEN_UV, 0.0).r;
		if (d0 > 1e-7) {
			vec4 v0 = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d0, 1.0);
			float h0 = sea_isl((INV_VIEW_MATRIX * vec4(v0.xyz / v0.w, 1.0)).xyz).z - wi.z;
			ghost = sea_under_ghost * smoothstep(0.0, 0.08, h0) * (1.0 - smoothstep(2.0, 4.0, h0));
			ghost_c = textureLod(screen_tex, clamp(SCREEN_UV + S.xy * 0.03, vec2(0.0), vec2(1.0)), 0.0).rgb / max(water_exposure, 1e-6);
		}
	}
	tok = 1.0 - obj;
	// the sky along the refracted ray, x n^2 (v92 SkyFree 1: the sky's own brightness); 0.4.0: or what stands there
	acc += tr * mix(sky_dome_nits(sea_gdt(Tn)) * water_snell.x, obj_c, obj) * 1.776889;   // v8 lever: the window's sky x water_snell.x
	{   // v24: the sun through the facets, its disc widened by the facets' spread
		float ang_i = sqrt(max(2.0 * (1.0 - dot(Tn, Ls)), 0.0));
		float bl_i = max(max(sqrt(0.014 * max(S.z, 0.004)), 1.5 * fwidth(ang_i)), 2e-3);
		float sp_i = 0.33 / max(Tn.z, 0.15);
		float s2_i = 0.25 * Rw_s * Rw_s + bl_i * bl_i + 0.496 * max(S.z, 0.0) * sp_i * sp_i;
		float up = step(0.0, water_sun_air.y);
		// v8 lever (water_snell.y > 1): the disc also gets a soft halo 3x wider, so the sun reads as a bright disc, not a pin
		float halo = max(water_snell.y - 1.0, 0.0);
		acc += up * tok * tr * vec3(1.0, 0.97, 0.9) * (1.7689 * water_sun_lux / (6.2831853 * s2_i)) * (exp(-0.5 * ang_i * ang_i / s2_i) * min(water_snell.y, 1.0)
			+ halo * 0.111 * exp(-0.5 * ang_i * ang_i / (9.0 * s2_i)));
	}
	// the whitecaps from below (tank v374): foam lets dull daylight through in place of the window's sky and sun
	SeaFoam fo = sea_foam_read_j(still, wi, cam, nq, TIME, sj0, sj1, sjl);
	acc = sea_foam_under_window(fo, acc);
	// the mirror (v67 UnderPhys): the water's glow along the reflected ray + the floor where it lands. v73 (S-B): where the
	// ray really lands, marched over the floor map (6 steps, then the crossing interpolated), within 30 m and where the
	// mirror counts (R > 0.06); its colour from the map. Outside the map: the still floor (v67's site depth).
	// (look thread 12 Dec, coherence round 1 "black dashes on the underside"): on a steep facet the mirrored ray points back UP
	// into the surface; w_glow ends a rising ray at the surface (length 0 from depth 0) and the floor term was gone, so those
	// facets drew black flecks. Such a ray meets the surface again and goes on near grazing (a second reflection): it sees the
	// water's level glow and the far floor, so the mirror is read along the ray held just below level
	vec3 Rr = reflect(I, (water_style > 0.5 && water_style < 1.5) ? normalize(vec3(S.xy * 0.45, -1.0)) : Nm);   // style A: the mirror read through a calmer normal (soft painted patches, no rings)
	Rr = normalize(vec3(Rr.xy, min(Rr.z, -0.05)));
	float H = max(sea_bathy_depth(vec2(wi.x, -wi.y)) + wi.z - water_y, 0.05);   // the floor beyond under this point
	float down = max(-Rr.z, 0.02);
	float uL = min(H / down, 400.0);
	float uL0 = uL;                                       // r5: the open mirror's path (no object in it)
	vec3 f_lit = sea_bathy_sand(H);                       // the still sand's radiance (v67; FloorNet 8: the net as its mean)
	vec3 f_lit0 = f_lit;
	float R = 1.0 - tr;
	float f_on = 0.0;                                     // 0.4.2: the share of the mirror that met the floor map's floor
	float pl_k = 0.0;                                     // r2: the share of the mirror that is the planar picture (true radiance: no style A dials)
	if (water_mirror_on > 0.5 && R > 0.06) {
		// PLANAR MIRROR (look thread 14 Dec; the floor map's march gave the rock's mirror a yes/no silhouette on a ~19 cm grid and the
		// top's colour on its flanks: the "shelf" / "second rock" of six blind rounds). This surface point, flattened to the level,
		// projects in the mirrored camera to where the reflected ray goes on; the ripple offset grows with the path (0 at the contact,
		// so a rock and its image meet at the waterline), and the picture is read over a disc that widens with the path
		vec3 pg = sea_gdt(vec3(wi.xy, water_y));
		vec2 uv0 = mirror_uv(pg);
		vec2 q0 = textureLod(water_mirror_path, uv0, 0.0).rg; float a0 = q0.g > 0.5 ? q0.r : 0.0;
		float p0 = a0 > 1e-3 ? -8.0 * log(a0) : 30.0;
		vec3 Rf = reflect(I, vec3(0.0, 0.0, -1.0));
		vec2 uvc = mirror_uv(pg + sea_gdt(Rr - Rf) * min(p0, 20.0));
		vec2 px = 1.0 / vec2(textureSize(water_mirror_tex, 0));
		float rad = 0.5 + 1.0 * clamp(p0 / 12.0, 0.0, 1.0);
		vec3 m_sum = vec3(0.0); float m_cov = 0.0, m_pa = 0.0;
		if (water_mirror_r2 > 0.5) {
			// r2 (look thread 20 Dec, critic a42: posterised two-tone blotches + stipple, ruler-straight wedge edges): the picture read over
			// 9 taps (centre + two rings) with Gaussian weights, the seen mask soft (the path pass is bilinear: its edge is a ramp, not a
			// step), and the capture's frustum edge faded instead of clamped (the clamp smeared the last texel into straight wedges)
			float wsum = 0.0;
			float rad2 = water_mirror_r2 > 4.5 ? max(rad, 1.25) : rad, rot = 0.0;   // r6: at least ~1 capture texel of spread (no texel edges)
			if (water_mirror_r2 > 1.5 && water_mirror_r2 < 2.5) {
				// r3 rough mirror (look thread 20 Dec, lead: r2 drew the mirrored sand as fine bright streaks): the waves too short to
				// carry a picture of their own (cascades 2-3 + the residual) spread the reflected ray by their slope, so at path p the
				// image is the average over a disc of radius 2 sigma_f p (sigma_f their slope rms, from the spectrum's moments). The long
				// waves keep the instantaneous offset above. The disc in capture pixels from the mirror projection; taps turned per pixel
				// (r3b: no per-pixel turn, it drew a stipple TAA did not average; the capture at 1/8 res is the wide pre-filter instead)
				float sf2 = sea_mom_x.z + sea_mom_x.w + sea_mom_y.z + sea_mom_y.w + sea_mom_r.x + sea_mom_r.y;
				float bm = 2.0 * sqrt(max(sf2, 0.0)) * min(p0, 20.0);
				vec2 du = (mirror_uv(pg + sea_gdt(vec3(bm, 0.0, 0.0))) - uv0) / px;
				vec2 dv = (mirror_uv(pg + sea_gdt(vec3(0.0, bm, 0.0))) - uv0) / px;
				rad2 = clamp(0.25 * (length(du) + length(dv)), rad, 14.0);
			}
			if (water_mirror_r2 > 5.5) {
				// r7 (look thread 21 Dec, blind gmir6: "crisp, noisy, photographic"; the finest foreshortened ripple band near the
				// horizon, too much contrast): sea_slope() already reads the waves at the pixel's own footprint and hands back the slope
				// variance it could not draw (S.z: the waves shorter than the footprint, plus the residual). Those waves spread the
				// reflected ray by twice their slope, so at path p the mirrored image is the average over a disc of radius 2 sigma p.
				// The capture reading ignored it: every pixel read a sharp image whatever its footprint. Near the eye S.z is the residual
				// only (sharp); toward the horizon the footprint swallows the ripples (soft, lower contrast, no sub-pixel band).
				// sigma through the same calmer normal style A reads the mirror with (x 0.45)
				float sg = sqrt(max(S.z, 0.0)) * ((water_style > 0.5 && water_style < 1.5) ? 0.45 : 1.0);
				float bm = 2.0 * sg * min(p0, 20.0);
				vec2 du = (mirror_uv(pg + sea_gdt(vec3(bm, 0.0, 0.0))) - uv0) / px;
				vec2 dv = (mirror_uv(pg + sea_gdt(vec3(0.0, bm, 0.0))) - uv0) / px;
				rad2 = clamp(0.5 * (length(du) + length(dv)), rad2, 6.0);
			}
			for (int k = 0; k < 9; k++) {
				float rr = k == 0 ? 0.0 : (k < 5 ? 1.0 : 2.0) * rad2;
				float an = float(k) * 1.5708 + (k < 5 ? 0.785 : 0.0) + rot;
				vec2 uk = uvc + (k == 0 ? vec2(0.0) : vec2(cos(an), sin(an)) * rr) * px;
				float wk = exp(-0.5 * (rr / max(rad2, 1e-3)) * (rr / max(rad2, 1e-3)));
				vec2 e = min(uk, 1.0 - uk);
				float edge = smoothstep(0.0, 0.06, min(e.x, e.y));
				uk = clamp(uk, vec2(0.001), vec2(0.999));
				vec4 mt = textureLod(water_mirror_tex, uk, 0.0);
				vec2 pq = textureLod(water_mirror_path, uk, 0.0).rg;
				float ok = (water_mirror_r2 > 4.5 ? pq.g : smoothstep(0.15, 0.85, pq.g)) * edge;   // r6: the seen mask as the bilinear ramp itself (r5 at 1/8 res: hard-edged flat patches)
				m_sum += wk * mt.rgb * ok; m_cov += wk * ok; m_pa += wk * pq.r * ok; wsum += wk;
			}
			m_sum *= 5.0 / wsum; m_cov /= wsum; m_pa /= wsum;   // same normalisation as r1 below (m_sum / (5 m_cov) is the mean)
			m_cov = m_cov; m_pa = m_pa;
		} else {
		for (int k = 0; k < 5; k++) {
			vec2 o = k == 0 ? vec2(0.0) : vec2(cos(float(k) * 1.5708 + 0.785), sin(float(k) * 1.5708 + 0.785)) * rad;
			vec2 uk = clamp(uvc + o * px, vec2(0.001), vec2(0.999));
			vec4 mt = textureLod(water_mirror_tex, uk, 0.0);
			vec2 pq = textureLod(water_mirror_path, uk, 0.0).rg;   // r = exp(-path/8), g = 1 where the mirror sees the water-world
			float ok = step(0.5, pq.g); float pa = pq.r * ok;
			m_sum += mt.rgb * ok; m_cov += ok; m_pa += pa;
		}
		m_cov /= 5.0; m_pa /= 5.0;
		}
		float f_fd = water_style > 0.5 && water_style < 1.5 ? 1.0 - smoothstep(30.0, 70.0, length(wi - cam)) : 1.0;
		// as the floor map's mirror: the reflection fades out over an 18-30 m path and at the critical angle's edge. The capture's
		// path tops out at ~55 m (8-bit-safe exp), so a far floor kept at that path took a shorter, darker glow than the open
		// mirror (H / down) beside it: the dark band along the far edge of the underside
		float m_p = -8.0 * log(clamp(m_pa / max(m_cov, 1e-3), 1e-4, 1.0));
		f_fd *= clamp((30.0 - m_p) / 12.0, 0.0, 1.0) * clamp((R - 0.06) / 0.06, 0.0, 1.0);
		float cov = m_cov * f_fd;
		if (m_cov > 1e-3) {
			f_lit = mix(f_lit, m_sum / (5.0 * m_cov), cov);
			uL = mix(uL, m_p, cov);
		}
		f_on = cov;
		pl_k = (water_mirror_r2 > 0.5 && water_mirror_r2 < 2.5) ? cov : 0.0;   // =3 (AO_MIRROR_PLANAR=4): the r2 reading with style A's mirror dials kept
	} else if (water_floor_org.w > 0.5 && uL < 30.0 && R > 0.06) {
		float f_fd = clamp((30.0 - uL) / 12.0, 0.0, 1.0) * clamp((R - 0.06) / 0.06, 0.0, 1.0);
		if (water_style > 0.5 && water_style < 1.5) f_fd *= 1.0 - smoothstep(30.0, 70.0, length(wi - cam));   // style A: the reef's reflection fades into the bare mirror far off
		float f_tm = min((H + 1.0) / down, 30.0);
		float f_tp = 0.0;
		float f_gp = wi.z - floor_top(wi.xy);
		float f_th = f_tm;
		float f_hit = 0.0;
		for (int fi = 1; fi <= (water_mirror_fe > 1.5 ? 24 : 6); fi++) {
			float f_t = f_tm * (water_mirror_fe > 1.5 ? float(fi * fi) / 576.0 : float(fi) / 6.0);
			vec3 f_q = wi + Rr * f_t;
			float f_g = f_q.z - floor_top(f_q.xy);
			if (f_hit < 0.5 && f_g <= 0.0) { f_th = mix(f_tp, f_t, clamp(f_gp / max(f_gp - f_g, 1e-3), 0.0, 1.0)); f_hit = 1.0; }
			if (f_hit < 0.5) { f_tp = f_t; f_gp = f_g; }
		}
		vec3 f_h = wi + Rr * f_th;
		vec3 fl;
		if (water_mirror_fe > 1.5 && f_hit > 0.5) {
			// the map holds the light of what faces UP. A ray that meets a flank (the arch's wall) took the sunlit top's light, so
			// the surface over a wall mirrored a bright top. The paint is read just inside the edge and lit again for the face the ray
			// met: its normal from the map's own heights, the sun by n.l, the fill by its share of up and down light at its depth
			vec2 f_dir = normalize(Rr.xy + vec2(1e-5, 0.0));
			vec2 f_in = f_h.xy + f_dir * 0.4;
			float e = 0.3;
			vec2 f_gr = vec2(floor_top(f_h.xy + vec2(e, 0.0)) - floor_top(f_h.xy - vec2(e, 0.0)), floor_top(f_h.xy + vec2(0.0, e)) - floor_top(f_h.xy - vec2(0.0, e))) / (2.0 * e);
			vec3 f_n = sea_gdt(normalize(vec3(-f_gr, 1.0)));
			float z_h = max(water_y - f_h.z, 0.0), z_t = max(water_y - floor_top(f_in), 0.0);
			float f_w = water_style > 0.5 && water_style < 1.5 ? 0.25 : 0.0;   // the rock's own light law (style_light wrap_k), so a wall and its image are lit alike
			vec3 e_h = water_es0 * w_Td(z_h) * clamp((dot(f_n, water_sun_w) + f_w) / (1.0 + f_w), 0.0, 1.0) / max((water_sun_w.y + f_w) / (1.0 + f_w), 0.2) + PI * w_fill(z_h, 0.5 + 0.5 * f_n.y);
			vec3 e_t = water_es0 * w_Td(z_t) + PI * w_fill(z_t, 1.0);
			fl = floor_light(f_in);
			fl = fl.x >= 0.0 ? fl * min(e_h / max(e_t, vec3(1e-6)), vec3(1.0)) : floor_light(f_h.xy);
		} else fl = floor_light(f_h.xy);
		float f_edge = 1.0;
		if (water_style > 0.5 && water_style < 1.5) { vec2 fu = floor_uv(f_h.xy); f_edge = smoothstep(0.0, 0.15, min(min(fu.x, fu.y), min(1.0 - fu.x, 1.0 - fu.y))); }   // style A: no hard cutoff / rectangle where the floor map ends
		if (fl.x >= 0.0) f_lit = mix(f_lit, fl, f_fd * f_edge);
		uL = mix(uL, f_th, f_fd);
		f_on = f_hit * f_fd;
	}
	vec3 c = w_c_obj();
	vec3 rg = sea_gdt(normalize(Rr));
	vec3 glow = w_glow(rg, 0.0, uL);
	if (water_style > 0.5 && water_style < 1.5)   // style A: the mirrored floor's hue pulled 60% toward the water's (no mustard / olive sheet), its light and dark kept
		f_lit = mix(f_lit, dot(f_lit, vec3(0.2126, 0.7152, 0.0722)) * glow / max(dot(glow, vec3(0.2126, 0.7152, 0.0722)), 1e-6), 0.6 * (1.0 - pl_k) * (1.0 - min(water_mirror_fe, 1.0)));   // AO_MIRROR_FLOOR_E: the floor's own colour (true radiance)
	vec3 u_mir = glow + f_lit * exp(-c * uL) * (water_style > 0.5 && water_style < 1.5 ? mix(0.4, 1.0, pl_k) : 1.0);   // style A: a soft blue mirror, not a sand-coloured sheet
	if ((water_mirror_r2 > 3.5 || water_mirror_fe > 0.5) && water_style > 0.5 && water_style < 1.5) {   // r5 (=4) / r6 (=5); AO_MIRROR_FLOOR_E: r6 on the floor-map mirror
		// r5 (look thread 20 Dec, blind gmir4: the reflection read darker than the water column, "oil-slick noise"): style A's x0.4
		// multiplied the reflected object's own light while its glow was already cut to the short path in front of it, so an object
		// took away the water's light behind it and gave back 40 % of its own: a dark slab. Energy-correct form of the same softening:
		// the object's true reflection (glow to it + its light through the path) faded 40 % in over the open mirror (what the mirror
		// shows with no object), by the share that met an object. With no object in the mirror this is exactly today's open mirror
		vec3 rg0 = sea_gdt(normalize(Rr));
		vec3 f0 = mix(f_lit0, dot(f_lit0, vec3(0.2126, 0.7152, 0.0722)) * glow / max(dot(glow, vec3(0.2126, 0.7152, 0.0722)), 1e-6), 0.6 * (1.0 - min(water_mirror_fe, 1.0)));
		vec3 u_bare = w_glow(rg0, 0.0, uL0) + f0 * exp(-c * uL0) * mix(0.4, 1.0, min(water_mirror_fe, 1.0));   // AO_MIRROR_FLOOR_E (21 Dec): the far floor's total-reflection image at its true radiance (the rig's band at zero scatter)
		vec3 u_obj = glow + f_lit * exp(-c * uL);
		// r6 (blind gmir5: the 40 % fade erased the reef image where it read, gate an "empty fog wall"): the critics' target is the
		// reef mirrored at close to its own brightness = the physical mirror, the object's reflection at full weight
		u_mir = u_bare + f_on * ((water_mirror_r2 > 4.5 || water_mirror_fe > 0.5) ? 1.0 : 0.4) * (u_obj - u_bare);
	}
	// 0.4.2 (water thread, 5 Dec, the reef Wall shots: near-black streaked fans on the underside seen from the crest): a mirrored
	// ray that meets no floor (out over the fore-reef and the open sea, the floor beyond far below the lagoon's) sees the open
	// water's own light field, as the eye's own ray does there (look/underwater_view: w_deep_o past the lagoon floor). The
	// lagoon's glow plus the deep floor's sand at 400 m read black, and the facets flipping between reef and void streaked it
	float kdm = (1.0 - f_on) * clamp((H - (water_y - water_floor_y)) / 10.0, 0.0, 1.0);
	if (kdm > 0.0) u_mir = mix(u_mir, w_deep_o(rg, 0.0, 1e4, sea_bathy_ss(20.0, 120.0, H)), kdm);
	acc += (1.0 - tr) * mirror_k * mix(u_mir, ghost_c, ghost);
	acc = sea_foam_under_haze(fo, acc);                     // the bubble cloud under breaking water: a bright haze
	// 0.4.0: the eye's own water path to here (underwater_view's ray-on-geometry branch, which this pixel draws over)
	vec3 col = acc * water_exposure;
	vec3 eye = CAMERA_POSITION_WORLD - vec3(0.0, sea_eye_wave, 0.0);
	if (eye.y < water_y) {
		vec3 pw = sea_gdt(wi);
		float L = min(length(pw - CAMERA_POSITION_WORLD), max_path);
		vec3 d = normalize(pw - CAMERA_POSITION_WORLD);
		float z0 = water_y - eye.y;
		float ocean = sea_bathy_ss(20.0, 120.0, sea_bathy_depth(eye.xz));
		// (water thread, 5 Dec, the reef Wall shots: looking down the wall from its crest the deep read near black) the water a ray
		// looks into is the water where it goes, not only where the eye is: from the crest out over the drop-off it is the ocean's
		// (look thread 12 Dec, coherence 'two waters': probed at the ray's end, min(L, 300 m), a level ray out through the reef pass
		// took the ocean's water while the sand beside it fogged with the lagoon's: a bright band, hard-edged. The water that lights a
		// ray is the water its glow forms in, within w_glow_reach of the eye, as the floor probe below)
		ocean = max(ocean, sea_bathy_ss(20.0, 120.0, sea_bathy_depth(eye.xz + d.xz * min(L, w_glow_reach()))));
		float fd = w_floor_dist(d, z0);
		// (look thread, Gary 6 Dec: a faint bright line at the keyframe's horizon) which water lights a level or upward ray is the
		// water its glow forms in: nearly all of it within w_glow_reach of the eye. The probe went to the ray's far end (1e5 m),
		// out past the reef, so the underside's farthest strip took the open ocean's brighter blue while the water just under
		// the horizon took the lagoon's. Same rule in look/underwater_view, so the two sides of the horizon agree everywhere.
		vec2 probe = eye.xz + d.xz * min(fd > 0.0 ? min(fd, L) : L, w_glow_reach());   // a ray that lands near: where it lands
		bool has_floor = z0 < water_y - water_floor_y - 0.05;
		vec2 fuv = clamp((probe - water_floor_org.xy) / water_floor_org.z + 0.5, vec2(0.002), vec2(0.998));
		if (has_floor && water_floor_org.w > 0.5) has_floor = textureLod(water_floor_height, fuv, 0.0).a > 0.5;
		// (look thread, Mac bench 5 Dec: open ocean at 1.5 m read a flat pale field past a curved edge, the girl unfogged white): past
		// the floor map the lagoon's floor plane was assumed under every ray, also out over the open ocean, so rays met stand-in sand a
		// metre down. The world's own depth (sea_bathy, as sea_top) says where the floor really is: deeper than the lagoon's = no floor.
		if (has_floor && sea_bathy_depth(probe) > water_y - water_floor_y + 1.0) has_floor = false;
		float zend = z0 + max(-d.y, 0.0) * L;
		float kd = has_floor ? clamp((zend - (water_y - water_floor_y)) / 10.0, 0.0, 1.0) : 1.0;
		vec3 glow = w_glow(d, z0, L);
		if (kd > 0.0) glow = mix(glow, w_deep_o(d, z0, L, ocean), kd);
		vec3 god = sea_god.x > 0.5 ? god_rays(eye, d, L, FRAGCOORD.xy, sea_god.y) : vec3(0.0);
		god = max(god, -GOD_GAP_GLOW * glow);   // god_rays 0.4.0: a gap only dims the water's own light that is there
		// (look thread, Gary 5 Dec "the hard halo when looking up at 250 m"): the window's sharp image (the sun, the window's rim)
		// is the unscattered share of the light; through tens of metres of water many small forward scatterings smear it into
		// the glow round the sun (w_glow / w_deep_o carry that lobe), so the sharp image fades out over a 25-80 m path
		// instead of showing as hard rings. The lagoon's paths (under 30 m) are unchanged.
		float sharp = 1.0 - smoothstep(25.0, 80.0, L);
		float uw = w_unified_w(z0);
		vec3 colu = col;
		col = max(col * exp(-w_c_obj() * L) * sharp + (glow + god) * water_exposure, vec3(0.0));
		if (uw > 0.0) {
			float oce = sea_bathy_ss(20.0, 120.0, max(sea_bathy_depth(eye.xz), z0));
			vec3 wu = w_unified(d, z0, L, oce);
			vec3 gu = max(god, -GOD_GAP_GLOW * wu);
			col = mix(col, max(colu * w_unified_T(L) * sharp + (wu + gu) * water_exposure, vec3(0.0)), uw);
		}
		if (water_style > 0.5 && water_style < 1.5) col = w_nemo(col, L);   // style candidate nemo
	}
	ALBEDO = hot_probe_paint(col, vec3(1.0, 0.0, 0.0));   // stress-shot switch (look/hot_probe), off in play
	if (hot_probe <= 0.0) ALBEDO = min(ALBEDO, vec3(30000.0));
	}   // profiling: flat
}
