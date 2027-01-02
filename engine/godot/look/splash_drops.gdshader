// Drops and white water 0.3.1 (bubble and splash thread, 28 Dec 2026; 2 Jan 2027: as a film camera has it, strokes of light and frayed white strings, no glass): what a splash throws up, on true arcs. Every instance is one drop, or one clot of many small ones, of a row (look/splash_events).
// Gary on the old spray (Oct 2026): torn into jets, white water, falling drops one can see, no cards at the lens. So: a clot is a cloud of drops of their true size, as many as it was thrown with, that only draws apart;
// it fades when the lens comes near it, and a streak is only as long as the drop moved while the shutter was open.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/splash_events.gdshaderinc"
#include "res://look/sea_touch.gdshaderinc"
const int EACH = 24;                 // drops a row (core/m40_splash/splash_flight.gd EACH)
uniform float shutter = 0.014;       // s (half a picture of a film at 30 a second: what flies is a soft bright stroke. At .006 every drop stood still, a glass bead with an outline)
const float DROP = 0.010;            // m: how far apart a clot's drops lie when it is thrown
varying flat vec4 v_a;               // its light in the middle, a: alpha
varying flat vec4 v_b;               // x: < 0 a clot (minus its length over its width), else a drop; y: its number, z: how torn 0..1, w: a pixel, in half widths
varying flat vec4 v_c;               // what its light gains toward the sun (rgb), how many drops from its middle to its edge
varying flat vec3 v_d;               // the sun on the picture, seen from its middle x, y; how far a clot has drawn apart, its first width over this one (its drops keep their size)
varying flat vec2 v_b2;              // half its width m; how near the lens is: 1 = its single drops can be told apart
varying flat vec3 v_g;               // 1 = clear water in strings, 0 = white with air; which way it was thrown, on the picture
varying vec4 v_q;                    // place on it x, y; m over the water there

uniform float flown = 0.0;      // (as look/splash_sheet: a ship's lumps are parcels)
void vertex() {
	int e = INSTANCE_ID / EACH, j = INSTANCE_ID - e * EACH; e = row_no(e); Row q = row_of(e); float t = now - q.t0; v_a = vec4(0.0); v_b = vec4(0.0); v_c = vec4(0.0); v_d = vec3(0.0); v_q = vec4(0.0); v_b2 = vec2(0.0); v_g = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	uint s = uint(q.who * 16.0 + 0.5) * 131u, u = uint(j);
	bool runs = q.kind > 1.5 && q.kind < 2.5 && q.r < 0.6;      // what runs off a body her size: a few uneven strings, not a curtain of equal drops
	if (t >= 0.0 && t < sp_life(q.u) && q.u > 0.0 && !(runs && j > 10)) {
		bool off = q.kind > 1.5 && q.kind < 2.5, clot = j % 3 == 0 && !(off && q.r < 0.09); float h1 = sp_rnd(s, u), h2 = sp_rnd(s, u + 64u), h3 = sp_rnd(s, u + 128u), h4 = sp_rnd(s, u + 192u), h5 = sp_rnd(s, u + 256u);
		float a = 6.2831853 * (float(j) + h1) / float(EACH); if (!off) a = sp_gather(a, q, clot ? 0.55 : 0.35); else if (runs) a = 6.2831853 * ((float(j % 3) + 0.35 * (h1 - 0.5)) / 3.0 + sp_rnd(uint(q.who), 900u)); float f = sp_finger(a, q);
		float rise = q.rise + (h3 - 0.5) * 0.5, sp = q.u * f * (clot ? 0.48 + 0.69 * h2 : 0.70 + 0.62 * h2 * h2); vec3 d = sp_dir(a);
		vec3 v = q.v * (off ? 0.80 + 0.25 * h2 : 0.40) + sp * (cos(rise) * d + vec3(0.0, sin(rise), 0.0));
		float low = 0.10 + 1.35 * h5; vec3 p0 = q.at + (off ? vec3(d.x * cos(low), -sin(low), d.z * cos(low)) : d) * q.r;      // (what runs off a body leaves from its under side)
		float r = q.drop * exp(1.0 * (h4 - 0.62) + 0.6 * (h5 - 0.5)) * (runs ? 0.40 + 1.5 * h2 * h2 : 1.0), k = clot ? 0.9 : clamp(1.6 - 150.0 * r, 0.75, 1.6), many = 1.0;
		if (clot) { r = clamp(q.r * (0.15 + 0.48 * h4 * h4) * (1.15 - 0.62 * h2), 0.012, 0.30 + 0.3 * max(q.r - 0.6, 0.0)) * (off ? 0.42 : q.kind > 2.5 && q.kind < 3.5 ? 0.45 : 1.0); many = r / DROP; if (r < 0.021) { clot = false; r *= 0.5; } }      // a ship's: none
		if (clot && !off && flown > 0.5 && q.r > 1.0) { clot = false; r = q.drop * 0.6; many = 1.0; }      // (the fastest water is the thinnest: what leads is strings, the lumps stay low)      // (too small for a cloud of drops: one big one, else it is a white pill)
		vec3 air = wind * (clot ? 0.35 : 0.6), p = sp_fly(p0, v, k, t, air), w = sp_speed(v, k, t, air); float level = (off ? q.at.y - q.before : q.at.y) + touch_top(vec2(p.x, -p.z) - sea_touch_rest.xy, 0.05).x;      // the water as it stands there now, dent and wave
		if (CAMERA_POSITION_WORLD.y > level && p.y > level - (clot ? r : 0.02) && !sp_dry(p, r)) {      // (a lens under the water sees the splash from below: its white and its air, not what flies over them)
			vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vv = (VIEW_MATRIX * vec4(w, 0.0)).xyz; float z = -vp.z, px = z / (abs(PROJECTION_MATRIX[1][1]) * 0.5 * VIEWPORT_SIZE.y);      // m a pixel covers there
			if (z > 0.08) {
				// a clot is a run of water that left at uneven speeds: it draws out along the way it was thrown, always the way it was thrown (all of it falls alike), and a little to its sides
				vec3 v0 = (VIEW_MATRIX * vec4(clot ? v - q.v * 0.40 : w, 0.0)).xyz; float gone = (1.0 - exp(-k * t)) / k, l0 = length(v0.xy);
				if (!clot) r *= mix(0.45, 1.15, h3 * h3 * h3);      // (very many fine ones, a few large: all of one size they were snow. Seen only, it flies as it did)
				float wide = max(clot ? r * (1.0 + 0.5 * min(t, 0.8)) + 0.045 * sp * gone : r, 0.75 * px), tall = wide + (clot ? 0.19 * l0 * gone : 0.5 * length(vv.xy) * shutter); vec2 up = l0 > 0.05 ? v0.xy / l0 : vec2(0.0, 1.0), sd = vec2(up.y, -up.x); float big_off = clot && off ? smoothstep(0.6, 2.0, q.r) : 0.0; tall += 4.5 * wide * big_off; wide *= 1.0 - 0.35 * big_off;      // (off a ship's side it runs in streams, not in flakes)
				float al = clot ? (off ? smoothstep(0.0, 0.04, t) : smoothstep(0.01, 0.13, t) * step(0.18, h5)) : (runs ? 0.60 : off ? 0.75 : 1.0) * min(r * r / (wide * wide), 1.0) * mix(1.0, wide / tall, 0.55); al *= 1.0 - 0.62 * (clot && off ? smoothstep(0.6, 2.0, q.r) : 0.0); al *= smoothstep(0.25, 0.95, z / (0.25 + (clot ? 0.75 + 14.0 * r : 0.0))); if (!clot) al *= 1.0 - smoothstep(0.005, 0.011, r / (px * VIEWPORT_SIZE.y));      // (a drop before the lens is out of focus: no pale card there)
				if (clot) al *= smoothstep(0.7, 1.6, z);      // (its beads before the lens were a handful of pale discs that came and went)
				if (clot && !off) al *= 1.0 - smoothstep(1.0, 1.7, t / max(1.0, sqrt(q.r / 0.3)));      // (it falls as what it is, lumps and strings, and is gone by the time it is down)
				vec2 c = VERTEX.xy * 2.0, o = sd * c.x * wide + up * c.y * tall; vp.xy += o; v_q = vec4(c.x, c.y * tall / wide, p.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y - level, 0.0);
				vec3 way = normalize(p - CAMERA_POSITION_WORLD), L = sp_from(), lv = (VIEW_MATRIX * vec4(L, 0.0)).xyz, sky = sp_sky(), mid = sp_light(way, -0.75 * L + vec3(0.0, 0.3, 0.0), sky), sunny = sp_light(way, L, sky);
				v_a = vec4(mid * water_exposure, al); v_c = vec4((sunny - mid) * water_exposure, many * sqrt(clamp(wide / r, 1.0, 9.0)) * DROP / max(DROP, 2.2 * px));      // (as it draws apart its lumps break into more and finer drops; from afar its drops are drawn in handfuls, two pixels and more: it stays a cloud of grains, never cotton)
				v_a.a *= 1.0 - (clot ? 0.97 : 0.85) * smoothstep(0.8, 2.2, q.r) * smoothstep(10.0, 45.0, z);      // (a ship's, seen from a ship's length away: grains drawn one by one were popcorn. What one sees there is the white breath, look/splash_mist)
			 v_d = vec3(dot(lv.xy, sd), dot(lv.xy, up), clot ? r / wide : 1.0);
				v_b2 = vec2(wide, clot ? smoothstep(1.5, 4.0, DROP / px) : smoothstep(1.2, 2.6, r / px)); v_b = vec4(clot ? -tall / wide : tall / wide, float(sp_mix(s + u) & 4095u), clot ? clamp(0.04 + 3.1 * max(t - 0.08, 0.0) / max(1.0, sqrt(q.r / 0.3)) + 0.42 * h2 * h2 + (off ? 0.42 : 0.0) + (q.kind > 0.5 && q.kind < 1.5 ? 0.10 : q.kind > 2.5 && q.kind < 3.5 ? 0.25 : 0.0), 0.0, off || q.r > 0.6 ? 0.90 : 1.06) : h5, px / wide);      // (white water holds together for a fifth of a second, then it is drops: a lump that flies on whole is cotton)
				v_g = vec3(clot ? (off ? 1.0 : smoothstep(0.08, 0.30, h2 + 0.25 * (h4 - 0.5) + 0.70 * (f - 0.50) - 0.40 * smoothstep(0.6, 2.0, q.r))) : 1.0, up); POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);      // (what leads is clear, whole water; what stays low is beaten white; a ship's is nearly all white: the air tears it)
			}
		}
	}
}

float lump(vec2 p, uint who) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); uint x = uint(int(i.x) + 512), y = uint(int(i.y) + 512) * 4096u;
	return mix(mix(sp_rnd(x + y, who), sp_rnd(x + 1u + y, who), f.x), mix(sp_rnd(x + y + 4096u, who), sp_rnd(x + 1u + y + 4096u, who), f.x), f.y); }
// what a bit of clear water shows, n its own side toward us: the world upside down through it (a ball of water is a strong lens: the sky low in it, the sea high in it), the sky in its rim, the sun as a spark
vec3 around(vec3 d) { return mix(v_a.rgb / water_exposure * vec3(0.34, 0.74, 0.86), sky_dome_nits(vec3(d.x, abs(d.y), d.z)), smoothstep(-0.45, 0.25, d.y)); }
vec4 glass(vec3 n, vec3 to) {
	float ci = clamp(-dot(n, to), 0.02, 1.0), fr = 0.02 + 0.98 * pow(1.0 - ci, 5.0); vec3 in1 = refract(to, n, 0.75), n2 = normalize(n + 2.0 * max(-dot(n, in1), 0.0) * in1), out1 = refract(in1, -n2, 1.333); if (dot(out1, out1) < 0.1) out1 = in1;
	vec3 r = reflect(to, n), L = normalize(water_sun_air); float up_ = step(0.0, water_sun_air.y), sun = 0.10 * pow(max(dot(r, L), 0.0), 60.0) + 0.6 * pow(max(dot(out1, L), 0.0), 24.0);
	return vec4(mix(around(out1), around(r), fr) + vec3(1.0, 0.97, 0.90) * water_sun_lux * up_ * sun, clamp(0.50 + 1.1 * fr + 4.0 * sun, 0.0, 1.0));
}
void fragment() {
	if (v_a.a < 0.003) discard;
	float over = smoothstep(-0.03, v_b.x < 0.0 ? 0.05 + 0.35 * v_b2.x : 0.05, v_q.z);      // under the water it is not there any more
	if (v_b.x > 0.0) {      // one drop, 0.3.0 (2 Jan 2027): a stroke of light, full in the middle, run out to nothing at both ends, as a film camera has it. (A ball of glass with its dark bar and its rim was a ring on bright water, and drawn out with round ends a pill)
		float y = abs(v_q.y) / v_b.x, x = v_q.x, side = mix(1.0, sqrt(max(1.0 - y * y, 0.0)), smoothstep(1.0, 1.6, v_b.x)), d = v_b.x > 1.0 ? x * x / max(side * side, 1e-3) : dot(v_q.xy, v_q.xy); d = mix(dot(v_q.xy, v_q.xy), d, smoothstep(1.0, 1.6, v_b.x));
		float a = v_a.a * over * smoothstep(1.0, 0.15, d) * mix(1.0, smoothstep(1.0, 0.25, y), smoothstep(1.0, 1.8, v_b.x)); if (a < 0.004) discard;
		float sun_ = clamp(0.35 * dot(v_q.xy * vec2(1.0, 1.0 / v_b.x), v_d.xy) + 0.72, 0.0, 1.0), heart = smoothstep(0.5, 0.0, d) * smoothstep(0.6, 0.0, y);
		float big_ = smoothstep(0.45, 0.16, v_b.w), glint = smoothstep(0.55, 0.0, length(v_q.xy * vec2(1.0, 1.0 / v_b.x) - 0.35 * v_d.xy));
		ALBEDO = v_a.rgb * 1.05 + v_c.rgb * (sun_ + 0.5 * heart + 0.9 * big_ * glint); ALPHA = clamp(a * mix(mix(0.78, 1.0, heart), 0.34 + 0.66 * glint, big_), 0.0, 1.0);      // (a large one is clear: the sea shows through it, and it has one glint on the sun's side)
	} else {
		vec2 q = v_q.xy / vec2(1.0, -v_b.x); float in_ = 1.0 - dot(q, q); if (in_ <= 0.0 || over <= 0.0) discard;
		uint who = uint(v_b.y);
		bool clear_ = v_g.x > float((who * 37u) & 63u) / 64.0; vec3 cw = vec3(0.0), cs = vec3(0.0); float aw = 0.0, a_s = 0.0;      // (white water that tears is strings and drops too: one lies in the other, so nothing white hangs there and shrinks to nothing)
		if (!clear_) {
		float torn = v_b.z, big = lump(v_q.xy * vec2(1.9, 0.9) + float(who) * 0.31, who), fine = lump(v_q.xy * vec2(5.6, 2.3) + float(who) * 0.17, who + 3u);      // (streaks along its way)
		float dens = clamp(in_ * 1.5, 0.0, 1.0) * (1.55 - 1.45 * torn) + (big - 0.5) * 1.1 + (fine - 0.5) * 0.7 - 0.12;      // how much of it is still together here
		// its drops: as many as there were, each in its own place of a slack net; drawn whole while they touch, one by one when they have drawn apart
		vec2 p = v_q.xy * v_c.w + float(who) * 1.7, i = floor(p), f = p - i; float soft = max(0.55 * v_b.w * v_c.w, 0.10), m = 0.0, lit = 0.0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			uint h = sp_mix(uint(int(i.x) + x + 512) * 1597334677u ^ uint(int(i.y) + y + 512) * 3812015801u ^ who * 2654435761u); float h0 = float(h & 255u) / 255.0, h9 = float(h >> 24u) / 255.0;
			vec2 o = vec2(float(x), float(y)) + 0.15 + 0.7 * vec2(float((h >> 8u) & 255u), float((h >> 16u) & 255u)) / 255.0 - f; float rad = (0.17 + 0.50 * h9 * h9 * h9) * clamp(0.55 + 0.9 * dens, 0.0, 1.35) * mix(v_d.z, 1.0, clamp(dens, 0.0, 1.0) * 0.5); rad = min(rad, max(0.016 * v_c.w / v_b2.x, 0.6 * soft)) * step(h0, dens * 1.25 + 0.12);
			float c = 1.0 - smoothstep(rad - soft, rad + soft, length(o)); c *= min(rad * rad / (soft * soft), 1.0); if (c > m) { m = c; lit = h0; } }
		float body = max(m, smoothstep(0.55, 0.95, dens) * (1.0 - 0.8 * v_b2.y) * smoothstep(0.025, 0.070, v_b2.x)), a = v_a.a * over * body * mix(0.96, 0.85, torn);
		float round_ = clamp(dot(q, v_d.xy) * 0.60 + 0.54 + (big - 0.5) * 0.9 + (fine - 0.5) * 0.7, 0.0, 1.0);      // its sunny and its shaded side, lump by lump
		round_ = mix(round_, 0.70, 0.7 * smoothstep(0.35, 0.85, torn)); cw = (v_a.rgb + v_c.rgb * round_) * mix(0.86 + 0.14 * lit + 0.10 * m, 0.55 + 0.35 * lit + 0.30 * m, v_b2.y); aw = a;
		}
		if (clear_ || (aw < 0.9 && v_b.z > 0.16)) {      // clear water: a few strings side by side with a skin between them, that neck, part and end as beads (a string breaks every four and a half times its width)
			float ball_top = 0.0; float x = v_q.x, y = v_q.y, len = -v_b.x, tn = clear_ ? v_b.z : min(v_b.z + 0.10, 0.80), best = -1.0, nx = 0.0, ny = 0.0; float web = 0.0;
			for (int k = 0; k < 6; k++) {
				float a0 = sp_rnd(who, 700u + uint(k)), a1 = sp_rnd(who, 720u + uint(k)), a2 = sp_rnd(who, 740u + uint(k)); float reach_ = len * (0.55 + 0.45 * a1), y0 = (a2 - 0.5) * (len - reach_);
				float mid_ = ((float(k) - 2.5) * 0.24 + (a0 - 0.5) * 0.34) * (1.0 + 0.55 * y / len) + 0.62 * (lump(vec2(y * 0.42 + a0 * 40.0, float(k) * 7.0), who) - 0.5) + 0.20 * (lump(vec2(y * 1.5 + a1 * 40.0, float(k) * 5.0), who + 5u) - 0.5), w0 = (0.09 + 0.15 * a2 * a2) * mix(1.0, 0.75, tn);
				w0 *= mix(v_d.z, 1.0, 0.25);      // (the clot opens, its water does not grow)
				float dy_ = abs(y - y0) - reach_ + w0, end_ = 1.0 - smoothstep(-0.30 * reach_, 0.0, dy_), cut = smoothstep(0.10, 0.62, tn + 0.35 * (a1 - 0.5) + 0.30 * (1.0 - end_)), lam = 9.0 * w0, wob = y + a0 * 17.0 + 0.7 * lam * (lump(vec2(y * 0.6, float(k) + 3.0), who + 9u) - 0.5);
				w0 = min(w0, mix(0.0070, 0.0042, cut) / v_b2.x); lam = 9.0 * w0; wob = y + a0 * 17.0 + 0.7 * lam * (lump(vec2(y * 0.6, float(k) + 3.0), who + 9u) - 0.5);      // (0.3.1: no string is thicker than a finger of hers. Three centimetres thick and smooth they were tusks; as thin as a pencil the crown was sand, and its fingers are what one reads)
				// string and beads hold the same water: as the string thins to nothing, a ball 1.9 times as wide gathers every nine widths
				float cell = floor(wob / lam); uint cu = uint(int(cell) + 512), ck = who + uint(k) * 31u; float gone_ = smoothstep(0.40, 0.90, tn), b0 = sp_rnd(ck, cu), by = (fract(wob / lam) - 0.5 + 0.54 * (sp_rnd(ck, cu + 90u) - 0.5) * cut) * lam, R_ = min(w0, 0.0042 / v_b2.x) * 1.9 * (0.30 + 0.90 * b0 * b0 * b0) * smoothstep(0.0, 0.6, cut) * step(0.55 * gone_, sp_rnd(ck, cu + 170u)); float x_ = x - 1.1 * (sp_rnd(ck, cu + 250u) - 0.5) * gone_ - mid_, string = w0 * (0.75 + 0.25 * a1) * mix(1.0, 0.30, smoothstep(-0.5, 1.0, (y - y0) / reach_)) * (0.45 + 1.1 * lump(vec2(y * 3.1 + a1 * 30.0, float(k) * 3.0), who + 12u)) * sqrt(max(1.0 - cut, 0.0)) * sqrt(clamp(1.0 - max(dy_, 0.0) * max(dy_, 0.0) / (w0 * w0), 0.0, 1.0)) * step(dy_, w0);
				float ball_ = dy_ < R_ ? sqrt(max(R_ * R_ - by * by, 0.0)) : 0.0, th = max(string, ball_) + 0.35 * min(string, ball_); if (th <= 0.001) continue;
				float u_ = (ball_ > string ? x_ : x - mid_) / th, h = 1.0 - u_ * u_; if (h > 0.0 && h * th > best) { best = h * th; ball_top = ball_ > string ? 1.0 : 0.0; nx = u_ * (ball_ > string ? th / max(R_, th) : 1.0); ny = ball_ > string * 0.5 ? clamp(by / max(R_, 1e-3), -0.95, 0.95) * min(ball_ / max(string, 1e-3) - 0.5, 1.0) : 1.5 * (lump(vec2(y * 2.4, x * 2.0 + float(k) * 9.0), who + 15u) - 0.5) * sqrt(h); }      // (a string is never a rod: it bulges, runs out thin to its tip, and each bulge turns the sky over)
				web = max(web, smoothstep(0.55, 0.0, abs(x - mid_)) * end_);
			}
			vec3 to = normalize((INV_VIEW_MATRIX * vec4((INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 1.0, 1.0)).xyz, 0.0)).xyz); vec2 up = v_g.yz, sd = vec2(up.y, -up.x); float px = v_b.w;
			if (best > 0.0) {
				vec3 nv = normalize(vec3(sd * nx + up * ny, sqrt(max(1.0 - nx * nx - ny * ny, 0.02)))); vec4 g = glass(normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz), to); float edge = smoothstep(0.0, 1.0, best / max(px * 1.2, 0.004));
				float thick_ = clamp(best / (px * 2.5), 0.0, 1.0);      // (thinner than two pixels its dark and its bright side are one: pale, a glint)
				float frayed = 0.55 * lump(vec2(y * 5.0, x * 11.0) + float(who & 31u), who + 41u) + 0.45 * lump(vec2(y * 12.0, x * 27.0), who + 42u); float high_ = smoothstep(-0.9, 0.7, y / len); cs = mix(v_a.rgb * mix(vec3(0.50, 0.80, 0.84), vec3(0.88, 1.05, 1.05), high_) + v_c.rgb * (0.15 + 0.60 * high_ + 0.45 * (frayed - 0.5) + 0.55 * max(dot(vec2(nx, ny), v_d.xy), 0.0)), g.rgb * water_exposure, 0.15 * thick_); a_s = v_a.a * over * edge * mix(0.85, 1.0, frayed) * (ball_top > 0.5 ? mix(1.0, 0.55, smoothstep(3.0 * px, 8.0 * px, best)) : 1.0) * smoothstep(0.16 + 0.30 * tn, 0.42 + 0.30 * tn, frayed + 0.30 * (1.0 - nx * nx));      // (beaten, airy water, white: clear glass with dark borders was wire)
			} else {      // the skin between them, while it holds: hardly there, brighter where it is thick
				float hole = lump(vec2(x * 2.6, y * 1.1) + 5.0, who + 21u), a = web * smoothstep(tn * 2.6 + 0.04, tn * 2.6 + 0.18, hole) * (clear_ ? 1.0 : 0.0); vec3 nv = normalize(vec3(sd * (hole - 0.5) * 1.6 + up * (lump(vec2(x * 2.0, y * 1.6), who + 22u) - 0.5), 0.8)); vec4 g = glass(normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz), to);
				cs = mix(g.rgb * water_exposure, v_a.rgb + v_c.rgb * 0.6, 0.55); a_s = v_a.a * over * a * 0.26;
			}
		}
		float al = aw + a_s * (1.0 - aw); if (al < 0.004) discard;
		ALBEDO = (cw * aw + cs * a_s * (1.0 - aw)) / al; ALPHA = al;
	}
}
