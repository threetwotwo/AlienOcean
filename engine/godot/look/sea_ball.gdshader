// THE SEA ROUND THE SHIP, DRAWN IN LIGHT (28 Dec 2026, Gary: "What is useful is the one that shows how close the ship is to a surface, like in thalassa"; "The glass ball can be holographic"; thread "Design and build the ships").
// The ground and what stands on it as a small copy that keeps the world's own directions: what lies ahead in the ball lies ahead. Heights come from the map the sea already keeps of what lies under it (sea_floor_map.gd: tops of rock
// and coral, 19 cm a dot); under a roof from what the ship felt with rays (cockpit.gd, 1.25 m a cell). It is light, not matter: lines of one height every metre or two, a skin between them that one half sees through (thinner, and over bright sand its shapes were lost), brighter where
// it turns away from the eye. What comes near the hull glows warm.
// Prior work: Thalassa v20.19 src/style/cockpit-mfd.js, the hero screen (six arcs, orange under 7.5, yellow under 14.5). Kept: warm = near, the ship in small in the middle. Changed: the real ground instead of six arcs.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/sea_ball.gdshaderinc"
void fragment() {
	float r = length(small_); if (r > 1.0 || r > open * 1.3 || small_.y * ball < lamp_y) discard;
	vec3 d = w_ - at; float cs = cos(turned), sn = sin(turned); vec3 q = vec3(cs * d.x - sn * d.z, d.y, sn * d.x + cs * d.z);      // seen from the ship
	vec3 e_ = (q - vec3(0.0, 0.0, 0.25)) / vec3(2.20, 1.36, 2.35); float gap = (length(e_) - 1.0) * mix(2.2, 1.36, clamp(abs(e_.y) / max(length(e_), 1e-3), 0.0, 1.0));      // m from its skin: an egg, near enough
	vec3 n = normalize(up_), v = normalize(INV_VIEW_MATRIX[3].xyz - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); float lit = 0.35 + 0.75 * clamp(dot(n, normalize(vec3(-0.45, 0.75, 0.48))), 0.0, 1.0), k = clamp(small_.y * 0.62 + 0.66, 0.0, 1.0), rim = pow(1.0 - abs(dot(n, v)), 2.5);
	vec3 hue = mix(vec3(0.05, 0.42, 0.46), vec3(0.16, 0.78, 0.72), k); vec3 col = hue * mix(vec3(1.0), tone * 1.25, 0.30) * (0.16 + 0.38 * k) * lit + hue * rim * 0.60;
	float fw = max(fwidth(w_.y), 1e-5), fine = 1.0 - smoothstep(12.0, 16.0, range); vec2 l = abs(fract(vec2(w_.y, w_.y * 0.5) + 0.5) - 0.5) * vec2(1.0, 2.0) / fw, on = clamp(1.3 - l, 0.0, 1.0) * clamp(vec2(0.30, 0.60) / fw - 0.6, 0.0, 1.0);
	float line = max(on.x * fine * 0.45, on.y), near = pow(1.0 - smoothstep(0.4, 3.2, gap), 1.4);
	col = mix(col, vec3(1.0, 0.36, 0.05) * (0.22 + 0.60 * lit + 0.5 * rim), near * 0.95); col += mix(hue * 0.75, vec3(1.0, 0.72, 0.30), near) * line * (0.65 + 0.85 * k);
	float five = length(d.xz) / 5.0; float fr = max(fwidth(five), 1e-5); col += hue * 0.55 * clamp(1.2 - abs(fract(five + 0.5) - 0.5) / fr, 0.0, 1.0) * step(0.5, five) * clamp(n.y * 2.0 - 0.8, 0.0, 1.0);      // a thin circle on the ground every 5 m: how far is far
	if (sonar >= 0.0) { float s = length(d.xz) - sonar; col += vec3(0.38, 0.90, 0.48) * exp(-s * s / (range * range * 0.0009)) + vec3(0.05, 0.18, 0.10) * smoothstep(-0.30 * range, 0.0, s) * step(s, 0.0); }
	float w = fwidth(r), edge = smoothstep(0.965 - w, 0.972, r); float fade = 1.0 - 0.60 * smoothstep(0.66, 0.97, r); col = col * fade + vec3(0.25, 0.80, 0.78) * edge * 0.45;      // toward the ball's wall it thins out; where the wall cuts it, a thread of light
	if (!FRONT_FACING) col = hue * 0.40 * fade + col * 0.25;      // a hill that the wall cuts open shows a filled cut, not a dark hole
	ALBEDO = col * glow; ALPHA = (0.62 + 0.20 * near) * fade * glow;      // unshaded = already in the camera's units
}
