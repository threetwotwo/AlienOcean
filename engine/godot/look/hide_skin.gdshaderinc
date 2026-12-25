// Hide 0.1.0 (animals' stories thread, 25 Dec 2026): the skin of a big shark. Its paint lies on the mesh's corners, a hand apart, and read as a blurred picture beside grained stone and sand (two blind
// judges on the First Cave's key frame). A shark's skin is sandpaper: millions of tiny teeth that lie back toward the tail. From some metres off one sees that as a fine grain drawn out along the body, an
// uneven border between dark back and pale belly, and a broad silky sheen where the light grazes it; never as wet gloss.
// p = the place on the straight body in metres (it stays with the skin while the body bends), high = 1 on the back, 0 on the belly. What is finer than a pixel fades out before it can shimmer.
// Off unless hide_k (look/program_fit.gd leaves it out of every other material).
uniform float hide_k : hint_range(0.0, 1.0) = 0.0;

float hide_hash(vec3 i) { i = fract(i * 0.3183099 + vec3(0.71, 0.113, 0.419)); i *= 17.0; return fract(i.x * i.y * i.z * (i.x + i.y + i.z)); }
float hide_noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hide_hash(i), hide_hash(i + vec3(1, 0, 0)), f.x), mix(hide_hash(i + vec3(0, 1, 0)), hide_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hide_hash(i + vec3(0, 0, 1)), hide_hash(i + vec3(1, 0, 1)), f.x), mix(hide_hash(i + vec3(0, 1, 1)), hide_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// c = the paint, n = the normal and v = the place in view space; px = a pixel's size on the skin, m
void hide_skin(vec3 p, float high, vec3 v, float px, inout vec3 c, inout vec3 n) {
	float wide = hide_noise(p * vec3(8.0, 8.0, 5.0)), small = hide_noise(p * vec3(34.0, 34.0, 19.0)), grain = hide_noise(p * vec3(150.0, 150.0, 60.0));
	float ks = 1.0 - smoothstep(0.008, 0.026, px), kg = 1.0 - smoothstep(0.0022, 0.0065, px);
	float back = smoothstep(0.38, 0.62, high + 0.16 * (wide - 0.5) + 0.12 * ks * (small - 0.5));
	c *= (1.2 - 0.6 * back) / (1.2 - 0.6 * high);      // the same back and belly as the mesh's paint, with a border one can see
	c *= 1.0 + back * (0.10 * (wide - 0.5) + 0.07 * ks * (small - 0.5)) + 0.20 * kg * (grain - 0.5);
	float h = 0.0010 * ks * small + 0.0008 * kg * grain;      // m
	vec3 dx = dFdx(v), dy = dFdy(v), r1 = cross(dy, n), r2 = cross(n, dx); float det = dot(dx, r1);
	n = normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
// The teeth's sheen under the sun: broad, strongest where the light grazes; x light / PI
float hide_sheen(vec3 n, vec3 l, vec3 v) {
	vec3 b = normalize(l + v); float d = max(dot(n, b), 0.0), f = pow(1.0 - max(dot(v, b), 0.0), 5.0);
	return (0.05 + 0.6 * f) * pow(d, 14.0) * 2.2 * smoothstep(0.0, 0.2, dot(n, l));
}
