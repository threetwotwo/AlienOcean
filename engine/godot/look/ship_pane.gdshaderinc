// THE CLEAR BALL'S SCRATCHES (29 Dec 2026, Gary: "Glass dome can be scratched. Also its frame"; thread "Damage the ship from every side"). core/m09_vessel/ship_scars.gd pane() says where, which way and how deep, in the ball's own axes.
// Acrylic does not turn grey where a rock slid over it: it gets fine lines, all but unseen until the sun stands across them; then a line lights up, and its neighbour, which lies a little otherwise, does not.
// Older word that holds: imperfections "until it's barely noticeable", so they are thin, few and add only light.
uniform int pane_n = 0; uniform vec4 pane_at[8]; uniform vec4 pane_way[8]; uniform sampler2D pane_grain : filter_linear_mipmap_anisotropic, repeat_enable;
// p: where on the ball, m; px: a dot of the screen there, m; half_: the way halfway between the sun and the eye, in the ball's axes. x = the line itself, y = how much of the sun it throws at the eye
vec2 pane_lines(vec3 p, float px, vec3 half_) {
	vec2 o = vec2(0.0);
	for (int i = 0; i < pane_n; i++) {
		float r = pane_at[i].w; vec3 d = p - pane_at[i].xyz; if (dot(d, d) > 9.0 * r * r) continue;
		vec3 w = pane_way[i].xyz, n = normalize(p), b = normalize(cross(n, w)); vec2 q = vec2(dot(d, w), dot(d, b)); float k = 1.0 - smoothstep(0.35, 1.0, length(q / vec2(2.0 * r, 0.55 * r))); if (k <= 0.0) continue;
		vec4 g = textureGrad(pane_grain, vec2(q.x / 1.1 + float(i) * 0.31, (q.y + 0.10 * q.x * q.x) / 0.045), vec2(px / 1.1, 0.0), vec2(0.0, px / 0.045));
		float edge = mix(0.70, 0.50, k * (0.3 + pane_way[i].w)), fine = smoothstep(edge, edge + 0.05, g.r) * k * (0.35 + pane_way[i].w); float across = dot(half_, w) + (g.b - 0.5) * 0.10;
		o = max(o, vec2(fine, fine * exp(-across * across * 90.0)));
	}
	return o;
}
