#ifndef SEA_FOAM_LACE
#define SEA_FOAM_LACE
// Sea foam as lace 0.4.0 (0.4.0, 29 Dec: the open sea's foam lies in streaks down the wind again, foam_streaks; the lace is left to what a body beats white) (bubble and splash thread, 28 Dec 2026). Gary: "10/10 sea foam too. For wakes or floating things", "Use real life references for all effects".
// The US Weather Service's photographs of force 9 to 11 (plans/bubbles_dec27/storm/REAL_STORM.md) show no sheets: near black water, and on it threads and small lace, gathered in loose chains that hang down the waves
// along the wind. Water turns over all the time; where it comes up it sweeps the bubbles aside, where it goes down it leaves them, so foam lies in LINES round open cells, big cells with smaller ones in between them. So here:
//   sl_line   the lines round the cells of one size: where a noise passes zero. A pixel holds as much of a line as it covers (box filter over fwidth), so a thread far away is faint, never a row of dots
//   sl_wall   the walls between open cells, thick where three meet: froth
//   foam_lace the chains (lines 8 m apart, long down the wind), and in and round them lines 2.3 m apart and froth of cells of .9 and .27 m, each as wide as there is foam. Much foam closes the cells to white, little leaves threads
// Include after sea_foam_shade's noise (sf_vn, sf_vs).
float sl_line(float n, float w) {      // n: the noise, w: half the line's width in the same measure. Out: the share of this pixel it covers
	float f = max(fwidth(n), 1e-4), a = clamp((min(w, n + 0.5 * f) - max(-w, n - 0.5 * f)) / f, 0.0, 1.0);
	return mix(a * smoothstep(0.12, 0.50, 2.0 * w / f), clamp(1.1 * w, 0.0, 1.0), smoothstep(0.7, 1.6, f));      // (cells smaller than the pixel: their mean. A hair far thinner than a pixel is not drawn: it came out as a row of dots)
}
// x: m, x along the wind, y across. c: how much foam the water carries here, 0..1. fp: a pixel on the water, m. size: 1 for the open sea, less for small things. along: how much longer than wide the chains are. gather: how far the wind has drawn it into
// chains, 1 the open sea, less for foam just made. Out: cover, how thick it lies
// the walls between open cells: how far this spot is from the nearest one, in cells (0 on it). Where three cells meet the wall is thick, as in a real froth; that is what a drawn squiggle has not
float sl_cells(vec2 p, uint seed) {
	vec2 fl = floor(p), f = p - fl; ivec2 ip = ivec2(fl); float a = 8.0, b = 8.0;
	for (int k = 0; k < 9; k++) {
		ivec2 g = ivec2(k % 3 - 1, k / 3 - 1); uint h = sf_hash(ip + g, seed); vec2 d = vec2(g) + 0.08 + 0.84 * vec2(float(h & 0xFFFFu), float(h >> 16u)) / 65535.0 - f; float l = length(d) * (0.82 + 0.36 * float((h * 747796405u) >> 16u) / 65535.0);
		if (l < a) { b = a; a = l; } else if (l < b) b = l;
	}
	return b - a;
}
float sl_wall(float n, float w) { float f = max(fwidth(n), 1e-4), a = clamp((w - n) / f + 0.5, 0.0, 1.0) * clamp((w + 0.5 * f) / f, 0.0, 1.0); return mix(a, clamp(2.2 * w, 0.0, 1.0), smoothstep(0.35, 0.9, f)); }
float sl_chain(float n, float w) { float f = fwidth(n), v = w * w + 0.35 * f * f; return exp(-n * n / v) * w / sqrt(v); }      // the same for a soft band w wide: what the pixel is too long for spreads and fades
// a heap of white water: domes against domes, dark where they meet. 0 in the creases, 1 on top
float sl_puff(vec2 p, uint seed) {
	vec2 fl = floor(p), f = p - fl; ivec2 ip = ivec2(fl); float m = 0.0;
	for (int k = 0; k < 9; k++) {
		ivec2 g = ivec2(k % 3 - 1, k / 3 - 1); uint h = sf_hash(ip + g, seed); vec2 d = vec2(g) + vec2(float(h & 0xFFFFu), float(h >> 16u)) / 65535.0 - f; float r = 0.55 + 0.60 * float((h * 747796405u) >> 16u) / 65535.0;
		m = max(m, 1.0 - dot(d, d) / (r * r));
	}
	return m;
}
vec2 foam_lace(vec2 x, float c, float fp, float size, float along, float gather, vec2 rim) {      // rim: how near the edge of its heap this spot is (0 inside, 1 at the edge), how freshly it broke
	x /= size; fp /= size;
	vec2 b = vec2(sf_vs(x / vec2(19.0, 11.0) + 3.1, 51u), sf_vs(x / vec2(19.0, 11.0) + 17.7, 52u)), s = vec2(sf_vs(x / 2.9 + 5.3, 53u), sf_vs(x / 2.9 + 23.9, 54u)), t = vec2(sf_vs(x / 0.62 + 1.9, 55u), sf_vs(x / 0.62 + 9.4, 56u)), u = vec2(sf_vs(x / 0.21 + 4.4, 65u), sf_vs(x / 0.21 + 8.3, 66u)) * (1.0 - smoothstep(0.08, 0.3, fp));
	vec2 q = x + vec2(3.0, 2.6) * b + 0.36 * s + 0.085 * t + 0.03 * u;      // (bent, never folded: bent further than its own size a pattern runs in long smooth loops, and foam looked like something poured)
	// the chains: foam a chain's width from its line, less and less beside it; along it thick places and gaps
	float n0 = sf_vs(q / vec2(8.0 * along, 8.0), 57u), n1 = sf_vs((q + 0.25 * s) / vec2(4.1 * along, 4.1) + 7.7, 58u), gap = sf_vn(q / vec2(5.2, 2.6) + 1.2, 67u), chain = max(sl_chain(n0, 0.05 + 0.20 * gap), 0.8 * sl_chain(n1, 0.03 + 0.15 * (1.0 - gap)));
	float grain = sf_vn(q / vec2(1.7, 1.1) + 2.2, 59u), full = smoothstep(0.62, 1.0, c);      // (full: just broken, white from edge to edge)
	float h = clamp(c * mix(mix(0.42 + 0.62 * grain, 0.16 + 1.05 * chain * (0.30 + 1.15 * grain), gather), 1.20, full), 0.0, 1.25);
	// 0.3.0 what has just fallen over is a heap of drops and froth, lump on lump down to a hand's width, with dark water in its pits; and every edge of the foam, thick or thin, is frayed by the same lumps
	// (0.2.0 drew it as rolls: long smooth curves, like cream, and they stretched like jelly as the wave went under them. Gary: "the foam/crests seem to be wobbly/jiggly")
	float apron = rim.x;      // (toward its edge a heap runs out: thinner, greyer, more and more pits, then crumbs. Without it a whitecap was cut out of paper)
	float roll = 0.5, up = 0.5, pit = 0.5;
	if (h > 0.02) {
		vec2 o = x + 0.05 * t + 0.012 * u; float k1 = 1.0 - smoothstep(0.30, 0.9, fp), k2 = 1.0 - smoothstep(0.11, 0.32, fp), k3 = 1.0 - smoothstep(0.04, 0.12, fp), k4 = 1.0 - smoothstep(0.015, 0.045, fp);
		float p1 = k1 > 0.0 ? mix(0.55, sl_puff(o / vec2(1.7, 1.0), 68u), k1) : 0.55, p2 = k2 > 0.0 ? mix(0.55, sl_puff(o / vec2(0.62, 0.36) + 0.3 * t, 69u), k2) : 0.55, p3 = k3 > 0.0 ? mix(0.55, sl_puff(o / vec2(0.21, 0.135) + 0.3 * u, 70u), k3) : 0.55, p4 = k4 > 0.0 ? mix(0.55, sl_puff(o / vec2(0.075, 0.052), 73u), k4) : 0.55;
		up = 0.26 * p1 + 0.30 * p2 + 0.26 * p3 + 0.18 * p4; float lie = 0.58 + 1.5 * (up - 0.58) + 0.50 * (0.5 * sf_vn(q / vec2(3.8, 2.4), 85u) + 0.5 * sf_vn(q / vec2(4.6, 0.8), 86u) - 0.5); roll = 1.22 * smoothstep(0.18, 0.98, lie); pit = mix(up, lie, 0.6);
		h = clamp(h + 1.4 * (up - 0.60) * smoothstep(0.10, 0.55, h) * (1.0 - 0.4 * full) - mix(0.35, 0.9, rim.y) * apron * (0.85 - up) * smoothstep(0.30, 0.7, h), 0.0, 1.25);
	}
	// the lines round the smaller cells, beaded: a thread is a row of clots, not a drawn stroke
	vec2 p = q + 0.13 * t + 0.035 * u; float bead = 0.10 + 1.8 * mix(0.5, sf_vn(p / 0.24, 60u), 1.0 - smoothstep(0.1, 0.4, fp)), clot = 0.25 + 1.5 * mix(0.5, sf_vn(p / 0.075, 61u), 1.0 - smoothstep(0.04, 0.13, fp));
	float hold = mix(smoothstep(0.42, 0.62, sf_vn(q / vec2(0.62, 0.50) + 6.6, 74u)), 1.0, smoothstep(0.25, 0.85, h));      // (little foam does not hold a whole net: its walls are torn to pieces)
	float l1 = mix(hold, 1.0, smoothstep(0.10, 0.30, h)) * sl_line(sf_vs(p / vec2(2.3 * mix(1.0, along, 0.5), 2.3), 62u), (0.45 * h * h + 0.10 * h) * bead * clot * mix(0.35, 1.0, smoothstep(0.05, 0.35, h)));
	// cells within cells: what is left between the big holes is itself full of small ones, fewer toward the thick of it, and frays into the holes along them. (Two nets laid over each other were stained glass: clean lines round big panes)
	float n2 = sl_cells((q + 0.26 * t + 0.07 * u + 0.35 * s) / vec2(0.95 * mix(1.0, along, 0.35), 0.80), 63u), w2 = (0.62 * h - 0.035) * mix(0.55, bead, 0.80) * mix(1.0, clot, 0.6);
	float froth = 1.0 - (1.0 - 0.92 * hold * sl_wall(n2, w2)) * (1.0 - 0.85 * clamp(1.75 * h - 0.22, 0.0, 1.0));      // (far off: the two as means)
	if (fp < 0.15) {
		float hh = 1.35 * h + 0.02, n3 = sl_cells((q + 0.14 * t + 0.05 * u) / 0.27, 64u), g = 0.55 * hh + 1.6 * ((0.62 * hh - 0.035) * mix(0.7, bead, 0.5) - n2) + 0.12 * smoothstep(0.02, 0.1, h) - 0.20 * (1.0 - hold), w3 = (0.80 * g - 0.06) * mix(1.0, clot, 0.5);
		float fine = sl_wall(n3, w3);
		if (fp < 0.030) fine = mix(sl_wall(sl_cells((q + 0.05 * t + 0.03 * u) / 0.085, 76u), 0.10 + 1.9 * (w3 - n3)), fine, smoothstep(0.012, 0.030, fp));      // (and those again, right before the lens)
		froth = mix(fine, froth, smoothstep(0.045, 0.12, fp));      // (cells of two pixels are pepper: before that their mean)
	}
	float cover = (1.0 - (1.0 - l1 * smoothstep(0.01, 0.10, h)) * (1.0 - froth)) * step(0.004, c);
	cover *= mix(1.0, smoothstep(-0.05, 0.20, pit - 0.42 + 0.34 * h - mix(0.40, 0.62, rim.y) * apron), smoothstep(0.30, 0.7, h));      // (the pits: the thinner it lies the more of them)
	return vec2(clamp(cover * mix(0.60, 1.0, smoothstep(0.05, 0.5, h)), 0.0, 1.0), mix(clamp(0.20 + 0.55 * h + (0.50 * (mix(0.5, sf_vn(p / 0.42, 83u), 1.0 - smoothstep(0.12, 0.4, fp)) - 0.5) + 0.40 * (mix(0.5, sf_vn(p / 0.13, 84u), 1.0 - smoothstep(0.04, 0.13, fp)) - 0.5)) * smoothstep(0.1, 0.4, h), 0.0, 0.95), roll * (1.0 - 0.60 * apron), smoothstep(0.35, 0.8, h)));
}
// Foam on the open sea when it blows (29 Dec 2026). Gary: "Unreal era foam did not have wobble". Beside each other in the same sea, that foam and the lace above it told why: the Unreal tank's lay in lanes drawn out down the wind, twelve metres long and more.
// The waves run that way too, and what they do to the water they carry is to squeeze and stretch it along their way, by half and more, every few seconds. A streak squeezed along its own length is still that streak; a net of round cells turns into ovals and
// back, and that is what jelly does. So the streaks are back, and in a gale they are what NOAA's photograph of the OSCAR DYSON shows: threads a hand wide and many metres long, hundreds side by side, gathered to white where the foam is thick.
// x: m along the wind, across it. c: how much foam lies here, 0..1. new_: how freshly it broke. Out: cover, how thick it lies
float st_n(vec2 x, float w, float l, uint who, vec2 px, out float seen) { seen = 1.0 - smoothstep(0.35, 1.05, max(px.y / w, px.x / l)); return seen > 0.0 ? sf_vn(x / vec2(l, w) + 0.37 * float(who & 7u), who) : 0.5; }
// threads side by side, one to a lane w wide: v = across / w, along = how far down it, in its own lengths. Each has its own place in its lane and its own thick and thin stretches, and ends in a point. Out: the share of this pixel it covers, for half a width of h (in lanes)
// (first drawn as the lines where a noise passes zero: those close into loops, and looked at along the wind the loops were worms)
float st_thread(float v, float along, float h, uint who) {
	float f = max(fwidth(v), 0.09), i = floor(v), d = v - i - (0.5 + 0.44 * (sf_vn(vec2(0.55 * along + 31.0 * fract(0.618 * i), i), who + 1u) - 0.5)); h *= clamp(2.6 * sf_vn(vec2(along + 17.0 * fract(0.381 * i), i), who) - 0.55, 0.0, 1.7);
	return mix(clamp((min(h, d + 0.5 * f) - max(-h, d - 0.5 * f)) / f, 0.0, 1.0), clamp(1.7 * h, 0.0, 1.0), smoothstep(0.45, 1.1, f));
}
vec2 foam_streaks(vec2 x, float c, float new_, float blown) {
	vec2 px = vec2(fwidth(x.x), fwidth(x.y));
	float b0 = sf_vs(x / vec2(41.0, 12.0) + 3.1, 101u), b1 = sf_vs(x / vec2(13.0, 3.7) + 8.4, 102u), b2 = sf_vs(x / vec2(3.9, 1.1) + 1.7, 103u), b3 = sf_vs(x / vec2(0.90, 0.33) + 6.1, 113u) * (1.0 - smoothstep(0.1, 0.33, px.y)); x.y += 1.9 * b0 + 0.95 * b1 + 0.33 * b2 + 0.06 * b3;      // (they wander, as water does; never so far that one turns across the wind)
	float r = mix(0.6, 1.0, blown), k0, k1, k2, k3, k4;
	// where it has gathered: lanes some metres apart and lanes within them, with gaps
	float n0 = st_n(x, 3.3, 13.0 * r, 104u, px, k0), n1 = st_n(x, 1.25, 4.6 * r, 105u, px, k1), n2 = st_n(x, 0.50, 1.9 * r, 106u, px, k2), lane = 0.42 * n0 + 0.36 * n1 + 0.22 * n2, h = clamp(c * mix(0.05 + 1.75 * smoothstep(0.33, 0.74, lane), 1.10, 0.75 * new_), 0.0, 0.80 + 0.30 * new_);
	// and what it is: threads, of four widths, each as wide as there is foam for; where there is much they close up to white, where there is little the finest are left, in dashes
	float n3 = st_n(x, 0.30, 0.80, 109u, px, k3), n4 = st_n(x, 0.085, 0.24, 108u, px, k4), n5 = k4 > 0.0 ? mix(0.5, sf_vn(x / vec2(0.075, 0.036), 114u), k4) : 0.5, bead = 0.30 + 1.4 * (0.45 * n3 + 0.33 * n4 + 0.22 * n5), fray = 0.55 * (n4 - 0.5) + 0.35 * (n5 - 0.5);
	float t1 = st_thread(x.y / 0.95 + 0.25 * fray, x.x / (3.4 * r), (0.95 * h * h + 0.03 * h) * bead, 110u), t2 = st_thread(x.y / 0.37 + 0.45 * fray + 0.37, x.x / (1.6 * r), (0.90 * h * h + 0.12 * h) * bead, 120u);
	float t3 = st_thread(x.y / 0.15 + 0.7 * fray + 0.71, x.x / (0.80 * r), (0.80 * h * h + 0.24 * h) * bead, 130u), t4 = k4 > 0.0 ? mix(0.25 * h, st_thread(x.y / 0.058 + 0.9 * (n5 - 0.5), x.x / (0.36 * r), (0.65 * h * h + 0.26 * h) * bead, 140u), k4) : 0.25 * h;
	// under and round them a skin of single bubbles, too thin to be white: no patch ends as if cut out with scissors
	float skin = 0.34 * smoothstep(0.10, 0.75, h * (0.55 + 0.9 * bead * 0.5)) * (0.45 + 1.1 * n5) * mix(1.0, 0.25, smoothstep(0.02, 0.12, px.y));
	float froth = 0.94 * smoothstep(0.42, 0.78, h + 0.60 * (n3 - 0.5) + 0.60 * (n4 - 0.5) + 0.55 * (n5 - 0.5));      // (much foam is one mass with pits in it. Only broad threads side by side left it full of dark cracks, like a broken pane)
	float cover = (1.0 - (1.0 - t1) * (1.0 - 0.95 * t2) * (1.0 - 0.85 * t3) * (1.0 - 0.6 * t4) * (1.0 - skin) * (1.0 - froth)) * smoothstep(0.004, 0.05, h);
	float heap = max(new_, 0.7 * smoothstep(0.30, 0.75, h)), lump = 0.5; if (heap > 0.03) lump = 0.5 + 0.50 * (mix(0.5, sf_vn(x / vec2(1.5, 0.80), 116u), 1.0 - smoothstep(0.3, 0.8, px.y)) - 0.5) + 0.45 * (mix(0.5, sf_vn(x / vec2(0.52, 0.27), 117u), 1.0 - smoothstep(0.1, 0.27, px.y)) - 0.5) + 0.35 * (mix(0.5, sf_vn(x / vec2(0.17, 0.10), 118u), 1.0 - smoothstep(0.04, 0.10, px.y)) - 0.5);      // (what has just fallen over is a heap of froth, not paint)
	return vec2(cover, clamp(1.3 * heap * (lump - 0.5) + 0.24 + 0.55 * h + 0.55 * (n2 - 0.5) + 0.40 * (n4 - 0.5) + 0.40 * (n5 - 0.5) + 0.25 * new_, 0.0, 1.0));
}
#endif
