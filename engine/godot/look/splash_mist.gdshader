// Fine spray 0.5.0 (bubble and splash thread, 28 Dec 2026): what a hard blow tears so fine that no drop of it can be told apart: a white breath that leaves with the drops, stops in the air at once and goes with the wind.
// It gives a splash its body and a storm its white flags off the bow. A few puffs a row (look/splash_events), each only as strong as the blow: under 2 m/s there is none.
// 0.4.0: it has a thickness. Every puff is a flat picture; where it crossed a ship's side it ended on a straight line. Now only the part of it that hangs before the wall is seen (the pictures of the depth are the ones the sea reads already).
// Never a ball of cotton: every puff is shreds drawn out along its way, and it goes by wearing thin, not by fading.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/splash_events.gdshaderinc"
#include "res://look/sea_touch.gdshaderinc"
#include "res://look/spray_shreds.gdshaderinc"
const int EACH = 8;                  // SeaTouch.MIST
uniform float much = 1.0;
uniform float flown = 0.0;           // 1 = a ship's spray flies as parcels (look/spray_parcels): none of it here; 2 = everybody's
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec4 v_a;               // its light on the shaded side, how thick
varying flat vec4 v_b;               // what its sunny side gains; its number
varying flat vec4 v_c;               // the sun on the picture x, y; how worn 0..1; how much longer than wide
varying vec4 v_q;                    // place on it; m over the water there; m a unit is
void vertex() {
	int e = INSTANCE_ID / EACH, j = INSTANCE_ID - e * EACH; e = row_no(e); Row q = row_of(e); float t = now - q.t0; POSITION = vec4(2.0, 2.0, 2.0, 1.0); v_a = vec4(0.0); v_b = vec4(0.0); v_c = vec4(0.0); v_q = vec4(0.0);
	float wide_ = smoothstep(0.3, 2.0, q.r), hard = mix(smoothstep(3.0, 14.0, q.u), smoothstep(1.5, 9.0, q.u), wide_); bool off = q.kind > 1.5 && q.kind < 2.5; uint s = uint(q.who * 16.0 + 0.5) * 131u, u = uint(j) + 640u; float h1 = sp_rnd(s, u), h2 = sp_rnd(s, u + 8u), h3 = sp_rnd(s, u + 16u), h4 = sp_rnd(s, u + 24u);
	float T = min((0.18 + 0.05 * q.u + 0.5 * q.r) * mix(0.55, 1.0, h3), mix(0.65, 4.5, wide_)) * mix(1.0, mix(0.22, 1.0, h3 * h3 * h3), wide_);      // (a small body's spray is gone within a second: only a ship throws enough of it to hang and drift; most of that too is down again within a second, a few shreds fly on)
	if (j > 4 && wide_ < 0.5 || wide_ > 0.5 && flown > 0.5 || flown > 1.5) t = -1.0;      // (three more for a ship)
	if (t > 0.02 && t < T && hard > 0.0 && !off) {
		float a = sp_gather(6.2831853 * (float(j) + h1) / float(EACH), q, 0.6), f = sp_finger(a, q), sp = q.u * f * mix(0.45, 0.95, h2); bool root = wide_ > 0.5 && j < 3; if (root) sp *= 0.38;      // (three of a ship's stay low and dense: the white wall stands in the water, it does not hang over it)
		vec3 d = sp_dir(a), v = q.v * 0.4 + sp * (cos(q.rise) * d + vec3(0.0, sin(q.rise), 0.0));
		float k = mix(5.0, 1.5, wide_); vec3 air = wind * 0.75 + vec3(0.0, 9.81 / k - 1.3, 0.0);      // (so fine that it falls slowly, and off a small body it stops in the air at once: flung far it was a ball of cotton in the sky)
		vec3 p = sp_fly(q.at + d * q.r * 0.9, v, k, t, air), w = sp_speed(v, k, t, air); float level = q.at.y + touch_top(vec2(p.x, -p.z) - sea_touch_rest.xy, 0.05).x;
		float R = 0.30 * q.r + 0.03 + (0.045 * q.u) * mix(0.6, 1.3, h4) * (1.0 - exp(-1.1 * t)); float R0 = 0.30 * q.r + 0.03, thin = mix(1.0, pow(R0 / R, 1.6), wide_); R *= mix(1.0, 2.0, wide_ * hard);      // (what a ship's bow throws up is a wall of white, metres across. It holds the same water however wide it grows, so it thins as it spreads)
		if (CAMERA_POSITION_WORLD.y > level && !sp_dry(p, 0.05)) {
			vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vv = (VIEW_MATRIX * vec4(wide_ > 0.5 ? w : normalize(p - q.at + 0.05 * v) * length(w), 0.0)).xyz;      // (a small one is a fan: it points away from where it was thrown, rising or falling)
			 float z = -vp.z; if (z > 0.1) {
				float l = length(vv.xy), out_ = mix(1.7, 1.0, wide_) + min(mix(0.16, 0.07, wide_) * l, mix(1.1, mix(0.15, 1.3, smoothstep(0.15, 0.9, t / T)), wide_)); vec2 up = l > 0.05 ? vv.xy / l : vec2(0.0, 1.0), sd = vec2(up.y, -up.x), c = VERTEX.xy * 2.0; vec2 o = sd * c.x * R + up * c.y * R * out_; vp.xy += o;
				vec3 way = normalize(p - CAMERA_POSITION_WORLD), L = sp_from(), lv = (VIEW_MATRIX * vec4(L, 0.0)).xyz, sky = sp_sky(), mid = sp_light(way, -0.75 * L + vec3(0.0, 0.3, 0.0), sky), sunny = sp_light(way, L, sky); mid = mix(sunny, mid, mix(0.75, 1.0, wide_));      // (a small puff lets the sun right through: its far side is no darker than the near one. Shaded like a cloud it was mauve smoke)
				float th = mix(0.11, 0.95, wide_) * hard * mix(0.45, 1.0, f) * thin * (root ? 1.5 : mix(1.0, mix(1.0, 0.32, smoothstep(0.4, mix(1.5, 6.0, hard), p.y - q.at.y)), wide_)) * smoothstep(0.02, 0.12, t) * smoothstep(0.6, 2.2, z / (0.3 + R)) * much;      // (one that comes to the lens thins: no veil before the eye)
				vec3 up_ = mix(vec3(0.86, 1.0, 1.03), vec3(1.0), wide_); mid *= up_; sunny *= up_;      // (a small one hangs close over the bright water and takes its light from below too)
				v_a = vec4(mid * water_exposure, th); v_b = vec4((sunny - mid) * water_exposure, float(sp_mix(s + u) & 4095u) + (wide_ > 0.5 ? 4096.0 : 0.0)); v_c = vec4(dot(lv.xy, sd), dot(lv.xy, up), t / T, out_); v_q = vec4(c, p.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y - level, R);
				POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
			}
		}
	}
}
float metres_off(float d, vec4 m2, vec4 m3) { d = max(d, 1e-6); return -(m2.z * d + m3.z) / (m2.w * d + m3.w); }
// A small body's spray, 0.5.0 (2 Jan 2027): a swarm of fine drops that were thrown together and draw apart, never a puff. They ride on the card itself (so many from its middle to its edge, whatever its size), each keeps its own size in metres, none is
// drawn finer than a pixel: it pays with its strength. Between them only a breath of haze. Torn noise on a card was smoke, the smaller the splash the more so. c: x along its way, y across; px: m a pixel covers. Out as spray_shreds
vec2 swarm(vec2 c, float long_, float R, float worn, float thick, uint who, float px) {
	vec2 w = vec2(c.x * long_, c.y); float n0 = ss_n(w * 1.6 + float(who & 255u) * 0.37, who), n1 = ss_n(w * 4.1 + 2.0 * n0, who + 5u), e = 0.5 + 0.5 * c.x, y_ = (c.y + 0.35 * (n0 - 0.5)) / mix(0.34, 0.92, sqrt(clamp(e, 0.0, 1.0))), dens = clamp(1.1 - y_ * y_, 0.0, 1.0) * mix(1.15, 0.16, smoothstep(0.1, 0.95, e + 0.5 * (n0 - 0.5))) * smoothstep(0.0, 0.10, e) * smoothstep(1.0, 0.80, e) * clamp(0.30 + 1.7 * (n1 - 0.25), 0.0, 1.3), a = 0.0;      // (a fan: close together where it comes from, a few far ahead. A round one was a ball of dots)
	if (dens <= 0.0) return vec2(0.0);
	for (int l = 0; l < 2; l++) {
		float K = l == 0 ? 9.0 : 17.0; vec2 tu = l == 0 ? vec2(0.83, 0.56) : vec2(0.36, -0.93), p = vec2(w.x * tu.x - w.y * tu.y, w.x * tu.y + w.y * tu.x) * K + float(who & 63u) * 1.37 + float(l) * 11.3, i = floor(p), f = p - i; float pc = px * K / R; uint id = who + uint(l) * 977u;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y)), j = i + o; float h = ss_rnd(j, id + 1u), big = ss_rnd(j, id + 2u); if (h > 0.85 * dens) continue;
			o += 1.3 * vec2(ss_rnd(j, id + 3u), ss_rnd(j, id + 4u)) - 0.15 - f; o = vec2(o.x * tu.x + o.y * tu.y, o.y * tu.x - o.x * tu.y);      // (two nets, both askew: along the card's own sides they were rows)
			 float rad = mix(0.0011, l == 0 ? 0.0055 : 0.0026, big * big * big * big) * K / R, s = max(rad, 0.75 * pc), d = length(o * vec2(0.55, 1.0)) / s;
			a = max(a, smoothstep(1.35, 0.25, d) * clamp(1.6 * rad / s, 0.0, 1.0)); }
	}
	float gone = 1.0 - smoothstep(0.45, 1.0, worn), haze = 1.0 - exp(-1.3 * thick * dens * (1.0 - worn)); a *= gone * smoothstep(0.0, 0.05, thick);
	return vec2((1.0 - (1.0 - 0.9 * a) * (1.0 - haze)) * smoothstep(1.0, 0.8, max(abs(c.x), abs(c.y))), mix(-0.55, 0.50, smoothstep(0.05, 0.75, e)) + 0.5 * (n1 - 0.5));      // (at its foot each stands in the others' shade, the sun is on its tips: one white all over had no shape)
}
void fragment() {
	if (v_a.a < 0.004) discard;
	float room = metres_off(textureLod(depth_tex, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX[2], INV_PROJECTION_MATRIX[3]) - metres_off(FRAGCOORD.z, INV_PROJECTION_MATRIX[2], INV_PROJECTION_MATRIX[3]), before = smoothstep(0.0, 1.0, room / (0.9 * v_q.w + 0.02));      // how much of the puff's own thickness hangs before what stands behind it
	if (before < 0.004) discard;
	vec2 c = v_q.xy, g;
	if (v_b.w > 4095.5) {      // 0.3.0: a ship's. In the Weather Service's photograph of force 12 the bow stands in a white wall, solid at its foot, feathered where the wind has it, and it goes off downwind as a veil: soft strands, no grains
		vec2 y = spray_burst(c.yx, v_c.w, v_c.z, uint(v_b.w) & 4095u, max(length(dFdx(c)), length(dFdy(c)))); float old = smoothstep(0.35, 0.75, v_c.z);
		if (old > 0.0) y = mix(y, spray_veil(c.yx, v_c.w, v_c.z, uint(v_b.w) & 4095u, max(length(dFdx(c)), length(dFdy(c))), 1.6) * vec2(0.7, 1.0), old);      // (at last it is mist)
		g = vec2(1.0 - exp(-3.2 * v_a.a * y.x), 2.0 * (y.y - 0.55));
	} else g = swarm(c.yx, v_c.w, v_q.w, v_c.z, v_a.a, uint(v_b.w), max(length(dFdx(c)), length(dFdy(c))) * v_q.w);
	float a = before * g.x * smoothstep(-0.02, 0.10 + 0.35 * v_q.w, v_q.z); if (a < 0.004) discard;
	float own = v_b.w > 4095.5 ? mix(0.54, 1.14, clamp(0.5 + 0.45 * g.y, 0.0, 1.0)) : 1.0;      // (under a closed sky there is no sunny side: a lump's own underside is what gives it shape)
	ALBEDO = (v_a.rgb + v_b.rgb * clamp(0.5 + 0.55 * dot(c, v_c.xy) + g.y, 0.0, 1.0)) * own; ALPHA = a;
}
