// FALLING RAIN 0.1.0 (1 Jan 2027, rain thread). Every drop is a ball of water that falls at 6 to 9 m/s and shows the whole sky behind it upside down: so it is as bright as the sky, whatever it falls before.
// Before the sky one hardly sees it, before a dark hull or a wave it is a pale thread (that is how photographs have it). The thread is as long as the drop falls while the shutter stands open.
// One mesh of quads, no memory: a drop's place follows from its number and the clock, in three boxes that go along with the eye (8, 24 and 70 m wide). The far ones stand for many drops each.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/rain_air.gdshaderinc"
global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_exposure; global uniform float water_y;
uniform vec3 eye_v = vec3(0.0); uniform float shutter = 0.011; uniform float strong = 1.0;
varying flat vec3 col_; varying flat vec3 k_;      // opacity, half length over half width, how far out of focus
void vertex() {
	int id = int(UV.x + 0.5), box = UV.y < 0.5 ? 0 : UV.y < 1.5 ? 1 : 2; vec3 h = rain_h3(id, box, 1), g = rain_h3(id, box, 2); vec2 c = VERTEX.xy; UV = c; POSITION = vec4(0.0, 0.0, -2.0, 1.0);
	float B = box == 0 ? 7.0 : box == 1 ? 22.0 : 64.0, mm = mix(1.0, 4.0, g.x * g.x * g.x), fall = 9.65 - 10.3 * exp(-0.6 * mm); vec3 v = vec3(rain_k.z * fall, -fall, rain_k.w * fall) * (1.0 + vec3(0.12, 0.05, 0.12) * (g - 0.5));      // (Atlas, Srivastava, Sekhon 1973)
	vec3 cam = CAMERA_POSITION_WORLD, p = (h + vec3(0.0, g.y, 0.0)) * B + v * rain_k.y; p = cam + mod(p - cam + 0.5 * B, B) - 0.5 * B;
	vec3 e = (VIEW_MATRIX * vec4(p, 1.0)).xyz; float z = -e.z, edge = 1.0 - smoothstep(0.38 * B, 0.5 * B, length(p - cam)); if (z > 0.25 && p.y > water_y - 9.0 && edge > 0.0 && rain_roof(p) > 0.5 && g.z < 0.15 + 0.85 * rain_k.x) {
		float much = (0.35 + 0.9 * h.y) * rain_sheets(p.xz - rain_k.zw * (p.y - water_y)), px = 2.0 * z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), blur = max(0.8 / z - 0.5, 0.0) * 0.0035, real = mm * 0.0005 * (box == 0 ? 1.0 : box == 1 ? 1.25 : 2.0), wide = max(real + blur, 0.62 * px);
		vec3 run = mat3(VIEW_MATRIX) * (v - eye_v); vec2 way = run.xy - e.xy / e.z * run.z; float len = length(way) * shutter * (box == 2 ? 1.9 : box == 1 ? 1.25 : 1.0) * 0.5; vec2 d = way / max(length(way), 1e-4);
		e.xy += d * c.y * (len + wide) + vec2(-d.y, d.x) * c.x * wide; POSITION = PROJECTION_MATRIX * vec4(e, 1.0);
		vec3 V = normalize(p - cam), L = normalize(water_sun_air); vec3 up = sky_dome_nits(normalize(vec3(V.x * 0.5, 1.0, V.z * 0.5))), on = sky_dome_nits(normalize(vec3(V.x, 0.45, V.z)));
		float cs = dot(V, L); col_ = (up * 0.45 + on * 0.50) * mix(0.85, 1.35, g.y) + step(0.0, L.y) * water_sun_lux * vec3(1.0, 0.95, 0.86) * (0.012 + 0.5 * pow(max(cs, 0.0), 24.0)) * 0.3;
		k_ = vec3(clamp(strong * much * edge * smoothstep(0.45, 1.5, z) * mix(1.0, 0.3, smoothstep(1.2, 4.0, wide / px)) * (real / wide) * (box == 0 ? 0.40 : box == 1 ? 0.62 : 1.90), 0.0, 0.55), (len + wide) / wide, smoothstep(0.0, 0.004, blur));
	}
}
void fragment() {
	float x = UV.x, l = k_.y, y = max(abs(UV.y) * l - (l - 1.0), 0.0), r2 = x * x + y * y; if (r2 > 1.0) discard;
	float in_ = mix(pow(1.0 - r2, 0.8), (1.0 - r2) * 0.55, k_.z);      // (out of focus it is a soft breath, no stick)
	ALPHA = k_.x * in_ * (1.0 - 0.45 * UV.y * UV.y); ALBEDO = col_ * water_exposure * (1.0 + 0.35 * (1.0 - x * x));
}
