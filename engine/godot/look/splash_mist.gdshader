// Fine spray 0.1.0 (bubble and splash thread, 28 Dec 2026): what a hard blow tears so fine that no drop of it can be told apart: a white breath that leaves with the drops, stops in the air at once and goes with the wind.
// It gives a splash its body and a storm its white flags off the bow. A few puffs a row (look/splash_events), each only as strong as the blow: under 2 m/s there is none.
// Never a ball of cotton: every puff is shreds drawn out along its way, and it goes by wearing thin, not by fading.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/splash_events.gdshaderinc"
#include "res://look/sea_touch.gdshaderinc"
#include "res://look/spray_shreds.gdshaderinc"
const int EACH = 5;                  // SeaTouch.MIST
uniform float much = 1.0;
varying flat vec4 v_a;               // its light on the shaded side, how thick
varying flat vec4 v_b;               // what its sunny side gains; its number
varying flat vec4 v_c;               // the sun on the picture x, y; how worn 0..1; how much longer than wide
varying vec4 v_q;                    // place on it; m over the water there; m a unit is
void vertex() {
	int e = INSTANCE_ID / EACH, j = INSTANCE_ID - e * EACH; e = row_no(e); Row q = row_of(e); float t = now - q.t0; POSITION = vec4(2.0, 2.0, 2.0, 1.0); v_a = vec4(0.0); v_b = vec4(0.0); v_c = vec4(0.0); v_q = vec4(0.0);
	float hard = smoothstep(3.0, 14.0, q.u); bool off = q.kind > 1.5 && q.kind < 2.5; uint s = uint(q.who * 16.0 + 0.5) * 131u, u = uint(j) + 640u; float h1 = sp_rnd(s, u), h2 = sp_rnd(s, u + 8u), h3 = sp_rnd(s, u + 16u), h4 = sp_rnd(s, u + 24u);
	float wide_ = smoothstep(0.3, 2.0, q.r), T = min((0.18 + 0.05 * q.u + 0.5 * q.r) * mix(0.55, 1.0, h3), mix(0.65, 4.5, wide_));      // (a small body's spray is gone within a second: only a ship throws enough of it to hang and drift)
	if (t > 0.02 && t < T && hard > 0.0 && !off) {
		float a = sp_gather(6.2831853 * (float(j) + h1) / float(EACH), q, 0.6), f = sp_finger(a, q), sp = q.u * f * mix(0.45, 0.95, h2); vec3 d = sp_dir(a), v = q.v * 0.4 + sp * (cos(q.rise) * d + vec3(0.0, sin(q.rise), 0.0));
		float k = mix(5.0, 1.5, wide_); vec3 air = wind * 0.75 + vec3(0.0, 9.81 / k - 1.3, 0.0);      // (so fine that it falls slowly, and off a small body it stops in the air at once: flung far it was a ball of cotton in the sky)
		vec3 p = sp_fly(q.at + d * q.r * 0.9, v, k, t, air), w = sp_speed(v, k, t, air); float level = q.at.y + touch_top(vec2(p.x, -p.z), 0.05).x;
		float R = 0.30 * q.r + 0.03 + (0.045 * q.u) * mix(0.6, 1.3, h4) * (1.0 - exp(-1.1 * t)); R *= mix(1.0, 2.0, wide_ * hard);      // (what a ship's bow throws up is a wall of white, metres across)
		if (CAMERA_POSITION_WORLD.y > level) {
			vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vv = (VIEW_MATRIX * vec4(w, 0.0)).xyz; float z = -vp.z; if (z > 0.1) {
				float l = length(vv.xy), out_ = 1.0 + min(0.10 * l, 1.6); vec2 up = l > 0.05 ? vv.xy / l : vec2(0.0, 1.0), sd = vec2(up.y, -up.x), c = VERTEX.xy * 2.0; vec2 o = sd * c.x * R + up * c.y * R * out_; vp.xy += o;
				vec3 way = normalize(p - CAMERA_POSITION_WORLD), L = normalize(water_sun_air), lv = (VIEW_MATRIX * vec4(L, 0.0)).xyz, sky = sp_sky(), mid = sp_light(way, -0.75 * L + vec3(0.0, 0.3, 0.0), sky), sunny = sp_light(way, L, sky);
				float th = mix(0.28, 0.95, wide_) * hard * mix(0.45, 1.0, f) * smoothstep(0.02, 0.12, t) * smoothstep(0.6, 2.2, z / (0.3 + R)) * much;      // (one that comes to the lens thins: no veil before the eye)
				v_a = vec4(mid * water_exposure, th); v_b = vec4((sunny - mid) * water_exposure, float(sp_mix(s + u) & 4095u)); v_c = vec4(dot(lv.xy, sd), dot(lv.xy, up), t / T, out_); v_q = vec4(c, p.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y - level, R);
				POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
			}
		}
	}
}
void fragment() {
	if (v_a.a < 0.004) discard;
	vec2 c = v_q.xy, g = spray_shreds(c.yx, v_c.w, v_q.w, v_c.z, v_a.a, uint(v_b.w)); float a = g.x * smoothstep(-0.02, 0.10 + 0.35 * v_q.w, v_q.z); if (a < 0.004) discard;
	ALBEDO = v_a.rgb + v_b.rgb * clamp(0.5 + 0.55 * dot(c, v_c.xy) + g.y, 0.0, 1.0); ALPHA = a;
}
