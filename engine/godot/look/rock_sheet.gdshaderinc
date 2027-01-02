#ifndef ROCK_SHEET_INC
#define ROCK_SHEET_INC
// The thin water on a rock in the surf, drawn on the stone itself (adapters/godot/rock_wash.gd; 2 Jan 2027, white water). Any stone's program may take it in: rock_sheet(place in the world, its outward way) gives x how white (0..1), y how much of a film lies there (0..1: dark and shining), z the film's small slope up and down.
// By the photo of a sea rock just after a wave: water does not stay on it as a skin, it runs together in the gullies and falls from ledge to ledge in white strings with dark stone between them. Where the strings are comes from the pool: where its water is deep and where it tore down.
global uniform sampler2D wash_top : filter_linear, repeat_disable;
global uniform vec4 wash_at;       // the middle, island x, y, its size m, 1 = there is one
global uniform vec4 wash_more;     // a clock s, the still sea's height in the world m, how high a body that moves rides m (0 = a rock)
global uniform sampler2D wash_flow : filter_linear, repeat_disable;      // how high the run-off still hangs on the stone, over the still sea m, how it runs x, y m/s
global uniform sampler2D wash_skin : filter_linear_mipmap_anisotropic, repeat_enable;      // the sea's own foam from close by (assets/sea/white/foam_near.png): r holes, g how high it stands
// white water by the sea's own tile: holes open in it as it thins, until only strings are left. Drawn out along its fall it IS strings. m = the share that is white
float rs_lace(vec2 p, float m) { float a = texture(wash_skin, p / 2.56).r, b = texture(wash_skin, p.yx / 1.13 + 0.37).r, ma = mix(m, 1.0, 0.35), mb = m / ma; return smoothstep(-0.10, 0.10, a - 1.0 + ma * 1.2 - 0.10) * smoothstep(-0.14, 0.14, b - 1.0 + mb * 1.28 - 0.14); }
vec4 rs_top(vec2 u) { const vec2 e = vec2(0.8, -0.8) / 256.0; return 0.25 * (textureLod(wash_top, u + e.xx, 0.0) + textureLod(wash_top, u + e.xy, 0.0) + textureLod(wash_top, u + e.yx, 0.0) + textureLod(wash_top, u + e.yy, 0.0)); }      // (a sheet a finger thick ends from one texel to the next: read once, its edge on the stone was a row of steps)
vec3 rock_sheet(vec3 w, vec3 n) {
	if (wash_at.w < 0.5) return vec3(0.0); vec2 x = vec2(w.x, -w.z), d = abs(x - wash_at.xy) / wash_at.z; float in_ = 1.0 - smoothstep(0.46, 0.49, max(d.x, d.y)); if (in_ <= 0.0) return vec3(0.0);
	float dx = wash_at.z / 256.0, y = w.y - wash_more.y, flat_ = smoothstep(0.62, 0.90, n.y), len = max(length(n.xz), 1e-3); vec2 o = vec2(n.x, -n.z) / len * (1.0 - flat_), u_ = (x - wash_at.xy) / wash_at.z + 0.5;
	vec4 q = rs_top(u_ + o * 1.3 / 256.0), q1 = rs_top(u_ - o / 256.0), g = textureLod(wash_flow, u_ + o * 1.3 / 256.0, 0.0);
	// on top: what the pool has there. On a face: what comes over its edge, and what still hangs from the last wave, sinking
	// (never higher than the water there has been: a stone that leans out over the sea is a roof, and the pool under it is not on it)
	y += 0.34 * (texture(wash_skin, vec2(w.x + w.z, w.y * 0.45) / 1.7).r - 0.5);      // (and no wave leaves a level line: it ends in tongues)
	float under_ = 1.0 - smoothstep(0.25, 0.60, y - max(g.x, textureLod(wash_flow, u_ - o / 256.0, 0.0).x)), lies = under_ * smoothstep(0.004, 0.060, q.y), over = under_ * smoothstep(0.006, 0.075, q1.y), hangs = smoothstep(-0.05, 0.35, g.x - y), film = mix(max(over, hangs), lies, flat_), wh = mix(max(over * (0.20 + q1.z), hangs * (0.18 + 0.60 * q.z)), lies * q.z, flat_);
	float lip = 0.0, near_ = 0.0; { vec4 b = textureLod(wash_top, u_ + o * 2.2 / 256.0, 0.0); near_ = y - b.w; lip = b.z * smoothstep(-0.40, -0.10, near_) * smoothstep(0.12, 0.40, b.y); }; wh *= smoothstep(-0.12, 0.05, y - q.w) * (0.55 + 0.75 * texture(wash_skin, vec2(w.x + w.z, w.y * 1.7) / 7.3).r);      // (what stands under water is not painted: the sea itself is white there)
	wh = max(wh, lip * smoothstep(0.12, 0.00, near_ - 0.16 * texture(wash_skin, vec2(w.x, w.z) / 1.3).g));      // (only where there is water enough for the net to be seen: else a row of white teeth hung on dry stone. Right at the water the stone is nearly as white as the sea beside it, up to an uneven line: the net's own edge is a row of straight cuts)
	wh *= mix(0.35, 1.0, smoothstep(5.0, 22.0, wash_at.z));      // (a fall of a hand's height takes hardly any air: a small rock runs clear and dark where a great one runs white)
	wh = min(0.85 * wh, 0.50);      // (never a closed coat: water that thin always shows the stone between its strings, see the photo. Closed it lay there like snow)
	vec3 r = w - vec3(wash_at.x, wash_more.z, -wash_at.y); float fall = r.y + 1.9 * wash_more.x, ax = n.x * n.x, az = n.z * n.z, s = 0.0;
	if (wh > 0.02) {
		float sc = clamp(26.0 / wash_at.z, 0.35, 4.0); vec2 k = vec2(1.9, 0.30) * sc; s = (rs_lace(vec2(r.z, fall) * k, wh) * ax + rs_lace(vec2(r.x, fall) * k + 0.5, wh) * az) / max(ax + az, 1e-4);
		if (flat_ > 0.01) { float go = wash_more.x / 0.35, f0 = fract(go), f1 = fract(go + 0.5); vec2 v = clamp(g.yz, vec2(-3.0), vec2(3.0)) * 0.35; s = mix(s, mix(rs_lace((vec2(r.x, -r.z) - v * f0) * 1.5 * sc + floor(go) * 0.37, wh), rs_lace((vec2(r.x, -r.z) - v * f1) * 1.5 * sc + floor(go + 0.5) * 0.37 + 0.2, wh), abs(1.0 - 2.0 * f0)), flat_); }      // (strings and holes are as fine as the rock is small: one size for all lay on a small rock as chalk. It runs along with the water: two turns of the pattern, each gone before it is torn)
	}
	s *= smoothstep(0.02, 0.20, wh) * mix(0.28, 0.80, smoothstep(0.10, 0.50, wh));      // (and the thinner it runs the more stone shines through: at one white all over the strings were strokes of chalk)
	return in_ * vec3(s, film, 0.0);
}
#endif
