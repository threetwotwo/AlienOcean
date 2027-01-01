// RAIN THAT STRIKES A THING, AND WHAT DRIPS OFF IT 0.1.0 (1 Jan 2027, rain thread). On what looks up each drop bursts into a handful of beads that leap a hand's breadth (the pale fur on a car's roof in a downpour);
// at the lowest places the water gathers, hangs a moment and falls, faster and faster. No memory: when and what follows from the quad's number and the rain's clock. adapters/godot/wet_body.gd finds the places.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/rain_air.gdshaderinc"
global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_exposure; global uniform float water_y;
uniform float drip = 0.0;      // 0..1: how much runs off (rain, or the sea it has just left)
varying flat vec3 col_; varying flat vec4 k_;      // age 0..1 (burst) or -1 (a falling drop), a number of its own, opacity, pixels in a unit
void vertex() {      // VERTEX: the place in the thing's own axes, NORMAL: the way its skin looks, UV: corner, UV2: number, kind (0 burst, 1 drip)
	int id = int(UV2.x + 0.5); vec2 c = UV * 2.0 - 1.0; POSITION = vec4(0.0, 0.0, -2.0, 1.0); vec3 cam = CAMERA_POSITION_WORLD, n = normalize(mat3(MODEL_MATRIX) * NORMAL), p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float life = UV2.y < 0.5 ? 0.20 : 0.0;
	for (int once = 0; once < 1; once++) {
		float far_ = length(p - cam), px = 2.0 * far_ / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), a, half_w; vec4 e; if (far_ > 30.0 || p.y < water_y) break;
		if (UV2.y < 0.5) {
			if (rain_k.x <= 0.0 || n.y < 0.12) break; float t = rain_k.y / life + rain_h3(id, 1, 1).x; int k = int(floor(t)) & 4095; vec3 h = rain_h3(id, k, 2); if (h.z > rain_k.x * rain_sheets(p.xz) * (0.35 + 0.65 * n.y)) break;
			vec3 s1 = normalize(cross(n, vec3(0.31, 0.2, 0.93))), s2 = cross(n, s1); p += (s1 * (h.x - 0.5) + s2 * (h.y - 0.5)) * 0.07; float size = mix(0.022, 0.05, h.z / max(rain_k.x, 0.1)); half_w = size; vec3 up = normalize(n + vec3(0.0, 0.8, 0.0));
			e = VIEW_MATRIX * vec4(p + up * (c.y * 0.5 + 0.42) * 2.0 * size, 1.0); e.x += c.x * size; k_ = vec4(fract(t), h.x, 1.0, size / px); a = clamp(0.9 * pow(clamp(0.06 * size / px, 0.0, 1.0), 0.8) * 1.0, 0.0, 0.5);
		} else {
			vec3 h0 = rain_h3(id, 5, 3); float turn = mix(0.9, 3.2, h0.x) / max(drip, 0.05), t = rain_k.y / turn + h0.y, s = fract(t) * turn, hang = 0.35, f = max(s - hang, 0.0), fell = 4.9 * f * f; vec3 h = rain_h3(id, int(floor(t)) & 4095, 4); if (drip <= 0.02 || h.z > 0.35 + 0.65 * drip) break;
			p.y -= 0.004 + fell; p.xz += rain_k.zw * fell * 0.12; if (p.y < water_y || fell > 6.0) break; float r = 0.0027 * (s < hang ? smoothstep(0.0, hang, s) : 1.0), w = max(r, 0.6 * px), l = w + 9.8 * f * 0.011 * 0.5; e = VIEW_MATRIX * vec4(p, 1.0); e.x += c.x * w; e.y += c.y * l; k_ = vec4(-1.0, h.x, 1.0, l / w); a = clamp(0.85 * r / w * 1.4, 0.0, 0.9);
		}
		e.xyz *= 0.995; POSITION = PROJECTION_MATRIX * e; UV = c; k_.z = a;
		vec3 V = normalize(p - cam), L = normalize(water_sun_air); col_ = sky_dome_nits(vec3(0.0, 1.0, 0.0)) * 0.6 + sky_dome_nits(normalize(vec3(V.x, 0.45, V.z))) * 0.5 + step(0.0, L.y) * water_sun_lux * (0.05 + 0.35 * pow(max(dot(V, L), 0.0), 8.0)) * 0.3;
	}
}
void fragment() {
	float o = 0.0; if (k_.x < 0.0) { float y = max(abs(UV.y) * k_.w - (k_.w - 1.0), 0.0), r2 = UV.x * UV.x + y * y; o = smoothstep(1.0, 0.4, r2); }
	else {
		float aa = clamp(1.0 / k_.w, 0.02, 0.5), t = k_.x; vec2 p = vec2(UV.x, UV.y * 0.5 + 0.42) ;
		for (int i = 0; i < 7; i++) { vec3 q = fract(sin(vec3(float(i) + k_.y * 17.0) * vec3(127.1, 311.7, 74.7)) * vec3(4375.85, 2246.82, 3571.19)); vec2 v = vec2((q.x - 0.5) * 1.9, 1.0 + 1.9 * q.y); vec2 at = vec2(v.x * t, v.y * t - 2.2 * t * t); float r = 0.014 + 0.032 * q.z * q.z * q.z; o = max(o, smoothstep(r + aa, max(r - aa, 0.0), length(p - at)) * smoothstep(1.0, 0.7, t)); }
		o = max(o, 0.5 * smoothstep(0.5, 0.0, t) * smoothstep(0.14 + 0.35 * t + aa, 0.05, abs(p.x)) * smoothstep(0.10 + 0.5 * t * (1.0 - t) + aa, 0.0, abs(p.y)));
	}
	ALPHA = clamp(o * k_.z, 0.0, 1.0); ALBEDO = col_ * water_exposure;
}
