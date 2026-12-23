// Blockout eggs 0.2.0 (ecosystem thread, 23 Dec 2026): the eggs of a coral tree on their way up. One instance = one egg, placed on its branch; INSTANCE_CUSTOM = (when it lets go, m/s it rises,
// a random number, how big). The way it takes is core/m35_lives/bloom.gd egg_at(): slow between the trees, then off on the current, and it stays under the surface. An egg is a flat card turned to the eye, shaded as the ball it is. Whoever swims through pushes them aside for a while.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "res://look/screen_ao.gdshaderinc"
uniform float now = 0.0;
uniform vec3 current = vec3(-0.25, 0.0, 0.0);
uniform float crown_y = -7.0;
uniform float top_y = 2.2;
uniform vec4 passed[24];                         // where a swimmer was (xyz) and when (w)
uniform vec4 pushed[24];                         // which way it went, m/s (xyz), and how wide it is, m (w)
uniform float egg_s = 120.0;                      // how long an egg lasts
uniform float wake = 0.0;                         // the pink the trees' blue-green light wakes in an egg (nits), most while it is still among the tips
uniform vec3 egg : source_color = vec3(1.0, 0.60, 0.62);
varying float shown;
varying float lit;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz; vec4 q = INSTANCE_CUSTOM; float age = now - q.r, a = max(age, 0.0), under = min(a, max(crown_y - at.y, 0.0) / q.g);
	vec3 p = vec3(at.x, min(at.y + q.g * a, top_y - 0.12 * q.b), at.z) + current * (0.12 * under + (a - under));
	float f = q.b * 6.283; p += 0.22 * min(a * 0.12, 1.0) * vec3(sin(now * 0.31 + f), 0.35 * sin(now * 0.23 + f * 3.0), cos(now * 0.27 + f * 2.0)) * (1.0 + 2.5 * smoothstep(20.0, 80.0, a));
	float z = fract(q.b * 37.7) * 2.0 - 1.0, w_ = fract(q.b * 91.3) * 6.283; p += vec3(sqrt(1.0 - z * z) * cos(w_), 0.4 * z, sqrt(1.0 - z * z) * sin(w_)) * 2.6 * (1.0 - exp(-a / 45.0)) * step(p.y, top_y - 1.2);      // the water between the trees scatters a branch's eggs into a cloud
	vec3 off = vec3(0.0);
	for (int i = 0; i < 24; i++) { float s = now - passed[i].w; if (s < 0.0 || s > 9.0) continue; vec3 d = p - passed[i].xyz; float w = pushed[i].w, k = exp(-dot(d, d) / (w * w * 2.0)) * (1.0 - exp(-s / 0.35)) * exp(-s / 3.5); off += (normalize(d + vec3(1e-3)) * w * 0.35 + pushed[i].xyz * 0.12) * k; }
	p += (age > 0.0 ? 1.0 : 0.0) * off / (1.0 + length(off));
	float r = q.a * smoothstep(-15.0, -3.0, age) * (1.0 - smoothstep(egg_s * 0.79, egg_s * 0.99, a)), dist = length(p - CAMERA_POSITION_WORLD);
	r = r <= 0.0 ? 0.0 : max(r, 0.0014 * dist * smoothstep(0.0, 0.01, r));      // a far one keeps the width of a point, or it falls between the pixels
	r *= smoothstep(0.3, 1.1, dist);              // none right in front of the eye
	lit = wake * (0.45 + 0.55 * exp(-a / 45.0)); shown = r > 0.0 ? 1.0 : 0.0; VERTEX = (inverse(MODEL_MATRIX) * vec4(p + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * 2.0 * r, 1.0)).xyz;
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float d = dot(u, u); if (d > 1.0 || shown < 0.5) discard;
	NORMAL = normalize(vec3(u.x, -u.y, sqrt(1.0 - d) + 0.15));
	ALBEDO = egg; ROUGHNESS = 0.8; AO = min(AO, screen_ao(SCREEN_UV)); BACKLIGHT = egg * 0.6; EMISSION = lit * egg * egg * (0.6 + 0.4 * sqrt(1.0 - d)); }
