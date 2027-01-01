// THE GLASS OF THE SHIP'S DISPLAYS (28 Dec 2026, thread "Design and build the ships"): a flat pane whose edge is ground round, as on any good instrument. It is clear; only its round edge catches the bright water overhead. Needs water_physics and water_fill_read.
vec2 pane_out(vec2 p, vec2 half_, float r) { vec2 e = abs(p) - half_ + r; vec2 o = e.x > 0.0 && e.y > 0.0 ? normalize(e) : e.x > e.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0); return o * sign(p); }
vec3 ground_edge(vec3 w, vec3 v, mat3 axes, vec2 p, vec2 half_, float r, float d) {      // v: to the eye; axes: right, up, out of the pane; d: m from its edge, below 0 inside. In the camera's own units
	float t = smoothstep(-0.0052, -0.0012, d); if (t <= 0.0) return vec3(0.0);
	vec2 o = pane_out(p, half_, r); vec3 n = normalize(axes[2] + (axes[0] * o.x + axes[1] * o.y) * t * 0.85), k = reflect(-v, n); float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	return w_fill_at(max(water_y - w.y, 0.0), 0.5 + 0.5 * k.y) * water_exposure * f * (0.5 + 5.0 * smoothstep(0.50, 0.80, k.y)) * t * (1.0 - smoothstep(-0.0016, -0.0006, d));
}
// WHAT MAKES THEM SCREENS (29 Dec 2026, Gary: "CRT: just some slight yet tasteful screen optics effect. To sell the illusion"). Four small things a real tube does, none that moves, since what moves draws the eye off the ocean:
//   the picture is made of fine lines, bent a little with the glass; they are seen from close by and are gone before they could shimmer
//   the glass is gently curved: the picture is a little weaker toward its corners, and the bright water overhead lies on it as one soft sheen that ends where the brow keeps its light off
//   the picture's own light runs out softly into the black round it (sub_screen.gdshader)
uniform float optics = 1.0;      // 0 = a flat pane, as until 29 Dec 2026
const float LINE_ = 0.0024;      // m from one line of the picture to the next
uniform float tube = 1.0;      // how it strikes when the ship wakes, and falls dark when she gets up (core/m09_vessel/ship_start.gd): 0 = off, a bright line grows from the middle, opens to the whole picture, 1 = on
vec2 tube_strike(vec2 p, vec2 half_) {      // x: how much of the picture is there; y: the stroke's own light
	if (tube >= 1.0) return vec2(1.0, 0.0);
	float wide = smoothstep(0.0, 0.36, tube), high = smoothstep(0.30, 0.94, tube); high *= high; float bow = 1.0 - 0.16 * (1.0 - high) * p.x * p.x / (half_.x * half_.x), h = mix(0.0011, half_.y * 1.15, high) * bow, soft = 0.0007 + 0.022 * high;
	float along = 1.0 - smoothstep(half_.x * 1.08 * wide - 0.030 * wide - 0.001, half_.x * 1.08 * wide, abs(p.x)), in_ = (1.0 - smoothstep(-soft, soft, abs(p.y) - h)) * along * smoothstep(0.0, 0.05, tube), left = 1.0 - high;
	return vec2(in_, in_ * (1.7 * pow(left, 7.0) + (0.20 + 0.10 * p.y / half_.y) * smoothstep(0.0, 0.2, high) * (1.0 - smoothstep(0.62, 1.0, tube))) + 0.45 * left * left * along * smoothstep(0.0, 0.05, tube) * exp(-max(abs(p.y) - h, 0.0) / 0.0050));
}
const vec3 STROKE = vec3(0.55, 0.88, 1.00);
float tube_lines(vec2 p, vec2 half_) { float y = p.y * (1.0 + 0.040 * p.x * p.x / (half_.x * half_.x)), n = length(vec2(dFdx(y), dFdy(y))) / LINE_; return optics * (1.0 - smoothstep(0.26, 0.50, n)) * cos(y / LINE_ * TAU); }      // -1 between two lines .. 1 on one; 0 on the average
float tube_round(vec2 p, vec2 half_) { vec2 u = p / half_; float r = dot(u, u); return 1.0 - optics * 0.065 * r * r; }
vec3 tube_sheen(vec3 w, vec3 v, mat3 axes, vec2 p, vec2 half_) {
	vec2 u = p / half_; vec3 n = normalize(axes[2] + (axes[0] * u.x + axes[1] * u.y) * 0.13), k = reflect(-v, n); float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0), climbs = dot(k, axes[1]) / max(dot(k, axes[2]), 0.05);
	return w_fill_at(max(water_y - w.y, 0.0), 0.5 + 0.5 * k.y) * water_exposure * f * (0.20 + 1.0 * smoothstep(0.40, 0.75, k.y)) * smoothstep(-0.012, 0.022, half_.y - 0.008 - p.y - climbs * 0.080) * optics;      // the brow stands 8 cm before the glass
}
