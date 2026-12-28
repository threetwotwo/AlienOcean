// What the making left in the ship's clear ball (28 Dec 2026, Gary: "Imperfections should come from manufacturing.", "Not too much. Just enough ."; thread "Design and build the ships").
// Such a ball is cast as two halves; the air is drawn out of the liquid acrylic under vacuum, the halves are set on each other, acrylic is poured into the joint, and the whole is turned and polished
// (Bruce Beasley's cast bathysphere, brucebeasley.com/artist/bathysphere; Triton's balls: two halves bonded). What stays: the joint, a finger wide, not quite even and almost clear (Gary, on a finer and brighter one: "You can make it thicker but clearer", "Until it’s barely noticeable"), all the way round at the middle; in it a
// few air bubbles as big as a pinhead, for no vacuum was drawn there; and glass that is not quite even anywhere (look/ship_lens.gdshaderinc). No scratches: the corporation looks after its windows.
// n: where on the ball; px: a pixel, of the ball's radius. Finer than a pixel they fade instead of flickering.
float cast_joint(vec3 n, float px) {
	float az = atan(n.z, n.x), y = n.y - 0.0006 * sin(az * 5.0 + 1.0) - 0.0004 * sin(az * 13.0), w = 0.0060;
	float joint = 0.15 * smoothstep(w + px, 0.0, abs(y)) * w / (w + px * 0.6) * (0.60 + 0.40 * sin(az * 3.0 + 2.0 * sin(az * 2.0)));      // here plainer, there all but gone
	float q = az * 7.0, id = floor(q), r1 = fract((id + 23.0) * 0.6180), r2 = fract((id + 23.0) * 0.4142);      // 44 places round the joint, a bubble in every third
	float r = 0.0010 + 0.0008 * r2; vec2 at = vec2((fract(q) - 0.25 - 0.5 * r2) / 7.0, y - (r1 * 6.0 - 5.0) * 0.005); float d = length(at);
	float bubble = r1 > 0.67 ? smoothstep(r + px, max(r - px, 0.0), d) * min(r * r / (px * px), 1.0) * (0.35 + 0.65 * smoothstep(-0.2, 0.7, dot(at, vec2(0.5, 0.85)) / r)) : 0.0;      // lit from above
	return joint + 1.3 * bubble;
}
vec3 cast_light(vec3 soft) { return mix(vec3(dot(soft, vec3(0.2126, 0.7152, 0.0722))), soft, 0.35) * vec3(0.92, 1.0, 0.98); }      // clear, not blue
