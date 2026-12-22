// Ported lagoon water physics (under_model.py / lagoonwater PHYS_CODE + UNDER_PHYS). Shared by every water shader.
#include "res://look/screen_ao.gdshaderinc"   // CORTAO screen AO for every lit material (ao thread 28 Nov)
global uniform float water_y;
global uniform float water_floor_y;
global uniform vec3 water_rrs;      // the deep water's Rrs (/sr, above the surface; WaterOptics.optics)
global uniform vec3 water_rrs_deep;  // the open ocean's Rrs (WaterOptics.OCEAN), past the reef (sea_top blends by floor depth 20-120 m)
global uniform float sea_open_gain;  // open water art levers (FftSea adds both: 2, 0.5 = the lifted Abzu blue Gary picked 28 Nov; 1, 0 = physical)
global uniform float sea_open_teal;
global uniform float sea_horizon_melt; // art lever (FftSea, AO_HORIZON_MELT): the last ~0.5 deg of sea under the horizon melts into the sky there (look/sea_top, look/sky)
global uniform vec3 water_a;
global uniform vec3 water_b;
global uniform vec3 water_kd;
global uniform vec3 water_ku;
// (fog thread 29 Nov, Gary picked "blue-green below the key frame depth") water_kd / water_ku carry the art direction's
// neutral light (WorldRoot.light_neutral, Gary's "Full"): white sunlight down to water_neutral_z (the key frame's depth), the
// water's own per-band loss below it (water_kd_true / water_ku_true), so a body at 10 m takes the blue-green light the water
// round it has. The light reaching depth z is w_Td(z) / w_Tu(z), continuous at the knee.
global uniform vec3 water_kd_true;
global uniform vec3 water_ku_true;
global uniform float water_neutral_z;
vec3 w_Td(float z) { return exp(-water_kd * min(z, water_neutral_z) - water_kd_true * max(z - water_neutral_z, 0.0)); }
vec3 w_Tu(float z) { return exp(-water_ku * min(z, water_neutral_z) - water_ku_true * max(z - water_neutral_z, 0.0)); }
// The sun's (and the sky's) per-metre loss along a ray from depth z0: the art loss water_kd / water_ku holds only down to
// water_neutral_z, the water's own below it (the w_Td knee). The glow's and the abyss's integrals took water_kd everywhere,
// so past the knee a ray going up met a sun that brightened at the luminance-mean rate (0.13 / m) though it dims at the
// water's blue 0.037 / m: x e^35 over 400 m, the white sky looking up from deep water (5 Dec, Gary's deep shots). Blended
// over one knee depth past it so the lagoon (all above the knee) is unchanged.
vec3 w_kd_at(float z0) { return mix(water_kd, water_kd_true, smoothstep(water_neutral_z, 2.0 * water_neutral_z, z0)); }
vec3 w_ku_at(float z0) { return mix(water_ku, water_ku_true, smoothstep(water_neutral_z, 2.0 * water_neutral_z, z0)); }
// w_Tu(z1) / w_Tu(z0) as one exponent: past ~200 m both underflow to 0 in fp32 and the plain ratio is 0/0 = NaN, which Godot's
// glow spreads over the whole frame (the flat cyan screen 250-400 m down, streaming thread 4 Dec)
vec3 w_Tu_ratio(float z1, float z0) {
	vec3 t1 = water_ku * min(z1, water_neutral_z) + water_ku_true * max(z1 - water_neutral_z, 0.0);
	vec3 t0 = water_ku * min(z0, water_neutral_z) + water_ku_true * max(z0 - water_neutral_z, 0.0);
	return exp(-(t1 - t0));
}
global uniform vec3 water_sun_w;
global uniform float water_es0;
global uniform float water_ek0;
global uniform vec3 water_sky_hue;   // lever AO_SKY_HUE: the sky light's colour with unit luminance ((1,1,1) = white, as before); every water_ek0 x w_Tu carries it
global uniform float water_exposure;
global uniform float water_glow_k;
global uniform float water_eye_floor;   // m: the seabed under the eye (WorldRoot, from core/world/bathymetry.gd); 0 = the lagoon floor
global uniform float water_unified;  // 1 = the unified water test (WorldRoot.WATER_UNIFIED)
global uniform float water_fog_k;    // the water's own brightness dial, every depth (1 = today's look; AO_FOG_K)
global uniform float water_style;    // style candidate (Gary 12 Dec two-style comparison, plans/look/STYLE_AB.md): 0 today, 1 nemo (style A)
global uniform vec4 water_caus_pool0;  // v8 lever (AO_POOLS): an authored caustic pool, xy = world x,z, z = radius m (0 = off), w = net strength outside the pools
global uniform vec4 water_caus_pool1;  // a second pool (z = 0: none); w = the net's gain inside the pools
global uniform float water_fog_spectral;   // v8 lever (AO_FOG_SPECTRAL): extra per-channel loss on the eye's path toward the far water, 0 = off, 1 = brief
global uniform vec2 water_snell;   // v8 lever (AO_SNELL_K, AO_SUN_DISC_K): x = Snell's window sky gain, y = the sun's disc through it; (1, 1) = physical
global uniform vec3 water_shade_tint;   // v8 lever (AO_SHADE_TINT): surfaces in shade (darker than lit sand) x this before the water path (underwater_view): lilac / blue-violet shade; (1,1,1) = today
global uniform vec3 water_lit_tint;     // v8 lever (AO_SHADE_TINT): the sun under water x this: cream light; (1,1,1) = today
global uniform float water_sand_warm;   // warm sand (Gary 14 Dec; won blind as A27, default k = 1, AO_SAND_WARM=0 = before): sun under water cream-gold (WorldRoot.shade_tint), style A near cool tint eased off by k
global uniform float water_mirror_on;   // 1 = the planar mirror is drawn this frame (adapters/godot/sea_mirror.gd, AO_MIRROR_PLANAR)
// the planar mirror's clip (fragment only): its cameras see layer 20 (the main camera never does) and must not draw the world
// above the still level (it sits between the mirrored eye and the plane)
#define MIRROR_CLIP(wp) if (water_mirror_on > 0.5 && (CAMERA_VISIBLE_LAYERS & (1u << 19u)) != 0u && (wp).y > water_y + 0.02) discard;
global uniform float water_sand_k;   // v8 lever (AO_SAND_K): the floor's paint x this outside the caustic pools; 1 = today
global uniform float water_ripple_off;   // test lever (AO_RIPPLE_OFF=1): the sand's ripples off (world_surface G.noRipple); 0 = today
global uniform float water_glow_ms;  // 1 = forward scattering kept on the ray (similarity relation), 0 = all scattering lost (as ported)
global uniform vec4 water_sand;
global uniform vec3 water_amb_ref;   // the scene's ambient colour (env ambient / exposure, nits): the fill's reference (WorldRoot)
global uniform float water_fill_ao;  // 1 = the water's fill goes through Godot's ambient path (SSAO, SSIL, AO occlude it), 0 = emission
const float W_G = 0.9;
// lever AO_GLOW_DE=1 (look thread 21 Dec, delta-Eddington; Joseph, Wiscombe & Weinman 1976): the HG 0.9 lobe's forward peak
// (share f = g^2 = 0.81, within a few degrees of the ray) carries the light already on the ray onward: objects and the water keep
// it (loss a + b (1 - f)), and the diffuse in-scatter comes from the broad rest only, b (1 - f), with g' = (g - f) / (1 - f).
// Before, the glow credited the peak with the lit sand of the lower half-space: 1.7x an exact single-scatter integral on a level
// open ray, 3-4x next to dark rock (tools/glow_exact_check.py). Style A default (WorldRoot.GLOW_DE); AO_GLOW_DE=0 = the old lobe.
// Cost: arithmetic only (a few multiply-adds per glow call, no texture reads or loops added).
// Style A pairs it with b(550) 0.04 (scat_k 0.8): the clearest Case-1 open ocean in the sources (0.044, Chl 0.05), not the reef range
// (0.09-0.27). With the peak kept, the near veil per unit b is ~1/6 of the old lobe's next to rock, so the darks allow far less b
// than first estimated (0.15 went milky, key p2 .35). Record: plans/look/engine_gap_dec19/STUDY.md (water veil).
global uniform float water_glow_de;
const float DE_F = W_G * W_G;
const float DE_G = W_G / (1.0 + W_G);
float w_de() { return water_glow_de > 0.5 ? 1.0 : 0.0; }
// the loss of what a ray sees (objects, the floor, the surface) on its way to the eye
vec3 w_c_obj() { return water_a + water_b * (1.0 - DE_F * w_de()); }
// the scattering that leaves the ray, and the share of a broad lobe from the lower half-space (Wd) for a ray going d.y
vec3 w_b_glow() { return water_b * (1.0 - DE_F * w_de()); }
float w_Wd(float dy) {
	if (water_glow_de > 0.5) return clamp(0.5 + 1.04 * (-dy) / (abs(dy) + 2.13), 0.0, 1.0);   // HG g' 0.474 fitted (fraction exact to 0.005)
	float pw = 0.548 * W_G / 0.9;
	return clamp(0.5 + pw * (-dy) / (abs(dy) + 0.118), 0.0, 1.0);
}
global uniform float water_tir;   // AO_UNDER_TIR (look thread 20 Dec): the Snell window + the total-reflection mirror of the floor
// the mirrored floor's radiance seen past the Snell window from depth z (nits): the sand's, through the up-and-back path (z + H) / 0.42

vec3 w_G(vec3 k, float L) {
	k = mix(k, k + 2e-4, step(abs(k), vec3(1e-4)));
	return (1.0 - exp(-clamp(k * L, -60.0, 60.0))) / k;
}
// The water's light along a ray (water thread, 5 Dec: looking up from 42 m on the reef wall half the screen blew white):
// the integral over 0..L of T(z0 - dy s) / T(z0) exp(-c s) ds, T(z) = exp(-kA min(z, nz) - kB max(z - nz, 0)), the light profile w_Td /
// w_Tu use (art direction's neutral kA down to water_neutral_z, the water's own kB below). The glow used to grow along the
// ray at kA all the way (exp(kA dy s) from the eye's light): from deep, up toward the surface, blue rose at 0.12 /m where the
// light only rises at 0.04 /m, ~10x too bright at 42 m. Exact for rays that stay above nz (the lagoon: unchanged)
vec3 w_Ipr(vec3 c, float z0, float dy, float L, vec3 kA, vec3 kB) {
	// relative to T(z0), with T(z1) / T(z0) taken as one exponent (fp32: both underflow past ~200 m, as w_Tu_ratio)
	float nz = water_neutral_z;
	bool deep0 = z0 > nz || (z0 == nz && dy < 0.0);
	float s1 = (z0 - nz) * dy > 0.0 ? min((z0 - nz) / dy, L) : L;   // where the ray crosses nz (or its end)
	float z1 = z0 - dy * s1;
	vec3 e = (kA * min(z1, nz) + kB * max(z1 - nz, 0.0)) - (kA * min(z0, nz) + kB * max(z0 - nz, 0.0));
	return w_G(c - (deep0 ? kB : kA) * dy, s1) + exp(clamp(-e - c * s1, -60.0, 60.0)) * w_G(c - (deep0 ? kA : kB) * dy, max(L - s1, 0.0));
}
// The sun's scattering lobe at depth z0 (look thread, Gary 5 Dec "end of tunnel" at 250 m looking up): the HG g = W_G lobe is
// one scattering of the sun's beam, but past the neutral layer the beam is scattered b x path times on its way down
// (ocean blue b 0.054 /m: ~14 times by 250 m), and n HG(g) scatterings in a row spread as HG(g^n) (their Legendre moments
// multiply). So the lobe widens with depth toward the broad asymptotic dome real deep water shows (zenith / horizontal ~20
// with the path term), and stays the narrow sun glow near the surface. Normalised: the light's total is unchanged. Lagoon
// (above water_neutral_z) unchanged.
vec3 w_sun_phase(float z0, float ct, float muw) {
	vec3 n = 1.0 + water_b * max(z0 - water_neutral_z, 0.0) / muw;
	vec3 g = pow(vec3(water_glow_de > 0.5 ? DE_G : W_G), n);
	vec3 g2 = g * g;
	return (1.0 - g2) / (4.0 * PI * pow(1.0 + g2 - 2.0 * g * ct, vec3(1.5)));
}
// The share of the sun's light at depth z still in its unscattered beam (look thread, Gary 5 Dec stress test: caustics and
// shaft streaks still sharp on a floor 105 m down): below the neutral layer each metre of slant path scatters b of the beam,
// smearing it; only the unscattered share can draw the light net's pattern (caustics) and the shafts. 1 in the lagoon.
float w_direct_share(float z) { return exp(-dot(water_b, vec3(1.0 / 3.0)) * max(z - water_neutral_z, 0.0) / max(water_sun_w.y, 0.2)); }
// the distance over which a ray's water glow forms (95%: 3 / the haze's own loss, as w_glow): which water lights a ray is the
// water within this reach of the eye (look thread, 6 Dec: the floor / open-water probe of underwater_view and sea_under)
float w_glow_reach() { vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms); return 3.0 / max((c.r + c.g + c.b) / 3.0, 1e-3); }
#ifndef WATER_FLOOR_MEAN_DECL
#define WATER_FLOOR_MEAN_DECL
global uniform vec4 water_floor_mean;   // the drawn floor's mean radiance in the floor map (nits; w 1 = valid; SeaFloorMap)
#endif
global uniform float water_glow_floor;   // AO_GLOW_FLOOR=1 (look thread 21 Dec): the haze's sand bounce from the drawn floor's own radiance; =2 also the fill's (w_fill, w_nemo_bounce)
// The light the floor sends up into the haze, as E x albedo (pi x its radiance), at depth H. The model's sand (E_H x water_sand / pi)
// stood for it: on the key frame that is 1.44x (green) / 1.9x (blue) the sand as drawn (stripe diagnostic 21 Dec: the drawn sun
// carries the sun's colour, the light tint, the relief and its shadows; the model's is a white flat plane). Lever AO_GLOW_FLOOR=1:
// the floor map's mean radiance (SeaFloorMap: the floor as the world's shaders light it, rock and shade included), carried from
// the lagoon's depth to H as sea_bathy_sand does, so the haze and the floor are lit by one light.
vec3 w_bounce_src(vec3 EH) {
	if (water_glow_floor > 0.5 && water_floor_mean.w > 0.5) {
		float H0 = max(water_y - water_floor_y, 0.5);
		vec3 E0 = water_es0 * w_Td(H0) + water_ek0 * water_sky_hue * w_Tu(H0);
		return PI * water_floor_mean.rgb * EH / max(E0, vec3(1e-6));
	}
	return EH * water_sand.rgb;
}
// w_glow without the surface's total reflection (the mirror's own in-scatter below; GLSL has no recursion)
vec3 w_glow_nt(vec3 d, float z0, float L) {
	vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	float H = max(water_y - water_floor_y, z0 + max(-d.y, 0.0) * L + 0.05);
	float muw = max(water_sun_w.y, 0.05);
	vec3 EH = water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 ph = w_sun_phase(z0, dot(d, water_sun_w), muw);
	float Wd = w_Wd(d.y);
	return water_glow_k * water_fog_k * w_b_glow() * (water_es0 * w_Td(z0) / muw * ph * w_Ipr(c, z0, d.y, L, water_kd, water_kd_true)
		+ water_ek0 * water_sky_hue * w_Tu(z0) * w_Ipr(c, z0, d.y, L, water_ku, water_ku_true) * (1.0 - Wd)
		+ w_bounce_src(EH) * w_Tu_ratio(H, z0) * w_Ipr(c, z0, d.y, L, -water_ku, -water_ku_true) * Wd) / PI;
}
// AO_UNDER_TIR (look thread 20 Dec; r2 21 Dec on today's terms): past the Snell window (48.6 deg round the zenith) the surface
// reflects totally, so from depth z the upper hemisphere there shows the water below mirrored: the floor (the drawn floor's own
// radiance, w_bounce_src, as the haze's bounce) through the up-and-back path (z + H) / mu, plus the water's own light along that
// path (the up leg from z to the surface, then the mirrored down leg to the floor). mu = 0.42, the mean cosine of those rays;
// the rays' azimuth across the sun's (the sun lobe's mean). Loss c' (delta-Eddington, as every object). r1 had the model sand,
// the similarity loss, and no in-scatter on the path.
vec3 w_mir_L(float z, float H, vec3 eh) {
	z = max(z, 0.0);
	vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * (1.0 - W_G);
	vec2 az = normalize(vec2(-water_sun_w.z, water_sun_w.x) + vec2(1e-4, 0.0)) * 0.9075;
	vec3 up = vec3(az.x, 0.42, az.y), dn = vec3(az.x, -0.42, az.y);
	vec3 Tz = exp(-c * z / 0.42);
	return w_bounce_src(eh) / PI * Tz * exp(-c * H / 0.42) + w_glow_nt(up, z, z / 0.42) + Tz * w_glow_nt(dn, 0.0, H / 0.42);
}
// in-scattered light (nits) along a ray from depth z0 (m under the surface), direction d (y up), length L
vec3 w_glow(vec3 d, float z0, float L) {
	// the haze's own loss: light scattered forward (HG g = W_G) stays on the ray, so the glow builds up to b J / (a + b (1 - g))
	// (the similarity relation), not b J / (a + b) (28 Nov: the far water read navy, the underside's mirror with it)
	vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	// (fog thread 29 Nov, PORTED from Unreal lagoonwater_v55 PHYS_CODE "if (dir.z > 1e-3) Lp = min(Lp, dc / dir.z)", as
	// god_rays.gdshaderinc already does) the water ends at the surface: an upward ray is lit only up to where it leaves it
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	// the floor the sand's bounce comes from is never above the ray's deepest point: past the lagoon floor (open water, a drop-off)
	// a downward ray would otherwise integrate an upwelling that grows exp(+Ku) without end: the white void (test level, 28 Nov)
	float H = max(water_y - water_floor_y, z0 + max(-d.y, 0.0) * L + 0.05);
	float muw = max(water_sun_w.y, 0.05);
	vec3 EH = water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	float ct = dot(d, water_sun_w);
	vec3 ph = w_sun_phase(z0, ct, muw);
	float Wd = w_Wd(d.y);
	// sun, sky and the sand's bounce by the depth profile along the ray (w_Ipr), each relative to its value at the eye
	return water_glow_k * water_fog_k * w_b_glow() * (water_es0 * w_Td(z0) / muw * ph * w_Ipr(c, z0, d.y, L, water_kd, water_kd_true)
		+ ((water_ek0 * water_sky_hue * w_Tu(z0) * mix(1.0, 0.603, water_tir) + water_tir * 0.661 * PI * w_mir_L(max(z0, 0.0), H, EH)) * w_Ipr(c, z0, d.y, L, water_ku, water_ku_true) * (1.0 - Wd)
		+ w_bounce_src(EH) * w_Tu_ratio(H, z0) * w_Ipr(c, z0, d.y, L, -water_ku, -water_ku_true) * Wd) / PI);
}
// w_glow with the in-scatter's three sources each scaled by its visibility along the ray (look thread 21 Dec, AO_GLOW_OCC):
// v.x the sun's beam, v.y the sky, v.z the sand's bounce. look/underwater_view finds them through the floor map's heights
vec3 w_glow_vis(vec3 d, float z0, float L, vec3 v) {
	// the haze's own loss: light scattered forward (HG g = W_G) stays on the ray, so the glow builds up to b J / (a + b (1 - g))
	// (the similarity relation), not b J / (a + b) (28 Nov: the far water read navy, the underside's mirror with it)
	vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	// (fog thread 29 Nov, PORTED from Unreal lagoonwater_v55 PHYS_CODE "if (dir.z > 1e-3) Lp = min(Lp, dc / dir.z)", as
	// god_rays.gdshaderinc already does) the water ends at the surface: an upward ray is lit only up to where it leaves it
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	// the floor the sand's bounce comes from is never above the ray's deepest point: past the lagoon floor (open water, a drop-off)
	// a downward ray would otherwise integrate an upwelling that grows exp(+Ku) without end: the white void (test level, 28 Nov)
	float H = max(water_y - water_floor_y, z0 + max(-d.y, 0.0) * L + 0.05);
	float muw = max(water_sun_w.y, 0.05);
	vec3 EH = water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	float ct = dot(d, water_sun_w);
	vec3 ph = w_sun_phase(z0, ct, muw);
	float Wd = w_Wd(d.y);
	// sun, sky and the sand's bounce by the depth profile along the ray (w_Ipr), each relative to its value at the eye
	return water_glow_k * water_fog_k * w_b_glow() * (v.x * water_es0 * w_Td(z0) / muw * ph * w_Ipr(c, z0, d.y, L, water_kd, water_kd_true)
		+ v.y * ((water_ek0 * water_sky_hue * w_Tu(z0) * mix(1.0, 0.603, water_tir) + water_tir * 0.661 * PI * w_mir_L(max(z0, 0.0), H, EH)) * w_Ipr(c, z0, d.y, L, water_ku, water_ku_true) * (1.0 - Wd)
		+ v.z * w_bounce_src(EH) * w_Tu_ratio(H, z0) * w_Ipr(c, z0, d.y, L, -water_ku, -water_ku_true) * Wd) / PI);
}
// The open ocean's deep water (no floor under the ray): PORTED from the Unreal open-water tank's deep-water light field
// (openocean_tank_v374 DEEP, drawn by M_OO_Abyss, the water seen looking down into the abyss). The upwelling radiance just
// under the surface is 1.8 Rrs Ed (Rrs defined above the water, x n^2 / t), a little brighter toward the horizontal, dimming
// with depth as Kd; the view fades into it at the beam attenuation c, so the visibility is the real one. Plus the sun's beam
// scattered toward the eye, as w_glow's (HG, through the haze), so the god rays and the sun's glow carry on over the deep.
// Rrs = water_rrs (WaterOptics.optics: Gordon / Lee from the water's own a and bb, the ocean's for open water).
// ocean 0..1: the share of the open ocean's water (sea_top's floor-depth blend, 20-120 m, at the eye), so above and below match
vec3 w_deep_o(vec3 d, float z0, float L, float ocean) {
	vec3 c = w_c_obj();   // the view's loss as every object's (delta-Eddington: the forward peak stays on the ray), so a floor fades into this water
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;   // the water ends at the surface (as w_glow, Unreal PHYS_CODE)
	float az = 1.0 - abs(d.y);
	vec3 shape = vec3(1.0 + 2.0 * az * az);
	vec3 kd = w_kd_at(z0);
	vec3 k = max(c - kd * d.y, 0.2 * c);
	vec3 fade = 1.0 - exp(-k * min(L, 1e4));
	vec3 Ed = water_es0 * w_Td(z0) + water_ek0 * water_sky_hue * w_Tu(z0);
	// the open sea's art levers, as the sea seen from above (sea_top): the same deep water from both sides
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), ocean);
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
	vec3 inf = Ed * 1.8 * rrs * (c + kd) / k * shape;
	vec3 ch = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);   // the glow's loss, as w_glow's
	float muw = max(water_sun_w.y, 0.05);
	float ct = dot(d, water_sun_w);
	vec3 ph = w_sun_phase(z0, ct, muw);
	// sun by the depth profile along the ray (w_Ipr); the local Kd (w_kd_at) shapes the upwelling's own fade above
	return water_glow_k * water_fog_k * (inf * fade + w_b_glow() * water_es0 * w_Td(z0) / muw * ph * w_Ipr(ch, z0, d.y, min(L, 1e4), water_kd, water_kd_true));
}
// UNIFIED WATER TEST (look thread, Gary 5 Dec): one water function for every view ray below the neutral layer, with only
// per-eye inputs (depth, the eye's ocean share), no per-ray branches. The water's own light: the deep upwelling's level seen
// level (as w_deep_o draws it there), x 4 looking straight up and / 4 looking straight down, smooth in d.y (the asymptotic
// light field's shape, sun lobe aside); plus the sun's scattered beam (w_sun_phase, widening with depth). The view:
// scene x T + water x (1 - T), T = exp(-c L). Returns the water's part; the caller adds scene x T.
// what of the scene behind reaches the eye through L m (the unified water): the same loss the water's own light builds up with
// (forward-scattered light stays on the ray, similarity relation), so a floor fades into exactly the water beside it. With the
// full beam loss a + b for the scene but a + b (1 - g) for the glow, a floor 30-60 m off lost more than the water gained: a dark
// band where the floor met the water at the horizon (stress test, floor 5 m under her at 40 m, Gary 5 Dec)
vec3 w_unified_T(float L) { return exp(-(water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms)) * L); }
float w_unified_w(float z0) { return water_unified > 1.5 ? 1.0 : water_unified * smoothstep(water_neutral_z, water_neutral_z + 12.0, z0); }   // 2 = unified at every depth, lagoon too (AO_WATER_UNIFIED=2 test)
vec3 w_unified(vec3 d, float z0, float L, float ocean) {
	vec3 c = w_c_obj();
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	vec3 kd = w_kd_at(z0);
	vec3 Ed = water_es0 * w_Td(z0) + water_ek0 * water_sky_hue * w_Tu(z0);
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), ocean);
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
	vec3 Lh = Ed * 1.8 * rrs * (c + kd) / c * 3.0;
	vec3 ch = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	vec3 own = Lh * exp2(2.0 * d.y) * (1.0 - exp(-ch * min(L, 1e4)));
	float muw = max(water_sun_w.y, 0.05);
	vec3 ph = w_sun_phase(z0, dot(d, water_sun_w), muw);
	return water_glow_k * water_fog_k * (own + w_b_glow() * water_es0 * w_Td(z0) / muw * ph * w_Ipr(ch, z0, d.y, min(L, 1e4), water_kd, water_kd_true));
}
vec3 w_deep(vec3 d, float z0, float L) { return w_deep_o(d, z0, L, 0.0); }
// the floor plane seen along a downward ray that meets no geometry (past the drawn floor): the distance to it (m, or -1 when the ray
// does not go down) and its radiance in nits (sand lit by the water's light at that depth, as the drawn sand is)
float w_floor_dist(vec3 d, float z0) {
	float H = max(water_y - water_floor_y, z0 + 0.05);
	return d.y < -1e-3 ? (H - z0) / (-d.y) : -1.0;
}
vec3 w_floor_nits() {
	float H = max(water_y - water_floor_y, 0.05);
	return (water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * water_sand_k / PI;   // x water_sand_k: the far stand-in floor matches the drawn one (v8 lever)
}
// irradiance on the flat sand (lux per band)
vec3 w_EH() {
	float H = max(water_y - water_floor_y, 0.05);
	return water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
}

// the water's diffuse light on a surface at depth z (m under the surface) whose normal points up by `up` (0.5 + 0.5 n.y), in nits per
// unit albedo: sky from above exp(-Ku z), the sand's bounce from below (as under_model.py); seabed_surface and ground_surface
vec3 w_fill(float z, float up) {
	// the floor the bounce comes from: the seabed under the eye where the world knows it (Mac bench 5 Dec: out over the open ocean
	// she was lit from below by lagoon sand that is not there and read white), else the lagoon's floor
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);
	vec3 ek = water_ek0 * water_sky_hue * w_Tu(z);
	vec3 eh = water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 eu = (water_glow_floor > 1.5 ? w_bounce_src(eh) : eh * water_sand.rgb) * w_Tu_ratio(max(H, z), z);   // AO_GLOW_FLOOR=2: the fill's bounce from the drawn floor too
	ek += water_tir * 0.4375 * PI * w_mir_L(z, H, eh);
	// below the lagoon's floor (down a reef wall, open water) there is no sand under the point: what comes up is the deep
	// water's own upwelling, pi x 1.8 Rrs x Ed (as w_deep_o draws the abyss), over the first 10 m past the floor. Before, the
	// lagoon's sunlit sand lit her from below at any depth: the girl read lit at 400 m (5 Dec, Gary's deep shots)
	vec3 eu_deep = (water_es0 * w_Td(z) + water_ek0 * water_sky_hue * w_Tu(z)) * PI * 1.8 * water_rrs;
	eu = mix(eu, eu_deep, smoothstep(H, H + 10.0, z));
	return (ek * up + eu * (1.0 - up)) / PI;
}
// Godot's ambient is one colour (water_amb_ref), so the fill's own colour and depth ride in the albedo as a ratio; the direct light
// divides it back out (light()), so the sun and the net are unchanged while SSAO / SSIL / AO now occlude the fill
// Under water with SDFGI on, Godot's ambient is the water's light field at water_zref (look/sky.gdshader under_*), already w_fill(z_ref, up) for
// this normal, so only the depth's own change rides in the albedo (a ratio near 1). Root cause it stands in for: Godot's sky light
// is one field for the whole scene, with no water between it and a point deeper or shallower than z_ref.
global uniform float water_amb_sky;
global uniform float water_zref;
// never 0: the direct light divides it back out (ALBEDO carries it), and deep down (past ~200 m the red fill is exactly 0 in
// fp32) 0 / 0 was NaN on the girl (deep water fix, 5 Dec). Floored at 2e-4, not lower: Godot keeps albedo at half precision
// on the way to the light sum (smallest normal 6e-5), and a smaller ratio lost a channel (torch-lit balls read cyan deep down);
// 2e-4 of the 2 m fill is 12 stops under it, black on screen.
// STYLE A (nemo) shared sand bounce (coherence lead, 13 Dec): an explicit fill from the lit sand below on down-facing faces, the
// same for rock lips, ground, bodies (GI's bounce under an overhang was too weak: the arch-top lip read L* 20). Nits, x ALBEDO
// into EMISSION, as w_fill. ny = the world normal's y. 0 outside style A.
global uniform float water_nemo_bounce_k;   // lever AO_NEMO_BOUNCE=k (look thread 20 Dec): the explicit bounce x k (1 = today; SDFGI already carries the sand's bounce)
global uniform float water_diag_fn;   // AO_DIAG_FLOORNITS=1 (diagnostic): water rows draw the haze model's lit-sand radiance, sand stripes the paint under its floor light
global uniform float water_diag_albedo;   // AO_DIAG_ALBEDO=1: rock / seabed / ground draw their paint only (albedo pass, engine-gap step 2)
global uniform float water_top_warm;   // lever AO_TOP_WARM=0 (engine-gap step 1, 20 Dec): style A's top terms on rock (warm top light, far boost of the net) off; 1 = today
global uniform float water_bounce_cream;   // lever AO_BOUNCE_CREAM: 1 = the bounce carries the sand's cream sunlight, 0 = today
vec3 w_nemo_bounce(float z, float ny) {
	if (water_style < 0.5 || water_style > 1.5) return vec3(0.0);
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);
	if (z > H + 10.0) return vec3(0.0);
	// lever AO_BOUNCE_CREAM=1 (look thread 20 Dec; critics gnb0: the lift read cool teal, "more ambient"): the sunlit sand the bounce
	// comes from is lit by the cream sun (water_lit_tint, Gary's warm sand A27), as the drawn sand is; the bounce carries that cream
	vec3 eh = water_es0 * w_Td(H) * mix(vec3(1.0), water_lit_tint, water_bounce_cream) + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 eu = (water_glow_floor > 1.5 ? w_bounce_src(eh) : eh * water_sand.rgb) * w_Tu_ratio(max(H, z), z);   // AO_GLOW_FLOOR=2: the drawn floor's light
	// (A10 critic: a pale band across undercuts just above the sand) none in the last metre above the floor: bases and
	// contact shadows stay dark, as in v7c; the callers also scale it by their own AO
	float hf = smoothstep(0.2, 1.4, H - z);
	return 0.6 * water_nemo_bounce_k * eu / PI * smoothstep(0.1, 1.0, -ny) * hf * (1.0 - smoothstep(H, H + 10.0, z));
}
// lever AO_FILL_ONE=1 (engine-gap step 2, 20 Dec): the same fill with each light through its own visibility (look/fill_one.gdshaderinc,
// from the floor map's top heights): vs = the share of the sky the point sees, vo = the share of the floor below it sees, vsun = the
// share of that floor the sun reaches (a ledge's own shadow sends up only the sky's light). 1, 1, 1 = w_fill.
global uniform float water_fill_one;
vec3 w_fill_vis(float z, float up, float vs, float vo, float vsun) {
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);
	vec3 ek = water_ek0 * water_sky_hue * w_Tu(z);
	vec3 eh = water_es0 * w_Td(H) * vsun + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 eu = (water_glow_floor > 1.5 ? w_bounce_src(eh) : eh * water_sand.rgb) * w_Tu_ratio(max(H, z), z);   // AO_GLOW_FLOOR=2: the fill's bounce from the drawn floor too
	ek += water_tir * 0.4375 * PI * w_mir_L(z, H, water_es0 * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H));
	vec3 eu_deep = (water_es0 * w_Td(z) + water_ek0 * water_sky_hue * w_Tu(z)) * PI * 1.8 * water_rrs;
	eu = mix(eu, eu_deep, smoothstep(H, H + 10.0, z));
	return (ek * up * vs + eu * (1.0 - up) * vo) / PI;
}
vec3 w_fill_ratio_vis(float z, float up, vec3 v) {
	if (water_amb_sky > 0.5) return max(w_fill_vis(z, up, v.x, v.y, v.z) / max(w_fill(water_zref, up), vec3(1e-9)), vec3(2e-4));
	return max(w_fill_vis(z, up, v.x, v.y, v.z) / max(water_amb_ref, vec3(1e-9)), vec3(2e-4));
}
vec3 w_fill_ratio(float z, float up) {
	if (water_amb_sky > 0.5) return max(w_fill(z, up) / max(w_fill(water_zref, up), vec3(1e-9)), vec3(2e-4));
	return max(w_fill(z, up) / max(water_amb_ref, vec3(1e-9)), vec3(2e-4));
}
// A light under the water that is not the sky's (a torch, the test lamp, later the biolights and ship lights): it is not
// pre-attenuated to z_ref and has no light net; only the water between it and the point dims it, exp(-c d), the beam
// attenuation (a + b). Godot's light() gives no light position, so the one lamp WorldRoot tracks (water_lamp: xyz, w 1 =
// on; the test lamp, AO_TEST_LAMP) sets d; other local lights get no water loss yet (d = 0).
global uniform vec4 water_lamp;
// Enclosed waters (an aquarium tank, a pool; adapters/godot/water_volume.gd, up to two): box min (xyz, w 1 = on) and max
// (xyz, w = its still surface). A point inside one is under THAT surface, wherever the world's sea is.
#include "res://look/water_box.gdshaderinc"   // AO_WATER_BOX: only where a tank stands (WaterVolume.enable_boxes)
#ifdef AO_WATER_BOX
global uniform vec4 water_box0_min;
global uniform vec4 water_box0_max;
global uniform vec4 water_box1_min;
global uniform vec4 water_box1_max;
global uniform vec4 water_box2_min;
global uniform vec4 water_box2_max;
// each enclosed water's own scattered light (rgb nits: the single-scatter radiance over the tank's mean chord, the term the
// water volume draws and the tank's ambient uses), for what reflects the water (a silver fish's flank)
global uniform vec4 water_box0_light;
global uniform vec4 water_box1_light;
global uniform vec4 water_box2_light;
float w_box_level(vec3 p) {   // the surface of the enclosed water holding p, or -1e9 (none)
	if (water_box0_min.w > 0.5 && all(greaterThanEqual(p, water_box0_min.xyz)) && p.x <= water_box0_max.x && p.z <= water_box0_max.z && p.y <= water_box0_max.w) return water_box0_max.w;
	if (water_box1_min.w > 0.5 && all(greaterThanEqual(p, water_box1_min.xyz)) && p.x <= water_box1_max.x && p.z <= water_box1_max.z && p.y <= water_box1_max.w) return water_box1_max.w;
	if (water_box2_min.w > 0.5 && all(greaterThanEqual(p, water_box2_min.xyz)) && p.x <= water_box2_max.x && p.z <= water_box2_max.z && p.y <= water_box2_max.w) return water_box2_max.w;
	return -1e9;
}
// The water's light seen from p along dir inside an enclosed water, in nits for EMISSION (Godot's camera exposure applies
// to emission itself; measured 12 Dec: x water_exposure left it ~100x too dim), or -1 (not in one): brighter looking up
// toward the lit surface (the in-scatter there is nearer the light), dimmer looking down (cosine-weighted share of the
// mean chord term; mean over the sphere = 1), dimmed by Kd with depth.
vec3 w_box_radiance(vec3 p, vec3 dir) {
	vec4 L = vec4(-1.0); float wk = 0.0;
	if (water_box0_min.w > 0.5 && all(greaterThanEqual(p, water_box0_min.xyz)) && p.x <= water_box0_max.x && p.z <= water_box0_max.z && p.y <= water_box0_max.w) { L = vec4(water_box0_light.rgb, water_box0_max.w); wk = water_box0_light.w; }
	else if (water_box1_min.w > 0.5 && all(greaterThanEqual(p, water_box1_min.xyz)) && p.x <= water_box1_max.x && p.z <= water_box1_max.z && p.y <= water_box1_max.w) { L = vec4(water_box1_light.rgb, water_box1_max.w); wk = water_box1_light.w; }
	else if (water_box2_min.w > 0.5 && all(greaterThanEqual(p, water_box2_min.xyz)) && p.x <= water_box2_max.x && p.z <= water_box2_max.z && p.y <= water_box2_max.w) { L = vec4(water_box2_light.rgb, water_box2_max.w); wk = water_box2_light.w; }
	if (L.w < -0.5 && L.x < 0.0) return vec3(-1.0);
	float z = max(L.w - p.y, 0.0);
	// looking up, a mirror meets the lit underside of the surface (the lamps' light just under it, dimmed by Kd to this depth) over
	// half that hemisphere, not the scattered glow: without it a silver fish in a lamp-lit tank reflected only the dark water and read
	// black (19 Dec, game vs Blender at the same camera). wk = that light over the ambient (water_volume.gd)
	float up = smoothstep(0.2, 0.9, dir.y);
	return L.rgb * ((0.4 + 1.2 * clamp(0.5 + 0.5 * dir.y, 0.0, 1.0)) + 0.5 * wk * up) * w_Td(z);
}
// Inside an enclosed water (a tank) a surface (a creature's skin) reflects the water's own light: Godot's reflection there comes from no
// probe and reads black, so mirror-flanked fish turned into black silhouettes (aquarium coherence critique, 12 Dec). Returns
// the emission to add: the tank water radiance along the reflection x Fresnel (dielectric) or albedo (metal) x AO. Zero
// outside a tank (the lagoon keeps its own sky / SDFGI reflections).
vec3 w_box_reflection(vec3 wpos, vec3 wnormal, vec3 wview, vec3 alb, float metal, float ao) {
	vec3 nw = normalize(wnormal); vec3 vw = normalize(wview);
	vec3 env = w_box_radiance(wpos, reflect(-vw, nw));
	if (env.x < 0.0) return vec3(0.0);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(nw, vw), 0.0, 1.0), 5.0);
	return env * mix(vec3(fres), alb, metal) * ao;
}
#else   // no tanks: nothing is inside an enclosed water
float w_box_level(vec3 p) { return -1e9; }
vec3 w_box_radiance(vec3 p, vec3 dir) { return vec3(-1.0); }
vec3 w_box_reflection(vec3 wpos, vec3 wnormal, vec3 wview, vec3 alb, float metal, float ao) { return vec3(0.0); }
#endif
vec3 w_lamp_k(vec3 wpos) {
#ifdef AO_WATER_BOX
	float lv = w_box_level(wpos);
	if (lv > -1e8) return w_Td(max(lv - wpos.y, 0.0));   // a lamp over an enclosed water: down through its surface, dimmed by Kd
#endif
	if (water_lamp.w < 0.5 || wpos.y >= water_y) return vec3(1.0);
	return exp(-w_c_obj() * length(wpos - water_lamp.xyz));
}

// STYLE A (nemo, water_style 1, round A1 toward v7c): a grade on the finished colour. Cool near-white near (v7c sand b* 4),
// a clean deep blue with distance: one smooth gradient, no saturation step at the horizon (no violet: red not lifted over green)
global uniform float water_far_paint;   // the far repaint below (1 = today); AO_FAR_PAINT=0 = the water keeps the colour its haze gives it
vec3 w_nemo(vec3 c, float L) {
	float f = smoothstep(0.0, 1.0, 1.0 - exp(-L / 40.0));
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 cool = c * mix(vec3(0.93, 1.0, 1.06), vec3(1.0), water_sand_warm);   // AO_SAND_WARM: the near cool tint eased off (Gary 14 Dec: warmer, inviting sand)
	vec3 blue = mix(c, vec3(l) * vec3(0.05, 1.25, 1.30), 0.8) * 0.85;   // A1: far hue held to v7c's bluest tone (~43/-16/-20), no added chroma
	return max(mix(cool, blue, f * water_far_paint), vec3(0.0));
}
