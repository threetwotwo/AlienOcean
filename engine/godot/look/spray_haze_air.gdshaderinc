#ifndef SPRAY_HAZE_AIR_INC
#define SPRAY_HAZE_AIR_INC
// The storm's low haze of spray between the eye and a point (29 Dec 2026, taken out of look/sea_spray_haze so that the sea can lay it over itself). Why the sea does it: the haze is one quad over the whole picture and had to GUESS
// where each look meets the water, from the waves it could read. A wave that breaks (look/white_water) was not among them: above the height of the eye it was taken for sky with 6 km of spray before it, and a straight pale line cut
// through the wave there. The water knows how far off it is. So with white water on, both sea programs lay their own haze and mark their pixels, and the quad draws only where no sea is (sky, ships): no guess, and 40 looks into the waves' maps less a pixel.
// Frames: island (x east, y north, z up). haze = extinction at the still level 1/m, scale height m, Hs m, wind m/s.
float sha_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 32768);
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = h * 747796405u + 2891336453u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	return float(h & 0xFFFFu) / 65535.0;
}
float sha_noise(vec2 p) {
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sha_hash(p), sha_hash(p + vec2(1.0, 0.0)), f.x), mix(sha_hash(p + vec2(0.0, 1.0)), sha_hash(p + vec2(1.0, 1.0)), f.x), f.y);
}
// how much of what lies L metres off along d is lost in spray. z0 = the eye over the still sea, x = where the look ends, wet = it ends on the sea
float spray_haze_share(vec4 hz, float clk, float z0, vec3 d, float L, vec2 x, vec2 wd, bool wet) {
	float H = max(hz.y, 0.5);
	// the spray along the ray: sigma exp(-(z0 + d.z s) / H) summed over s = 0..L
	float k = d.z * L / H;
	float f = abs(k) < 1e-3 ? 1.0 - 0.5 * k : (1.0 - exp(-k)) / k;
	float tau = hz.x * exp(-z0 / H) * L * f;
	// streaks of thicker spray along the wind, riding it, where the view meets the sea near the eye
	if (wet && L < 400.0) {
		vec2 q = vec2(dot(x, wd) - 0.6 * hz.w * clk, dot(x, vec2(-wd.y, wd.x)));
		float n = 0.65 * sha_noise(q / vec2(90.0, 11.0)) + 0.35 * sha_noise(q / vec2(37.0, 4.3) + 17.0);
		tau *= mix(1.0, 0.45 + 1.1 * n, 1.0 - smoothstep(150.0, 400.0, L));
	}
	return 1.0 - exp(-tau);
}
// its light, nits: day = the light on a level face, cs = cosine between the look and the sun
vec3 spray_haze_nits(vec3 day, vec3 sun_lux, float cs, float glow) {
	float ph = (1.0 - 0.36) / (12.566 * pow(max(1.36 - 1.2 * cs, 1e-4), 1.5));
	return day * (0.8 * 0.3183) + sun_lux * glow * min(ph, 1.0) * 0.6;
}
// under an open sky the spray sends on what the air behind it sends: the light of the horizon there (rim, nits), else it lies as a grey strip along it. open_ = how much of the day's light is the sun's own beam
vec3 spray_haze_open(vec3 nits, vec3 rim, vec3 day, vec3 sun_lux, float up) { return mix(nits, rim, clamp(1.6 * dot(sun_lux, vec3(0.333)) * max(up, 0.0) / max(dot(day, vec3(0.333)), 1e-3), 0.0, 1.0)); }
#endif
