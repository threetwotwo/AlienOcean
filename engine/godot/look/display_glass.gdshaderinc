// THE GLASS OF THE SHIP'S DISPLAYS (28 Dec 2026, thread "Design and build the ships"): a flat pane whose edge is ground round, as on any good instrument. It is clear; only its round edge catches the bright water overhead. Needs water_physics and water_fill_read.
vec2 pane_out(vec2 p, vec2 half_, float r) { vec2 e = abs(p) - half_ + r; vec2 o = e.x > 0.0 && e.y > 0.0 ? normalize(e) : e.x > e.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0); return o * sign(p); }
vec3 ground_edge(vec3 w, vec3 v, mat3 axes, vec2 p, vec2 half_, float r, float d) {      // v: to the eye; axes: right, up, out of the pane; d: m from its edge, below 0 inside. In the camera's own units
	float t = smoothstep(-0.0052, -0.0012, d); if (t <= 0.0) return vec3(0.0);
	vec2 o = pane_out(p, half_, r); vec3 n = normalize(axes[2] + (axes[0] * o.x + axes[1] * o.y) * t * 0.85), k = reflect(-v, n); float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	return w_fill_at(max(water_y - w.y, 0.0), 0.5 + 0.5 * k.y) * water_exposure * f * (0.5 + 5.0 * smoothstep(0.50, 0.80, k.y)) * t * (1.0 - smoothstep(-0.0016, -0.0006, d));
}
