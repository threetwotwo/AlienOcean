// The sun map 0.1.0 (water and light thread, 22 Dec 2026; the garden and canyon key frames: "one sun map lights the rock and the shafts"):
// how much of the sun comes through the surface at each spot, x plain sun, seen from above round the eye. Drawn once a frame by
// adapters/godot/sun_map.gd, read by everything the sun lights under water (look/caustics.gdshaderinc sun_places) and by the shafts
// (look/god_rays.gdshaderinc), so a shaft always ends in a bright patch on something. Two parts:
//   the level's own places (its manifest's "sun"): the sun lands on chosen pieces, a little less of it (base) falls elsewhere;
//   what the long waves gather (waves): six long waves, summed and raised to a few bright spots on a wide dim ground, which wander.
// The fine net (water_caus_map, lines 0.3 m apart) is laid over both by the readers.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform vec4 org;                 // centre x, z (Godot, at the still surface), size m, base
uniform vec4 at[16];              // a place: x, z where its sunlight comes through the surface, radius m, gain x plain sun
uniform int n = 0;
uniform float waves = 0.0;        // the long waves' share
uniform float wave_m = 1.5;       // m, the middle one of the six (0.6 to 1.7 x this)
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

void fragment() {
	vec2 e = org.xy + (UV - 0.5) * org.z;
	float g = org.w;
	for (int i = 0; i < n; i++) {
		vec2 d = e - at[i].xy; float a = atan(d.y, d.x);
		// a lobed soft rim, never a drawn circle; the lobes turn slowly (one turn in 1000 s and two)
		float r = at[i].z * (1.0 + 0.14 * sin(3.0 * a + at[i].x + t * 0.0188495559) + 0.09 * sin(5.0 * a + 1.7 * at[i].y - t * 0.0125663706));
		g = max(g, mix(org.w, at[i].w, 1.0 - smoothstep(0.35, 1.0, length(d) / r)));
	}
	vec4 b = beams(vec2(e.x, -e.y));
	COLOR = vec4(g * (1.0 + waves * b.x), b.yz, b.w);
}
