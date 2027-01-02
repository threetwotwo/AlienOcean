#ifndef FOAM_NEAR_INC
#define FOAM_NEAR_INC
// Foam from close by, for every sea and everything that makes foam (taken out of look/boil_foam on 2 Jan 2027, when a swimmer's wake began to wear it too: one foam, one hand). Include after sea_foam_shade (sf_clear). Its tile: WhiteWater.skin("foam_near")
#if !defined(WHITE_WATER) && !defined(WHITE_HOLE)
uniform sampler2D ww_skin : filter_linear_mipmap_anisotropic, repeat_enable;      // (those two bring it with look/white_water.gdshaderinc)
#endif
// Foam is so white that what falls into a crease comes out again after many turns (.85 of it each time; Jimenez and others 2016): creases are pale. sea_top reckons with .45, and near by they were as grey as old snow. z = the sky a spot sees, 0..1
float foam_crease(float z) { float r = z / (0.15 + 0.85 * z); return 0.55 * r / (1.0 - 0.45 * r); }
// Foam from close by (1 Jan 2027; Gary: "Need close up shots of foam."): a raft of bubbles in which holes open until only threads are left (tools/white_water/foam_bubbles.py, in the place of the puffs' skin). The cloud tile seen from a few metres was marbled oil. The same lace
// twice, in windows of a hand to half a metre and in some of up to two metres. x = m on the water, m = the share of it that lies under foam. Gives how white (0..1), how high the foam stands (0..1), its slope both ways; off: m a pixel covers
vec4 foam_lace(vec2 x, float m, float fp, out vec2 hem) {      // hem.x, in a hole: 1 by its rim, 0 in its heart; hem.y: how thick the raft is (1 = no water to be seen), thinnest where its next great window will open
	m = clamp(m + 2.2 * m * (1.0 - m) * (texture(ww_skin, x / 21.0 + 0.13).g - 0.5), 0.0, 1.0);      // (no raft is holed evenly: closed for some metres, then all windows)
	vec4 a = texture(ww_skin, x / 2.56), b = texture(ww_skin, x.yx / 7.9 + 0.37); float w = clamp(4.0 * fp, 0.05, 0.5), ma = mix(m, 1.0, 0.14), mb = m / ma; 
	float eye_ = 1.0 - smoothstep(0.0025, 0.0075, fp); vec4 c = eye_ > 0.0 ? texture(ww_skin, x.yx / 0.61 + 0.71) : vec4(0.5);      // (by the swimmer's own eye, an arm's length off, a bubble of the tile is a blur: there the same raft once more, four times smaller)
	a.r += 0.16 * eye_ * (c.r - 0.5);
	float k = smoothstep(-w, w, a.r - 1.0 + ma * (1.0 + 2.0 * w) - w) * smoothstep(-0.6 * w - 0.03, 0.6 * w + 0.03, b.r - 1.0 + mb * (1.06 + 1.2 * w) - 0.03 - 0.6 * w);
	hem.y = mix(mix(0.36, 0.20, smoothstep(0.70, 0.97, m)), 1.0, smoothstep(0.0, 0.66, b.r - 1.0 + mb * 1.06 + 0.7 * (a.g - 0.5)));
	hem.x = min(clamp(a.r / max(1.0 - ma, 0.06), 0.0, 1.0), clamp(b.r / max(1.0 - mb, 0.06), 0.0, 1.0));
	k *= mix(1.0, mix(0.50, 1.0, smoothstep(0.0, 0.13, a.r - 1.0 + ma)), 1.0 - smoothstep(0.004, 0.02, fp));      // (at its rim a raft is one bubble thick and the water shines through: with the same white up to the edge it was cut out of paper)
	float h = 0.58 * a.g + 0.42 * b.g + 0.22 * eye_ * (c.g - 0.5); k *= mix(0.66, 1.0, smoothstep(0.15, 0.50, h));      // (a thin skin of bubbles lets the water through)
	// (and white water just beaten stands in heaps with creases between them, highest where the great bubbles come up and the windows will open: there the same form upside down. With the hollows of old foam it was spotted with dirt)
	float up = smoothstep(0.70, 0.97, m); float grey_ = 1.0 - sf_clear(), heap = 1.05 - (mix(0.42, 0.35, grey_) * a.g + mix(0.30, 0.75, grey_) * b.g) - 0.30 * eye_ * (c.g - 0.3);      // (under a closed sky light comes from all sides and only the creases tell the form; the sun draws it with its own shade, and dark creases beside that were dirt)
	 return vec4(k, mix(h, 0.30 + 0.70 * heap, up), (1.0 - 2.0 * up) * (mix(2.0, 2.4, up) * (a.ba - 0.5) + mix(2.0, mix(1.7, 2.6, grey_), up) * (b.ab - 0.5)) + 1.1 * eye_ * (c.ab - 0.5));
}
#endif
