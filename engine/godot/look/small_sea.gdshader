// THE SEA ROUND THE SHIP, DRAWN IN LIGHT (28 Dec 2026, Gary: "What is useful is the one that shows how close the ship is to a surface, like in thalassa"; "Can hardly see hologram", when it stood in a small glass ball before bright sand: now it stands large on a black stage; thread "Design and build the ships").
// The ground and what stands on it as a small copy that keeps the world's own directions: what lies ahead in the picture lies ahead. Heights come from the map the sea already keeps of what lies under it (sea_floor_map.gd: tops of rock
// and coral, 19 cm a dot); under a roof from what the ship felt with rays (cockpit.gd, 1.25 m a cell). It is light, not matter: lines of one height every metre or two, a thin skin between them, brighter where
// it turns away from the eye. What comes near the hull glows warm.
// Prior work: Thalassa v20.19 src/style/cockpit-mfd.js, the hero screen (six arcs, orange under 7.5, yellow under 14.5). Kept: warm = near, the ship in small in the middle. Changed: the real ground instead of six arcs.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/small_sea.gdshaderinc"
void fragment() {
	float r = length(small_), here = on_stage((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX[3].xyz); if (r > 1.0 || r > open * 1.3 || here < 0.004) discard;
	vec3 d = w_ - at; float cs = cos(turned), sn = sin(turned); vec3 q = vec3(cs * d.x - sn * d.z, d.y, sn * d.x + cs * d.z);      // seen from the ship
	vec3 e_ = (q - vec3(0.0, 0.0, 0.25)) / vec3(2.20, 1.36, 2.35); float gap = (length(e_) - 1.0) * mix(2.2, 1.36, clamp(abs(e_.y) / max(length(e_), 1e-3), 0.0, 1.0));      // m from its skin: an egg, near enough
	vec3 n = normalize(up_), v = normalize(INV_VIEW_MATRIX[3].xyz - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); float lit = 0.25 + 0.85 * clamp(dot(n, normalize(vec3(-0.45, 0.75, 0.48))), 0.0, 1.0), k = clamp((w_.y - at.y) * 0.13 + 0.42, 0.0, 1.0), rim = pow(1.0 - abs(dot(n, v)), 3.0);
	vec3 hue = mix(vec3(0.012, 0.150, 0.190), vec3(0.300, 0.860, 0.800), k * k * (3.0 - 2.0 * k)); vec3 col = hue * mix(vec3(1.0), tone * 1.2, 0.15) * (0.24 + 0.16 * k) * lit + hue * rim * 0.45;      // a dark skin, deep below and pale above, so that the lines of height carry the form
	float below = 1.0 - smoothstep(-2.3, -1.2, d.y), near = mix(1.0 - smoothstep(2.4, 3.6, gap), 1.0 - smoothstep(0.7, 1.5, gap), below), close = 1.0 - smoothstep(0.30, 1.30, gap), warm = near * mix(0.22, 1.0, 1.0 - smoothstep(0.2, 3.2, gap)); vec3 fire = vec3(1.0, 0.34, 0.035);      // near: within 3 m of the hull; close: it will soon touch. The ground she glides over is no danger until it is much nearer (below)
	float fw = max(fwidth(w_.y), 1e-5); vec2 l = abs(fract(vec2(w_.y * 2.0, w_.y * 0.5) + 0.5) - 0.5) * vec2(0.5, 2.0) / fw, on = clamp(vec2(1.0, 1.35) - l, 0.0, 1.0) * clamp(vec2(0.16, 0.60) / fw - 0.6, 0.0, 1.0);      // thin every half metre, strong every two
	float line = max(on.x * 0.34 * (1.0 - smoothstep(11.0, 15.0, range)), on.y);
	col = mix(col, fire * (0.05 + 0.34 * lit + 0.5 * rim), max(near * 0.13, close * 0.80)); col += mix(mix(hue, vec3(0.55, 0.95, 0.90), 0.45) * 0.80, vec3(1.0, 0.60, 0.20) * 1.05, warm) * line * (1.0 - 0.55 * near);
	float gw = max(fwidth(gap / 0.8), 1e-5), in_ = fract(gap / 0.8); vec3 heat = mix(vec3(1.0, 0.045, 0.012), mix(vec3(1.0, 0.30, 0.02), vec3(1.0, 0.66, 0.22), smoothstep(1.4, 3.2, gap)), smoothstep(0.5, 1.5, gap));
	col += heat * near * (0.10 + 0.34 * warm) * clamp(min(in_ - 0.10, 0.80 - in_) / gw + 0.5, 0.0, 1.0) * step(0.0, gap);      // the ground and the rock itself wear the same bands as the water round the ship (look/small_sea_near.gdshader), softer: how near they come from below
	float five = length(d.xz) / 5.0; float fr = max(fwidth(five), 1e-5); col += vec3(0.30, 0.70, 0.68) * 0.40 * clamp(1.0 - abs(fract(five + 0.5) - 0.5) / fr, 0.0, 1.0) * step(0.5, five) * clamp(n.y * 2.0 - 0.8, 0.0, 1.0);      // a thin circle on the ground every 5 m: how far is far
	col *= mix(1.0, 0.45, smoothstep(0.30, 0.95, r));      // the ship's own place is the bright one
	if (sonar >= 0.0) { float s = length(d.xz) - sonar; col += vec3(0.38, 0.90, 0.48) * exp(-s * s / (range * range * 0.0009)) + vec3(0.05, 0.18, 0.10) * smoothstep(-0.30 * range, 0.0, s) * step(s, 0.0); }
	here *= 1.0 - smoothstep(0.80, 1.0, r);
	if (!FRONT_FACING) col *= 0.25;
	ALBEDO = col * 1.25 * here * glow; ALPHA = 0.8 * here * glow;      // unshaded = already in the camera's units
}
