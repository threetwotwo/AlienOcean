// The sand's close relief 0.1.0 (1 Jan 2027; Gary 30 Dec 2026: "sand up close looks flat. Needs normal/macro work?"). Between the grain (a tile of 17 mm) and the built ripples (16 cm and up)
// the sand had no form, so from an arm's length it was a smooth sheet. This lays in what stands between: ripples 10 cm apart with sharp crests and round troughs, small rungs across the troughs, coarse bits on the crests. All from one
// tile that is grown, not drawn (tools/floor/sand_close.py; its numbers stand below), for every place's sand (WorldTextures.make_material). Calm from afar: gone past SC_FAR m.
// Cost: two reads at most, only where it shows. AO_SAND_CLOSE=0 = off.
uniform sampler2D sand_close_tile : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sand_close = 0.0;            // how much of it: 0 = none (and nothing read), 1 = as tuned
uniform vec4 sand_close_form = vec4(1.1, 0.30, 0.10, 1.75);      // slope gain (under water the sun stands high: true slopes change its light by 2 %), shade of the hollows, depth of the coarse bits' colour, the way across the ripples (rad, island frame)
const float SC_M = 1.6, SC_SLOPE = 0.6, SC_NEAR = 1.6, SC_FAR = 5.5;      // the tile's side, its full scale of a slope; whole up to, gone past (m)
// p = island xy (m), dx dy its derivatives, l = metres from the eye. xy = slope (height per metre, with its gain), z = the light a spot keeps in its hollow, w = coarse bits 0..1
vec4 sand_close_at(vec2 p, vec2 dx, vec2 dy, float l) {
	float k = sand_close * (1.0 - smoothstep(SC_NEAR, SC_FAR, l));
	if (k <= 0.001) return vec4(0.0, 0.0, 1.0, 0.0);
	vec2 o = p * 1.9; float other = smoothstep(-0.35, 0.35, sin(o.x + 1.9 * sin(o.y * 0.61)) + sin(o.y * 0.83 + 1.7 * sin(o.x * 0.47 + 1.0))), calm = mix(0.25, 1.0, smoothstep(-0.9, 0.5, sin(o.x * 0.71 + 2.1 * sin(o.y * 0.37 + 2.0)) + sin(o.y * 0.57 + 1.8 * sin(o.x * 0.29))));      // which patch lies here, and how calm it is: slow waves that bend each other, metres wide
	vec4 s = vec4(0.0); float a = sand_close_form.w;
	for (int i = 0; i < 2; i++) {      // laid twice, a third of a right angle apart and not of one size, each where the other is not: no spot is met again
		float w = i == 0 ? 1.0 - other : other; if (w < 0.01) continue;
		float t = i == 0 ? a : a + 0.45, m = SC_M * (i == 0 ? 1.0 : 1.27); vec2 c = vec2(cos(t), sin(t)); mat2 r = mat2(vec2(c.x, -c.y), vec2(c.y, c.x));      // world to tile
		vec4 q = textureGrad(sand_close_tile, r * p / m + float(i) * 0.43, r * dx / m, r * dy / m);
		vec2 g = (q.rg * 2.0 - 1.0) * SC_SLOPE; s += w * vec4(g * r, q.b, q.a); }      // (g * r = the slope turned back)
	k *= calm;
	return vec4(s.xy * sand_close_form.x * k, 1.0 + clamp((s.z - 0.5) * 1.8, -0.5, 0.5) * sand_close_form.y * k, s.w * k);
}
