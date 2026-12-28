#ifndef SPRAY_SHREDS
#define SPRAY_SHREDS
// How fine spray looks on its card (bubble and splash thread, 28 Dec 2026): shreds drawn out along its way, that wear through and come apart into grains, each a drop or a few. Used by what a body throws (look/splash_mist)
// and by what the wind tears off the crests (look/sea_spray): one storm, one kind of water. Before, the wind's was sixteen painted puffs: cotton.
float ss_rnd(vec2 i, uint who) { uint h = (uint(int(i.x) + 4096) * 1597334677u) ^ (uint(int(i.y) + 4096) * 3812015801u) ^ (who * 2654435761u); h ^= h >> 16u; h *= 2246822519u; h ^= h >> 13u; h *= 3266489917u; h ^= h >> 16u; return float(h >> 8u) / 16777216.0; }
float ss_n(vec2 p, uint who) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(ss_rnd(i, who), ss_rnd(i + vec2(1.0, 0.0), who), f.x), mix(ss_rnd(i + vec2(0.0, 1.0), who), ss_rnd(i + vec2(1.0, 1.0), who), f.x), f.y); }
// c: place on the card, x along its way, y across, -1..1; long: how many times longer than wide; R: m half its width; worn 0..1; thick: how much there is of it. Out: how much of the light it takes, how much of its own light side shows
vec2 spray_shreds(vec2 c, float long_, float R, float worn, float thick, uint who) {
	vec2 p = vec2(c.x * long_ * 0.55, c.y) + float(who & 255u) * 0.37;
	float n0 = ss_n(p * 1.7, who), n1 = ss_n(p * 3.9 + 3.0 * n0, who + 5u), n2 = ss_n(p * 9.0 + 2.0 * n1, who + 9u), n3 = ss_n(p * 21.0, who + 13u), n = 0.40 * n0 + 0.30 * n1 + 0.19 * n2 + 0.11 * n3;
	float r2 = dot(c, c) + 0.55 * (n0 - 0.5), dens = clamp(1.0 - r2, 0.0, 1.0) * 1.1 + (n - 0.52) * 2.1 - 1.15 * worn * worn - 0.25 * worn; if (dens <= 0.0) return vec2(0.0);
	vec2 g = c * R * vec2(long_, 1.0) / max(1.0, R * 1.2) + float(who & 63u); float grain = smoothstep(0.30, 0.74, 0.45 * ss_n(g * vec2(22.0, 30.0), who + 17u) + 0.35 * ss_n(g * vec2(53.0, 71.0), who + 23u) + 0.20 * n3), fine = clamp(1.1 * worn + 0.08, 0.0, 1.0);
	float a = 1.0 - exp(-1.9 * dens * thick * (1.0 - 0.45 * worn) * mix(1.0, 1.75 * grain, fine));
	return vec2(a * smoothstep(1.0, 0.7, max(abs(c.x), abs(c.y))), clamp(0.9 * (n1 - 0.5) + 0.35 * (1.0 - dens), -0.5, 1.0));
}
// A veil off the open sea's crests (28 Dec 2026): thick at the lip it left (c.x = -1), torn into tails of their own lengths downwind; no outline of its own. From a strong breeze to a near gale; above that the crests smoke (spray_smoke)
vec2 spray_tails(vec2 c, float long_, float worn, uint who, float px) {
	vec2 p = vec2(c.x * long_ * 0.42 + float(who & 1023u) * 0.713, c.y); float b = ss_n(p * vec2(0.9, 1.4), who + 21u) - 0.5; p.y += 0.55 * b;
	float n0 = ss_n(p * vec2(1.15, 2.3), who + 22u), n1 = ss_n(p * vec2(2.7, 6.2) + 1.3 * n0, who + 23u), n2 = ss_n(p * vec2(6.4, 14.0) + 1.1 * n1, who + 24u), n3 = ss_n(p * vec2(15.0, 31.0) + 1.1 * n2, who + 25u);
	float n = 0.33 * n0 + 0.30 * n1 + 0.22 * mix(0.5, n2, 1.0 - smoothstep(0.04, 0.12, px)) + 0.15 * mix(0.5, n3, 1.0 - smoothstep(0.016, 0.05, px)), y = c.y + 0.35 * b;
	float e = clamp(0.5 * c.x + 0.5, 0.0, 1.0), far_ = 0.62 + 0.75 * ss_n(vec2(p.x * 0.25 + 9.0, p.y * 3.1), who + 26u);
	float body = exp(-3.0 * y * y) * smoothstep(0.0, 0.16, e) * (1.0 - smoothstep(0.35 * far_, far_, e)) * (1.0 - smoothstep(0.98, 1.0, e)) * smoothstep(1.0, 0.55, abs(c.y));
	return vec2(body * smoothstep(0.38 + 0.14 * worn, 0.90, n + 0.24 * body), clamp(0.5 + 0.9 * y + 0.8 * (n1 - 0.5), 0.0, 1.0));
}
// The smoke of a breaking crest (29 Dec 2026, after NOAA's photograph of the OSCAR DYSON in a gale and Gary: "more natural looking"): one soft mist, white where it stands on the lip, trailing off in a long faint tail. No strands, no outline: it is seen through
// everywhere. c.x -1 the lip .. 1 the end; L m from end to end; w m half its width; m: m a pixel is. The lumps ride in the air (they are measured from the end that flies with the wind), so they stream away from the lip and are never stretched as the smoke grows longer
vec2 spray_smoke(vec2 c, float L, float w, uint who, float m, float across) {      // across: 1 = seen from the side, 0 = from its end, where it is a low bank as wide as the lip
	float e = 0.5 * c.x + 0.5, y = c.y * w; vec2 p = vec2((e - 1.0) * L + float(who & 1023u) * 0.713, y); float b = ss_n(p * vec2(0.30, 0.45), who + 41u) - 0.5; p.y += 0.6 * w * b * (0.3 + e);
	float n0 = ss_n(p * vec2(0.50, 0.85), who + 42u), n1 = ss_n(p * vec2(1.20, 2.0) + n0 * vec2(1.0, 0.6), who + 43u), n2 = ss_n(p * vec2(2.9, 4.6) + n1 * vec2(1.0, 0.6), who + 44u), n3 = ss_n(p * vec2(7.0, 11.0) + n2, who + 45u), n4 = ss_n(p * vec2(17.0, 25.0), who + 46u);
	float n = 0.36 * n0 + 0.29 * n1 + 0.18 * mix(0.5, n2, 1.0 - smoothstep(0.12, 0.4, m)) + 0.10 * mix(0.5, n3, 1.0 - smoothstep(0.05, 0.16, m)) + 0.07 * mix(0.5, n4, 1.0 - smoothstep(0.02, 0.07, m));
	// narrow where it leaves the lip, wider and wider downwind; it thickens over its first quarter (a lip is no wall: ended at once it was a row of round white heads), then thins
	float s = mix(0.55, 0.16 + 0.62 * sqrt(e), across), v = (c.y + 0.24 - 0.30 * e + 0.6 * b * (0.25 + e)) / s, reach = 0.45 + 0.75 * ss_n(vec2(p.x * 0.2, p.y * 0.8), who + 47u);
	float run = smoothstep(0.0, 0.24, e + 0.22 * (n1 - 0.5)) * (1.15 * exp(-4.5 * e) + 0.55 * exp(-1.8 * e / reach)) * (1.0 - smoothstep(0.45, 1.0, e)), bank = 0.55 * exp(-2.6 * c.x * c.x) * smoothstep(1.0, 0.5, abs(c.x));
	float d = exp(-1.5 * v * v) * mix(bank, run, across) * smoothstep(1.0, 0.6, abs(c.y));
	return vec2(0.80 * (1.0 - exp(-1.25 * d * pow(max(3.6 * (n - 0.30 - 0.10 * e), 0.0), 1.5))), clamp(0.5 + 0.35 * v + 1.0 * (n - 0.5), 0.0, 1.0));
}
// what a hull throws up, while it is young (0.3.0, 29 Dec 2026, after NOAA's picture wea00820: a ship's side in a storm): a white wall of drops, soft at its edge and grained all through, lumps in lumps, thinner between them but nowhere cut out. c: x along its way,
// y across it, -1..1. Out: how thick, how light
// (0.2.0 bent its lumps further than their own size and cut them off at one level: white flames licking up the ship's side. 0.1.0, all strands from the start, was fur)
vec2 spray_burst(vec2 c, float long_, float worn, uint who, float px) {
	vec2 p = vec2(c.x * long_ * 0.95 * mix(1.0, 0.6, smoothstep(0.15, 0.8, worn)) + float(who & 1023u) * 0.713, c.y) * 1.5; px *= 1.5;
	vec2 w = vec2(ss_n(p * 1.1, who + 31u), ss_n(p * 1.1 + 5.7, who + 32u)) - 0.5; p += 0.28 * w;
	float n0 = ss_n(p * 1.3, who + 33u), n1 = ss_n(p * 3.1 + 0.4 * n0, who + 34u), n2 = ss_n(p * 7.3 + 0.4 * n1, who + 35u), n3 = ss_n(p * 17.0, who + 36u), n4 = ss_n(p * 41.0, who + 37u);
	float n = 0.28 * n0 + 0.26 * n1 + 0.20 * mix(0.5, n2, 1.0 - smoothstep(0.04, 0.12, px)) + 0.15 * mix(0.5, n3, 1.0 - smoothstep(0.016, 0.05, px)) + 0.11 * mix(0.5, n4, 1.0 - smoothstep(0.007, 0.022, px)), r2 = dot(c, c) + 0.9 * w.x;
	// full inside and torn only at its edge: the lumps eat into it from outside, so it stays one wall, not a cluster of balls; inside they only shade it
	float body = exp(-1.7 * max(r2, 0.0)) * smoothstep(1.0, 0.6, abs(c.x)) * smoothstep(1.0, 0.6, abs(c.y)), fill = smoothstep(0.10, 0.95, 1.25 * body + 1.5 * (n - 0.52) - 0.10 * worn) * smoothstep(0.0, 0.25, body);
	return vec2(1.15 * fill * (0.75 + 0.7 * (n - 0.5)), clamp(0.5 + 0.40 * c.y + 0.8 * (n0 - 0.5) + 0.8 * (n1 - 0.5) + 0.5 * (n2 - 0.5), 0.0, 1.0));
}
// and when it is old: the same water as haze, drawn out a little by the wind, going by getting thinner everywhere
vec2 spray_haze(vec2 c, float long_, float worn, uint who, float px) {
	vec2 p = vec2(c.x * long_ * 0.62 + float(who & 1023u) * 0.713, c.y) * 1.3; px *= 1.3; float b = ss_n(p * vec2(0.8, 1.1), who + 51u) - 0.5; p.y += 0.35 * b;
	float n0 = ss_n(p * vec2(1.0, 1.35), who + 52u), n1 = ss_n(p * vec2(2.4, 3.3) + 0.5 * n0, who + 53u), n2 = ss_n(p * vec2(5.6, 7.6) + 0.5 * n1, who + 54u), n3 = ss_n(p * vec2(13.0, 17.0), who + 55u);
	float n = 0.38 * n0 + 0.30 * n1 + 0.19 * mix(0.5, n2, 1.0 - smoothstep(0.05, 0.14, px)) + 0.13 * mix(0.5, n3, 1.0 - smoothstep(0.02, 0.06, px)), r2 = c.x * c.x + (c.y + 0.35 * b) * (c.y + 0.35 * b) * 1.2;
	float body = exp(-2.0 * r2) * smoothstep(1.0, 0.5, abs(c.x)) * smoothstep(1.0, 0.5, abs(c.y));
	return vec2(0.62 * body * smoothstep(0.0, 1.0, 1.05 * body + 1.5 * (n - 0.47 - 0.12 * worn)), clamp(0.5 + 0.4 * c.y + 0.7 * (n1 - 0.5), 0.0, 1.0));
}
#endif
