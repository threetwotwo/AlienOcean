// The sun under water at a lit point 0.1.0 (look thread, 28 Nov 2026): one copy for every surface the sun lights under water
// (seabed, ground, creatures). The key light arrives pre-attenuated to water_zref (WorldRoot); this corrects its beam to the point's
// own depth (exp(-Kd (z - z_ref))) and lays the light net on it (look/caustics.gdshaderinc, Unreal lagoonwater v98: mean ~1, by
// depth, slid by the refracted sun). Needs water_physics.gdshaderinc and caustics.gdshaderinc included first.
// the size of a screen pixel on a surface at wpos, m (the net's reader widens its taps over it)
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/mover_shade.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
float sun_under_pixel_m(vec3 wpos, mat4 inv_view, mat4 proj, vec2 viewport) {
	return length(wpos - inv_view[3].xyz) * 2.0 / (abs(proj[1][1]) * viewport.y);
}
// a light's factor at a lit point: the sky's key (directional) as sun_under, any local light as w_lamp_k
// The net's contrast fades on faces the sun grazes (walls, cave sides): the pattern stretches by 1 / N.L there and the sun's
// spread smears it into streaks, so a near-vertical wall gets the soft mean light, not hard drips (level tool caves, 12 Dec).
float caus_face(float ndl) { return smoothstep(0.05, 0.6, ndl); }
// style A (round A1): the net fades with distance from the eye (v7c: crisp at the feet, calm beyond). x, y: from and to, m; z: what is left (CausticsMap.FAR)
global uniform vec3 water_net_far;
float caus_far(float dist) { return water_style > 0.5 && water_style < 1.5 ? mix(1.0, water_net_far.z, smoothstep(water_net_far.x, water_net_far.y, dist)) : 1.0; }
// v8 lever (brief 13 Dec: "one lit pool 4 m wide per view, caustics at half strength elsewhere"; AO_POOLS records): the net at full
// strength (x pool_inside, 1.35) inside the authored pools, water_caus_pool0.w (0.5) of it elsewhere. A lobed, soft rim (not a drawn circle)
float caus_pool1(vec3 p, vec4 q) {
	if (q.z <= 0.0) return 0.0;
	vec2 d = p.xz - q.xy;
	float a = atan(d.y, d.x);
	float r = q.z * (1.0 + 0.12 * sin(3.0 * a + q.x) + 0.08 * sin(5.0 * a + 1.7 * q.y));
	return 1.0 - smoothstep(0.5, 1.0, length(d) / r);
}
float caus_pool(vec3 p) {
	if (water_caus_pool0.z <= 0.0) return 1.0;
	return mix(water_caus_pool0.w, max(water_caus_pool1.w, 1.0), max(caus_pool1(p, water_caus_pool0), caus_pool1(p, water_caus_pool1)));   // pool1.w: the net's gain inside (bigger, readable ribbons)
}
#ifndef SUN_POS
#define SUN_POS(p) (p)      // (where the water is asked for: a thing that waves bare is in the air below the still level too, look/wet.gdshaderinc)
#endif
#define LIGHT_UNDER(wpos, px, t, k) (LIGHT_IS_DIRECTIONAL ? sun_under(SUN_SCREEN(wpos), SUN_POS(wpos), px, t, (k) * caus_face(dot(NORMAL, LIGHT)) * caus_far(length((wpos) - INV_VIEW_MATRIX[3].xyz)) * caus_pool(wpos)) : lamp_under(wpos, px, t, k))
// a local light (sandbox thread, 11 Dec): over an enclosed water (an aquarium's lamps over its tank) it comes down through the
// still surface like the sun: dimmed by Kd with depth and carrying the light net under that surface; anywhere else w_lamp_k
vec3 lamp_under(vec3 wpos, float pixel_m, float time_s, float net_k) {
#ifdef AO_WATER_BOX
	float lv = w_box_level(wpos);
	if (lv < -1e8) return w_lamp_k(wpos);
	float z = max(lv - wpos.y, 0.0);
	return w_Td(z) * caustic_lamp(wpos, z, vec3(0.0, 1.0, 0.0), pixel_m, time_s, net_k);
#else
	return w_lamp_k(wpos);
#endif
}
// lever AO_SUN_WARM_SAND (look thread 19 Dec): Gary's warm sand (14 Dec, AO_SAND_WARM) is carried by the sun's tint, so every sunlit
// rock and reef top took it too (critics: lit tops b* +8..+12 on lilac-grey paint). A material's share of the tint: 1 = all (today);
// DressCell / ReefCell set 0 in style A (default since blind pair gsunw, 19 Dec; AO_SUN_WARM_SAND=0 = old), so the warmth stays the sand's
uniform float sun_tint_k = 1.0;
// seen: what the screen pass already knows about this point (SUN_SCREEN), or vec4(0.0) = work it out here
vec3 sun_under(vec4 seen, vec3 wpos, float pixel_m, float time_s, float net_k) {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = w_sun_at(z);
	float cs = caustic_sun_seen(seen, wpos, water_y - wpos.y, water_sun_w, pixel_m, time_s, net_k);
	corr *= mix(vec3(1.0), water_lit_tint, sun_tint_k);   // v8 lever: cream sunlight (1 = today); sun_tint_k: this material's share of it
#ifndef MS_NO_SHADE
#ifdef SUN_OWN
	corr *= seen.a > 0.5 ? sun_seen_shade(seen.b) : mover_shade(wpos, time_s);
#else
	corr *= seen.a > 0.5 ? sun_seen_shade(seen.b) : 1.0;
#endif
#endif
	// lever AO_MOVER_SHADE: movers' shadows, darkness by caster height (look/mover_shade.gdshaderinc)
	if (water_net_hue > 0.0 && seen.a > 0.5) {      // the lines' coloured edges: the same light, parted. On the sand alone, as its warmth is (sun_tint_k): over a coral's bumps they read as an orange stain (26 Dec)
		float h = sun_seen_hue(seen.b) * sun_tint_k, s = caustic_share(z, net_k), top = caustic_top(z);
		corr *= vec3(caustic_at(seen.r * (1.0 + h), s, top), caustic_at(seen.r, s, top), caustic_at(seen.r * (1.0 - h), s, top)) / max(caustic_at(seen.r, s, top), 0.05);
	}
	if (water_style > 0.5 && water_style < 1.5) return corr * cs * mix(vec3(1.0), vec3(1.08, 1.0, 0.86), clamp(cs - 1.0, 0.0, 1.0));   // style A: warm bright ribbons (v7c), the mean unchanged in shade
	return corr * cs;
}
