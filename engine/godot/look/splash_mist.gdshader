// Fine spray 0.6.0 (0.6.0, 29 Dec: a ship's is one smooth wall, then one sheet with the wind: spray_burst; what her parts throw overlaps along her side, and none hangs higher than its speed carries it) (bubble and splash thread, 28 Dec 2026): what a hard blow tears so fine that no drop of it can be told apart: a white breath that leaves with the drops, stops in the air at once and goes with the wind.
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
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec4 v_a;               // its light on the shaded side, how thick
varying flat vec4 v_b;               // what its sunny side gains; its number
varying flat vec4 v_c;               // the sun on the picture x, y; how worn 0..1; how much longer than wide
varying flat float v_top;             // how high over the water it can have come, m
varying vec3 v_air;                  // where this corner is in the air that flies with the wind (look/spray_shreds)
varying vec4 v_q;                    // place on it; m over the water there; m a unit is
void vertex() {
	int e = INSTANCE_ID / EACH, j = INSTANCE_ID - e * EACH; e = row_no(e); Row q = row_of(e); float t = now - q.t0; POSITION = vec4(2.0, 2.0, 2.0, 1.0); v_a = vec4(0.0); v_b = vec4(0.0); v_c = vec4(0.0); v_q = vec4(0.0); v_air = vec3(0.0); v_top = 0.0;
	float wide_ = smoothstep(0.3, 2.0, q.r), hard = mix(smoothstep(3.0, 14.0, q.u), smoothstep(4.5, 13.0, q.u), wide_); bool off = q.kind > 1.5 && q.kind < 2.5; uint s = uint(q.who * 16.0 + 0.5) * 131u, u = uint(j) + 640u; float h1 = sp_rnd(s, u), h2 = sp_rnd(s, u + 8u), h3 = sp_rnd(s, u + 16u), h4 = sp_rnd(s, u + 24u);
	float T = min((0.18 + 0.05 * q.u + 0.5 * q.r) * mix(0.55, 1.0, h3), mix(0.65, 4.5, wide_)) * mix(1.0, mix(0.22, 1.0, h3 * h3 * h3), wide_);      // (a small body's spray is gone within a second: only a ship throws enough of it to hang and drift; most of that too is down again within a second, a few shreds fly on)
	if (j > 4 && wide_ < 0.5) t = -1.0;      // (three more for a ship)
	if (t > 0.02 && t < T && hard > 0.0 && !off) {
		float a = sp_gather(6.2831853 * (float(j) + h1) / float(EACH), q, 0.6), f = sp_finger(a, q), sp = q.u * f * mix(0.45, 0.95, h2); bool root = wide_ > 0.5 && j < 3; if (root) sp *= 0.38;      // (three of a ship's stay low and dense: the white wall stands in the water, it does not hang over it)
		vec3 d = sp_dir(a), v = q.v * 0.4 + sp * (cos(q.rise) * d + vec3(0.0, sin(q.rise), 0.0));
		float k = mix(5.0, 1.5, wide_); vec3 air = wind * 0.75 + vec3(0.0, 9.81 / k - 1.3, 0.0);      // (so fine that it falls slowly, and off a small body it stops in the air at once: flung far it was a ball of cotton in the sky)
		vec3 p = sp_fly(q.at + d * q.r * 0.9, v, k, t, air), w = sp_speed(v, k, t, air); float level = q.at.y + touch_top(vec2(p.x, -p.z), 0.05).x;
		float R = 0.30 * q.r + 0.03 + (0.045 * q.u) * mix(0.6, 1.3, h4) * (1.0 - exp(-1.1 * t)); float R0 = 0.30 * q.r + 0.03, thin = mix(1.0, pow(R0 / R, 1.6), wide_); R *= mix(1.0, 2.0, wide_ * hard); float side = mix(1.0, max(root ? 2.6 * q.r / R : 1.6, 1.0), wide_); thin *= mix(1.0, 1.0 / sqrt(side), 0.6);      // (her side is a row of places that strike the water one beside the other, some five metres apart: what each throws is as wide as that and more, or they stood along her like a row of bushes)      // (what a ship's bow throws up is a wall of white, metres across. It holds the same water however wide it grows, so it thins as it spreads)
		if (CAMERA_POSITION_WORLD.y > level) {
			vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vv = (VIEW_MATRIX * vec4(w, 0.0)).xyz; float z = -vp.z; if (z > 0.1) {
				float l = length(vv.xy), out_ = 1.0 + min(mix(0.10, 0.07, wide_) * l, mix(1.6, mix(0.15, 1.3, smoothstep(0.15, 0.9, t / T)), wide_)); vec2 up = l > 0.05 ? vv.xy / l : vec2(0.0, 1.0), sd = vec2(up.y, -up.x), c = VERTEX.xy * 2.0; vec2 o = sd * c.x * R * side + up * c.y * R * out_; vp.xy += o; out_ /= side; R *= side;
				vec3 way = normalize(p - CAMERA_POSITION_WORLD), L = normalize(water_sun_air), lv = (VIEW_MATRIX * vec4(L, 0.0)).xyz, sky = sp_sky(), mid = sp_light(way, -0.75 * L + vec3(0.0, 0.3, 0.0), sky), sunny = sp_light(way, L, sky);
				float th = mix(0.28, 0.95, wide_) * hard * mix(0.45, 1.0, f) * thin * (root ? 1.5 : mix(1.0, mix(1.0, 0.32, smoothstep(0.4, mix(1.5, 6.0, hard), p.y - q.at.y)), wide_)) * smoothstep(0.02, 0.12, t) * smoothstep(0.6, 2.2, z / (0.3 + R)) * much;      // (one that comes to the lens thins: no veil before the eye)
				v_a = vec4(mid * water_exposure, th); v_b = vec4((sunny - mid) * water_exposure, float(sp_mix(s + u) & 4095u) + (wide_ > 0.5 ? 4096.0 : 0.0)); v_c = vec4(dot(lv.xy, sd), dot(lv.xy, up), t / T, out_); v_q = vec4(c, p.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y - level, R);
				float up_ = q.u * sin(q.rise); v_top = 0.3 + up_ * up_ / 20.0 + 0.10 * length(wind.xz) * t + 1e3 * (1.0 - wide_);      // (water thrown at that speed comes no higher; a small body's is not cut)
				vec3 at_ = p + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).xyz; vec2 wd = length(wind.xz) > 0.5 ? normalize(wind.xz) : vec2(1.0, 0.0); v_air = vec3(dot(at_.xz, wd) - 0.80 * length(wind.xz) * now, dot(at_.xz, vec2(-wd.y, wd.x)), at_.y);
				POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
			}
		}
	}
}
float metres_off(float d, vec4 m2, vec4 m3) { d = max(d, 1e-6); return -(m2.z * d + m3.z) / (m2.w * d + m3.w); }
void fragment() {
	if (v_a.a < 0.004) discard;
	float room = metres_off(textureLod(depth_tex, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX[2], INV_PROJECTION_MATRIX[3]) - metres_off(FRAGCOORD.z, INV_PROJECTION_MATRIX[2], INV_PROJECTION_MATRIX[3]), before = smoothstep(0.0, 1.0, room / (0.9 * v_q.w + 0.02));      // how much of the puff's own thickness hangs before what stands behind it
	if (before < 0.004) discard;
	vec2 c = v_q.xy, g;
	if (v_b.w > 4095.5) {      // 0.3.0: a ship's. In the Weather Service's photograph of force 12 the bow stands in a white wall, solid at its foot, feathered where the wind has it, and it goes off downwind as a veil: soft strands, no grains
		vec2 y = spray_burst(c.yx, v_c.w, v_c.z, uint(v_b.w) & 4095u, max(length(dFdx(c)), length(dFdy(c))) * v_q.w, v_air);
		g = vec2(1.0 - exp(-3.2 * v_a.a * y.x), 2.0 * (y.y - 0.55));
	} else g = spray_shreds(c.yx, v_c.w, v_q.w, v_c.z, v_a.a, uint(v_b.w));
	float a = before * g.x * (v_b.w > 4095.5 ? smoothstep(-0.9, 0.1, v_q.z / v_q.w) : smoothstep(-0.02, 0.10 + 0.35 * v_q.w, v_q.z)) * (v_b.w > 4095.5 ? spray_top(v_air.x + 0.80 * length(wind.xz) * now + 0.8 * v_air.y, v_q.z, v_top, now) : 1.0); if (a < 0.004) discard;
	float own = v_b.w > 4095.5 ? mix(0.54, 1.14, clamp(0.5 + 0.45 * g.y, 0.0, 1.0)) : 1.0;      // (under a closed sky there is no sunny side: a lump's own underside is what gives it shape)
	ALBEDO = (v_a.rgb + v_b.rgb * clamp(0.5 + 0.55 * dot(c, v_c.xy) + g.y, 0.0, 1.0)) * own; ALPHA = a;
}
