// Sea foam look 0.7.0 (0.7.0, 28 Dec: far foam read along the whole pixel, and all of it carried on one clock, sea_foam_run; 0.6.0, 28 Dec 2026: a storm's foam is lace in chains, look/sea_foam_lace; 0.4.0: the tank's fine lace and streaks back, the small waves' squeeze read at the pixel's mip; 0.3.0: old foam not thinned twice; 0.2.0, water artifacts thread: soft storm foam, Gary's pick) (water surface thread, 28 Nov 2026): how the whitecaps are drawn on the sea, ported from the
// Unreal open-water tank (openocean_tank v374, the assembled SEA_N_HLSL foam path and SEA_SHADE_HLSL's foam terms).
// The foam MAP is adapters/godot/fft_sea.gd's (look/sea_foam.glsl, the tank's FOAM_HLSL); this file only draws it.
//
// INCLUDE ORDER: after water_physics, sky_dome and sea_waves (it uses sea_disp / sea_deriv / sea_patch / sea_mom_*,
// sea_isl / sea_gdt, SEA_CHOP / SEA_MOD, water_a / water_b / water_kd, sky_dome_nits) and after the shader's own
// `global uniform vec3 water_sun_air; global uniform float water_sun_lux;`.
//
// What is ported (tank names in brackets; the numbers are the tank's):
//   sea_foam_read()  = SEA_N's foam path, in its order:
//     the map read at the still-water point (fm; r foam, b the break clock) and, beyond the map and over its outer
//       40 m, the fold of cascades 0-1 with a wider margin (now / nowf / dj, fitted in the tank to the map's cover);
//     the bubble cloud (plume: the map over a 2.2 m footprint) and the bright crest (v325-v331 fresh: the break
//       clock's flare, rise 0.4 s, fade 2.5 s, half from the same footprint; beyond the map the W/30 fold);
//     the small waves' squeeze thickening or thinning the foam (detail, from cascades 2-3 while they are drawn);
//     the v337 roller's white (the W/10 to W/30 fold, squared, on the rings finer than 4 m);
//     ragged edges and streaks along the wind (rag 1.7 / 0.75 m; streak 14 x 1.3 m and 29 x 3.4 m, bent by a 23 x 7 m
//       noise), old foam pulled into the streaks from 7 m/s up (sw) and dense white streaks in a storm (v31);
//     v350 foam opaque on top (old foam's cover x FOAM_AGED_OP 0.4, x the storm thinning);
//     the lace (v6): three octaves of round bubble holes on a twice-warped grid near the eye, and further out v334's
//       wind streaks (LACE_STREAKS); the thresholds are the tank's fitted polynomials LACE_T / LACE_TC with the
//       v339 soft widths (LACE_SOFT 0.04 / 0.08, at least a pixel).
//   sea_foam_bump()  = v24: the drawn foam as a 2 cm layer tilting the normal (slope capped at 0.35).
//   sea_foam_top_nits() = SEA_SHADE above: foam albedo 0.55 (old) to 0.92 (fresh), old foam tinted a fifth toward the
//     water's colour (v21), lit by the sun on the drawn normal and by the sky (the tank's lit base colour).
//   sea_foam_plume_nits() = the turquoise bubble cloud under and behind a whitecap, seen from above.
//   sea_foam_under_window() / sea_foam_under_haze() = SEA_SHADE below: daylight through the foam (old foam 0.3,
//     fresh 0.18 of the daylight, / pi) in place of the window, and the bubble cloud as a bright haze in front of the
//     surface (0.11 of the daylight half a metre down, the surface behind it dimmed by 0.6 plume).
//   FW_HLSL (v319: the map read through a 0.8 m warp and a 4-tap tent, so no edge follows the map's texels) is ON
//     (SF_WARP), and the bubble cloud and the crest's footprint are a 3 x 3 tent instead of the tank's four taps.
//     The tank ended with FW off (FOAM_VEILS False since v325) because its foam fluid (v336) carried the map with a
//     bilinear read that smoothed it; this map moves by whole texels and keeps its texel speckle, and without the
//     warp and the tent the 0.39 m lattice showed from 50 m up (shots foam_dbg/ch, 27 Nov).
//   BK_HLSL (v321 break-up pattern) is ported but OFF as the tank left it (FOAM_BREAKUP False since v325): SF_BREAKUP.
// Left out: the floats', swimmers', ripples' and breach's churn (v351, no such bodies here), the foam fluid's flow
//   map (v322 / v336), the plankton glow, v354's damping of the shortest ripples under foam (it needs cascade 3's
//   slope apart from sea_slope()'s sum), the crest's light-through bubbles term (the crest glow is not ported), the
//   cloud shadow (no cloud map here), the v340 second copy of cascade 2 in `detail` (one read: the term only thins or
//   thickens the foam a little near the eye).
// Stand-ins, because the sea has no global for them yet (say so to whoever owns fft_sea.gd):
//   the roller's height gate saturate(min(0.12 Hs, 0.6) / 0.1) is taken as 1 (true for Hs over 0.83 m);
//   the water's colour for the old foam's tint is b / (a + b) instead of the tank's Rrs.
global uniform sampler2D sea_foam : filter_linear, repeat_disable;
global uniform vec4 sea_foam_org;    // centre island x, y, size m, 1 = valid
global uniform vec2 sea_foam_run;    // how far the wind has carried the foam, island m (FftSea): whatever is drawn on it is worked out at (place - this)
#include "res://look/shader_numbers_sea.gdshaderinc"
global uniform vec4 sea_foam_k;      // FoamK: the Jacobian threshold (cascades 0-1), soft width, the deep-fold step, 1
global uniform vec4 sea_wind;        // wind dir island x, y, U10 m/s, storm ramp (not used: the tank's own ramp below)

const float SF_AMOUNT = 1.0;         // Water.y FoamAmount
const float SF_S1 = 0.35;            // Detail.y FoamBubbleSize m
const float SF_ST = 2.5;             // Detail.z FoamStretch downwind
const float SF_STORM = 1.0;          // Detail.w StormFoam
const float SF_SHARP = 3.0;          // Look.w Sharpness (the tank's cascade fade)
const float SF_AGED_OP = 0.4;        // FOAM_AGED_OP
const float SF_FRESH_TAU = 2.5, SF_FRESH_RISE = 0.4;
const float SF_ROLL_DE = 4.0;        // ROLL_DE m
const bool SF_WARP = true;           // FW_HLSL (FOAM_VEILS); the tank ended with it off, see the header
const bool SF_BREAKUP = false;       // BK_HLSL (FOAM_BREAKUP), off as the tank left it since v325 (on = 0.3.0's marbled sheets; Gary 28 Nov: they lost the fine detail)
const float SF_SOFT = 0.0;           // 0 = the tank's far lace and streaks (0.4.0, Gary 28 Nov: "the ue5 fine details were much better"); 1 = 0.2.0's soft patches
const float SF_BK_CAP = 0.720;
const float SF_LANES = 1.0;          // the wind lanes' share, 1 = the tank's (0.3.0 tried 0.25; the stripes' root was the pull, look/sea_foam.glsl 0.3.0)
const float SF_DETAIL = 1.0;         // the tank's small waves' squeeze on the foam (0.4.0: read at the footprint's mip, so no speckle)
const float SF_AGED_B = 0.75;        // 0.3.0: old foam's opacity against a fresh whitecap's (Koepke 1984: about half; 0.55 greyed the storm, 0.75 kept)
const float SF_STORM_SKY = 2.0;      // (sea_foam_top_nits; look/sea_spray takes the same)
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKES)
// how much of the daylight is the sun's own: 1 in the open, 0 under a closed sky. (There old foam does not step back so far, and foam is white, not cream: grey on grey it was dust)
float sf_clear() { float b_ = water_sun_lux * max(water_sun_air.y, 0.0); return smoothstep(0.08, 0.45, b_ / max(b_ + PI * water_sky_nits, 1e-3)); }
#endif
const float SF_AGE_TWICE = 1.0;      // the tank's v350 thinning of old foam (0.4.0 back to 1: at 0 the storm drew a sheet of white, the lace lost)

#if defined(WHITE_WATER) || defined(WHITE_HOLE)
const float SF_OLD = 0.56;      // old foam's white: foam that dies loses its cover, not its colour
const float SF_COMB = 2.0;      // how much longer its holes are down the wind than across
#else
const float SF_OLD = 0.36;
#endif
#ifdef WHITE_VEIL
const float FOAM_BLUE = 0.665;      // under a gale's blue haze sunlit foam has to be this warm to look white
#else
const float FOAM_BLUE = 0.735;      // (over a lagoon the same came out as cream)
#endif
struct SeaFoam {
	float foam;     // the drawn cover 0-1 (Misc.y)
	float fresh;    // the breaking crest (Misc.z)
	float aged;     // old foam (Misc2.y)
	float plume;    // the bubble cloud under it (Misc2.x)
	float storm;    // Misc2.w
	float thick;    // 0.5.0: how thick it lies here, 0-1 (a storm's foam has hills and thin places; .5 elsewhere)
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKES)
	float milk;     // air in the water under and round it, 0..1
	vec4 body;      // the puffs' skin here: slope along the event and across it, sky seen, how much body stands here (look/white_water)
#endif
	float young;    // SEA_SHADE's young = saturate(1.5 fresh + 0.5 (1 - saturate(3 aged)))
};

uint sf_hash(ivec2 c, uint seed) {       // the tank's lattice hash
	uvec2 hc = uvec2(c + 32768);
	uint h = (hc.x * 1597334677u) ^ (hc.y * 3812015801u) ^ (seed * 2654435761u);
	h = h * 747796405u + 2891336453u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return h;
}
float sf_vn(vec2 p, uint seed) {         // value noise 0-1
	vec2 fl = floor(p);
	ivec2 i = ivec2(fl);
	vec2 f = p - fl;
	vec2 s = f * f * (3.0 - 2.0 * f);
	float a = float(sf_hash(i, seed) & 0xFFFFu) / 65535.0;
	float b = float(sf_hash(i + ivec2(1, 0), seed) & 0xFFFFu) / 65535.0;
	float c = float(sf_hash(i + ivec2(0, 1), seed) & 0xFFFFu) / 65535.0;
	float d = float(sf_hash(i + ivec2(1, 1), seed) & 0xFFFFu) / 65535.0;
	return mix(mix(a, b, s.x), mix(c, d, s.x), s.y);
}
float sf_vs(vec2 p, uint seed) { return sf_vn(p, seed) * 2.0 - 1.0; }
float sf_flare(float b) {                // v327: the break clock's flare
	return clamp(1.5 * exp(-b / SF_FRESH_TAU) * (1.0 - exp(-b / SF_FRESH_RISE)) * clamp((5.8 - b) / 0.3, 0.0, 1.0), 0.0, 1.0);
}
float sf_hole(vec2 p, float rlo, float rhi) {   // v6: distance to the nearest hole centre / its radius (< 1 inside)
	vec2 fl = floor(p);
	ivec2 ip = ivec2(fl);
	vec2 f = p - fl;
	float m = 8.0;
	for (int k = 0; k < 9; k++) {
		ivec2 gc = ivec2(k % 3 - 1, k / 3 - 1);
		uint h = sf_hash(ip + gc, 0u);
		uint h2 = h * 747796405u + 2891336453u;
		h2 ^= h2 >> 16u;
		float rr = float(h2 & 0xFFFFu) / 65535.0;
		vec2 dl = vec2(gc) + 0.1 + 0.8 * vec2(float(h & 0xFFFFu), float(h >> 16u)) / 65535.0 - f;
		m = min(m, length(dl) / (rlo + (rhi - rlo) * rr * rr));
	}
	return min(m, 2.0);
}

#include "res://look/sea_foam_lace.gdshaderinc"
// Xl = the pixel's island still-water point, P = its island world point, cam = island camera, nq = the mesh's quads
// per ring
// jc0, jc1, jl: cascades 0-1's squeeze sums from sea_slope_j where it read them at mip 0 (jl = 1), the same reads this
// fold takes (sea speed thread, 28 Nov); jl = 0 reads them here
SeaFoam sea_foam_read_j(vec2 Xl, vec3 P, vec3 cam, float nq, vec3 jc0, vec3 jc1, vec2 jl) {
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKES)
	SeaFoam o = SeaFoam(0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, vec4(0.0, 0.0, 1.0, 0.0), 0.0);
#else
	SeaFoam o = SeaFoam(0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0);
#endif
	// the pixel's footprint on the sea (m), as sea_slope() and the tank take it
	vec3 vr = P - cam;
	float vl = max(length(vr), 1e-3);
	vec3 vu = vr / vl;
	float pa = max(max(length(dFdx(vu)), length(dFdy(vu))) * SEA_READ, 1e-7);
	float mu = max(abs(vu.z), 0.02);
	float fpa = vl * pa;
	vec2 along = vu.xy * (fpa / mu);
	float fp = max(max(fpa, 0.25 * fpa / mu), 1e-5);
	if (sea_foam_on < 0.5 || sea_on < 0.5 || sea_foam_k.x < -5.0 || (sea_prof & 16) != 0) return o;          // no whitecaps (the calm lagoon)
	float U = sea_wind.z;
	vec2 wd = normalize(sea_wind.xy + vec2(1e-6, 0.0));
	vec2 wp = vec2(-wd.y, wd.x);
	vec2 Xr = Xl - sea_foam_run;
	float storm = clamp(clamp(SF_STORM, 0.0, 2.0) * clamp((U - 15.5) / 10.9, 0.0, 1.0), 0.0, 1.0);
	o.storm = storm;
	// the map
	vec2 fu = (Xl - sea_foam_org.xy) / sea_foam_org.z + 0.5;
	float inb = sea_foam_org.w > 0.5 ? min(min(fu.x, fu.y), min(1.0 - fu.x, 1.0 - fu.y)) : 0.0;
	float edge = clamp(10.0 * inb, 0.0, 1.0);
	float fr_e = clamp(4.0 * inb, 0.0, 1.0);                    // v326: blends over the map's outer 100 m
	vec2 fw_u = fu;
	if (SF_WARP) {   // FW_HLSL v319: the map read through a warp (2.6 m and 1.1 m noise, up to 0.8 m) and a 4-tap tent
		vec2 fw_t = vec2(0.0);
		for (int q = 0; q < 4; q++) {
			float sc = q < 2 ? 2.6 : 1.1;
			float v = sf_vs(Xr / sc + vec2(3.7 + 13.1 * float(q), 11.9 - 7.3 * float(q)), uint(q + 11)) * (1.0 - smoothstep(0.4, 1.6, fp / sc));
			float w = q < 2 ? 0.55 : 0.25;
			if (q == 0 || q == 2) fw_t.x += w * v; else fw_t.y += w * v;
		}
		fw_u = fu + fw_t / sea_foam_org.z;
	}
	vec3 fm = textureLod(sea_foam, clamp(fw_u, 0.0, 1.0), 0.0).rgb;
	float fmr = fm.r, flr = sf_flare(fm.b);
	if (SF_WARP) {
		// 0.7.0: a pixel of a far, flat seen sea is metres long and a hand wide, and the map was read at one spot of it: every crest wore rows of dots that jumped from picture to picture. Four reads along the pixel's length
		float e = 0.0004883; vec2 lo = along / sea_foam_org.z; fmr = 0.0; flr = 0.0;
		for (int q = 0; q < 4; q++) { vec3 m = textureLod(sea_foam, clamp(fw_u + lo * (float(q) - 1.5) * 0.25 + vec2(q == 0 || q == 3 ? e : -e, q < 2 ? e : -e), 0.0, 1.0), 0.0).rgb; fmr += 0.25 * m.r; flr += 0.25 * sf_flare(m.b); }
	}
#ifdef WHITE_WATER
	float lies_ = fmr * (1.0 - 0.35 * ww_w);      // (the sea's own foam is drawn up the face with its water; it was nearly all taken away, and every breaker was a clean dark wall in a white sea)
	{ float c = 1.0 - exp(-4.5 * ww_tap(ww_p).z); fmr = max(fmr * (1.0 - 0.35 * ww_w), c * ww_w); flr = max(flr * (1.0 - ww_w), ww_w * smoothstep(0.35, 0.9, c)); }      // a recorded event's own air (look/white_water): one foam, drawn by one hand
#endif
	// the fold of cascades 0-1 at full detail (v361 mp_a0: four taps along the view), wanted beyond the map, for the
	// roller and for the small waves' modulation; and the squeeze of cascades 2-3 while the tank draws them
	float L2 = sea_patch.z;
	float lr2 = log2(fp / (2.0 * L2 / 256.0)) - log2(SF_SHARP / 1.7);
	// 0.3.0 switched the small waves' squeeze off (SF_DETAIL 0) for a pixel speckle; 0.4.0 found its root (the read's mip,
	// below) and turned it back on: it is much of the foam's fine grain
	float w2 = SF_DETAIL * (1.0 - smoothstep(4.0, 5.0, lr2));
	float J0 = 1.0, Jf = 1.0;
	if (edge < 1.0 || w2 > 0.0) {
		float jxx = 1.0, jyy = 1.0, jxy = 0.0;
		for (int c = 0; c < 2; c++) {
			float L = c == 0 ? sea_patch.x : sea_patch.y;
			// sea speed thread 28 Nov: only the taps that reach new texels of mip 0 (sea_taps; 4 wherever the view's stretch
			// spans 2 texels or more, as before)
			if ((c == 0 ? jl.x : jl.y) > 0.5) {
				vec3 jc = c == 0 ? jc0 : jc1;
				jxx += jc.x; jyy += jc.y; jxy += jc.z;
				continue;
			}
			float tr = sea_tap_r(length(along), 0.0, L);
			int nk = sea_taps(tr);
			float fk = 1.0 / float(nk);
			for (int k = 0; k < 4; k++) {
				if (k >= nk) break;
				vec3 uk = vec3((Xl + along * sea_tap_off(k, nk, tr)) / L, float(c));
				vec4 g = textureLod(sea_deriv, uk, 0.0);
				jxx += fk * g.z; jyy += fk * g.w; jxy += fk * textureLod(sea_disp, uk, 0.0).w;
			}
		}
		J0 = jxx * jyy - jxy * jxy;
#ifdef WHITE_WATER
		J0 = mix(J0, 1.0, ww_w);
#endif
		if (w2 > 0.0) {
			float v0 = SEA_CHOP * SEA_CHOP * (sea_mom_x.x + sea_mom_y.x + sea_mom_x.y + sea_mom_y.y);
			float md = clamp(1.0 + SEA_MOD * (1.0 - J0), 0.3, 2.5) * inversesqrt(1.0 + SEA_MOD * SEA_MOD * v0);
			float fxx = 1.0, fyy = 1.0, fxy = 0.0;
			for (int c = 2; c < 4; c++) {
				float L = c == 2 ? sea_patch.z : sea_patch.w;
				float lr = log2(fp / (2.0 * L / 256.0)) - log2(SF_SHARP / 1.7);
				float w = (1.0 - smoothstep(4.0, 5.0, lr)) * md;
				if (w > 0.0) {
					vec3 uk = vec3(Xl / L, float(c));
					// 0.4.0 (Gary 28 Nov: the dotted outlines): read at the pixel's own footprint mip, as sea_slope() does. The tank's
					// lr is 1.8 mips finer than the footprint, so the squeeze was sampled at a third of a pixel and aliased into
					// pixel dots at every foam edge (on main too). The fade by lr stays.
					float lod = max(log2(fp * 256.0 / L), 0.0) - mip_bias();
					vec4 g = textureLod(sea_deriv, uk, lod);
					fxx += w * g.z; fyy += w * g.w; fxy += w * textureLod(sea_disp, uk, lod).w;
				}
			}
			Jf = fxx * fyy - fxy * fxy;
		}
	}
	float now = clamp((sea_foam_k.x - J0) / sea_foam_k.y, 0.0, 1.0);
	float dj = min(0.06 + 0.004 * max(U - 6.0, 0.0), 0.2);
	float nowf = clamp(2.5 * clamp((sea_foam_k.x + dj - J0) / (sea_foam_k.y + dj), 0.0, 1.0), 0.0, 1.0);
	float fcov = mix(nowf, fmr, edge);
	vec2 xw = vec2(dot(Xr, wd), dot(Xr, wp));
	// the bubble cloud under breaking water: the map over about 2 m round the point; v331: the bright crest too
	float plume = 0.0, fr_cs = 0.0, lies = 0.0;      // (lies: how much foam lies within half a metre: 1 inside a patch, a half at its edge)
#ifdef WHITE_WATER
	plume = fmr; fr_cs = flr;
#else
	if (edge > 0.0) {
		// (the tank: four taps 1.1 m out. Here a 3 x 3 tent, 0.59 m (1.5 texels) apart, the same 2.2 m footprint: the
		// map here is not smoothed by the foam fluid's carry, and four taps of it drew the texel lattice)
		for (int pk = 0; pk < 9; pk++) {
			vec2 pi = vec2(float(pk % 3 - 1), float(pk / 3 - 1));
			float pw = (2.0 - abs(pi.x)) * (2.0 - abs(pi.y)) / 16.0;
			vec2 po = pi * 0.586;
			vec2 pu = fw_u + (po.x * wd + po.y * wp) / sea_foam_org.z;
			vec2 pfb = textureLod(sea_foam, clamp(pu, 0.0, 1.0), 0.0).rb;
			plume += pw * pfb.x;
			fr_cs += pw * sf_flare(pfb.y);
		}
	}
#endif
#ifdef WHITE_VEIL
	float cov = mix(nowf, plume, edge);      // (0.13.0: past the map's 200 m the squeeze of the waves says how much is white, as the tank fitted it to the map. The storm had lost that: beyond 200 m no wave broke)
#endif
	lies = max(plume, fr_cs);
	plume = clamp(mix(max(1.5 * now, 0.6 * nowf), max(plume, 0.6 * fmr), edge) * SF_AMOUNT, 0.0, 1.0);
	// v325-v331: bright and opaque only while the crest breaks
	float fr_a = clamp((sea_foam_k.x - 1.7 * sea_foam_k.z - J0) / sea_foam_k.y, 0.0, 1.0);
	float fr_c = 0.5 * flr + 0.5 * fr_cs;
	float fresh = mix(fr_a, fr_c, fr_e);
	float detail = clamp(0.5 + 2.5 * (1.0 - Jf), 0.0, 1.0);
	float foam = clamp(fcov * SF_AMOUNT * sea_foam_k.w * mix(1.0, 0.3 + 1.4 * detail, w2), 0.0, 1.0);
	{   // v337: the roller's thick whitewater, on the rings finer than ROLL_DE (the ring spacing under this pixel)
		float W0 = SEA_D0 * nq;
		float cheb = max(abs(Xl.x - cam.x), abs(Xl.y - cam.y));
		float l = max(0.0, ceil(log2(max(cheb, 1e-3) / W0) - 1e-3));
		float de = SEA_D0 * exp2(l) * (1.0 + clamp((cheb / (W0 * exp2(l)) - 0.70) / 0.25, 0.0, 1.0));
		float rfold = clamp((sea_foam_k.x - J0) / (sea_foam_k.y + 1.7 * sea_foam_k.z), 0.0, 1.0);
		float roll = rfold * rfold * clamp((SF_ROLL_DE - de) / 2.0, 0.0, 1.0);
		fresh = max(fresh, roll);
		foam = max(foam, roll);
	}
	float raw = foam;      // what the map and the crests carry, before it is drawn
#ifdef WHITE_WATER
	// 0.7.0: what a recorded event has just beaten white is a heap, not lace: white from edge to edge, its rim torn by lumps a hand to a foot wide. (Gary found the foam of the first rough film the best: it was this.) Where it is white the record alone says; the pattern only tears its rim (it made whole patches come and go each time it took its turn: they flickered). The pattern lies on the water that
	// carries it, not on the sheet: two of them take turns (ww_shift). The lace is the still sea's round it
	float aged = clamp(foam - fresh, 0.0, 1.0); o.thick = 0.5; float sea_own = mix(nowf, lies_, edge), blown = clamp((U - 6.0) / 12.0, 0.0, 1.0); foam = 0.0;
	if (max(sea_own, fresh * (1.0 - ww_w)) > 0.001) {
		float fr_ = fresh * (1.0 - ww_w), cm = clamp(1.10 * pow(sea_own, 1.15) * (1.0 - 0.30 * sea_own) + mix(0.3, 0.5, blown) * fr_, 0.0, 1.2) * mix(1.0, 0.50 + 0.85 * mix(sf_vn(xw / vec2(6.5, 1.3), 81u), sf_vn(xw / vec2(2.2, 0.5) + 4.0, 82u), 0.4), blown);
		cm *= mix(1.0, smoothstep(0.12, 0.60, cm), clamp(2.5 * fr_cs * (1.0 - ww_w), 0.0, 1.0));      // (word for word as the sea does below: at the rim the two have to be one)
		vec2 lc = ww_dies(xw, cm, SF_COMB); foam = lc.x; o.thick = lc.y;
	}
	float air_ = ww_tap(ww_p).z * ww_w; o.body = vec4(0.0, 0.0, 1.0, 0.0);
	if (air_ > 0.01) {
		// 0.8.0: the body (look/white_water ww_skin): two skins that ride on the water; where they hand over, the higher puff wins, so puffs rise and sink as white water boils, and no skin is ever half there
		float first; vec4 go = ww_shift(ww_p, first); vec4 sk[2]; float b0 = clamp(first + 1.5 * (ww_q.x - ww_q.y) * first * (1.0 - first), 0.0, 1.0); vec2 b_ = vec2(b0, 1.0 - b0);
		for (int k = 0; k < 2; k++) {
			vec2 x = ww_wind(Xl + ww_turn(k == 0 ? go.xy : go.zw), ww_at.zw) / (ww_run.y * WW_SKIN_M); sk[k] = vec4(0.0);
			if (b_[k] < 0.02) continue;
			sk[k] = ww_puffs(x);
		}
		vec2 v_ = vec2(sk[0].x, sk[1].x) + 1.35 * b_; float m_ = max(v_.x, v_.y) - 0.34; vec2 w_ = max(v_ - m_, 0.0) * step(0.02, b_); w_ /= max(w_.x + w_.y, 1e-4); vec4 s_ = sk[0] * w_.x + sk[1] * w_.y;
		float h = 3.0 * air_ - 0.40 + 1.15 * (s_.x - 0.46), heap = smoothstep(0.0, 0.16, h);      // creases open first, puffs stay longest: so it dies as foam does
		// its rim is round: it falls to the water over the last hand's width, and under it and round it the water is full of air (pale, green)
		o.body = vec4(s_.zw, s_.y * mix(0.80, 1.0, smoothstep(0.0, 0.35, h)), heap); o.milk = smoothstep(-0.75, 0.05, h) * smoothstep(0.02, 0.12, air_);
		// what is left of it once the heap has sunk: the lace, on the same water
		vec2 xk = ww_wind(Xl + ww_turn(w_.x > w_.y ? go.xy : go.zw), wd), ld = ww_dies(xk, 0.92 * (1.0 - exp(-4.5 * air_)), SF_COMB); o.thick = mix(o.thick, ld.y, step(foam, ld.x)); foam = max(foam, ld.x);
		o.thick = mix(o.thick, clamp(0.62 + 0.30 * smoothstep(0.0, 0.9, h), 0.0, 1.0), heap); foam = max(foam, heap); fresh = max(fresh, heap * smoothstep(0.15, 0.40, air_)); aged = min(aged, foam - min(foam, fresh));
	}
#elif defined(WHITE_VEIL)
	// 0.9.0 (29 Dec; Gary on film 4: "Still not right still riddled with bugs. Maybe just look at sea of thieves for a fresh perspective."): foam as that game has it (Ang 2018, and its trailers picture by picture): a soft, see-through veil that hangs over the
	// crests, thick in its folds, thin between, green water shining through; no holes, no hard edge, none on the rest of the sea. How much: the map's foam over some 2 m, so it has no grain of its own, and only its young half. Its folds: look/white_water ww_folds
	float aged = clamp(foam - fresh, 0.0, 1.0); o.thick = 0.5; foam = 0.0;
	{
		// Two bodies of foam (look/sea_white.glsl works out both). The roller: white water that rides on the front of a breaking crest and runs with it, so its folds run with it too: two copies of them take turns, each carried on at the breaker's own speed for a
		// second and let go, every spot at its own moment. The veil: what the roller left behind, lying still in the water. How much of the water it still covers is what the map says (it fades as measured foam does), and its thin folds open first, so it dies by
		// opening, not by greying. The grain: near the eye both are made of bubbles
		vec4 rl = textureLod(sea_foam, clamp(fw_u, 0.0, 1.0), 0.0); vec3 jj = jc0 + jc1; float sq = -0.5 * (jj.x + jj.y) + sqrt(0.25 * (jj.x - jj.y) * (jj.x - jj.y) + jj.z * jj.z), near_ = 1.0 - smoothstep(0.02, 0.12, fp);
		float cap = mix(fr_a, smoothstep(0.10, 0.80, rl.g), edge), m = clamp(cov * (1.0 + 2.6 * max(sq, 0.0)) + 0.42 * smoothstep(0.24, 0.58, sq), 0.0, 1.0);      // (where the sea draws its surface together, on every sharp ridge, the foam that floats on it is drawn together too)
		if (max(m, cap) > 0.004) {
			// 0.11.0 (29 Dec; Gary: "I would be happy if the look can match sea of thieves", "Soft cloudy wisps. Can you use cloud work?"): foam lies on the water as thin cloud lies in the sky, by the same laws (look/white_water ww_wisps). The map says which share of
			// the water is under it; a wide read of the same tile gathers that share in some places and leaves others clear. A swimmer has it a yard from the eye: there small holes fray its thin rims
			vec4 v = ww_folds(xw), g = max(cap, smoothstep(0.22, 0.55, sq)) > 0.004 ? vec4(0.5) : ww_folds(xw * 4.3 + 2.7); float wide_ = clamp(0.5 + 1.5 * (textureLod(ww_veil, xw.yx / 71.0 + 0.4, max(textureQueryLod(ww_veil, xw.yx / 71.0).y, 4.5)).r - 0.5), 0.0, 1.0), by_ = 1.0 - smoothstep(0.012, 0.050, fp), fr_ = 0.0, old_ = edge * smoothstep(0.5, 4.5, rl.b) * (1.0 - cap) * mix(0.40, 1.0, sf_clear());      // (old_, 0.14.0: how long ago it broke here. A critic, unlabelled, beside Sea of Thieves: "one even cream white, no thickness, marbled paper")
			if (by_ > 0.0) fr_ = by_ * (0.7 * texture(ww_age, vec2(xw.x * 0.94 - xw.y * 0.34, xw.x * 0.34 + xw.y * 0.94) * vec2(0.62, 0.80)).r + 0.3 * texture(ww_age, xw * 2.3 + 0.37).r - 0.5);
			float m_ = clamp(m * (0.45 + 1.1 * wide_), 0.0, 1.0), full_ = v.x + 0.16 * (g.x - 0.5) * near_ + 0.10 * fr_, fold_ = smoothstep(1.0 - m_, 1.0 - 0.35 * m_, full_);
			float top_ = 0.0, tx_ = 0.0, hd_ = v.w, b_ = by_, own_ = 1.0; vec2 ts = vec2(0.0), xf = xw, sl_ = vec2(0.0);
			// 0.12.0: where the sea is squeezed together (on every sharp crest to a fifth) whatever is drawn on the water is squeezed with it: soft folds lay there side by side like combed hair. Real foam is stirred anew there. So on a crest the folds are laid out in the
			// world, not on the water, and run along with the crest
			float comb_ = smoothstep(0.22, 0.55, sq);
			if (max(cap, comb_) > 0.004) {
				// 0.15.0 (30 Dec; Gary, on the crest behind the ship: "this part looks ai coded and unnatural"): it lay there in rings, like marbled paper. Every spot had its own moment AND was carried along by it, so of two spots a metre apart one was carried metres
				// farther: the pattern was sheared until it folded over itself. Now it is carried in patches, each stiff as a board, that melt into one another: a patch has its own moment and its own piece of the tile, and all of them run at the one speed of a gale's breakers (read off the map spot by spot it was another a metre on, and the rings came back)
				vec2 pw = vec2(dot(P.xy, wd), dot(P.xy, wp)), fine_ = xw * 4.3 + 2.7, lq = pw / 6.5; float sure_ = 1.0 - comb_; lq += (lq.x + lq.y) * 0.36602540; vec2 l0 = floor(lq), lf = lq - l0, l1 = lf.x > lf.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
				vec2 gx_ = 1.7 / 16.0 * dFdx(pw), gy_ = 1.7 / 16.0 * dFdy(pw);      // (one patch ends where the next begins: how fine to read the tile is the same for both, or a dotted line runs between them)
				float run_ = clamp(0.27 * U, 5.0, 9.0), ws = 0.0, w2 = 1e-5, best = 0.0, hs = 0.0; vec3 share = lf.x > lf.y ? vec3(1.0 - lf.x, lf.x - lf.y, lf.y) : vec3(1.0 - lf.y, lf.y - lf.x, lf.x);
				for (int k = 0; k < 3; k++) {
					vec2 id = l0 + (k == 0 ? vec2(0.0) : k == 1 ? l1 : vec2(1.0)); vec3 h_ = fract(sin(vec3(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)), dot(id, vec2(419.2, 371.9)))) * 43758.5453);
					float ph = sea_clock / 1.2 + h_.x, n_ = floor(ph); ph -= n_;
					vec2 at_ = 1.7 * (pw - vec2(run_ * 1.2 * (ph - 0.5), 0.0)) + 16.0 * h_.yz + vec2(5.31, 3.17) * mod(n_, 32.0); vec4 q = textureGrad(ww_veil, at_ / 16.0, gx_, gy_); q = vec4(q.r, (q.ba - 0.5) * 2.0, q.g); float w = share[k] * share[k] * (1.0 - abs(2.0 * ph - 1.0)) + 1e-4;
					tx_ += w * (q.x - 0.5); ts += w * q.yz; hs += w * q.w; ws += w; w2 += w * w; if (w > best) { best = w; if (comb_ > 0.5) { fine_ = 2.5 * at_; xf = at_ / 1.7; } }
				}
				tx_ *= 0.76 / sqrt(w2); ts *= 0.86 / sqrt(w2); hd_ = mix(hd_, hs / ws, comb_); if (comb_ > 0.5) sure_ = clamp(2.0 * best / ws - 1.0, 0.0, 1.0);
				sure_ *= abs(2.0 * comb_ - 1.0); g = mix(vec4(0.5, 0.0, 0.0, 0.5), ww_folds(fine_), sure_); b_ *= sure_;      // 0.13.0: the finest grain too (it lay in ribs like a shell's across each breaking crest), hidden at the moment it goes over from one sheet to the other
				full_ = mix(full_, 0.5 + 1.15 * tx_ + 0.10 * fr_ * (1.0 - comb_), comb_); fold_ = smoothstep(1.0 - m_, 1.0 - 0.35 * m_, full_);
				tx_ = 0.47 + tx_ * 0.90 + 0.55 * (g.x - 0.5) * (1.0 - smoothstep(0.05, 0.20, fp)) + 0.10 * fr_ * (1.0 - comb_); top_ = 0.97 * smoothstep(0.94 - 1.14 * cap, 1.36 - 1.10 * cap, tx_);
			}
			if (b_ > 0.0) {      // 0.13.0: a yard from the eye foam is bubbles on bubbles: small heaps of them, dark creases in between, thin places full of small holes. (The cloud tile has nothing finer than a hand: foam was a blurred white sheet there)
				vec4 s_ = ww_puffs(xf / 1.3); float d_ = s_.x - 0.46; full_ += b_ * (mix(0.20, 0.30, old_) * d_ + mix(0.22, 0.60, old_) * fr_ / by_); tx_ += b_ * 0.12 * d_; own_ = mix(1.0, 0.28 + 0.72 * s_.y, b_); sl_ = 0.95 * b_ * s_.zw;
			}
			float veil = mix(0.95, 0.58, old_) * ww_wisps(full_, mix(hd_, g.w, 0.35 * near_ * (1.0 - comb_)), m_) * smoothstep(0.0, 0.05, m);
			float deep_ = own_ * mix(1.0, 0.45, old_) * mix(fold_, smoothstep(0.10, 0.95, tx_), top_); foam = max(veil, top_); o.thick = foam * mix(0.18, 1.0, deep_) * (0.75 + 0.25 * top_); o.milk = 0.75 * smoothstep(0.05, 0.9, max(m, cap));
			o.body = vec4(mix(v.yz, 1.6 * ts, max(top_, comb_)) + 0.8 * g.yz * near_ * (1.0 - 0.7 * comb_) + sl_, mix(0.34, 1.0, deep_), foam); fresh = max(fresh, top_);
		}
		fresh = min(fresh, foam); aged = min(aged, foam - fresh);
	}
#elif defined(WHITE_HOLE)
	// 0.8.0: a storm's old foam dies hole by hole (look/white_water ww_dies): the chips, sheets and nets below are the everyday sea's
	float aged = clamp(foam - fresh, 0.0, 1.0), blown = clamp((U - 6.0) / 12.0, 0.0, 1.0); o.thick = 0.5; foam = 0.0;
	if (raw > 0.001) {
		float cm = clamp(1.10 * pow(fcov, 1.15) * (1.0 - 0.30 * fcov) + mix(0.3, 0.5, blown) * fresh, 0.0, 1.2); cm *= mix(1.0, 0.50 + 0.85 * mix(sf_vn(xw / vec2(6.5, 1.3), 81u), sf_vn(xw / vec2(2.2, 0.5) + 4.0, 82u), 0.4), blown);      // (a gale combs it into streaks)
		cm *= mix(1.0, smoothstep(0.12, 0.60, cm), clamp(2.5 * fr_cs, 0.0, 1.0));      // (what has just broken has a ragged edge, no net round it: a net takes time)
		vec2 lc = ww_dies(xw, cm, SF_COMB); foam = lc.x; o.thick = lc.y;
		if (fresh > 0.02) {      // and the sea's own small crests, as they fall, are heaps of the same puffs, half the size
			vec4 s_ = ww_puffs(xw / (0.55 * WW_SKIN_M)); float h = 1.30 * fresh - 0.58 + 1.25 * (s_.x - 0.46), heap = smoothstep(0.0, 0.16, h);
			o.body = vec4(s_.zw, s_.y * mix(0.80, 1.0, smoothstep(0.0, 0.35, h)), heap); o.milk = smoothstep(-0.6, 0.05, h) * smoothstep(0.05, 0.3, fresh);
			o.thick = mix(o.thick, clamp(0.62 + 0.30 * smoothstep(0.0, 0.9, h), 0.0, 1.0), heap); foam = max(foam, heap); aged = min(aged, foam - min(foam, fresh));
		}
	}
#else
	// ragged edges and streaks along the wind
	float rag = 0.5, streak = 0.5;
	if (foam > 0.001) {
		vec2 xa = vec2(0.9925 * xw.x - 0.1219 * xw.y, 0.1219 * xw.x + 0.9925 * xw.y);
		vec2 xb = vec2(0.9816 * xw.x + 0.1908 * xw.y, -0.1908 * xw.x + 0.9816 * xw.y);
		float q0 = sf_vn(xw / vec2(1.7 * SF_ST, 1.7) + 5.3, 0u);
		float q1 = sf_vn(xw / vec2(0.75 * SF_ST, 0.75) + 9.1, 1u);
		float bend = (sf_vn(xw / vec2(23.0, 7.0) + 1.3, 2u) - 0.5) * 2.0;
		float q3 = sf_vn(xa / vec2(14.0, 1.3) + vec2(2.7, 2.7 + 1.3 * bend), 3u);
		float q4 = sf_vn(xb / vec2(29.0, 3.4) + vec2(4.1, 4.1 + 0.5 * bend), 4u);
		rag = 0.5 + (q0 - 0.5) * 0.8 * (1.0 - smoothstep(0.4, 1.6, fp / 1.7)) + (q1 - 0.5) * 0.5 * (1.0 - smoothstep(0.4, 1.6, fp / 0.75));
		streak = 0.5 + (q3 - 0.5) * 0.55 * (1.0 - smoothstep(0.4, 1.6, fp / 1.3)) + (q4 - 0.5) * 0.45 * (1.0 - smoothstep(0.4, 1.6, fp / 3.4));
	}
	float aged = clamp(foam - fresh, 0.0, 1.0);
	float sw = clamp((U - 7.0) / 9.0, 0.0, 1.0) * SF_LANES;
	float sk = smoothstep(mix(0.32, mix(0.42, 0.30, SF_SOFT), storm), mix(0.70, mix(0.58, 0.74, SF_SOFT), storm), streak);   // 0.2.0: soft lane edges in a storm
	foam = clamp(foam - aged + aged * mix(1.0, mix(0.35, 0.1, storm) + mix(1.5, 2.2, storm) * sk, sw), 0.0, 1.0);
	foam = clamp(foam * (0.45 + 1.1 * rag), 0.0, 1.0);
	if (SF_BREAKUP && foam > 0.001) {   // BK_HLSL v321: a 1.5-22 m pattern stretched along the wind, with open channels
		vec2 bq = vec2(xw.x / 2.5, xw.y);
		vec2 bw = vec2(sf_vs(bq / 30.0 + vec2(5.1, 2.3), 21u), sf_vs(bq / 30.0 + vec2(12.8, -0.8), 22u));
		float bfb = 0.0, bws = 0.0;
		float bv1 = 0.0, bv2 = 0.0, bv3 = 0.0;
		for (int bo = 2; bo < 6; bo++) {
			float bsc = bo == 2 ? 22.0 : (bo == 3 ? 9.0 : (bo == 4 ? 3.6 : 1.5));
			float bnv = sf_vs((bq + 10.5 * bw) / bsc + vec2(20.5 + 7.7 * float(bo), 8.4 - 3.1 * float(bo)), uint(bo + 21));
			float ba = 1.0 - smoothstep(0.4, 1.6, fp / (0.5 * bsc));
			float bwt = bo == 2 ? 0.2 : (bo == 3 ? 0.35 : (bo == 4 ? 0.3 : 0.15));
			bfb += bwt * ba * bnv;
			bws += bwt * ba;
			if (bo == 3) bv1 = bnv * ba;
			if (bo == 4) bv2 = bnv * ba;
			if (bo == 5) bv3 = bnv * ba;
		}
		float bP = clamp(0.5 + 1.2 * bfb / max(bws, 1e-4), 0.0, 1.0);
		float bch = smoothstep(0.82, 0.95, 1.0 - abs(0.7 * bv1 + 0.3 * bv2));
		bws *= smoothstep(10.0, 18.0, U);   // 0.3.0: the marbled sheets are a gale's; small whitecaps stay whole (at force 4 they broke into flat chips)
		float bfc = min(foam, SF_BK_CAP);
		float bbr = smoothstep(1.0 - bfc - 0.16, 1.0 - bfc + 0.16, bP) * (1.0 - 0.9 * bch);
		// 0.3.0 hybrid: the sheet's inside mottled, thick and thin (GodotOceanWaves' foam is never one flat white), from the
		// 3.6 m and 1.5 m octaves, each gone where it is under a pixel's size
		bbr *= clamp(0.78 + 0.5 * (0.6 * bv2 + 0.4 * bv3), 0.45, 1.0);
		foam = mix(foam, bbr, bws);
	}
	float op_y = clamp(1.5 * fresh + 0.5 * (1.0 - clamp(3.0 * aged, 0.0, 1.0)), 0.0, 1.0);   // v350: foam opaque on top
	// 0.3.0 (water artifacts thread, 28 Nov; Gary: the storm "not close to GodotOceanWaves"): old foam is no longer thinned
	// again here. The map's value already fades with the foam's age (exp(-t / tau), look/sea_foam.glsl), so the tank's
	// extra x0.4 for aged foam (v350) and its storm factor counted the ageing twice: a force-10 sea drew about a fifth of
	// the cover Monahan measured (SeaSpectrum.foam_life), and read as blue water with flecks. SF_AGE_TWICE 1 = the tank's.
	// What does stay: old foam (stage B) is a thinner sheet than a fresh whitecap and reflects about half as much
	// (Koepke 1984: 22 % effective for whitecaps as a whole, fresh foam about 55 %), so it is drawn at SF_AGED_B of a
	// fresh one's opacity (at force 4 old foam at full white read as flat chips pasted on the sea)
	foam *= mix(1.0, mix(SF_AGED_OP, 1.0, op_y) * mix(0.35 + 0.65 * op_y, 0.7 + 0.3 * op_y, storm), SF_AGE_TWICE) * mix(SF_AGED_B, 1.0, op_y);
	// the lace (v6): the holes between the bubbles near the eye, v334's wind streaks further out
	// 0.5.0: a storm's slopes are seen along the water: there the pixel is long, and holes smaller than it drew rows of dots. Its long side counts then
	float fpl = mix(fp, max(fp, 0.7 * fpa / mu), storm);
	float wl = 1.0 - smoothstep(0.04 * SF_S1, 0.2 * SF_S1, fpl);
	float wl2 = 1.0 - smoothstep(0.16 * SF_S1, 0.8 * SF_S1, fpl);
	float film = foam * storm;      // 0.5.0: the thin milk between the patches: foam wears out, it is not cut out
	if (foam > 0.001 && wl2 > 0.0) {
		vec2 q = vec2(xw.x / SF_ST, xw.y) / SF_S1;
		float vn0 = sf_vs(q * 0.6 + 3.1, 0u);
		float vn1 = sf_vs(q * 0.6 + 7.7, 0u);
		float vn2 = sf_vs(q * 2.3 + 1.7, 0u);
		float vn3 = sf_vs(q * 0.21 + 5.5, 0u);
		float vn4 = sf_vs(q * 0.21 + 9.9, 0u);
		float lfill = 0.5 + 0.4 * vn0 + 0.1 * vn2;
		vec2 qw = q + 0.5 * vec2(vn0, vn1) + 1.2 * vec2(vn3, vn4);
		float torn = storm > 0.0 ? 1.0 + storm * (0.34 * sf_vs(xw / vec2(2.40, 0.28) + vec2(1.5 * vn3, 0.9 * vn4), 41u) * (1.0 - smoothstep(0.4, 1.6, fp / 0.30)) + 0.30 * sf_vs(xw / vec2(0.85, 0.11) + 1.1 * vn4, 42u) * (1.0 - smoothstep(0.4, 1.6, fp / 0.13)) + 0.20 * sf_vs(xw / vec2(0.28, 0.05), 43u) * (1.0 - smoothstep(0.4, 1.6, fp / 0.06))) : 1.0;      // (near and far alike: close by, a storm's foam was smooth white with round holes cut in it)
		float lace = 2.0;
		if (wl > 0.0) {
			float g = (0.8 + 0.4 * lfill) * (1.0 + 0.3 * vn2);      // and a ragged edge on every hole
			float h0 = sf_hole(qw * 0.7 + 3.3, 0.2, 0.8);
			float h1 = sf_hole(qw * 1.9 + 11.1, 0.2, 0.7);
			float h2 = sf_hole(qw * 4.4 + 23.7, 0.25, 0.6);
			lace = min(min(h0, 0.35 + 0.75 * h1), 0.6 + 0.5 * h2) * g * torn;
		}
		float lacec = 1.0;
		if (wl < 1.0) {   // LACE_STREAKS v334: lanes about 5 m apart with 1.8 m lanes inside, 12 m long to 40 m in a storm
			float lc_al = mix(12.0, 40.0, storm);
			float n0 = sf_vs(xw / 20.0 + 17.3, 0u);
			float n1 = sf_vs(vec2(xw.x / 9.0, xw.y / 6.0) + 33.7, 0u);
			float lc_ys = xw.y + 4.0 * n0 + 1.2 * n1;
			float n2 = sf_vs(vec2(xw.x / lc_al, lc_ys / 5.0) + 71.3, 0u);
			float n3 = sf_vs(vec2(xw.x / (0.4 * lc_al), (lc_ys + 0.8 * n1) / 1.8) + 83.9, 0u);
			float n4 = sf_vs(vec2(xw.x / 15.0, xw.y / 6.0) + 29.1, 0u);
			float n5 = sf_vs(qw * 0.175 + 41.7, 0u);
			float n6 = sf_vs(vec2(0.7986 * qw.x - 0.6018 * qw.y, 0.6018 * qw.x + 0.7986 * qw.y) * 0.35 + 53.1, 0u);
			float lc_g = (0.8 + 0.4 * lfill) * (1.0 + 0.3 * vn2 * (1.0 - smoothstep(0.03, 0.08, fp)));
			lacec = (1.0 + 0.9 * (0.3 * n2 + 0.25 * n3 + 0.2 * n4 + 0.15 * n5 * (1.0 - smoothstep(0.25, 0.6, fp))
				+ 0.1 * n6 * (1.0 - smoothstep(0.12, 0.3, fp)))) * lc_g;
			// 0.5.0: a storm's foam is torn: its edges run into strings and crumbs a hand wide, drawn out down the wind. Without them its patches were smooth spots, like a cow's
			lacec *= torn;
		}
		float c = clamp(foam + 0.35 * fresh, 0.0, 1.0);
		float t = (((0.8951 * c - 4.3314) * c + 5.1046) * c - 2.9541) * c + 1.4595;    // LACE_T
		float tc = (((0.3261 * c - 2.1570) * c + 2.7425) * c - 1.7248) * c + 1.4166;   // LACE_TC
		float lw_f = max(mix(0.040, 0.13, storm), 3.0 * fp / SF_S1);   // v339: at least a pixel's change in the holes
		float lw_c = max(mix(0.080, 0.250, storm), 0.2 * fp);           // and in the far streaks
		// 0.2.0 soft storm foam (Gary's style pick 28 Nov 13:07Z: "soft patches that linger, streaks along the wind"):
		// past the near bubble lace the foam is the built-up map's cover itself, softly shaded by the wind lanes
		// (lacec around 1), not cut into hard chips by a threshold (tank v334's LACE_TC streak chips drew small bright
		// confetti from 10 m out). SF_SOFT 1 = soft, 0 = the tank's chips.
		float far_c = mix(smoothstep(tc - lw_c, tc + lw_c, lacec), clamp(foam * (1.0 - 0.45 * SF_LANES + 0.45 * SF_LANES * lacec), 0.0, 1.0), SF_SOFT);
		float lit = mix(far_c, smoothstep(t - lw_f, t + lw_f, lace), wl);
		foam = mix(foam, lit, mix(max(wl, 0.85 * wl2), wl, SF_SOFT)); foam = max(foam, 0.34 * film * (0.55 + 0.9 * sf_vn(xw / vec2(2.6, 0.7) + 1.7 * rag, 33u)));
	}
	if (storm > 0.0 && foam > 0.001) o.thick = mix(0.5, clamp(0.5 + 0.62 * sf_vs(xw / vec2(3.4, 1.5) + 2.0 * rag, 31u) * (1.0 - smoothstep(0.4, 1.6, fp / 1.5)) + 0.42 * sf_vs(xw / vec2(0.9, 0.5) + 3.0 * streak, 32u) * (1.0 - smoothstep(0.4, 1.6, fp / 0.5)) + 0.40 * sf_vs(xw / vec2(0.42, 0.10) + 2.0 * rag, 34u) * (1.0 - smoothstep(0.4, 1.6, fp / 0.10)), 0.0, 1.0), storm);
	float laced = clamp((U - 4.0) / 3.0, 0.0, 1.0), blown = clamp((U - 6.0) / 12.0, 0.0, 1.0);
	if (laced > 0.0 && raw > 0.001) {      // 0.6.0: foam is lace, look/sea_foam_lace, and the harder it blows the more it lies in chains (it was chips, and in a storm soft sheets and streaks)
		float cm = clamp(1.10 * pow(fcov, 1.15) * (1.0 - 0.30 * fcov) + mix(0.3, 0.5, blown) * fresh, 0.0, 1.2); cm *= mix(1.0, 0.50 + 0.85 * mix(sf_vn(xw / vec2(6.5, 1.3), 81u), sf_vn(xw / vec2(2.2, 0.5) + 4.0, 82u), 0.4), blown);      // (a gale combs it into streaks: a smooth heap was a pad of cotton)
		cm *= mix(1.0, smoothstep(0.12, 0.60, cm), clamp(2.5 * fr_cs, 0.0, 1.0));      // (what has just broken has a ragged edge, no net round it: a net takes time)
		vec2 lc = foam_lace(xw, cm, max(fp, 0.4 * fpa / mu), mix(0.6, 1.0, blown), mix(1.3, 2.6, blown), blown, vec2(1.0 - smoothstep(0.45, 0.95, lies) * smoothstep(0.66, 1.12, cm), clamp(2.0 * fr_cs, 0.0, 1.0))); foam = mix(foam, lc.x, laced); o.thick = mix(o.thick, lc.y, laced);
	}
#endif
	o.foam = foam;
	o.fresh = fresh;
	o.aged = aged;
	o.young = clamp(1.5 * fresh + 0.5 * (1.0 - clamp(3.0 * aged, 0.0, 1.0)), 0.0, 1.0);
	// SEA_SHADE: the cloud thins with the old foam above it
	o.plume = plume * sqrt(mix(0.35 + 0.65 * o.young, 0.7 + 0.3 * o.young, storm));
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
	o.plume = max(o.plume, o.milk);
#endif
	return o;
}

// 0.6.0: a crest that falls over is a heap of white water a foot or two high, not a painted patch: how much higher the sea stands there, m (still: the still-water point, away: m from the eye, grid: how wide the sea's squares are here). None by the lens, whose height others work out too
float sea_foam_heap(vec2 still_, float away, float grid) {
	float gale = clamp((sea_wind.z - 15.5) / 10.9, 0.0, 1.0); if (gale <= 0.0 || sea_foam_on < 0.5 || sea_foam_org.w < 0.5) return 0.0;
	vec2 fu = (still_ - sea_foam_org.xy) / sea_foam_org.z + 0.5; if (min(min(fu.x, fu.y), min(1.0 - fu.x, 1.0 - fu.y)) < 0.02) return 0.0;
#ifdef WHITE_VEIL
	{      // (the roller's own body: a wave that runs at 8 m/s carries a heap a third of a metre high)
		vec2 h_ = vec2(0.0); for (int k = 0; k < 4; k++) h_ += 0.25 * textureLod(sea_foam, fu + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 1.1 / sea_foam_org.z, 0.0).ga;
		return gale * smoothstep(0.15, 0.85, h_.x) * 0.045 * h_.y * smoothstep(3.0, 14.0, away) * (1.0 - smoothstep(1.0, 3.0, grid));
	}
#endif
	vec2 on_ = still_ - sea_foam_run; float f = 0.0; for (int k = 0; k < 4; k++) f += 0.25 * sf_flare(textureLod(sea_foam, fu + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 1.1 / sea_foam_org.z, 0.0).b);
	return gale * f * (0.25 + mix(0.33, abs(sf_vs(on_ / 2.7, 71u)), 1.0 - smoothstep(0.7, 1.8, grid)) + 0.6 * mix(0.33, abs(sf_vs(on_ / 1.1, 72u)), 1.0 - smoothstep(0.3, 0.8, grid))) * 0.60 * smoothstep(8.0, 30.0, away);
}
// v24: the drawn foam, lace and all, is a 2 cm layer; its gradient on the still sea tilts the normal (island, z up)
vec3 sea_foam_bump(vec3 N, float foam, vec2 Xl) {
	float fh = 0.02 * foam;
	vec2 pdx = dFdx(Xl), pdy = dFdy(Xl);
	float phx = dFdx(fh), phy = dFdy(fh);
	float pdet = pdx.x * pdy.y - pdx.y * pdy.x;
	vec2 pg = abs(pdet) > 1e-12 ? vec2(pdy.y * phx - pdx.y * phy, pdx.x * phy - pdy.x * phx) / pdet : vec2(0.0);
	float pgl = length(pg);
	pg *= min(pgl, 0.35) / max(pgl, 1e-6);
	return normalize(N - vec3(pg, 0.0) * N.z);
}

#ifdef SEA_TOUCH
global uniform vec3 plankton_glow;      // nits: at night torn water shines by itself (adapters/godot/plankton.gd). Gary, 29 Dec 2026: "wakes, sprays are supposed to light the bioplankton"
vec3 sf_alive(SeaFoam f) { return plankton_glow * (f.foam * mix(0.15, 0.7, f.young) + 0.08 * f.plume * (1.0 - f.foam)); }
#else
vec3 sf_alive(SeaFoam f) { return vec3(0.0); }
#endif
vec3 sf_sun_lux() {                      // the beam, lux on a surface facing it (0 with the sun down)
	return vec3(1.0, 0.97, 0.9) * water_sun_lux * step(0.0, water_sun_air.y);
}
#ifdef SF_SKY_CORNERS
varying flat vec3 sf_sky_v;      // the same for the whole sea: worked out at the corners, not five times over in every pixel
vec3 sf_sky_sum() {                      // the sky's light on a level surface: five looks at the dome, cosine weighted
	vec3 e = 0.36 * sky_dome_nits(vec3(0.0, 1.0, 0.0));
	e += 0.16 * (sky_dome_nits(vec3(0.5793, 0.5736, 0.5793)) + sky_dome_nits(vec3(-0.5793, 0.5736, 0.5793))
		+ sky_dome_nits(vec3(0.5793, 0.5736, -0.5793)) + sky_dome_nits(vec3(-0.5793, 0.5736, -0.5793)));
	return PI * e;
}
vec3 sf_sky_lux() { return sf_sky_v; }
#else
vec3 sf_sky_lux() {                      // the sky's light on a level surface: five looks at the dome, cosine weighted
	vec3 e = 0.36 * sky_dome_nits(vec3(0.0, 1.0, 0.0));
	e += 0.16 * (sky_dome_nits(vec3(0.5793, 0.5736, 0.5793)) + sky_dome_nits(vec3(-0.5793, 0.5736, 0.5793))
		+ sky_dome_nits(vec3(0.5793, 0.5736, -0.5793)) + sky_dome_nits(vec3(-0.5793, 0.5736, -0.5793)));
	return PI * e;
}
#endif
vec3 sf_daylight() {                     // SEA_SHADE's Ed: sun and sky on the level sea
	return sf_sun_lux() * max(normalize(water_sun_air).y, 0.0) + sf_sky_lux();
}

// the foam seen from above, nits: add to the water's own light x (1 - foam). N = the drawn normal (island, up).
vec3 sea_foam_top_nits(SeaFoam f, vec3 N) {
	if (f.foam <= 0.0) return vec3(0.0);
	vec3 wc = water_b / max(water_a + water_b, vec3(1e-6));
	// 0.5.0 (28 Dec 2026, the storm: flat grey patches of one tone). Old foam is thin and lets the dark water through, what has just broken is thick and white, and both lie in hills: so the crests lead and the rest steps back
	vec3 alb = vec3(f.foam * mix(mix(0.55, SF_OLD, f.storm), mix(0.92, 1.0, f.storm), f.young) * mix(clamp((sea_wind.z - 4.0) / 3.0, 0.0, 1.0) > 0.0 ? mix(0.72, 1.16, f.thick) : 1.0, mix(mix(0.50, 0.30, f.young), 1.24, f.thick), f.storm));
	alb *= mix(vec3(1.0), wc / max(max(wc.r, wc.g), max(wc.b, 1e-6)), 0.2 * (1.0 - f.young));   // v21
	vec3 Ls = sea_isl(normalize(water_sun_air));
	// 0.5.0: under a real closed sky most light comes from straight overhead, three times what the horizon sends (CIE overcast), so white water stands out against the sky behind it. The storm sky is painted dark overhead
	// for its mood, and its foam came out as grey as the horizon: it gets the light such a sky would send
#if defined(WHITE_VEIL) || defined(SEA_WAKES)
	// foam is full of light: a low sun behind it comes through where it is thin, and its lit side goes softly over into its shade. (The sky of a gale is lifted only as far as it is a closed one: a low sun through a gap is bright enough by itself)
#ifndef WHITE_VEIL
	vec3 al0_ = alb; alb = vec3(f.foam * mix(0.72, 1.16, f.thick)); f.storm = 0.0;
#endif
	float nl = dot(N, Ls), sun_ = water_sun_lux * step(0.0, water_sun_air.y), own = clamp(sun_ * max(Ls.z, 0.0) / max(dot(sf_sky_lux(), vec3(0.33)), 1e-3), 0.0, 1.0);
	float side_ = mix(0.9, 0.3, own) * dot(N.xy, Ls.xy) / max(length(Ls.xy), 1e-3); side_ = side_ > 0.0 ? 1.0 + side_ : 1.0 / (1.0 - 1.3 * side_);      // (a closed sky is brighter on the side where the sun stands behind it, and foam leaning that way with it: by the height of the sky alone its heaps were ice floes. The far side keeps half its light, and what it gives back is the sea's: at a fifth, and grey, it was a brown rim of dirt)
	alb *= mix(vec3(1.0), mix(mix(vec3(0.80, 0.93, 0.95), vec3(0.62, 0.97, 1.02), sf_clear()), vec3(1.0), smoothstep(0.35, 0.95, f.body.z * min(side_, 1.0))), f.body.w);      // (what comes out of a crease has been through the water under it: its shade is the sea's colour. In grey, foam was snow)
#ifdef WHITE_VEIL
	return
#else
	alb *= mix(vec3(1.0), vec3(0.42, 0.92, 1.08), f.body.w > 0.0 ? 1.0 - smoothstep(0.15, 0.75, f.foam) : 0.0);      // (a film one bubble thick is lit from the water under it as much as from above: with the sun's warm white alone it lay on the blue as a pink rim)
	vec3 o_ =
#endif
	alb * mix(vec3(0.73, 0.76, 0.77), vec3(0.79, 0.76, FOAM_BLUE), sf_clear()) * (sun_ * mix(vec3(1.0, 0.95, 0.84), water_sun_in, 0.4) * (0.75 * max((nl + 0.3) / 1.3, 0.0) + 0.60 * max(0.5 + 0.5 * nl, 0.0) * mix(1.0, 0.55, f.thick)) + sky_on_white(sf_sky_lux() / PI, 0.55) * PI * mix(1.0, SF_STORM_SKY, f.storm * (1.0 - own)) * side_) / PI;
#endif
#if defined(SEA_WAKES) && !defined(WHITE_VEIL)
	return mix(al0_ * (sf_sun_lux() * max(dot(N, Ls), 0.0) + sky_on_white(sf_sky_lux() / PI, 0.0) * PI) / PI * mix(1.0, SF_STORM_SKY, f.storm), o_, f.body.w);      // (on the everyday sea only what a body leaves is near foam, its own few whitecaps stay as they are)
#endif
	return alb * (sf_sun_lux() * max(dot(N, Ls), 0.0) + sky_on_white(sf_sky_lux() / PI, 0.0) * PI) / PI * mix(1.0, SF_STORM_SKY, f.storm);
}
// the turquoise bubble cloud under and behind a whitecap, seen from above, nits (F = the surface's Fresnel mirror)
vec3 sea_foam_plume_nits(SeaFoam f, float F) {
	float pl = f.plume * (1.0 - f.foam);
	if (pl <= 0.001) return vec3(0.0);
	vec3 tp = exp(-water_a * mix(6.0, 1.5, f.young));
#ifdef WHITE_VEIL
	tp *= mix(vec3(1.0), vec3(0.72, 1.16, 0.90), sf_clear());      // (2 Jan; Gary: "color. Sea of thieves."): in the sun water full of air is turquoise, not a pool's blue
#endif
	return sf_daylight() * (0.08 / 1.777) * mix(0.5, 1.0, f.young) * pl * tp * (1.0 - F);
}
// seen from below: Lin = the light through the window (nits); foam lets daylight through in its place
vec3 sea_foam_under_window(SeaFoam f, vec3 Lin) {
	if (f.foam <= 0.0) return Lin;
#ifdef WHITE_VEIL
	return Lin * (1.0 - f.foam) + f.foam * sf_daylight() * mix(0.85, 0.40, f.thick) * 0.3183;      // (a low sun and a wide sky come through a hand of foam white, where it lies thick it is a shade)
#endif
	return Lin * (1.0 - f.foam) + f.foam * sf_daylight() * mix(0.3, 0.18, f.young) * 0.3183;   // v58
}
// seen from below: Ls = the whole surface (window + mirror, nits); the bubble cloud is a bright haze in front of it
vec3 sea_foam_under_haze(SeaFoam f, vec3 Ls) {
	if (f.plume <= 0.0) return Ls + sf_alive(f);
	return Ls * (1.0 - 0.6 * f.plume) + sf_daylight() * w_Td(0.5) * 0.11 * f.plume + sf_alive(f);
}
SeaFoam sea_foam_read(vec2 Xl, vec3 P, vec3 cam, float nq) {
	return sea_foam_read_j(Xl, P, cam, nq, vec3(0.0), vec3(0.0), vec2(0.0));
}
