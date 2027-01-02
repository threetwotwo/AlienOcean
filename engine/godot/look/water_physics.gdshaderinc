// Ported lagoon water physics (under_model.py / lagoonwater PHYS_CODE + UNDER_PHYS). Shared by every water shader.
#include "res://look/screen_ao.gdshaderinc"   // CORTAO screen AO for every lit material (ao thread 28 Nov)
global uniform float water_y;
#include "res://look/shader_numbers.gdshaderinc"
global uniform vec3 water_a;        // follows the eye out over the deep (WaterOptics.eye_optics)
global uniform vec3 water_rrs;      // the deep water's Rrs (/sr, above the surface; WaterOptics.optics)
global uniform float sea_open_gain;  // open water art levers (FftSea adds both: 2, 0.5 = the lifted Abzu blue Gary picked 28 Nov; 1, 0 = physical)
global uniform float sea_open_teal;
global uniform float sea_horizon_melt; // art lever (FftSea, AO_HORIZON_MELT): the last ~0.5 deg of sea under the horizon melts into the sky there (look/sea_top, look/sky)
global uniform vec3 water_b;
global uniform vec3 water_kd;
global uniform vec3 water_ku;
// (fog thread 29 Nov, Gary picked "blue-green below the key frame depth") water_kd / water_ku carry the art direction's
// neutral light (WorldRoot.light_neutral, Gary's "Full"): white sunlight down to water_neutral_z (the key frame's depth), the
// water's own per-band loss below it (water_kd_true / water_ku_true), so a body at 10 m takes the blue-green light the water
// round it has. The light reaching depth z is w_Td(z) / w_Tu(z), continuous at the knee.
global uniform vec3 water_kd_true;
global uniform vec3 water_ku_true;
vec3 w_Td(float z) { return exp(-water_kd * min(z, water_neutral_z) - water_kd_true * max(z - water_neutral_z, 0.0)); }
vec3 w_Tu(float z) { return exp(-water_ku * min(z, water_neutral_z) - water_ku_true * max(z - water_neutral_z, 0.0)); }
// Warm paint in deep water (2 Jan 2027: her orange suit turned bottle green at 30 m). Orange sends back a third of the green band, but only its yellow end (560 nm and up); the green still left
// down there is the band's blue end (about 490 nm), where orange sends back hardly more than it does of blue. Three bands cannot know that, so below water_neutral_z the paint's green goes to its blue: dark brown, then black.
// Nothing changes above it, nor for paint that is blue, grey or white, nor in a level that doesn't say "paint_deep". It goes as fast as the red goes (s), so a suit turns from orange to brown, never through green.
vec3 w_paint_deep(vec3 w_c_, float z) { float s = 0.9 * water_paint_deep * (1.0 - exp(-water_kd_true.r * max(z - water_neutral_z, 0.0))); return vec3(w_c_.r, mix(w_c_.g, min(w_c_.g, w_c_.b), s), w_c_.b); }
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
global uniform vec3 water_sun_in;    // the colour of the sun's light in the water, unit luminance, seen from the picked afternoon ((1,1,1) there; gold when it stands low): goes with every water_es0
#ifndef WATER_EK0
#define WATER_EK0
global uniform float water_ek0;
#endif
global uniform vec3 water_sky_hue;   // lever AO_SKY_HUE: the sky light's colour with unit luminance ((1,1,1) = white, as before); every water_ek0 x w_Tu carries it
global uniform float water_exposure;
global uniform float water_glow_k;
global uniform float water_eye_floor;   // m: the seabed under the eye (WorldRoot, from core/world/bathymetry.gd); 0 = the lagoon floor
global uniform float water_fog_k;    // the water's own brightness dial, every depth (1 = today's look; AO_FOG_K)
global uniform vec4 water_caus_pool0;  // v8 lever (AO_POOLS): an authored caustic pool, xy = world x,z, z = radius m (0 = off), w = net strength outside the pools
global uniform vec4 water_caus_pool1;  // a second pool (z = 0: none); w = the net's gain inside the pools
global uniform vec3 water_shade_tint;   // v8 lever (AO_SHADE_TINT): surfaces in shade (darker than lit sand) x this before the water path (underwater_view): lilac / blue-violet shade; (1,1,1) = today
global uniform vec3 water_bounce_tint;  // the sun the sand sends back up x this: its share of water_lit_tint (AO_BOUNCE_WARM); (1,1,1) = the sand throws white light
global uniform vec3 water_lit_tint;     // v8 lever (AO_SHADE_TINT): the sun under water x this: cream light; (1,1,1) = today
global uniform float water_mirror_on;   // 1 = the planar mirror is drawn this frame (adapters/godot/sea_mirror.gd, AO_MIRROR_PLANAR)
global uniform float water_mirror_fp;   // m: in that picture the ground is painted as if a pixel covered at least this much of it (its own far look: no ripples, bits or grains); 0 = as the eye sees it
global uniform vec4 water_sand;
global uniform vec3 water_amb_ref;   // the scene's ambient colour (env ambient / exposure, nits): the fill's reference (WorldRoot)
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
const float DE_F = W_G * W_G;
const float DE_G = W_G / (1.0 + W_G);
float w_de() { return water_glow_de > 0.5 ? 1.0 : 0.0; }
// the loss of what a ray sees (objects, the floor, the surface) on its way to the eye
vec3 w_c_obj() { return water_a + water_b * (1.0 - DE_F * w_de()); }
// The same loss as the eye reads it for THINGS (sand, rock, coral, bodies; look thread, 22 Dec): one warm sand turned mint past 6 m, because
// water takes red five times faster than green on its way to the eye (sand thread's measurement, plans/sand/wet_fill2/MEASURE.md). The
// light on its way down is already neutral to 3 m (Gary's "Full"); this is the same choice on the way back. Red only, so far shapes fade
// no faster; things only, so the water's own light and the mirror under the surface keep the true loss and stay blue-green.
// water_view_red = the share of red's extra loss (over green's) given back; WorldRoot fades it out below the shallows. 0 = true water
global uniform float water_view_red;
vec3 w_c_eye() { vec3 c = w_c_obj(); c.r -= water_view_red * max(water_a.r - water_a.g, 0.0); return c; }
// the scattering that leaves the ray, and the share of a broad lobe from the lower half-space (Wd) for a ray going d.y
vec3 w_b_glow() { return water_b * (1.0 - DE_F * w_de()); }
float w_Wd(float dy) {
	if (water_glow_de > 0.5) return clamp(0.5 + 1.04 * (-dy) / (abs(dy) + 2.13), 0.0, 1.0);   // HG g' 0.474 fitted (fraction exact to 0.005)
	float pw = 0.548 * W_G / 0.9;
	return clamp(0.5 + pw * (-dy) / (abs(dy) + 0.118), 0.0, 1.0);
}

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
// The silt thins out toward the eye (22 Dec, two blind critics and the path-traced key frame: "take the grey veil off near things"). At the
// amount of silt that makes far water soft, the veil over a rock 3 m away was three times that of clear water and its shade went grey.
// x: the share of the scattering that is silt (/m, WaterOptics.scatter past CLEAR_K), y: how fast it comes in, m (0 = evenly spread):
// silt x (1 - exp(-s / y))^2, s m from the eye. An art choice, labelled so: water does not know where the eye is. The horizon keeps its
// colour and the first metres are as clear as clear water. Only for rays that start at the eye.
// A level's "clear" (m) asks the same of all the scattering, clear water's own too (23 Dec): in a sunny garden 9 m down the haze of the first 3 m
// alone lifted the darkest shade from L* 16 to 22, a grey-teal veil over the whole picture (two blind judges). water_clear 1 = all, 0 = the silt only
global uniform vec2 water_silt;
vec3 w_thin() { return mix(vec3(water_silt.x), water_b, water_clear); }   // the scattering that comes in with distance, /m
vec3 w_silt_glow(float L) {   // x the glow of a ray L m long
	if (water_silt.y <= 0.0) return vec3(1.0);
	float q = 1.0 / water_silt.y; vec3 c = w_c_obj(); L = clamp(L, 1e-2, 1e3);
	return 1.0 - w_thin() / max(water_b, vec3(1e-6)) * (2.0 * w_G(c + q, L) - w_G(c + 2.0 * q, L)) / w_G(c, L);
}
vec3 w_silt_gain(float L) {   // x what a thing L m away keeps of its light: the silt that is not there takes none
	if (water_silt.y <= 0.0) return vec3(1.0);
	float e = exp(-L / water_silt.y);
	return exp(w_thin() * (1.0 - DE_F * w_de()) * water_silt.y * (2.0 * (1.0 - e) - 0.5 * (1.0 - e * e)));
}
// The water BEHIND a thing L m away, where the thing lets it through or is itself scattered into it (a fin's web, a far fish): x this, written as light of the thing. look/underwater_view then lays over it
// what it lays over every thing (its red given back, the clear first metres) and the sum is the water drawn beside it. Without it such light came out a fifth too bright and twice too red (2 Jan 2027)
vec3 w_behind(float L) {
	float red = water_view_red * max(water_a.r - water_a.g, 0.0); vec3 k = vec3(exp(-red * (water_red_to > 0.0 ? min(L, 0.5 * (L + water_red_to)) : L)), 1.0, 1.0);
	if (water_silt.y <= 0.0) return k;
	float q = 1.0 / water_silt.y, e = exp(-L * q); vec3 c = w_c_obj();
	return k * (1.0 - w_thin() / max(water_b, vec3(1e-6)) * c * (2.0 * e / (c + q) - e * e / (c + 2.0 * q))) / w_silt_gain(L);
}
// The sun's scattering lobe at depth z0 (look thread, Gary 5 Dec "end of tunnel" at 250 m looking up): the HG g = W_G lobe is
// one scattering of the sun's beam, but past the neutral layer the beam is scattered b x path times on its way down
// (ocean blue b 0.054 /m: ~14 times by 250 m), and n HG(g) scatterings in a row spread as HG(g^n) (their Legendre moments
// multiply). So the lobe widens with depth toward the broad asymptotic dome real deep water shows (zenith / horizontal ~20
// with the path term), and stays the narrow sun glow near the surface. Normalised: the light's total is unchanged. Lagoon
// (above water_neutral_z) unchanged.
vec3 w_sun_lobe(float z0, float muw) { return pow(vec3(water_glow_de > 0.5 ? DE_G : W_G), 1.0 + water_b * max(z0 - water_neutral_z, 0.0) / muw); }   // how narrow it is at depth z0 (g)
vec3 w_lobe_at(vec3 g, float ct) { vec3 g2 = g * g; return (1.0 - g2) / (4.0 * PI * pow(1.0 + g2 - 2.0 * g * ct, vec3(1.5))); }
vec3 w_sun_phase(float z0, float ct, float muw) { return w_lobe_at(w_sun_lobe(z0, muw), ct); }
// The share of the sun's light at depth z still in its unscattered beam (look thread, Gary 5 Dec stress test: caustics and
// shaft streaks still sharp on a floor 105 m down): below the neutral layer each metre of slant path scatters b of the beam,
// smearing it; only the unscattered share can draw the light net's pattern (caustics) and the shafts. 1 in the lagoon.
float w_direct_share(float z) { return exp(-dot(water_b, vec3(1.0 / 3.0)) * max(z - water_neutral_z, 0.0) / max(water_sun_w.y, 0.2)); }
// the distance over which a ray's water glow forms (95%: 3 / the haze's own loss, as w_glow): which water lights a ray is the
// water within this reach of the eye (look thread, 6 Dec: the floor / open-water probe of underwater_view and sea_under)
float w_glow_reach() { vec3 c = water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms); return 3.0 / max((c.r + c.g + c.b) / 3.0, 1e-3); }
// how far the ground in direction d has fallen away under the level's floor, 0 to 1 (SeaFloorMap._open_water; smooth over directions)
global uniform vec3 water_open;
float w_open(vec3 d) { return clamp(water_open.x + dot(water_open.yz, d.xz), 0.0, 1.0); }
float w_fell(vec3 d) { float s = 10.0 * w_open(d); return s + min(s, 1.0); }   // the same in metres (SeaFloorMap: 0 to 1 is 1 to 11 m; OPEN_FALL)
#ifndef WATER_FLOOR_MEAN_DECL
#define WATER_FLOOR_MEAN_DECL
global uniform vec4 water_floor_mean;   // the drawn floor's mean radiance in the floor map (nits; w 1 = valid; SeaFloorMap)
#endif
// The light the floor sends up into the haze, as E x albedo (pi x its radiance), at depth H (look thread 21 Dec). The model's flat
// floor (E_H x water_sand / pi: a white sun on a flat plane) stood for it; on the key frame that is 1.44x (green) / 1.9x (blue)
// the sand as drawn (diagnostic stripes: the drawn sun carries the sun's colour, the light tint, the relief and its shadows).
// Now the floor map's mean radiance (SeaFloorMap: the floor as the world's shaders light it, rock and shade included), carried
// from the lagoon's depth to H as sea_bathy_sand does, so the haze and the floor are lit by one light.
vec3 w_bounce_src(vec3 EH) {
	if (water_glow_floor > 0.5 && water_floor_mean.w > 0.5) {
		float H0 = max(water_y - water_floor_y, 0.5);
		vec3 E0 = water_es0 * water_sun_in * w_Td(H0) + water_ek0 * water_sky_hue * w_Tu(H0);
		return PI * water_floor_mean.rgb * EH / max(E0, vec3(1e-6));
	}
	return EH * water_sand.rgb;
}
// The haze's two missing steps (water and light thread, 22 Dec; tools/lagoon_light_check.py against an exact light transport solve): the
// sand's light loses colour on its way UP to the water that scatters it (x: 2 m of path per metre above the sand), and light scattered
// once is scattered again (y: 1 / (1 - half the scattering share of the loss)). Without them the level water was 6-19 % short in blue and
// 60 % too red, more with more scattering; with them green and blue stay within 9 % for b(550) 0.04 to 0.16. 1 = on, 0 = off
vec3 w_glow_again(vec3 c) { return mix(vec3(1.0), 1.0 / (1.0 - 0.5 * w_b_glow() / c), water_glow_exact); }
vec3 w_glow_up(vec3 c, float h) { return mix(vec3(1.0), exp(-2.0 * c * max(h, 0.0)), water_glow_exact); }
// in-scattered light (nits) along a ray from depth z0 (m under the surface), direction d (y up), length L
//
// THE EYE'S PART AND THE RAY'S (24 Dec, 60 fps thread). Half of what the water's light needs hangs on where the eye is and on nothing else: the light that is left at
// its depth, the lobe's width, the open sea's own light. A program that fills the picture asks for that half once, in vertex(), and hands it over in flat varyings
// (look/underwater_view); who asks for a ray here and there takes w_glow, w_deep_o and w_unified, which do both halves.
struct WEye {
	float z0;        // m under the surface
	vec3 sun;        // the sun's light there, x what the water throws out of its way, x the brightness dials
	vec3 sky;        // the sky's, the same, / pi
	vec3 lobe;       // w_sun_lobe
	vec3 deep;       // the open sea's upwelling there, x (c + kd)
	vec3 deep_u;     // the same for the unified water (its ocean share may be another), seen level
};
vec3 w_ch() { return water_glow_de > 0.5 ? w_c_obj() : water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms); }   // the glow's own loss
vec3 w_dials() { return water_glow_k * water_fog_k * w_b_glow(); }
vec3 w_eye_sun(float z0) { return w_dials() * water_es0 * water_sun_in * w_Td(z0) / max(water_sun_w.y, 0.05); }
vec3 w_eye_sky(float z0) { return w_dials() * water_ek0 * water_sky_hue * w_Tu(z0) / PI; }
// A low sun leaves the sky bright on its own side: how many times the sky's mean share of the water's light a ray toward d meets, per colour. The mean over all directions
// is 1, so what lights the ground stays as it is. water_sky_to: the way to the sun, risen or gone, level; water_sky_side (0, 0, 0) = the same all round
global uniform vec3 water_sky_to;
global uniform vec3 water_sky_side;
vec3 w_sky_side(vec3 d) { float s = 0.5 + 0.5 * dot(d, water_sky_to); s *= s; return (1.0 + water_sky_side * s * s) / (1.0 + 0.2 * water_sky_side); }
// The gold of a low sun in the water itself. A few metres down the water has taken every bit of red out of its own light, so no multiplier (water_sky_side) makes its haze gold, only green.
// A painter's licence, as the film's: close around the sun as it stands in the water, this share (.a) of the haze, and of the surface seen through it, keeps the colour the sun had above (.rgb, unit luminance). 
global uniform vec4 water_side_gold;
const vec3 W_ROSE = vec3(1.0, -0.346, 0.483);      // between gold and blue lies rose, as in the sky of such an evening, not the grey that paints mix to (adds no light: luminance nought)
global uniform float water_side_near;      // how closely the gold keeps to the sun: the deeper, the closer, but there it is always whole (fainter with depth it mixed half and half with blue, and gold and blue make grey)
vec3 w_side_gold(vec3 glow, vec3 d) {
	float k = min(water_side_gold.a * pow(0.5 + 0.5 * dot(d, water_sun_w), water_side_near), 1.0), l = dot(glow, vec3(0.2126, 0.7152, 0.0722));
	return mix(glow, water_side_gold.rgb * l, k) + (k - k * k) * l * W_ROSE;
}
vec3 w_eye_deep(float z0, float ocean) {      // (w_deep_o says what it is)
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), ocean);
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;      // the open sea's art levers, as the sea seen from above (sea_top): the same deep water from both sides
	return water_glow_k * water_fog_k * (water_es0 * water_sun_in * w_Td(z0) + water_ek0 * water_sky_hue * w_Tu(z0)) * 1.8 * rrs * (w_c_obj() + w_kd_at(z0));
}
WEye w_eye(float z0, float ocean, float ocean_u) {
	WEye e; e.z0 = z0; e.sun = w_eye_sun(z0); e.sky = w_eye_sky(z0); e.lobe = w_sun_lobe(z0, max(water_sun_w.y, 0.05));
	e.deep = w_eye_deep(z0, ocean); e.deep_u = w_eye_deep(z0, ocean_u) / w_c_obj() * 3.0; return e;
}
vec3 w_glow_from(vec3 esun, vec3 esky, vec3 d, float z0, float L, vec3 ph) {   // esun, esky: w_eye_sun, w_eye_sky at z0   // (ph: the sun's lobe toward the eye, w_sun_phase; the rest hangs on depth, slope and length alone, look/water_light_table)
	// the haze's own loss: light scattered forward (HG g = W_G) stays on the ray, so the glow builds up to b J / (a + b (1 - g))
	// (the similarity relation), not b J / (a + b) (28 Nov: the far water read navy, the underside's mirror with it)
	vec3 c = w_ch();
	// (fog thread 29 Nov, PORTED from Unreal lagoonwater_v55 PHYS_CODE "if (dir.z > 1e-3) Lp = min(Lp, dc / dir.z)", as
	// god_rays.gdshaderinc already does) the water ends at the surface: an upward ray is lit only up to where it leaves it
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	// the floor the sand's bounce comes from is never above the ray's deepest point: past the lagoon floor (open water, a drop-off)
	// a downward ray would otherwise integrate an upwelling that grows exp(+Ku) without end: the white void (test level, 28 Nov)
	// (24 Dec) deepest within the reach the glow forms in, not where the ray ends: past a slope the rays just under eye level end far down, lost the
	// sand's light at once and drew a dark band at eye height. Below H no light comes up, so the bounce is summed only that far (Lb)
	float H = max(water_y - water_floor_y, z0 + max(-d.y, 0.0) * min(L, 3.0 / max((c.r + c.g + c.b) / 3.0, 1e-3)) + 0.05);
	float Lb = min(L, (H - z0) / max(-d.y, 1e-5));
	vec3 EH = water_es0 * water_sun_in * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	float Wd = w_Wd(d.y);
	// sun, sky and the sand's bounce by the depth profile along the ray (w_Ipr), each relative to its value at the eye
	return w_glow_again(c) * (esun * ph * w_Ipr(c, z0, d.y, L, water_kd, water_kd_true) + esky * w_Ipr(c, z0, d.y, L, water_ku, water_ku_true) * (1.0 - Wd)
		+ w_dials() / PI * w_bounce_src(EH) * w_glow_up(c, H - z0) * w_Tu_ratio(H, z0) * w_Ipr(c, z0, d.y, Lb, -water_ku, -water_ku_true) * Wd);
}
vec3 w_glow_by(vec3 d, float z0, float L, vec3 ph) { return w_glow_from(w_eye_sun(z0), w_eye_sky(z0), d, z0, L, ph); }
vec3 w_glow(vec3 d, float z0, float L) { return w_glow_by(d, z0, L, w_sun_phase(z0, dot(d, water_sun_w), max(water_sun_w.y, 0.05))); }
// The open ocean's deep water (no floor under the ray): PORTED from the Unreal open-water tank's deep-water light field
// (openocean_tank_v374 DEEP, drawn by M_OO_Abyss, the water seen looking down into the abyss). The upwelling radiance just
// under the surface is 1.8 Rrs Ed (Rrs defined above the water, x n^2 / t), a little brighter toward the horizontal, dimming
// with depth as Kd; the view fades into it at the beam attenuation c, so the visibility is the real one. Plus the sun's beam
// scattered toward the eye, as w_glow's (HG, through the haze), so the god rays and the sun's glow carry on over the deep.
// Rrs = water_rrs (WaterOptics.optics: Gordon / Lee from the water's own a and bb, the ocean's for open water).
// ocean 0..1: the share of the open ocean's water (sea_top's floor-depth blend, 20-120 m, at the eye), so above and below match
vec3 w_deep_from(WEye e, vec3 d, float L, vec3 ph) {
	vec3 c = w_c_obj();   // the view's loss as every object's (delta-Eddington: the forward peak stays on the ray), so a floor fades into this water
	L = min(d.y > 1e-3 ? min(L, max(e.z0, 0.0) / d.y) : L, 1e4);   // the water ends at the surface (as w_glow, Unreal PHYS_CODE)
	float az = 1.0 - abs(d.y);
	vec3 k = max(c - w_kd_at(e.z0) * d.y, 0.2 * c);
	// sun by the depth profile along the ray (w_Ipr); the local Kd (w_kd_at) shapes the upwelling's own fade
	return e.deep / k * (1.0 + 2.0 * az * az) * (1.0 - exp(-k * L)) + e.sun * ph * w_Ipr(w_ch(), e.z0, d.y, L, water_kd, water_kd_true);
}
vec3 w_deep_o(vec3 d, float z0, float L, float ocean) { WEye e = w_eye(z0, ocean, ocean); return w_deep_from(e, d, L, w_lobe_at(e.lobe, dot(d, water_sun_w))); }
// UNIFIED WATER TEST (look thread, Gary 5 Dec): one water function for every view ray below the neutral layer, with only
// per-eye inputs (depth, the eye's ocean share), no per-ray branches. The water's own light: the deep upwelling's level seen
// level (as w_deep_o draws it there), x 4 looking straight up and / 4 looking straight down, smooth in d.y (the asymptotic
// light field's shape, sun lobe aside); plus the sun's scattered beam (w_sun_phase, widening with depth). The view:
// scene x T + water x (1 - T), T = exp(-c L). Returns the water's part; the caller adds scene x T.
// what of the scene behind reaches the eye through L m (the unified water): the same loss the water's own light builds up with
// (forward-scattered light stays on the ray, similarity relation), so a floor fades into exactly the water beside it. With the
// full beam loss a + b for the scene but a + b (1 - g) for the glow, a floor 30-60 m off lost more than the water gained: a dark
// band where the floor met the water at the horizon (stress test, floor 5 m under her at 40 m, Gary 5 Dec)
vec3 w_unified_T(float L) { return exp(-w_ch() * L); }
float w_unified_w(float z0) { return water_unified > 1.5 ? 1.0 : water_unified * smoothstep(water_neutral_z, water_neutral_z + 12.0, z0); }   // 2 = unified at every depth, lagoon too (AO_WATER_UNIFIED=2 test)
vec3 w_unified_from(WEye e, vec3 d, float L, vec3 ph) {
	L = min(d.y > 1e-3 ? min(L, max(e.z0, 0.0) / d.y) : L, 1e4); vec3 ch = w_ch();
	return e.deep_u * exp2(2.0 * d.y) * (1.0 - exp(-ch * L)) + e.sun * ph * w_Ipr(ch, e.z0, d.y, L, water_kd, water_kd_true);
}
vec3 w_unified(vec3 d, float z0, float L, float ocean) { WEye e = w_eye(z0, ocean, ocean); return w_unified_from(e, d, L, w_lobe_at(e.lobe, dot(d, water_sun_w))); }
vec3 w_deep(vec3 d, float z0, float L) { return w_deep_o(d, z0, L, 0.0); }
// the floor plane seen along a downward ray that meets no geometry (past the drawn floor): the distance to it (m, or -1 when the ray
// does not go down) and its radiance in nits (sand lit by the water's light at that depth, as the drawn sand is)
// How far (0 to 1) the level's floor is no floor for a ray: 0 while the eye is above it and the ground there lies no more than a metre lower, 1 when the eye has sunk 4 m
// past it or the ground there lies 12 m lower.
float w_no_floor(float z0, float there) { float h = water_y - water_floor_y; return max(smoothstep(-0.05, 4.0, z0 - h), smoothstep(1.0, 12.0, there - h)); }
float w_sea_depth(vec3 d, float z0, float L, float none) { return mix(clamp((z0 + max(-d.y, 0.0) * min(L, w_glow_reach()) - (water_y - water_floor_y)) / 10.0, 0.0, 1.0), 1.0, none); }      // (the first of the two below)
// the open sea's share of the water that lights a ray L m long: by how deep the water lies that lights it (zend), and by how far the ground this way has fallen away
float w_sea_share(vec3 d, float z0, float L, float none) {
	return max(w_sea_depth(d, z0, L, none), w_open(d) * min(L / w_glow_reach(), 1.0));
}
float w_floor_dist_at(vec3 d, float z0, float fell) {      // fell: m the ground lies under the level's floor
	float H = max(water_y - water_floor_y + fell, z0 + 0.05);
	return d.y < -1e-3 ? (H - z0) / (-d.y) : -1.0;
}
float w_floor_dist(vec3 d, float z0) { return w_floor_dist_at(d, z0, 0.0); }
vec3 w_floor_nits_at(float H) { return (water_es0 * water_sun_in * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * water_sand_k / PI; }
vec3 w_floor_nits_by(vec3 sun_tint) {
	float H = max(water_y - water_floor_y, 0.05);
	return (water_es0 * water_sun_in * sun_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * water_sand_k / PI;   // x water_sand_k: the far stand-in floor matches the drawn one (v8 lever)
}
vec3 w_floor_nits() { return w_floor_nits_by(vec3(1.0)); }
// irradiance on the flat sand (lux per band)
vec3 w_EH() {
	float H = max(water_y - water_floor_y, 0.05);
	return water_es0 * water_sun_in * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
}

// the water's diffuse light on a surface at depth z (m under the surface) whose normal points up by `up` (0.5 + 0.5 n.y), in nits per
// unit albedo: sky from above exp(-Ku z), the sand's bounce from below (as under_model.py); seabed_surface and ground_surface
vec3 w_fill_h(float z, float up, float H) {   // over a floor H m down
	vec3 ek = water_ek0 * water_sky_hue * w_Tu(z);
	vec3 eh = water_floor_sun * water_es0 * water_sun_in * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 eu = eh * water_sand.rgb * w_Tu_ratio(max(H, z), z);
	// below the lagoon's floor (down a reef wall, open water) there is no sand under the point: what comes up is the deep
	// water's own upwelling, pi x 1.8 Rrs x Ed (as w_deep_o draws the abyss), over the first 10 m past the floor. Before, the
	// lagoon's sunlit sand lit her from below at any depth: the girl read lit at 400 m (5 Dec, Gary's deep shots)
	vec3 eu_deep = (water_es0 * water_sun_in * w_Td(z) + water_ek0 * water_sky_hue * w_Tu(z)) * PI * 1.8 * water_rrs;
	eu = mix(eu, eu_deep, smoothstep(H, H + 10.0, z));
	return (ek * up + eu * (1.0 - up)) / PI;
}
vec3 w_fill(float z, float up) {
	// the floor the bounce comes from: the seabed under the eye where the world knows it (Mac bench 5 Dec: out over the open ocean
	// she was lit from below by lagoon sand that is not there and read white), else the lagoon's floor
	return w_fill_h(z, up, max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05));
}
// Godot's ambient is one colour (water_amb_ref), so the fill's own colour and depth ride in the albedo as a ratio; the direct light
// divides it back out (light()), so the sun and the net are unchanged while SSAO / SSIL / AO now occlude the fill
// Under water with SDFGI on, Godot's ambient is the water's light field at water_zref (look/sky.gdshader under_*), already w_fill(z_ref, up) for
// this normal, so only the depth's own change rides in the albedo (a ratio near 1). Root cause it stands in for: Godot's sky light
// is one field for the whole scene, with no water between it and a point deeper or shallower than z_ref.
global uniform float water_amb_sky;
// never 0: the direct light divides it back out (ALBEDO carries it), and deep down (past ~200 m the red fill is exactly 0 in
// fp32) 0 / 0 was NaN on the girl (deep water fix, 5 Dec). Floored at 2e-4, not lower: Godot keeps albedo at half precision
// on the way to the light sum (smallest normal 6e-5), and a smaller ratio lost a channel (torch-lit balls read cyan deep down);
// 2e-4 of the 2 m fill is 12 stops under it, black on screen.
// STYLE A (nemo) shared sand bounce (coherence lead, 13 Dec): an explicit fill from the lit sand below on down-facing faces, the
// same for rock lips, ground, bodies (GI's bounce under an overhang was too weak: the arch-top lip read L* 20). Nits, x ALBEDO
// into EMISSION, as w_fill. ny = the world normal's y. 0 outside style A.
global uniform float water_nemo_bounce_k;   // lever AO_NEMO_BOUNCE=k (look thread 20 Dec): the explicit bounce x k (1 = today; SDFGI already carries the sand's bounce)
vec3 w_bounce_deep(float z) {      // ... at depth z, on a face that looks straight down
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);
	if (z > H + 10.0) return vec3(0.0);
	vec3 eh = water_floor_sun * water_es0 * water_sun_in * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H);
	vec3 eu = eh * water_sand.rgb * w_Tu_ratio(max(H, z), z);
	return 0.6 * water_nemo_bounce_k * eu / PI * (1.0 - smoothstep(H, H + 10.0, z));
}
vec3 w_nemo_bounce(float z, float ny) {
	if (water_style < 0.5 || water_style > 1.5) return vec3(0.0);
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);
	// (A10 critic: a pale band across undercuts just above the sand) none in the last metre above the floor: bases and
	// contact shadows stay dark, as in v7c; the callers also scale it by their own AO
	return w_bounce_deep(z) * smoothstep(0.1, 1.0, -ny) * smoothstep(0.2, 1.4, H - z);
}
// What the fill at depth z is divided by: Godot's ambient for this normal. With GI on that is the lagoon's light field at z_ref; without it
// (the reef light carries the bounce, adapters/godot/reef_light.gd) the ambient is one colour, and the field's own shape comes in here.
// Over the open ocean the two must agree as well: the deep look Gary picked (5 and 21 Dec) was lit by the field, sand glow and all, and
// with the ambient alone a thing 20 m down lost half its light (22 Dec). In the lagoon this is water_amb_ref exactly.
vec3 w_fill_ref(float up) {
	vec3 here = max(w_fill(water_zref, up), vec3(1e-9));
	if (water_amb_sky > 0.5) return here;
	return max(water_amb_ref, vec3(1e-9)) * here / max(w_fill_h(water_zref, up, max(water_y - water_floor_y, 0.05)), vec3(1e-9));
}
vec3 w_fill_ratio(float z, float up) {
	return max(w_fill(z, up) / w_fill_ref(up), vec3(2e-4));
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

// STYLE A (nemo, water_style 1): the near tint only. Until 22 Dec this also repainted the picture by distance: up to 80 % of its colour
// replaced by one fixed blue at x0.85 brightness (round A1, 12 Dec, made for the old haze, which was wrong far off). The haze has been
// rebuilt since (PRs 382, 393, 397, 399) and now matches an exact light transport solve of the lagoon (tools/lagoon_light_check.py), so
// the repaint darkened correct water by 15 % and took its red: the navy band. AO_FAR_PAINT=1 = the old repaint.
global uniform float water_far_paint;
vec3 w_nemo(vec3 c, float L) {
	vec3 cool = c * mix(vec3(0.93, 1.0, 1.06), vec3(1.0), water_sand_warm);   // AO_SAND_WARM: the near cool tint eased off (Gary 14 Dec: warmer, inviting sand)
	float f = water_far_paint * smoothstep(0.0, 1.0, 1.0 - exp(-L / 40.0));
	if (f <= 0.0) return max(cool, vec3(0.0));
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 blue = mix(c, vec3(l) * vec3(0.05, 1.25, 1.30), 0.8) * 0.85;
	return max(mix(cool, blue, f), vec3(0.0));
}
