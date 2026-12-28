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
// A veil of the finest spray, torn off a crest by a gale (0.2.0, 28 Dec 2026; NOAA's photograph of a ship in a gale): no grains, long soft strands down the wind that thin out until the air is clear. c, long_, who as above; worn 0..1; px: a pixel in c's
// units; fine: how many strands (1 a thin veil, 2 a wall of white water); out: how much of the light it takes, how much of its light side shows (its upper edge)
vec2 spray_veil(vec2 c, float long_, float worn, uint who, float px, float fine) {
	vec2 p = vec2(c.x * long_ * 0.42 + float(who & 1023u) * 0.713, c.y); float b = ss_n(p * vec2(0.9, 1.4), who + 21u) - 0.5; p.y += 0.55 * b; p *= fine; px *= fine;
	float n0 = ss_n(p * vec2(1.0, 2.3), who + 22u), n1 = ss_n(p * vec2(2.1, 6.1) + n0, who + 23u), n2 = ss_n(p * vec2(4.7, 15.0) + n1, who + 24u) , n3 = ss_n(p * vec2(11.0, 34.0) + n2, who + 25u);
	float n = 0.33 * n0 + 0.30 * n1 + 0.22 * mix(0.5, n2, 1.0 - smoothstep(0.04, 0.12, px)) + 0.15 * mix(0.5, n3, 1.0 - smoothstep(0.016, 0.05, px)), x = c.x, y = c.y + 0.35 * b;
	float body = exp(-3.4 * y * y) * (1.0 - smoothstep(0.35, 1.0, abs(x))) * smoothstep(1.0, 0.6, abs(c.y));
	return vec2(body * smoothstep(0.42 + 0.16 * worn, 0.84, n + 0.24 * body), clamp(0.5 + 0.9 * y + 0.8 * (n1 - 0.5), 0.0, 1.0));
}
// A veil off the open sea's crests (28 Dec 2026): thick at the lip it left (c.x = -1), torn into tails of their own lengths downwind; no outline of its own. (spray_veil's was a lens: flying by itself over a trough it was a white pad, and its straight strands were a comb)
vec2 spray_tails(vec2 c, float long_, float worn, uint who, float px) {
	vec2 p = vec2(c.x * long_ * 0.42 + float(who & 1023u) * 0.713, c.y); float b = ss_n(p * vec2(0.9, 1.4), who + 21u) - 0.5; p.y += 0.55 * b;
	float n0 = ss_n(p * vec2(1.15, 2.3), who + 22u), n1 = ss_n(p * vec2(2.7, 6.2) + 1.3 * n0, who + 23u), n2 = ss_n(p * vec2(6.4, 14.0) + 1.1 * n1, who + 24u), n3 = ss_n(p * vec2(15.0, 31.0) + 1.1 * n2, who + 25u);
	float n = 0.33 * n0 + 0.30 * n1 + 0.22 * mix(0.5, n2, 1.0 - smoothstep(0.04, 0.12, px)) + 0.15 * mix(0.5, n3, 1.0 - smoothstep(0.016, 0.05, px)), y = c.y + 0.35 * b;
	float e = clamp(0.5 * c.x + 0.5, 0.0, 1.0), far_ = 0.62 + 0.75 * ss_n(vec2(p.x * 0.25 + 9.0, p.y * 3.1), who + 26u);
	float body = exp(-3.0 * y * y) * smoothstep(0.0, 0.16, e) * (1.0 - smoothstep(0.35 * far_, far_, e)) * (1.0 - smoothstep(0.98, 1.0, e)) * smoothstep(1.0, 0.55, abs(c.y));
	return vec2(body * smoothstep(0.38 + 0.14 * worn, 0.90, n + 0.24 * body), clamp(0.5 + 0.9 * y + 0.8 * (n1 - 0.5), 0.0, 1.0));
}
// what a hull throws up, while it is young: lumps in lumps with holes between them, down to crumbs a hand wide; as it wears the wind draws it out into the same strands as a veil. c: x along its way, y across it, -1..1. Out: how thick, how light
// (all strands from the start, it was fur, and as thick at the stern as at the bow, a bank of wool over the whole ship)
vec2 spray_burst(vec2 c, float long_, float worn, uint who, float px) {
	float a = mix(1.0, 0.55, smoothstep(0.15, 0.8, worn)); vec2 p = vec2(c.x * long_ * 0.95 * a + float(who & 1023u) * 0.713, c.y) * 1.5; px *= 1.5;
	vec2 w = vec2(ss_n(p * 1.2, who + 31u), ss_n(p * 1.2 + 5.7, who + 32u)) - 0.5; p += 0.75 * w; vec2 t = vec2(1.0, mix(1.0, 1.5, smoothstep(0.15, 0.8, worn)));
	float n0 = ss_n(p * t * 1.6, who + 33u), n1 = ss_n(p * t * 3.7 + 0.9 * n0, who + 34u), n2 = ss_n(p * t * 8.6 + 0.9 * n1, who + 35u), n3 = ss_n(p * t * 20.0 + n2, who + 36u);
	float n = 0.34 * n0 + 0.26 * n1 + 0.22 * mix(0.5, n2, 1.0 - smoothstep(0.03, 0.09, px)) + 0.18 * mix(0.5, n3, 1.0 - smoothstep(0.012, 0.04, px)), r2 = dot(c, c) + 0.5 * w.x;
	n = 0.5 + (n - 0.5) * (1.0 + 0.45 * smoothstep(0.03, 0.12, px));      // (from far off the fine lumps are under a pixel: what is left is as ragged as before, else it was a dab of paint)
	float body = clamp(1.15 - 1.05 * r2, 0.0, 1.0) * smoothstep(1.0, 0.72, abs(c.x)) * smoothstep(1.0, 0.72, abs(c.y));
	return vec2(body * smoothstep(0.46 + 0.12 * worn, mix(0.66, 0.86, worn), n + 0.26 * (body - 0.5)), clamp(0.5 + 0.45 * c.y + 1.5 * (n0 - 0.5) + 1.1 * (n1 - 0.5), 0.0, 1.0));
}
#endif
