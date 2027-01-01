// What the ship's clear ball does to the picture behind it (28 Dec 2026, Gary on the thick glass: "Add slight optic refraction/ very slight imperfections", "Imperfections should come from manufacturing."; thread "Design and build the ships").
// `bend`: the share by which things at the ball's edge are drawn further out (below 0) or in, less towards the middle. A real ball of air under water draws everything a quarter smaller, further in. But then what one
// should see beside the arch is hidden by it: things stood twice along its edge, and she would be small. This way round every pixel finds what it needs, and the eye takes it for thick glass all the same.
// `wave`: cast acrylic is never quite even. A few mm, and it rides with the ball.
// Used by look/underwater_view.gdshader, the one place that lays the water over the finished scene: bent there, she, her cabin and the sea behind her bend together and the water between is right.
// What stands before the glass (the arch, a lamp) is neither bent nor pulled in. From inside the ball nothing bends: she looks out through it square on. No ship near, or not drawn: ship_lens.w = 0.
// Slight on purpose, too: a picture drawn with straight rays holds nothing for a strong bend (look/port_view.gdshaderinc says why). Needs depth_tex.
global uniform vec4 ship_lens;      // the ball's middle, its radius (m)
global uniform vec4 ship_lens_way;      // which way it is turned (cos, sin), bend, wave (of its radius)
vec2 ship_lens_uv(vec2 uv, mat4 view, mat4 pr, mat4 ipr) {
	vec3 o = (view * vec4(ship_lens.xyz, 1.0)).xyz; float R = ship_lens.w; vec4 v = ipr * vec4(uv * 2.0 - 1.0, 1.0, 1.0); vec3 rd = normalize(v.xyz / v.w); float b = dot(o, rd); vec3 e = rd * b - o; float d2 = dot(e, e);
	if (b < 0.0 || d2 > R * R || dot(o, o) < R * R) return uv;
	v = ipr * vec4(uv * 2.0 - 1.0, max(texture(depth_tex, uv).r, 1e-7), 1.0); float front = b - sqrt(R * R - d2); if (length(v.xyz / v.w) < front) return uv;
	vec3 m = ((rd * front - o) * mat3(view)) / R; m.xz = vec2(ship_lens_way.x * m.x - ship_lens_way.y * m.z, ship_lens_way.y * m.x + ship_lens_way.x * m.z);      // where on the ball
	vec2 wave = vec2(sin(m.y * 9.0 + 2.0 * sin(m.x * 5.0)) + 0.6 * sin(m.z * 14.0 + m.x * 6.0), sin(m.x * 8.0 + 2.0 * sin(m.z * 6.0 + 1.0)) + 0.6 * sin(m.y * 13.0 - m.z * 5.0)) * ship_lens_way.w * R;
	wave.y += 0.10 * m.y * exp(-m.y * m.y / 3.0e-4) * R;      // the joint of its two halves (look/ship_cast.gdshaderinc) lifts and lowers the picture by a mm
	float low = smoothstep(0.02, -0.10, (rd * mat3(view)).y);      // over eye level nothing bends: the sea from below is drawn later and straight, and what stands before it would be cut in two where the bent sand ends
	low *= 1.0 - smoothstep(0.92, 0.99, d2 / (R * R));      // nothing bends at the very edge: the dark arch, drawn outward up to there and cut off, stood round the glass as a row of dark dots. The clear edge lies over it (ship_ball.gdshader)
	vec4 q = pr * vec4(o + (e * ship_lens_way.z * d2 / (R * R) + vec3(wave, 0.0)) * low + e, 1.0); vec2 to = clamp(q.xy / q.w * 0.5 + 0.5, vec2(0.001), vec2(0.999));
	v = ipr * vec4(to * 2.0 - 1.0, max(texture(depth_tex, to).r, 1e-7), 1.0);
	return length(v.xyz / v.w) < front ? uv : to;
}
