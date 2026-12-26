// THE SIGHT ON THE SUB'S GLASS (26 Dec 2026, thread "Design and build the ships"): a fine open ring where the nose points; its four sides glow toward what is close (up, right, down, left).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 near = vec4(0.0);
uniform float ahead = 0.0;
uniform float shown = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; p.y = -p.y; float r = length(p); float px = max(fwidth(r), 1e-4); float a = atan(p.x, p.y);      // 0 = up, clockwise
	float side = 0.0; float gap = 0.0;
	for (int i = 0; i < 4; i++) { float d = abs(mod(a - float(i) * PI * 0.5 + PI, TAU) - PI); side += near[i] * (1.0 - smoothstep(0.55, 0.62, d)); gap = max(gap, 1.0 - smoothstep(0.10, 0.13, d)); }
	float fine = (1.0 - smoothstep(0.012, 0.012 + px, abs(r - 0.42))) * (1.0 - gap); float dot_ = 1.0 - smoothstep(0.035, 0.035 + px, r);
	float arc = side * (1.0 - smoothstep(0.05, 0.05 + px, abs(r - 0.62)));
	float al = max(fine * 0.75, max(dot_ * 0.75, arc)) * shown; vec3 ink = mix(vec3(0.86, 0.97, 0.95), vec3(0.96, 0.60, 0.15), clamp(max(ahead, arc), 0.0, 1.0));
	ALBEDO = ink; ALPHA = al;
}
