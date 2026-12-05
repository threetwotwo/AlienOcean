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
global uniform vec3 water_sun_w;
global uniform float water_es0;
global uniform float water_ek0;
global uniform float water_exposure;
global uniform float water_glow_k;
global uniform float water_glow_ms;  // 1 = forward scattering kept on the ray (similarity relation), 0 = all scattering lost (as ported)
global uniform vec4 water_sand;
global uniform vec3 water_amb_ref;   // the scene's ambient colour (env ambient / exposure, nits): the fill's reference (WorldRoot)
global uniform float water_fill_ao;  // 1 = the water's fill goes through Godot's ambient path (SSAO, SSIL, AO occlude it), 0 = emission
const float W_G = 0.9;

vec3 w_G(vec3 k, float L) {
	k = mix(k, k + 2e-4, step(abs(k), vec3(1e-4)));
	return (1.0 - exp(-clamp(k * L, -60.0, 60.0))) / k;
}
// The water's light along a ray (water thread, 5 Dec: looking up from 42 m on the reef wall half the screen blew white):
// the integral over 0..L of T(z0 - dy s) exp(-c s) ds, T(z) = exp(-kA min(z, nz) - kB max(z - nz, 0)), the light profile w_Td /
// w_Tu use (art direction's neutral kA down to water_neutral_z, the water's own kB below). The glow used to grow along the
// ray at kA all the way (exp(kA dy s) from the eye's light): from deep, up toward the surface, blue rose at 0.12 /m where the
// light only rises at 0.04 /m, ~10x too bright at 42 m. Exact for rays that stay above nz (the lagoon: unchanged)
vec3 w_Ip(vec3 c, float z0, float dy, float L, vec3 kA, vec3 kB) {
	float nz = water_neutral_z;
	bool deep0 = z0 > nz || (z0 == nz && dy < 0.0);
	float s1 = (z0 - nz) * dy > 0.0 ? min((z0 - nz) / dy, L) : L;   // where the ray crosses nz (or its end)
	float z1 = z0 - dy * s1;
	vec3 T0 = exp(-kA * min(z0, nz) - kB * max(z0 - nz, 0.0));
	vec3 T1 = exp(-kA * min(z1, nz) - kB * max(z1 - nz, 0.0));
	return T0 * w_G(c - (deep0 ? kB : kA) * dy, s1) + T1 * exp(-min(c * s1, vec3(60.0))) * w_G(c - (deep0 ? kA : kB) * dy, max(L - s1, 0.0));
}
// in-scattered light (nits) along a ray from depth z0 (m under the surface), direction d (y up), length L
vec3 w_glow(vec3 d, float z0, float L) {
	// the haze's own loss: light scattered forward (HG g = W_G) stays on the ray, so the glow builds up to b J / (a + b (1 - g))
	// (the similarity relation), not b J / (a + b) (28 Nov: the far water read navy, the underside's mirror with it)
	vec3 c = water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	// (fog thread 29 Nov, PORTED from Unreal lagoonwater_v55 PHYS_CODE "if (dir.z > 1e-3) Lp = min(Lp, dc / dir.z)", as
	// god_rays.gdshaderinc already does) the water ends at the surface: an upward ray is lit only up to where it leaves it
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;
	// the floor the sand's bounce comes from is never above the ray's deepest point: past the lagoon floor (open water, a drop-off)
	// a downward ray would otherwise integrate an upwelling that grows exp(+Ku) without end: the white void (test level, 28 Nov)
	float H = max(water_y - water_floor_y, z0 + max(-d.y, 0.0) * L + 0.05);
	float muw = max(water_sun_w.y, 0.05);
	vec3 EH = water_es0 * w_Td(H) + water_ek0 * w_Tu(H);
	float ct = dot(d, water_sun_w);
	float ph = (1.0 - W_G * W_G) / (4.0 * PI * pow(1.0 + W_G * W_G - 2.0 * W_G * ct, 1.5));
	float pw = 0.548 * W_G / 0.9;
	float Wd = clamp(0.5 + pw * (-d.y) / (abs(d.y) + 0.118), 0.0, 1.0);
	// sun and sky by the depth profile along the ray (w_Ip); the sand's bounce Eu(z) = EH sand Tu(H) / Tu(z) the same way
	return water_glow_k * water_b * (water_es0 / muw * ph * w_Ip(c, z0, d.y, L, water_kd, water_kd_true)
		+ (water_ek0 * w_Ip(c, z0, d.y, L, water_ku, water_ku_true) * (1.0 - Wd)
		+ EH * water_sand.rgb * w_Tu(H) * w_Ip(c, z0, d.y, L, -water_ku, -water_ku_true) * Wd) / PI);
}
// The open ocean's deep water (no floor under the ray): PORTED from the Unreal open-water tank's deep-water light field
// (openocean_tank_v374 DEEP, drawn by M_OO_Abyss, the water seen looking down into the abyss). The upwelling radiance just
// under the surface is 1.8 Rrs Ed (Rrs defined above the water, x n^2 / t), a little brighter toward the horizontal, dimming
// with depth as Kd; the view fades into it at the beam attenuation c, so the visibility is the real one. Plus the sun's beam
// scattered toward the eye, as w_glow's (HG, through the haze), so the god rays and the sun's glow carry on over the deep.
// Rrs = water_rrs (WaterOptics.optics: Gordon / Lee from the water's own a and bb, the ocean's for open water).
// ocean 0..1: the share of the open ocean's water (sea_top's floor-depth blend, 20-120 m, at the eye), so above and below match
vec3 w_deep_o(vec3 d, float z0, float L, float ocean) {
	vec3 c = water_a + water_b;
	L = d.y > 1e-3 ? min(L, max(z0, 0.0) / d.y) : L;   // the water ends at the surface (as w_glow, Unreal PHYS_CODE)
	float az = 1.0 - abs(d.y);
	vec3 shape = vec3(1.0 + 2.0 * az * az);
	vec3 k = max(c - water_kd * d.y, 0.2 * c);
	vec3 fade = 1.0 - exp(-k * min(L, 1e4));
	vec3 Ed = water_es0 * w_Td(z0) + water_ek0 * w_Tu(z0);
	// the open sea's art levers, as the sea seen from above (sea_top): the same deep water from both sides
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), ocean);
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
	vec3 inf = Ed * 1.8 * rrs * (c + water_kd) / k * shape;
	vec3 ch = water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms);
	float muw = max(water_sun_w.y, 0.05);
	float ct = dot(d, water_sun_w);
	float ph = (1.0 - W_G * W_G) / (4.0 * PI * pow(1.0 + W_G * W_G - 2.0 * W_G * ct, 1.5));
	return water_glow_k * (inf * fade + water_b * water_es0 / muw * ph * w_Ip(ch, z0, d.y, min(L, 1e4), water_kd, water_kd_true));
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
	return (water_es0 * w_Td(H) + water_ek0 * w_Tu(H)) * water_sand.rgb / PI;
}
// irradiance on the flat sand (lux per band)
vec3 w_EH() {
	float H = max(water_y - water_floor_y, 0.05);
	return water_es0 * w_Td(H) + water_ek0 * w_Tu(H);
}

// the water's diffuse light on a surface at depth z (m under the surface) whose normal points up by `up` (0.5 + 0.5 n.y), in nits per
// unit albedo: sky from above exp(-Ku z), the sand's bounce from below (as under_model.py); seabed_surface and ground_surface
vec3 w_fill(float z, float up) {
	float H = max(water_y - water_floor_y, 0.05);
	vec3 ek = water_ek0 * w_Tu(z);
	vec3 eh = water_es0 * w_Td(H) + water_ek0 * w_Tu(H);
	vec3 eu = eh * water_sand.rgb * (w_Tu(max(H, z)) / w_Tu(z));
	return (ek * up + eu * (1.0 - up)) / PI;
}
// Godot's ambient is one colour (water_amb_ref), so the fill's own colour and depth ride in the albedo as a ratio; the direct light
// divides it back out (light()), so the sun and the net are unchanged while SSAO / SSIL / AO now occlude the fill
// Under water with SDFGI on, Godot's ambient is the water's light field at water_zref (look/sky.gdshader under_*), already w_fill(z_ref, up) for
// this normal, so only the depth's own change rides in the albedo (a ratio near 1). Root cause it stands in for: Godot's sky light
// is one field for the whole scene, with no water between it and a point deeper or shallower than z_ref.
global uniform float water_amb_sky;
global uniform float water_zref;
// floored at 1e-6 (water thread, 5 Dec: white halo discs on the deep floor, from 400 m up and from 25 m down over the abyss,
// once the far plane let it draw): the surfaces carry the ratio in ALBEDO and their light() divides it back out (sun / fr).
// Past ~200 m it underflowed toward 0, the divide blew the sun term past half-float range on a few pixels, and the glow spread
// them into discs. At 1e-6 of the shallow fill the floor's own ambient is black either way; the sun term stays exact
vec3 w_fill_ratio(float z, float up) {
	if (water_amb_sky > 0.5) return max(w_fill(z, up) / max(w_fill(water_zref, up), vec3(1e-9)), vec3(1e-6));
	return max(w_fill(z, up) / max(water_amb_ref, vec3(1e-9)), vec3(1e-6));
}
