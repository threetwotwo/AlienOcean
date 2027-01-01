// WHERE DROPS STRIKE THE SEA 0.1.0 (1 Jan 2027, rain thread): a small crown torn at its rim, beads thrown off it, then the thin stalk that stands up out of the closing hole with one bead on top. All over in a third of a second.
// No memory: place and moment follow from the quad's number and the clock. It stands on the drawn waves (the sea's own maps, read at its corner).
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
//! storm
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/rain_air.gdshaderinc"
global uniform vec3 water_sun_air; global uniform float water_sun_lux;
uniform float strong = 1.0;
varying flat vec3 col_; varying flat vec4 k_;      // seconds since it struck, a number of its own, opacity, how many pixels one unit is
varying flat float tilt_;      // how far one looks down on it: 0 level, 1 straight down
const float CROWN = 0.13, TALL = 3.4;      // s the crown stands; how high the quad reaches, in crown widths
void vertex() {
	int id = int(UV.x + 0.5), box = int(UV.y + 0.5); vec2 c = vec2(VERTEX.x, VERTEX.y * 0.5 + 0.5); UV = c; POSITION = vec4(0.0, 0.0, -2.0, 1.0); vec3 cam = CAMERA_POSITION_WORLD; vec2 eye = vec2(cam.x, -cam.z), S; float sec, own, size, reach; bool on;
	for (int once = 0; once < 1; once++) {      // (break = nothing to draw)
	if (box < 2) {      // near: the squares round the eye, the very hits whose rings are drawn
		int n = box == 0 ? 30 : 46, nets = box == 0 ? 4 : 2, l = id / (n * n) + (box == 0 ? 0 : 4); int k = id % (n * n); if (l > (box == 0 ? 3 : 5)) break;
		float s, life, age; vec2 ax, at; rain_net(l, s, life, ax); ivec2 sq = ivec2(floor(vec2(dot(eye, ax), dot(eye, vec2(-ax.y, ax.x))) / s)) + ivec2(k % n, k / n) - n / 2; on = rain_hit(l, sq, life, at, age, own);
		vec2 q = (vec2(sq) + 0.5 + at) * s; S = q.x * ax + q.y * vec2(-ax.y, ax.x); sec = age * life; size = box == 0 ? mix(0.007, 0.012, own) : mix(0.013, 0.024, own * own); reach = 0.5 * float(n) * s;
	} else {      // farther out: hits that nobody can count, as many as the eye still sees
		float B = 52.0, t = rain_k.y / 0.34 + rain_h3(id, box, 11).x; int n = int(floor(t)) & 4095; vec3 d = rain_h3(id ^ (n * 7919), box, n); sec = fract(t) * 0.34; S = d.xy * B; S = eye + mod(S - eye + 0.5 * B, B) - 0.5 * B; own = d.z / max(rain_k.x, 1e-3); on = own < 1.0; size = mix(0.018, 0.034, own); reach = 0.5 * B;
	}
	float much = rain_sheets(vec2(S.x, -S.y)); if (!on || own > much || sec > 0.34) break;
	vec3 D = sea_disp_at(S, 0.07), p = vec3(S.x + D.x, water_y + D.z, -(S.y + D.y)); float far_ = length(p.xz - cam.xz), edge = (1.0 - smoothstep(0.75 * reach, reach, far_)) * rain_roof(p), z = -(VIEW_MATRIX * vec4(p, 1.0)).z, px = 2.0 * z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); if (box == 2) edge *= smoothstep(6.0, 10.0, far_);
	if (z < 0.2 || edge <= 0.0) break;
	float fit = max(size, 0.55 * px); vec3 up = normalize(vec3(rain_k.z * 0.25, 1.0, rain_k.w * 0.25)); p += normalize(INV_VIEW_MATRIX[0].xyz) * c.x * 2.0 * fit + up * (c.y * (TALL + 0.6) - 0.6) * fit;
	vec4 e = VIEW_MATRIX * vec4(p, 1.0); e.xyz *= 0.996; POSITION = PROJECTION_MATRIX * e;
	vec3 V = normalize(p - cam), L = normalize(water_sun_air); float cs = dot(V, L); vec3 sky = sky_dome_nits(vec3(0.0, 1.0, 0.0)) * 0.55 + sky_dome_nits(normalize(vec3(V.x, 0.45, V.z))) * 0.45; tilt_ = clamp(-V.y, 0.05, 0.95);
	col_ = sky + step(0.0, L.y) * water_sun_lux * vec3(1.0, 0.95, 0.86) * (0.05 + 0.35 * pow(max(cs, 0.0), 8.0)) * 0.3; k_ = vec4(sec, fract(own * 7.31 + float(id) * 0.618), clamp(strong * edge * pow(size / fit, 1.3), 0.0, 1.0), fit / px);
	}
}
float bead(vec2 p, vec2 at, float r, float aa) { return smoothstep(r + aa, max(r - aa, 0.0), length(p - at)); }
void fragment() {
	float sec = k_.x, s = k_.y, aa = clamp(0.9 / k_.w, 0.03, 0.7), o = 0.0; vec2 p = vec2(UV.x * 2.0, UV.y * (TALL + 0.6) - 0.6);      // one unit = the crown's width at its foot
	float u = sec / CROWN;
	if (u < 1.0) {      // a thin wall that leans outward, seen from above into its mouth; its rim stands in uneven fingers
		float h = 2.9 * u * (1.0 - u) * (0.7 + 0.6 * fract(s * 5.1)), r0 = 0.40 + 0.35 * u, r1 = r0 * (1.15 + 0.35 * u), x = p.x / r1, in_ = sqrt(max(1.0 - x * x, 0.0)), th = asin(clamp(x, -1.0, 1.0)), thin = 1.0 - 0.75 * u;
		float fb = sin(th * 5.0 + s * 40.0) * 0.5 + sin(th * 11.0 + s * 71.0) * 0.5, ff = sin(th * 4.0 - s * 53.0) * 0.5 + sin(th * 9.0 + s * 31.0) * 0.5; float back = h * (1.0 + 0.22 * fb) + r1 * tilt_ * in_, front = h * (1.0 + 0.22 * ff) - r1 * tilt_ * in_, foot = -r0 * tilt_ * sqrt(max(1.0 - p.x * p.x / (r0 * r0), 0.0));
		float side = smoothstep(1.0 + aa, 1.0 - aa, abs(x)), e = pow(abs(x), 3.0); o = side * smoothstep(back + aa, back - aa, p.y) * smoothstep(foot - aa, foot + aa, p.y) * (0.26 + 0.44 * e) * thin;
		o = max(o, side * thin * 0.85 * smoothstep(0.10 + aa, 0.0, abs(p.y - front)) * (0.55 + 0.45 * ff)); o = max(o, side * thin * 0.60 * smoothstep(0.08 + aa, 0.0, abs(p.y - back)) * (0.5 + 0.5 * fb));
	}
	for (int i = 0; i < 5; i++) { vec3 q = fract(sin(vec3(float(i) + s * 17.0) * vec3(127.1, 311.7, 74.7)) * vec3(4375.85, 2246.82, 3571.19)); float t = sec / 0.24, r = 0.05 + 0.09 * q.z * q.z; vec2 v = vec2((q.x - 0.5) * 3.4, 2.4 + 3.2 * q.y); vec2 at = vec2((0.35 * sign(v.x)) + v.x * t, v.y * t * 1.5 - 5.2 * t * t); if (t < 1.0) o = max(o, bead(p, at, r, aa) * 0.65 * smoothstep(0.0, 0.2, at.y)); }
	float b = (sec - 0.10) / 0.24; if (b > 0.0 && b < 1.0 && s > 0.62) { float h = (1.1 + 1.7 * s) * 4.0 * b * (1.0 - b); o = max(o, smoothstep(0.17 + aa, 0.05, abs(p.x) * (1.0 + 0.5 * p.y)) * smoothstep(h + aa, h - aa, p.y) * smoothstep(-0.25, 0.0, p.y) * 0.45); o = max(o, bead(p, vec2(0.0, h + 0.08), 0.17, aa)); }
	ALPHA = clamp(o * k_.z * 0.9, 0.0, 1.0); ALBEDO = col_ * water_exposure * (0.80 + 0.30 * clamp(p.y, 0.0, 1.0));
}
