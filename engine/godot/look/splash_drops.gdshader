// Drops and white water 0.2.0 (bubble and splash thread, 28 Dec 2026): what a splash throws up, on true arcs. Every instance is one drop, or one clot of many small ones, of a row (look/splash_events).
// Gary on the old spray (Oct 2026): torn into jets, white water, falling drops one can see, no cards at the lens. So: a clot is a cloud of drops of their true size, as many as it was thrown with, that only draws apart;
// it fades when the lens comes near it, and a streak is only as long as the drop moved while the shutter was open.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/splash_events.gdshaderinc"
#include "res://look/sea_touch.gdshaderinc"
const int EACH = 24;                 // drops a row (core/m40_splash/splash_flight.gd EACH)
uniform float shutter = 0.006;       // s
const float DROP = 0.010;            // m: how far apart a clot's drops lie when it is thrown
varying flat vec4 v_a;               // its light in the middle, a: alpha
varying flat vec4 v_b;               // x: < 0 a clot (minus its length over its width), else a drop; y: its number, z: how torn 0..1, w: a pixel, in half widths
varying flat vec4 v_c;               // what its light gains toward the sun (rgb), how many drops from its middle to its edge
varying flat vec3 v_d;               // the sun on the picture, seen from its middle x, y; how far a clot has drawn apart, its first width over this one (its drops keep their size)
varying flat vec2 v_b2;              // half its width m; how near the lens is: 1 = its single drops can be told apart
varying vec4 v_q;                    // place on it x, y; m over the water there

void vertex() {
	int e = INSTANCE_ID / EACH, j = INSTANCE_ID - e * EACH; e = row_no(e); Row q = row_of(e); float t = now - q.t0; v_a = vec4(0.0); v_b = vec4(0.0); v_c = vec4(0.0); v_d = vec3(0.0); v_q = vec4(0.0); v_b2 = vec2(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	uint s = uint(q.who * 16.0 + 0.5) * 131u, u = uint(j);
	if (t >= 0.0 && t < sp_life(q.u) && q.u > 0.0) {
		bool off = q.kind > 1.5 && q.kind < 2.5, clot = j % 3 == 0 && !(off && q.r < 0.09); float h1 = sp_rnd(s, u), h2 = sp_rnd(s, u + 64u), h3 = sp_rnd(s, u + 128u), h4 = sp_rnd(s, u + 192u), h5 = sp_rnd(s, u + 256u);
		float a = 6.2831853 * (float(j) + h1) / float(EACH); if (!off) a = sp_gather(a, q, clot ? 0.55 : 0.35); float f = sp_finger(a, q);
		float rise = q.rise + (h3 - 0.5) * 0.5, sp = q.u * f * (clot ? 0.72 + 0.45 * h2 : 0.70 + 0.62 * h2 * h2); vec3 d = sp_dir(a);
		vec3 v = q.v * (off ? 0.80 + 0.25 * h2 : 0.40) + sp * (cos(rise) * d + vec3(0.0, sin(rise), 0.0));
		float low = 0.10 + 1.35 * h5; vec3 p0 = q.at + (off ? vec3(d.x * cos(low), -sin(low), d.z * cos(low)) : d) * q.r;      // (what runs off a body leaves from its under side)
		float r = q.drop * exp(1.0 * (h4 - 0.62) + 0.6 * (h5 - 0.5)), k = clot ? 0.9 : clamp(1.6 - 150.0 * r, 0.75, 1.6), many = 1.0;
		if (clot) { r = clamp(q.r * (0.15 + 0.48 * h4 * h4) * (1.15 - 0.62 * h2), 0.012, 0.30 + 0.3 * max(q.r - 0.6, 0.0)) * (off ? 0.42 : q.kind > 2.5 && q.kind < 3.5 ? 0.45 : 1.0); many = r / DROP; if (r < 0.021) { clot = false; r *= 0.5; } }      // (the fastest water is the thinnest: what leads is strings, the lumps stay low)      // (too small for a cloud of drops: one big one, else it is a white pill)
		vec3 air = wind * (clot ? 0.35 : 0.6), p = sp_fly(p0, v, k, t, air), w = sp_speed(v, k, t, air); float level = (off ? q.at.y - q.before : q.at.y) + touch_top(vec2(p.x, -p.z), 0.05).x;      // the water as it stands there now, dent and wave
		if (CAMERA_POSITION_WORLD.y > level && p.y > level - (clot ? r : 0.02) ) {      // (a lens under the water sees the splash from below: its white and its air, not what flies over them)
			vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vv = (VIEW_MATRIX * vec4(w, 0.0)).xyz; float z = -vp.z, px = z / (abs(PROJECTION_MATRIX[1][1]) * 0.5 * VIEWPORT_SIZE.y);      // m a pixel covers there
			if (z > 0.08) {
				// a clot is a run of water that left at uneven speeds: it draws out along the way it was thrown, always the way it was thrown (all of it falls alike), and a little to its sides
				vec3 v0 = (VIEW_MATRIX * vec4(clot ? v - q.v * 0.40 : w, 0.0)).xyz; float gone = (1.0 - exp(-k * t)) / k, l0 = length(v0.xy);
				float wide = max(clot ? r * (1.0 + 0.5 * min(t, 0.8)) + 0.045 * sp * gone : r, 0.75 * px), tall = wide + (clot ? 0.19 * l0 * gone : 0.5 * length(vv.xy) * shutter); vec2 up = l0 > 0.05 ? v0.xy / l0 : vec2(0.0, 1.0), sd = vec2(up.y, -up.x);
				float al = clot ? (off ? smoothstep(0.0, 0.04, t) : smoothstep(0.01, 0.13, t) * step(0.18, h5)) : (off ? 0.75 : 1.0) * min(r * r / (wide * wide), 1.0) * mix(1.0, wide / tall, 0.55); al *= smoothstep(0.25, 0.95, z / (0.25 + (clot ? 0.25 + 14.0 * r : 0.0)));
				if (clot && !off) al *= 1.0 - smoothstep(1.0, 1.7, t / max(1.0, sqrt(q.r / 0.3)));      // (it falls as what it is, lumps and strings, and is gone by the time it is down)
				vec2 c = VERTEX.xy * 2.0, o = sd * c.x * wide + up * c.y * tall; vp.xy += o; v_q = vec4(c.x, c.y * tall / wide, p.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y - level, 0.0);
				vec3 way = normalize(p - CAMERA_POSITION_WORLD), L = normalize(water_sun_air), lv = (VIEW_MATRIX * vec4(L, 0.0)).xyz, sky = sp_sky(), mid = sp_light(way, -0.75 * L + vec3(0.0, 0.3, 0.0), sky), sunny = sp_light(way, L, sky);
				v_a = vec4(mid * water_exposure, al); v_c = vec4((sunny - mid) * water_exposure, many * sqrt(clamp(wide / r, 1.0, 9.0)) * DROP / max(DROP, 2.2 * px));      // (as it draws apart its lumps break into more and finer drops; from afar its drops are drawn in handfuls, two pixels and more: it stays a cloud of grains, never cotton)
			 v_d = vec3(dot(lv.xy, sd), dot(lv.xy, up), clot ? r / wide : 1.0);
				v_b2 = vec2(wide, clot ? smoothstep(1.5, 4.0, DROP / px) : smoothstep(1.6, 3.6, r / px)); v_b = vec4(clot ? -tall / wide : tall / wide, float(sp_mix(s + u) & 4095u), clot ? clamp(0.04 + 1.40 * max(t - 0.06, 0.0) / max(1.0, sqrt(q.r / 0.3)) + 0.42 * h2 * h2 + (off ? 0.42 : 0.0) + (q.kind > 0.5 && q.kind < 1.5 ? 0.10 : q.kind > 2.5 && q.kind < 3.5 ? 0.25 : 0.0), 0.0, 0.90) : h5, px / wide);
				POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
			}
		}
	}
}

float lump(vec2 p, uint who) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); uint x = uint(int(i.x) + 512), y = uint(int(i.y) + 512) * 4096u;
	return mix(mix(sp_rnd(x + y, who), sp_rnd(x + 1u + y, who), f.x), mix(sp_rnd(x + y + 4096u, who), sp_rnd(x + 1u + y + 4096u, who), f.x), f.y); }
void fragment() {
	if (v_a.a < 0.003) discard;
	float over = smoothstep(-0.03, v_b.x < 0.0 ? 0.05 + 0.35 * v_b2.x : 0.05, v_q.z);      // under the water it is not there any more
	if (v_b.x > 0.0) {      // one drop, drawn out along its way: a small lens, bright on the sun's side
		vec2 q = v_q.xy; q.y = sign(q.y) * max(abs(q.y) - (v_b.x - 1.0), 0.0); float d = dot(q, q), a = v_a.a * over * smoothstep(1.0, 0.35, d); if (a < 0.004) discard;
		// from close by it is what a drop is: clear, a bright rim, one spark on the sun's side; from afar only its light is left
		vec2 s2 = q - 0.45 * v_d.xy; float spark = smoothstep(0.10, 0.0, dot(s2, s2)), rim = smoothstep(0.35, 0.85, d) * smoothstep(1.0, 0.85, d), clear = v_b2.y;
		ALBEDO = v_a.rgb * mix(1.10, 0.85, d) + v_c.rgb * mix(clamp(0.6 * dot(q, v_d.xy) + 0.55, 0.0, 1.0), 1.5 * spark + 0.3 * rim, clear); ALPHA = a * mix(1.0, clamp(0.16 + 0.5 * rim + spark, 0.0, 1.0), clear);
	} else {
		vec2 q = v_q.xy / vec2(1.0, -v_b.x); float in_ = 1.0 - dot(q, q); if (in_ <= 0.0 || over <= 0.0) discard;
		uint who = uint(v_b.y); float torn = v_b.z, big = lump(v_q.xy * vec2(1.9, 0.9) + float(who) * 0.31, who), fine = lump(v_q.xy * vec2(5.6, 2.3) + float(who) * 0.17, who + 3u);      // (streaks along its way)
		float dens = clamp(in_ * 1.5, 0.0, 1.0) * (1.55 - 1.45 * torn) + (big - 0.5) * 1.1 + (fine - 0.5) * 0.7 - 0.12;      // how much of it is still together here
		// its drops: as many as there were, each in its own place of a slack net; drawn whole while they touch, one by one when they have drawn apart
		vec2 p = v_q.xy * v_c.w + float(who) * 1.7, i = floor(p), f = p - i; float soft = max(0.55 * v_b.w * v_c.w, 0.10), m = 0.0, lit = 0.0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			uint h = sp_mix(uint(int(i.x) + x + 512) * 1597334677u ^ uint(int(i.y) + y + 512) * 3812015801u ^ who * 2654435761u); float h0 = float(h & 255u) / 255.0, h9 = float(h >> 24u) / 255.0;
			vec2 o = vec2(float(x), float(y)) + 0.15 + 0.7 * vec2(float((h >> 8u) & 255u), float((h >> 16u) & 255u)) / 255.0 - f; float rad = (0.17 + 0.50 * h9 * h9 * h9) * clamp(0.55 + 0.9 * dens, 0.0, 1.35) * mix(v_d.z, 1.0, clamp(dens, 0.0, 1.0) * 0.5); rad = min(rad, max(0.016 * v_c.w / v_b2.x, 0.6 * soft)) * step(h0, dens * 1.25 + 0.12);
			float c = 1.0 - smoothstep(rad - soft, rad + soft, length(o)); c *= min(rad * rad / (soft * soft), 1.0); if (c > m) { m = c; lit = h0; } }
		float body = max(m, smoothstep(0.55, 0.95, dens) * (1.0 - 0.8 * v_b2.y) * smoothstep(0.025, 0.070, v_b2.x)), a = v_a.a * over * body * mix(0.96, 0.85, torn); if (a < 0.004) discard;
		float round_ = clamp(dot(q, v_d.xy) * 0.60 + 0.54 + (big - 0.5) * 0.9 + (fine - 0.5) * 0.7, 0.0, 1.0);      // its sunny and its shaded side, lump by lump
		round_ = mix(round_, 0.70, 0.7 * smoothstep(0.35, 0.85, torn)); ALBEDO = (v_a.rgb + v_c.rgb * round_) * mix(0.86 + 0.14 * lit + 0.10 * m, 0.55 + 0.35 * lit + 0.30 * m, v_b2.y); ALPHA = a;
	}
}
