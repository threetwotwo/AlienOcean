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
	vec3 hue = mix(vec3(0.040, 0.190, 0.420), vec3(0.260, 0.600, 1.000), k * k * (3.0 - 2.0 * k)); vec3 col = hue * (0.80 + 0.20 * k) * lit + hue * rim * 0.45;      // blue light (Gary, 28 Dec: "bluish hologram. More minimal"), full enough to be a ground by itself: with a thin skin only its lines were left, and by day not even those (29 Dec: "how to improve readability")
	float stands = smoothstep(-1.60, -1.30, d.y); vec3 rock = mix(vec3(0.200, 0.400, 0.620), vec3(0.420, 0.680, 0.900), clamp(d.y * 0.16 + 0.24, 0.0, 1.0)); col = mix(col, rock * (0.75 * lit + 0.45 * rim), stands); hue = mix(hue, vec3(0.75, 0.92, 1.0), stands);      // what stands as high as the hull is paler, like ice. (It was amber for an hour, as on the map beside it: then the warm shield before the rock could not be seen. Here warm means one thing: too near)
	float below = 1.0 - smoothstep(-2.3, -1.2, d.y), near = mix(1.0 - smoothstep(2.4, 3.6, gap), 1.0 - smoothstep(0.7, 1.5, gap), below), close = 1.0 - smoothstep(0.30, 1.30, gap), warm = near * mix(0.22, 1.0, 1.0 - smoothstep(0.2, 3.2, gap)); vec3 fire = vec3(1.0, 0.34, 0.035);      // near: within 3 m of the hull; close: it will soon touch. The ground she glides over is no danger until it is much nearer (below)
	float fw = max(fwidth(w_.y), 1e-5); float on = clamp(2.30 - abs(fract(w_.y * 0.5 + 0.5) - 0.5) * 2.0 / fw, 0.0, 1.0) * clamp(0.60 / fw - 0.6, 0.0, 1.0);
	float line = on;      // one line every two metres and no others
	col = mix(col, fire * (0.05 + 0.34 * lit + 0.5 * rim), max(near * 0.45, close * 0.90)); col += mix(mix(hue, vec3(0.50, 0.78, 1.00), 0.45) * 0.80, vec3(1.0, 0.60, 0.20) * 1.05, warm) * line * (1.0 - 0.55 * near);
	// (the ground wore the same bands as the water round the ship for an hour: too many stripes. Now one arc speaks for each side, look/small_sea_near.gdshader, and the ground only glows where it is close)
	col *= mix(1.0, 0.55, smoothstep(0.20, 0.90, r));      // the ship's own place is the bright one
	if (sonar >= 0.0) { float s = length(d.xz) - sonar; col += vec3(0.55, 0.85, 1.0) * exp(-s * s / (range * range * 0.0009)) + vec3(0.03, 0.10, 0.20) * smoothstep(-0.30 * range, 0.0, s) * step(s, 0.0); }
	if (open < 1.0) { float s = r - open * 1.25; col += vec3(0.50, 0.82, 1.0) * (exp(-s * s / 0.0006) * 1.1 + 0.22 * exp(s / 0.10) * step(s, 0.0)) * smoothstep(0.0, 0.10, open) * (1.0 - smoothstep(0.75, 1.0, open)); }      // as the ship wakes it runs outward behind one bright line
	here *= 1.0 - smoothstep(0.80, 1.0, r);
	if (!FRONT_FACING) col = vec3(0.010, 0.042, 0.080);      // the inside of a rock that the glass cuts through: dark water, not a brown hole
	ALBEDO = own_colour(col) * 1.25 * here * glow; ALPHA = 0.9 * here * glow;      // unshaded = already in the camera's units
}
