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
// The smoke of a breaking crest 0.3.0 (29 Dec 2026, after NOAA's photograph of the OSCAR DYSON in a gale; Gary: "more natural looking", "struggled with sprays"). In it there is not one lump: a torn lip is white and dense in a line, and from there one smooth sheet goes
// off with the wind, wider and fainter, combed into fine lines along its way. What broke ours was that every card carried lumps of its own: cards side by side were a row of cotton balls. So here a card only says how much spray there is where it hangs, and what
// one sees in it is read from the air itself: one field of streaks for the whole sea (air: m along the wind in air that flies with it, m across, m up), the same for all cards. Where they lie over one another they are one sheet.
// c.x -1 the lip .. 1 the end, c.y across it; L m from end to end; w m half its width; m: m a pixel is; across: 1 = seen from the side, 0 = from its end, where it is a low bank as wide as the lip
vec2 spray_smoke(vec2 c, float L, float w, uint who, float m, float across, vec3 air, float gone) {      // gone: how far the crest has let go of it: then it has no dense root any more, only a thin end that trails off (with the root kept it flew on with round white heads, like fingers). Where it begins is torn along the wind's own lines, never a rounded end
	float e = 0.5 * c.x + 0.5, bend = ss_n(vec2(air.x / 11.0, air.y / 3.0), 40u) - 0.5; vec2 q = vec2(air.x, air.z + 0.45 * air.y + 0.9 * bend);
	float g0 = ss_n(vec2(q.x / 5.5, air.y / 2.4), 41u), s0 = ss_n(q / vec2(9.0, 0.75), 42u), s1 = ss_n(q / vec2(5.0, 0.27), 43u), s2 = ss_n(q / vec2(2.6, 0.095), 44u), s3 = ss_n(q / vec2(0.9, 0.034), 45u);
	float comb = 0.40 * s0 + 0.30 * mix(0.5, s1, 1.0 - smoothstep(0.10, 0.30, m)) + 0.19 * mix(0.5, s2, 1.0 - smoothstep(0.035, 0.11, m)) + 0.11 * mix(0.5, s3, 1.0 - smoothstep(0.012, 0.04, m));      // (gusts, and the lines they comb it into)
	float own = ss_n(vec2(float(who & 1023u) * 0.713, 0.5), 46u), reach = mix(0.30, 0.95, own);
	float s = mix(0.60, 0.13 + 0.60 * pow(e, 0.7), across), v = (c.y + 0.42 - 0.55 * pow(e, 0.8) + 0.12 * (g0 - 0.5)) / s, up_ = v > 0.0 ? 0.75 : 1.7;      // (it stands up from the lip and leans over; soft above, its foot clearer)
	gone = smoothstep(0.0, 0.35, gone); float tear = 0.40 * ss_n(vec2(q.x / 7.0, q.y / 0.75), 49u) + 0.34 * mix(0.5, ss_n(vec2(q.x / 4.0, q.y / 0.24), 54u), 1.0 - smoothstep(0.08, 0.24, m)) + 0.26 * mix(0.5, ss_n(vec2(q.x / 2.2, q.y / 0.08), 55u), 1.0 - smoothstep(0.03, 0.08, m)), run = smoothstep(0.0, mix(0.20, 0.70, gone), e - mix(0.42, 0.75, gone) * smoothstep(0.25, 0.75, tear)) * (1.1 * (1.0 - gone) * exp(-6.0 * e) + 0.62 * exp(-2.4 * e / reach)) * (1.0 - smoothstep(0.35, 1.0, e)), bank = 0.42 * exp(-1.5 * c.x * c.x) * smoothstep(1.0, 0.4, abs(c.x));
	float d = exp(-up_ * v * v) * mix(bank, run, across) * smoothstep(1.0, 0.55, abs(c.y)) * (0.45 + 1.1 * g0) * max(1.0 + mix(1.6, 3.4, smoothstep(0.0, 0.5, e)) * (comb - 0.5), 0.05);
	return vec2(1.0 - exp(-3.0 * d), clamp(0.5 + 0.30 * v + 0.9 * (comb - 0.5), 0.0, 1.0));
}
// how high the white wall at a hull stands from place to place: one ragged edge for the whole side, whichever card draws it, tongues a stride and a hand wide that shoot up and are torn off. (Each card had its own round top: a row of bushes)
float spray_top(float s, float z, float top, float t) {
	float n = 0.50 * ss_n(vec2(s / 1.9, z / 3.0 - 0.9 * t), 51u) + 0.32 * ss_n(vec2(s / 0.62, z / 1.3 - 1.9 * t), 52u) + 0.18 * ss_n(vec2(s / 0.21, z / 0.6 - 3.1 * t), 53u), h = top * clamp(0.10 + 1.7 * (n - 0.22), 0.12, 1.15);
	return smoothstep(h, 0.35 * h, z);
}
// what a hull throws up 0.4.0 (29 Dec 2026, after NOAA's picture wea00820, a ship's side in a storm): one smooth white wall, bright and even inside, that ends softly in a fringe of drops too fine to tell apart; then the wind has it, and it is the same sheet as off a crest,
// combed along its way. There is no lump in that picture. (0.3.0 had lumps in lumps with a dark side each: cauliflower. 0.2.0 white flames. 0.1.0 fur.) c: x along its way, y across it, -1..1; air: as for spray_smoke. Out: how thick, how light
vec2 spray_burst(vec2 c, float long_, float worn, uint who, float m, vec3 air) {
	vec2 p = vec2(c.x * long_, c.y) + float(who & 1023u) * 0.713; float n0 = ss_n(p * 1.3, who + 33u), n1 = ss_n(p * 3.1, who + 34u); vec2 q = vec2(air.x, air.z + 0.45 * air.y);
	float g0 = ss_n(vec2(q.x / 5.5, air.y / 2.4), 41u), s0 = ss_n(q / vec2(9.0, 0.75), 42u), s1 = ss_n(q / vec2(5.0, 0.27), 43u), s2 = ss_n(q / vec2(2.6, 0.095), 44u), f0 = ss_n(vec2(air.x + air.y, air.z) / 0.16, 47u), f1 = ss_n(vec2(air.x + air.y, air.z) / 0.055, 48u);
	float comb = 0.46 * s0 + 0.33 * mix(0.5, s1, 1.0 - smoothstep(0.10, 0.30, m)) + 0.21 * mix(0.5, s2, 1.0 - smoothstep(0.035, 0.11, m)), grain = 0.55 * mix(0.5, f0, 1.0 - smoothstep(0.06, 0.18, m)) + 0.45 * mix(0.5, f1, 1.0 - smoothstep(0.02, 0.06, m));
	float old = smoothstep(0.15, 0.75, worn), r2 = c.x * c.x + c.y * c.y + 0.55 * (n0 - 0.5) + 0.25 * (n1 - 0.5), body = exp(-1.3 * max(r2, 0.0)) * smoothstep(1.0, 0.45, abs(c.x)) * smoothstep(1.0, 0.45, abs(c.y));
	float d = body * mix(1.25, 0.48 * smoothstep(1.0, 0.7, worn) * (0.5 + g0), old) * (1.0 + 2.2 * (1.0 - body) * (grain - 0.5)) * max(1.0 + mix(0.5, 1.7, old) * (comb - 0.5), 0.05);
	return vec2(d, clamp(0.55 + 0.28 * c.y + 0.35 * (n0 - 0.5) + mix(0.25, 0.8, old) * (comb - 0.5), 0.0, 1.0));
}
#endif
