// The sun map 0.1.0 (water and light thread, 22 Dec 2026; the garden and canyon key frames: "one sun map lights the rock and the shafts"):
// how much of the sun comes through the surface at each spot, x plain sun, seen from above round the eye. Drawn once a frame by
// adapters/godot/sun_map.gd, read by everything the sun lights under water (look/caustics.gdshaderinc sun_places) and by the shafts
// (look/god_rays.gdshaderinc), so a shaft always ends in a bright patch on something. Two parts:
//   the level's own places (its manifest's "sun"): the sun lands on chosen pieces, a little less of it (base) falls elsewhere;
//   what the long waves gather (waves): six long waves, summed and raised to a few bright spots on a wide dim ground, which wander.
//   broad soft gaps of full sun (clouds), a share of it taken between them, so that one group stands in the light and the next in shade.
// The fine net (water_caus_map, lines 0.3 m apart) is laid over both by the readers.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform vec4 org;                 // centre x, z (Godot, at the still surface), size m, base
uniform vec4 at[16];              // a place: x, z where its sunlight comes through the surface, radius m, gain x plain sun
uniform float sunny[16];         // how far a place keeps the shade between the gaps off itself (0 = not at all; below 0 = how far it holds that shade on itself)
uniform int n = 0;
uniform float waves = 0.0;        // the long waves' share
uniform float wave_m = 1.5;       // m, the middle one of the six (0.6 to 1.7 x this)
uniform float clouds = 0.0;       // the share of the sun taken between the gaps
uniform float cloud_m = 16.0;     // m, how far the gaps lie apart, about
uniform vec2 cloud_edge = vec2(-0.45, 0.35);   // where a gap begins and where it is whole: higher = fewer gaps, closer together = harder rims
uniform vec2 cloud_at = vec2(0.0);   // where one gap stands at that moment (at the still surface)
uniform float cloud_shift = 0.0;     // s, when it stands there
uniform float cloud_sand = 1.0;      // how much of that shade open sand gets, away from the reefs (1 = as much as they do)
uniform sampler2D reefs : filter_linear, repeat_disable;   // the level from above: 1 on its rock, 0 on open sand
uniform vec4 reefs_at = vec4(0.0);   // its corner x, z and size in m; w 0 = none
uniform vec4 lean = vec4(0.0);       // how far the sun that comes in here lands from here: on the level's floor (xy), on a reef 4 m high (zw)
float reef(vec2 w) { vec2 u = (w - reefs_at.xy) / reefs_at.z; return all(greaterThan(u, vec2(0.0))) && all(lessThan(u, vec2(1.0))) ? texture(reefs, u).r : 0.0; }
uniform float t = 0.0;            // s, the drawn sea's clock (it wraps at 1000 s: whole turns below)

// x: what they gather, its mean over e 0; yz: the slope of those same waves (island x, y; root mean square 1), for the surface seen from below,
// so the bright windows overhead belong to the patches on the sand. rad / m, own rates x 0.35: they wander, they do not flicker
const vec4 K[6] = {vec4(4.728, 1.005, 384.0, 0.0), vec4(3.095, -2.418, 346.0, 1.7), vec4(1.077, 3.127, -317.0, 4.1), vec4(0.474, -2.690, 288.0, 2.6),
	vec4(1.768, 1.382, -261.0, 5.3), vec4(1.756, -0.373, 234.0, 0.4)};
vec4 beams(vec2 e) {
	e *= 2.1 / wave_m;
	float x = 0.0; vec2 g = vec2(0.0);
	for (int i = 0; i < 6; i++) { float a = dot(K[i].xy, e) + K[i].z * t * 0.0062831853 + K[i].w; x += sin(a); g += K[i].xy * cos(a); }
	return vec4(min(exp(0.52 * x - 0.405), 3.2) - 0.97, g / 5.72, x / 1.732);
}

// five long waves of light and shade that all peak at cloud_at when t = cloud_shift and drift the same way, slowly, whole turns in the clock's 1000 s. 1 = in a gap, 0 = between
const vec3 C[5] = {vec3(0.94, 0.34, 17.0), vec3(-0.42, 0.91, -13.0), vec3(0.55, -0.83, 11.0), vec3(1.28, 0.62, 23.0), vec3(-0.31, 1.45, -19.0)};   // x, z in turns / cloud_m, turns in 1000 s
float gap(vec2 e) {
	e = (e - cloud_at) * 6.2831853 / cloud_m;
	float x = 0.0; for (int i = 0; i < 5; i++) x += cos(dot(C[i].xy, e) - C[i].z * (t - cloud_shift) * 0.0062831853);
	return smoothstep(cloud_edge.x, cloud_edge.y, x / 5.0);
}

void fragment() {
	vec2 e = org.xy + (UV - 0.5) * org.z;
	float g = org.w, open = 0.0, shut = 0.0;
	for (int i = 0; i < n; i++) {
		vec2 d = e - at[i].xy; float a = atan(d.y, d.x);
		// a lobed soft rim, never a drawn circle; the lobes turn slowly (one turn in 1000 s and two)
		float r = at[i].z * (1.0 + 0.14 * sin(3.0 * a + at[i].x + t * 0.0188495559) + 0.09 * sin(5.0 * a + 1.7 * at[i].y - t * 0.0125663706));
		float in_it = 1.0 - smoothstep(0.35, 1.0, length(d) / r);
		g = max(g, mix(org.w, at[i].w, in_it)); open = max(open, sunny[i] * in_it); shut = max(shut, -sunny[i] * in_it);
	}
	vec4 b = beams(vec2(e.x, -e.y));
	float some = clouds;      // shade nothing throws reads as a stain on open sand; among corals it parts one group from the next
	if (cloud_sand < 1.0 && reefs_at.w > 0.5) some *= mix(cloud_sand, 1.0, max(reef(e - lean.xy), reef(e - lean.zw)));
	if (clouds > 0.0) g *= 1.0 - some * (1.0 - max(gap(e) * (1.0 - shut), open));
	COLOR = vec4(g * (1.0 + waves * b.x), b.yz, b.w);
}
