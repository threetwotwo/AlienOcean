// Mover shade 0.1.0 (look thread, 14 Dec 2026): how much of the sun a moving caster (fish, the girl) leaves at a point, by its height.
// Two lobes (adapters/godot/mover_shade.gd): the direct beam over water_shade_a.x (tan of its half angle) and the forward-scattered
// share water_shade_t.w over water_shade_a.y. A blocker search finds the casters' mean height h above the point along the beam; each
// lobe is filtered over a disc of radius h x tan(half lobe): contact = hard and dark, a fish 1.3 m up = soft and light, a school = a pool.
// 1 = no mover in the way (and outside the map, or lever off).
#ifdef MS_NO_SHADE
float mover_shade(vec3 wpos, float time_s) { return 1.0; }
#else
global uniform sampler2D water_shade_tex : filter_nearest;
global uniform mat4 water_shade_vp;
global uniform vec4 water_shade_o;
global uniform vec4 water_shade_t;
global uniform vec4 water_shade_a;
vec2 ms_vogel(int i, int n, float rot) {
	float r = sqrt((float(i) + 0.5) / float(n));
	float a = float(i) * 2.39996 + rot;
	return vec2(cos(a), sin(a)) * r;
}
float ms_pcf(vec2 uv, float dr, float r_m, float rot, float bias) {
	float b = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 q = textureLod(water_shade_tex, uv + ms_vogel(i, 10, rot) * r_m * water_shade_a.z, 0.0).rg;
		b += (q.g > 0.5 && dr - q.r > bias) ? 1.0 : 0.0;
	}
	return b / 10.0;
}
float mover_shade(vec3 wpos, float time_s) {
	if (water_shade_o.w < 0.5) return 1.0;
	vec4 c = water_shade_vp * vec4(wpos, 1.0);
	vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5);
	vec2 e = min(uv, 1.0 - uv);
	float fade = smoothstep(0.0, 0.08, min(e.x, e.y));     // the map's rim: movers' shadows fade out 16-32 m off rather than cut
	if (fade <= 0.0) return 1.0;
	float dr = dot(wpos - water_shade_o.xyz, water_shade_t.xyz) - 40.0;   // as the map stores it (mover_shade.gd BACK_M)
	float tm = water_shade_a.w;
	float bias = 0.012;      // only a caster's own slack: what throws a shadow never reads this map, so nothing can shade itself. (It was 3 cm and a texel and a half: a small fish on the sand threw none)
	float rot = 6.2832 * fract(sin(dot(mod(floor(wpos * 800.0), 289.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453 + time_s * 9.7);   // TAA averages the turn (a turn for every millimetre: one a centimetre stood on the sand as tiles beside a small fish)
	// blocker search: over the wide lobe's disc for a caster 3 m up, thickest in the middle: a small fish near the ground covers only a few centimetres of it, and evenly spread
	// (one of ten within 8 cm) the search never met it
	float rs = max(3.0 * water_shade_a.y, 2.0 * tm);
	float sb = 0.0, nb = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 v = ms_vogel(i, 10, rot); vec2 q = textureLod(water_shade_tex, uv + v * length(v) * rs * water_shade_a.z, 0.0).rg;
		if (q.g > 0.5 && dr - q.r > bias) { sb += q.r; nb += 1.0; }
	}
	if (nb < 0.5) return 1.0;
	float h = max(dr - sb / nb, 0.0);
	float fn = ms_pcf(uv, dr, max(h * water_shade_a.x, 1.1 * tm), rot + 1.3, bias);
	float fw = ms_pcf(uv, dr, max(h * water_shade_a.y, 1.1 * tm), rot + 2.6, bias);
	float s = water_shade_t.w;
	return 1.0 - fade * ((1.0 - s) * fn + s * fw);
}
#endif
