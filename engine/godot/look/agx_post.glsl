#version 450
// AgX post 0.1.0 (engine thread): the Unreal M_PP_AgX tonemapper (sun_v184 AGX_HLSL) ported as is, run by
// adapters/godot/agx_effect.gd as a CompositorEffect after the transparent pass. Godot's own tonemapper is set to
// LINEAR, so this writes display-linear light and Godot only encodes it to sRGB.
// Unreal's Depth > SkyDepthKm (the sky) is Godot's reverse-Z depth == 0; CamV / SunT are rebuilt in y-up world space.
// Bloom 0.1.0 (28 Nov): the key frame's veiling glare (look/bloom.glsl) is added here, right after exposure and before
// the tone curve, energy kept (light above the threshold leaves its pixel, the PSF puts it back around it). Then the
// vignette (scene light, before the curve). Godot's glow stays off while this runs.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_out;
layout(set = 0, binding = 1) uniform sampler2D color_src;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(set = 0, binding = 3, std140) uniform Params {
	mat4 inv_proj;
	mat4 cam_basis;  // its first column's last number: 1 = the alpha tells what covers the sky; its second's: 1 = the water glows; its last column, no part of the turn: how high the eye is over the sea (m), how far the sea's last strip melts into the sky (0 = no sea), the waves' share of that (m), 1 / how far one sees through the damp air on the sea (m)
	vec4 MA;          // moon A: direction (world, y-up), angular radius (rad); w 0 = none
	vec4 MB;
	vec4 DG;          // depth gain rgb (under-water white point), w: teal trim (mode 3)
	vec4 SunT;        // sun direction xyz (y-up), w 1 = the eye is under water
	vec4 p0;          // Exposure (exposed units per nit), Bias, BufScale (buffer units per nit), WhiteNow (K)
	vec4 p1;          // StopsBelow, StopsAbove, Punch, Saturation
	vec4 p2;          // WhiteTemp, SkyBlue, NightLook, HueKeep
	vec4 p3;          // StarKeep, NightDeep, PhotoSky, TwilightSoft
	vec4 p4;          // EmitKeep, EmitFrom, NightSky, Mode (0 AgX, 1 identity, 2 constant 0.5)
	vec4 p5;          // width, height, grade far (m; 0 = grade everywhere), grade floor (0..1: camera depth weight)
	vec4 p6;          // Bloom (0 off, 1 key frame), BloomThr (exposed units), Vignette (corner light lost), BloomMax (excess cap)
	vec4 p7;          // PSF weights 0-3; mode 3 (no bloom): y, z = soft distance (far_soften); x = the share of what distance alone brings in (far tint, deep darks lift), 0 in the lagoon
	vec4 p8;          // PSF weight 4, Keep (1 energy kept, 0 added glow), IsoFloor, IsoK (look/bloom.glsl lone-texel rule)
	vec4 f0;          // the look's film (mode 3): its share of the picture (0 = off, Godot's own film makes it), stops, contrast, colour strength
	vec4 f1;          // its white balance rgb, how much of a colour's own hue it keeps
	vec4 a0;          // Godot's film for the rest of the share: exposure, AgX contrast, picture contrast, colour strength
	vec4 h0;          // the veil (mode 3): the share of every point's light spread round it, and its PSF weights 0-2
	vec4 h1;          // PSF weights 3-4, the alpha written (1; FSR 2 reads it as its reactive mask: agx_effect.gd), BloomMax
	vec4 r0;          // the look's film: the room above middle grey (agx_effect.gd film_room): where its shoulder begins (0 = the short one of 23 Dec), how soft it is, how much of a bright colour's own hue it keeps; w: the night eye's share (0 = by day)
	vec4 r1;          // the night eye: the blue it sees the dark in (luminance 1), and the light (exposed units) at which half the colour is back
} P;
layout(set = 0, binding = 4) uniform sampler2D glare0;
layout(set = 0, binding = 5) uniform sampler2D glare1;
layout(set = 0, binding = 6) uniform sampler2D glare2;
layout(set = 0, binding = 7) uniform sampler2D glare3;
layout(set = 0, binding = 8) uniform sampler2D glare4;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
float sat(float x) { return clamp(x, 0.0, 1.0); }
float lum_at(ivec2 q, ivec2 sz) {
	q = clamp(q, ivec2(0), sz - 1);
	return dot(texelFetch(color_src, q, 0).rgb, LUMA);
}
vec3 agx_curve(vec3 x) {
	vec3 x2 = x * x; vec3 x4 = x2 * x2;
	return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}
float agx_curve1(float x) {
	float x2 = x * x; float x4 = x2 * x2;
	return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}
// HLSL float3x3(a..i) is row-major and mul(M, v) = rows . v; GLSL mat3 is column-major, so build with transpose().
mat3 hm(float a, float b, float c, float d, float e, float f, float g, float h, float i) {
	return transpose(mat3(a, b, c, d, e, f, g, h, i));
}

bool broken(vec3 v) { return any(equal(floatBitsToUint(v) & uvec3(0x7f800000u), uvec3(0x7f800000u))); }      // no number at all, or past what the picture holds; off its bits: a driver may take isnan() for "never" (look/bloom.glsl)

// SOFT DISTANCE (26 Dec, two critics: "far reefs keep every twig, so they look small instead of far"; the locked picture and the films have a soft background): water throws light a little
// aside on its long way to the eye. A point past P.p7.z metres spreads over P.p7.y x (1 - from / its distance) radians. A look counts only if what it finds is itself spread that far, so a near
// thing keeps its knife edge and never bleeds into the reef behind it; what stands behind counts no wider than the pixel's own thing. Open water and the sea overhead have no depth: they only
// take in the edge of a far reef before them, their own ripples stay as they are. 12 looks, and none for what stands nearer
float metres(ivec2 q, vec2 sz) {
	float d = texelFetch(depth_tex, q, 0).r; if (d <= 0.0) return 0.0;
	vec4 v = P.inv_proj * vec4((vec2(q) + 0.5) / sz * 2.0 - 1.0, d, 1.0); return length(v.xyz / v.w);
}
vec3 far_soften(ivec2 px, ivec2 sz, vec3 own) {
	float most = P.p7.y * 0.5 * float(sz.y) / abs(P.inv_proj[1][1]), z = metres(px, vec2(sz));      // pixels
	if (most < 0.5 || (z > 0.0 && z <= P.p7.z)) return own;
	float r = z > 0.0 ? most * (1.0 - P.p7.z / z) : most; if (r < 0.4) return own;
	vec3 sum = own; float n = 1.0;
	for (int i = 0; i < 12; i++) {
		float a = 2.39996 * float(i) + 0.7, o = r * sqrt((float(i) + 0.8) / 12.0); ivec2 q = clamp(px + ivec2(round(vec2(cos(a), sin(a)) * o)), ivec2(0), sz - 1);
		float zq = metres(q, vec2(sz)), rq = zq > 0.0 ? most * max(1.0 - P.p7.z / zq, 0.0) : (z > 0.0 ? r : 0.0); if (z > 0.0 && zq > z) rq = min(rq, r);
		float w = clamp(rq - o + 1.0, 0.0, 1.0);
		vec3 cq = texelFetch(color_src, q, 0).rgb; if (broken(cq)) w = 0.0;
		sum += mix(own, cq, w); n += 1.0;
	}
	return sum / n;
}

// THE LOOK'S FILM (23 Dec, water and light thread): the film of the picture Gary locked as the style (plans/look/dream_dec22/src/post.py film(), q3.py's
// numbers), so the game's light goes through the same curve. Against Godot's AgX with the strength turned up after it (1.45): lit colours stay soft and pale
// instead of loud, shade keeps its colour. x = scene light, exposed (0.18 = middle grey)
vec3 look_film(vec3 x) {
	x *= P.f1.rgb * exp2(P.f0.y);
	float l = dot(x, LUMA);
	x = max(l + (x - l) * P.f0.w, vec3(0.0)) + vec3(0.0035, 0.0042, 0.0077);            // a breath of blue in the deepest shade
	float lo = max(dot(x, vec3(0.25, 0.6, 0.15)), 1e-6);
	vec3 y = P.f1.w * x / lo * (lo * (1.0 + lo / 25.0) / (1.0 + lo)) + (1.0 - P.f1.w) * (x * (1.0 + x / 25.0) / (1.0 + x));
	// THE FILM'S SHOULDER: the contrast sends all light over y = .67 past 1. Cut off there, a bright patch of sky was one flat neon turquoise: green and blue full, red never
	// coming up. Now each layer fills softly, and what TWO full layers can't hold goes into the third, so the brightest light pales toward white and keeps
	// its form. Counted by the second layer, not the brightest: a sunlit yellow (red full, blue empty) keeps its colour. Under SOFT_FROM nothing changes
	y = 0.18 * pow(max(y, vec3(1e-6)) / 0.18, vec3(P.f0.z));
	// ROOM ABOVE MIDDLE GREY (28 Dec, Gary: "In some scenes/conditions the light is blown out"). The shoulder below fills within half a stop, so with a place's own stops and contrast (the
	// Canyons: 2.3 and 1.6) all that is brighter than middle grey ended at the same white: sunlit sand, walls, her suit. Now every stop up to FILM_TOP takes an equal step toward white. Shade
	// and middle tones are untouched (under r0.x nothing changes). Part of it goes by the brightest layer alone, so cream stays cream and yellow yellow; blue-green light too bright for its two
	// layers still pales toward white, as the sky overhead does
	if (P.r0.x > 0.0) {
		float m = max(y.r, max(y.g, y.b)), fm = m < P.r0.x ? m : P.r0.x + P.r0.y * log(1.0 + (m - P.r0.x) / P.r0.y);
		vec3 f = mix(y, P.r0.x + P.r0.y * log(1.0 + max(y - P.r0.x, vec3(0.0)) / P.r0.y), step(vec3(P.r0.x), y));
		float gb = min(y.g, y.b), pale = max(gb - 1.0, 0.0) * clamp(1.0 - y.r / max(gb, 1e-6), 0.0, 1.0);
		y = min(mix(f, y * (fm / max(m, 1e-6)), P.r0.z), vec3(1.0));
		return y + (max(y.r, max(y.g, y.b)) - y) * pale / (1.0 + pale);
	}
	const float SOFT_FROM = 0.9, ROOM = 1.0 - SOFT_FROM;
	float over = max(max(min(y.r, y.g), min(max(y.r, y.g), y.b)) - 1.0, 0.0);
	y = min(y, SOFT_FROM + ROOM * (1.0 - exp(-max(y - SOFT_FROM, 0.0) / ROOM)));
	y += (max(y.r, max(y.g, y.b)) - y) * over / (1.0 + over);
	return clamp(y, vec3(0.0), vec3(1.0));   // display light
}
vec3 to_srgb(vec3 c) { return mix(1.055 * pow(max(c, vec3(1e-9)), vec3(1.0 / 2.4)) - 0.055, 12.92 * c, lessThan(c, vec3(0.0031308))); }
vec3 to_linear(vec3 c) { return mix(pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
// Godot 4.7's own AgX (tonemap.glsl, allenwp curve; white 16.29) and picture contrast and strength after it, for the way between the two films
vec3 godot_film(vec3 x) {
	const mat3 IN = mat3(0.544814746488245, 0.140416948464053, 0.0888104196149096, 0.373787398372697, 0.754137554567394, 0.178871756420858, 0.0813978551390581, 0.105445496968552, 0.732317823964232);
	const mat3 OUT = mat3(1.96488741169489, -0.299313364904742, -0.164352742528393, -0.855988495690215, 1.32639796461980, -0.238183969428088, -0.108898916004672, -0.0270845997150571, 1.40253671195648);
	x = IN * max(x * P.a0.x, vec3(0.0));
	float k = P.a0.y, m = pow(0.18, k), ta = (1.0 / 0.18 - 1.0) * m, sl = k * pow(0.18, k - 1.0) * ta / ((m + ta) * (m + ta)), w = (16.29 - 0.18) * (16.29 - 0.18) / 0.82 * sl;
	vec3 s = sl * (x - 0.18); s = s * (1.0 + (x - 0.18) / w) / (1.0 + s / 0.82) + 0.18;
	vec3 t = pow(x, vec3(k)); t = t / (t + ta);
	vec3 y = to_srgb(max(OUT * min(mix(s, t, lessThan(x, vec3(0.18))), vec3(1.0)), vec3(0.0)));
	y = mix(vec3(0.5), y, P.a0.z);
	return to_linear(clamp(mix(vec3(dot(y, vec3(0.33333))), y, P.a0.w), vec3(0.0), vec3(1.0)));
}

// THE NIGHT EYE (28 Dec, Gary: "too bright and too colorful in the moonlight"; film stills by moon: Life of Pi, Finding Nemo, Coco). Neither film had one that knew light from dark: all colour went a
// little, everywhere, toward grey, and the garden's corals stood in the moon in their daytime colours. In the dark the eye sees no colour, only light, all of it bluish, and red things darkest; what is
// bright or shines by itself is seen in its own colour. So a dim reef is one quiet blue and a glowing animal in it keeps its colour, with no list of what glows
vec3 night_eye(vec3 x) {
	float l = 0.5 * dot(x, LUMA) + 0.5 * max(max(x.r, x.g), x.b), v = dot(x, vec3(0.06, 0.62, 0.32));
	return mix(x, v * P.r1.rgb, P.r0.w * P.r1.w / (l + P.r1.w));
}

// LIVING LIGHT (29 Dec 2026, Gary: "the rim is burning hot white when it should be more very neon blue"). Both films send every strong light to white, a pure blue one through pale lavender: right for the sun, wrong for
// plankton, whose light is one narrow blue band however much of it there is. While the water glows, light that is nearly all blue keeps its blue and only grows fuller; stars, moons and lamps are not blue enough to be meant.
vec3 living(vec3 shown, vec3 raw) {
	if (P.cam_basis[1].w < 0.5 || (P.p4.w > 2.5 && P.f0.x <= 0.0)) return shown;      // (without a film here another one follows: too early)
	float b = raw.b, k = (1.0 - smoothstep(0.28, 0.46, raw.g / max(b, 1e-6))) * (1.0 - smoothstep(0.08, 0.25, raw.r / max(b, 1e-6))) * smoothstep(0.35, 1.0, b); if (k <= 0.0) return shown;
	float full = 1.0 - exp(-0.55 * b); vec3 blue = vec3(0.10 * (1.0 - exp(-b / 14.0)), 0.17 * full + 0.19 * (1.0 - exp(-b / 9.0)) + 0.32 * smoothstep(3.0, 13.0, b), full);      // (deep blue, azure, cyan: 2 Jan 2027, as in Gary's pictures of a glowing bay)
	// one last layer (Gary, same day: "Maybe add accent of white hot where the activity is hottest"): only light far past the rim's own fullness turns white, by way of pale cyan
	float hot = smoothstep(15.0, 32.0, b); return mix(shown, mix(blue, vec3(0.80 * hot, 0.93, 1.0), hot), k);
}

void main() {
	ivec2 sz = ivec2(P.p5.xy);
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= sz.x || px.y >= sz.y) return;
	float mode = P.p4.w;
	vec3 buf = texelFetch(color_src, px, 0).rgb;
	if (broken(buf)) {      // a pixel some material could not work out takes the colour round it
		vec4 sum = vec4(0.0); for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) { vec3 q = texelFetch(color_src, clamp(px + ivec2(i, j), ivec2(0), sz - 1), 0).rgb; if (!broken(q)) sum += vec4(q, 1.0); }
		buf = sum.rgb / max(sum.w, 1.0);
	}
	if (mode > 2.5 && P.p7.y > 0.0 && P.SunT.w > 0.5) buf = far_soften(px, sz, buf);
	if (mode > 1.5 && mode < 2.5) { imageStore(color_out, px, vec4(0.5, 0.5, 0.5, P.h1.z)); return; }
	if (mode > 0.5 && mode < 1.5) { imageStore(color_out, px, vec4(buf, P.h1.z)); return; }

	float Exposure = P.p0.x, Bias = P.p0.y, BufScale = P.p0.z, WhiteNow = P.p0.w;
	float StopsBelow = P.p1.x, StopsAbove = P.p1.y, Punch = P.p1.z, Saturation = P.p1.w;
	float WhiteTemp = P.p2.x, SkyBlue = P.p2.y, NightLook = P.p2.z, HueKeep = P.p2.w;
	float StarKeep = P.p3.x, NightDeep = P.p3.y, PhotoSky = P.p3.z, TwilightSoft = P.p3.w;
	float EmitKeep = P.p4.x, EmitFrom = P.p4.y, NightSky = P.p4.z;

	vec2 uv = (vec2(px) + 0.5) / vec2(sz);
	float depth = texelFetch(depth_tex, px, 0).r;
	// Unreal: saturate(Depth / SkyDepth - 1). Godot's water surface is transparent and writes no depth, so under water
	// nothing counts as sky (the sky is seen only through the surface shader's Snell's window there).
	float skym = (depth <= 0.0 && P.SunT.w < 0.5) ? 1.0 : 0.0;
	// glowing spray in front of the night sky is no sky (29 Dec 2026, Gary: "Hard cut"): the night's last step darkens the sky alone, and a splash that rose over the horizon was cut off there in a straight line.
	// Nothing see-through writes a depth, so what is drawn over the sky leaves its cover in the picture's alpha (adapters/godot/plankton.gd Haze sets it to 0 there first; only on a night with glowing water)
	if (P.cam_basis[0].w > 0.5) skym *= 1.0 - clamp(texelFetch(color_src, px, 0).a, 0.0, 1.0);
	vec4 vp = P.inv_proj * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
	vec3 vd = normalize(mat3(P.cam_basis) * (vp.xyz / vp.w)); // view direction, world (Unreal -normalize(CamV))

	// THE SEA'S LAST HALF DEGREE (29 Dec, Gary: "There is a very fine hairline at the horizon"): look/sea_top melts it into the sky, but the finish took the one for sky and the other not, so it stood as a pale row
	// under the sky at night and dusk. As far as it is sky there, it is sky here: the same sums as sea_top's melt, for what lies at the sea's own height and nothing that stands on it (the far mesh is coarse: a metre off the curve 32 km out)
	vec4 sea = P.cam_basis[3];
	if (depth > 0.0 && sea.y > 0.0 && sea.x > 0.0 && P.SunT.w < 0.5) {
		vec4 q = P.inv_proj * vec4(uv * 2.0 - 1.0, depth, 1.0); vec3 at = mat3(P.cam_basis) * (q.xyz / q.w); float far = length(at);
		float stands = sea.x + at.y + dot(at.xz, at.xz) / 4.0e5 * smoothstep(0.0, 1.0, sea.x);
		if (abs(stands) < 0.3 + sea.z + 2.0e-9 * far * far) { float low = max(sqrt(2.0 * sea.x / 2.0e5) - 0.0045, 0.0); skym = sea.y * (1.0 - smoothstep(0.0, 0.012 + 0.15 * low, max(-at.y / far - low + max(stands, 0.0) / max(far, 1.0), sea.z / max(far, 1.0)))); skym = 1.0 - (1.0 - skym) * mix(1.0, exp(-far * sea.w), 0.9); }
		if (P.cam_basis[0].w > 0.5 && skym > 0.0) for (int k = 1; k < 16; k++) { ivec2 q2 = px - ivec2(0, k); if (q2.y < 0) break; if (texelFetch(depth_tex, q2, 0).r <= 0.0) { skym *= 1.0 - clamp(texelFetch(color_src, q2, 0).a, 0.0, 1.0); break; } }      // (the sea's own strip has no mark: what covers the sky right over it covers it too)
	}

	// the picture in scene units (nits): Godot's buffer is already multiplied by its exposure normalisation
	vec3 c = max(buf / max(BufScale, 1e-30), vec3(0.0));
	c *= max(P.DG.rgb, vec3(0.0));                        // v168 DepthGain, before the tone curve

	// v53 StarKeep: a point star keeps its colour
	float yl = dot(c, LUMA);
	float yb = dot(buf, LUMA);
	float dx = abs(lum_at(px + ivec2(1, 0), sz) - yb), dy = abs(lum_at(px + ivec2(0, 1), sz) - yb);
	float lc = max(dx, dy) / max(yb, 1e-12);              // relative slope (scale free, so buffer units are fine)
	float ye = yl * Exposure * exp2(Bias);
	float inm = 0.0;                                      // in a moon's disc: only where the sky itself is seen (23 Dec: under water, or behind a crown, the circle was graded as sky: a grey-brown disc)
	if (skym > 0.5 && P.MA.w > 0.0) inm = max(inm, step(acos(clamp(dot(vd, normalize(P.MA.xyz)), -1.0, 1.0)), P.MA.w * 1.1));
	if (skym > 0.5 && P.MB.w > 0.0) inm = max(inm, step(acos(clamp(dot(vd, normalize(P.MB.xyz)), -1.0, 1.0)), P.MB.w * 1.1));
	float pt = StarKeep * smoothstep(0.1, 0.6, ye) * smoothstep(0.15, 0.4, lc) * (1.0 - inm) * skym;
	// v88/v89 EmitKeep: strongly coloured lights keep their colour
	float cmx = max(max(c.r, c.g), c.b);
	float chs = (cmx - min(min(c.r, c.g), c.b)) / max(cmx, 1e-12);
	float yad = yl / max(0.18 / max(Exposure, 1e-12), 1e-12);
	float egt = EmitFrom > 0.0 ? smoothstep(0.4 * EmitFrom, EmitFrom, yad) : 1.0 - skym;
	float emk = EmitKeep * smoothstep(0.45, 0.7, chs) * egt * (1.0 - inm);
	float src = sat(max(pt, emk));

	// v2 night look (Purkinje shift)
	if (NightLook > 0.0) {
		float Yp = dot(c, LUMA);
		float Xp = dot(c, vec3(0.4124564, 0.3575761, 0.1804375));
		float Zp = dot(c, vec3(0.0193339, 0.1191920, 0.9503041));
		float V = max(Yp * (1.33 * (1.0 + (Yp + Zp) / max(Xp, 1e-9)) - 1.68), 0.0) / 2.575;
		float La = 0.18 / max(Exposure, 1e-12);
		float wa = sat((1.477 - log(max(La, 1e-9)) / log(10.0)) / 3.0);
		float wp = sat((1.0 - log(max(Yp, 1e-9)) / log(10.0)) / 3.0);
		float psk = PhotoSky * skym;
		c = mix(c, V * vec3(0.88, 1.0, 1.35), NightLook * wa * wp * (1.0 - src) * (1.0 - psk));
	}
	c *= Exposure * exp2(Bias);

	// camera veiling glare (bloom): same exposed units as the pyramid's prefilter (look/bloom.glsl)
	if (P.p6.x > 0.0) {
		vec3 ex = clamp(c - P.p6.y, vec3(0.0), vec3(P.p6.w));
		// the same lone-texel rule as the pyramid's prefilter (neighbours in the same exposed units)
		float kx = Exposure * exp2(Bias) / max(BufScale, 1e-30);
		vec3 nb = vec3(0.0);
		for (int q = 0; q < 4; q++) {
			ivec2 o4 = q == 0 ? ivec2(1, 0) : q == 1 ? ivec2(-1, 0) : q == 2 ? ivec2(0, 1) : ivec2(0, -1);
			vec3 bn = texelFetch(color_src, clamp(px + o4, ivec2(0), sz - 1), 0).rgb;
			if (broken(bn)) bn = vec3(0.0);   // as the prefilter: a broken texel gives no glare
			nb = max(nb, clamp(bn * kx * max(P.DG.rgb, vec3(0.0)) - P.p6.y, vec3(0.0), vec3(P.p6.w)));
		}
		ex = min(ex, max(vec3(P.p8.z), P.p8.w * nb));
		vec3 g = P.p7.x * texture(glare0, uv).rgb + P.p7.y * texture(glare1, uv).rgb + P.p7.z * texture(glare2, uv).rgb
		       + P.p7.w * texture(glare3, uv).rgb + P.p8.x * texture(glare4, uv).rgb;
		c = max(c + P.p6.x * (g - P.p8.y * ex), vec3(0.0));
	}
	// natural vignette: corners keep (1 - Vignette) of their light (art bible round 6 post.py). In mode 3 it goes on last:
	// there near things take the ungraded light back, and lost it with the grade (25 Dec)
	float vig = 1.0;
	if (P.p6.z > 0.0) {
		vec2 q = uv * 2.0 - 1.0; float r2 = dot(q, q) * 0.5;
		float k = inversesqrt(max(1.0 - P.p6.z, 1e-3)) - 1.0;
		vig = 1.0 / ((1.0 + k * r2) * (1.0 + k * r2));
	}
	if (mode < 2.5) c *= vig;

	// v69 NightDeep
	float wn = sat((1.477 - log(max(0.18 / max(Exposure, 1e-12), 1e-9)) / log(10.0)) / 3.0);   // 0 by day, 1 at night
	if (NightDeep > 0.0 && wn > 0.0) {
		float yd = dot(c, LUMA);
		float sd = smoothstep(log2(0.06), log2(0.5), log2(max(yd, 1e-10)));
		float ftw = TwilightSoft * smoothstep(-0.2756, -0.1045, normalize(P.SunT.xyz + vec3(0.0, 1e-6, 0.0)).y) * skym;
		c *= exp2(-NightDeep * wn * (1.0 - sd) * (1.0 - pt) * (1.0 - ftw));
	}

	// white balance: WhiteTemp kelvin (0 = follow the light, WhiteNow) becomes white (Bradford to D65)
	float wt = (WhiteTemp > 1.0) ? WhiteTemp : WhiteNow;
	if (abs(wt - 6500.0) > 1.0) {
		float T = clamp(wt, 4000.0, 25000.0) * (6504.0 / 6500.0);
		float T2 = T * T; float T3 = T2 * T;
		float wx = (T <= 7000.0) ? (-4.6070e9 / T3 + 2.9678e6 / T2 + 99.11 / T + 0.244063)
		                         : (-2.0064e9 / T3 + 1.9018e6 / T2 + 247.48 / T + 0.237040);
		float wy = -3.0 * wx * wx + 2.87 * wx - 0.275;
		mat3 RGB2XYZ = hm(0.4124564, 0.3575761, 0.1804375, 0.2126729, 0.7151522, 0.0721750, 0.0193339, 0.1191920, 0.9503041);
		mat3 XYZ2RGB = hm(3.2404542, -1.5371385, -0.4985314, -0.9692660, 1.8760108, 0.0415560, 0.0556434, -0.2040259, 1.0572252);
		mat3 BRAD = hm(0.8951, 0.2664, -0.1614, -0.7502, 1.7135, 0.0367, 0.0389, -0.0685, 1.0296);
		mat3 BRADI = hm(0.9869929, -0.1470543, 0.1599627, 0.4323053, 0.5183603, 0.0492912, -0.0085287, 0.0400428, 0.9684867);
		vec3 s_ = BRAD * vec3(wx / wy, 1.0, (1.0 - wx - wy) / wy);
		vec3 d_ = BRAD * vec3(0.95047, 1.0, 1.08883);
		c = max(XYZ2RGB * (BRADI * ((BRAD * (RGB2XYZ * c)) * (d_ / s_))), vec3(0.0));
	}

	// v34 night sky: greyer and NightSky stops darker
	float kn = wn * skym;
	if (kn > 0.0) {
		float yS = dot(c, LUMA);
		vec3 cg = yS * vec3(0.93, 1.0, 1.12) / dot(vec3(0.93, 1.0, 1.12), LUMA);
		float kc = mix(mix(0.55, 1.0, PhotoSky), 1.0, src);
		c = mix(c, max(cg + kc * (c - yS), vec3(0.0)), kn) * exp2(-NightSky * kn);
	}

	// SkyBlue: the sky only, by day
	float skyY = dot(c, LUMA);
	float skyW = sat(((c.b - c.g) / max(c.b, 1e-6) - 0.12) / 0.28);
	skyW = skyW * skyW * (3.0 - 2.0 * skyW) * step(c.r, c.b);
	skyW *= sat(((c.g - c.r) / max(c.b - c.r, 1e-6) - 0.15) / 0.2);
	skyW *= skym * (1.0 - wn);
	c = max(skyY + (1.0 + SkyBlue * skyW) * (c - skyY), vec3(0.0));

	// mode 3, grade only (28 Nov): hand the graded scene light back in Godot's buffer units, unclamped; Godot's AgX and glow
	// make the picture from it (Gary's tone curve pick). A neutral pixel comes back as it came in.
	if (mode > 2.5) {
		vec3 g = c * BufScale / max(Exposure * exp2(Bias), 1e-30);
		// deep and night only (28 Nov, Style choices): near things keep Godot's own colour (the key frame's warm sand); the grade
		// comes in with distance (far, open water: its lifted blue), with the eye's depth (p5.w) and at night (wn)
		vec4 vq = P.inv_proj * vec4(uv * 2.0 - 1.0, depth, 1.0);
		float dist = depth <= 0.0 ? 1e9 : length(vq.xyz / vq.w);
		if (P.p5.z < 0.0) g = buf;                       // no grade: only the teal trim below
		else if (P.p5.z > 0.0) {
			// above water by day the sky and the sea keep Godot's own look (Gary's sky picks): only the night grades there
			float w = P.SunT.w > 0.5 ? max(max(P.p5.w, wn), P.p7.x * smoothstep(0.25 * P.p5.z, P.p5.z, dist)) : wn;
			g = mix(buf, g, w);
		}
		// teal trim (Gary 28 Nov 15:47Z "reduce the teal slightly"): blue-green light gives part of its green to blue, so the
		// water leans blue; neutral, warm and plain blue light are untouched (k = 0 where red >= green or blue)
		if (P.DG.w > 0.0) {
			float k = sat((min(g.g, g.b) - g.r) / max(max(g.g, g.b), 1e-12));
			float dgr = P.DG.w * k * g.g;
			g.g -= dgr; g.b += 0.5 * dgr;
		}
		// deep darks lift (28 Nov, look thread): Godot's AgX toe crushes the open water's deep blue toward black (abyss looking
		// down: half the old curve's lifted blue, the look Gary picked). Under water, far water only (15-60 m: open water, the
		// abyss, never the near floor), the darks below middle grey are lifted by up to p6.y stops (mode 3 has no bloom).
		if (P.p6.y > 0.0 && P.SunT.w > 0.5) {
			float ye = dot(g, LUMA) * Exposure * exp2(Bias) / max(BufScale, 1e-30);   // exposed: 0.18 = middle grey
			// only the deep's own darks (the abyss sits near ye 0.024): the lift fades out by ye 0.12, so open water's brighter
			// blues and every highlight keep Godot's own curve; the stretch tapers the lift below the pivot
			// (5 Dec, Gary's "hard halo" looking up from 100-250 m): the taper was a smoothstep over 0.024-0.12, so a pixel at 0.06
			// got more stops than it takes to reach 0.12 and came out brighter than one at 0.1: the curve went back down, and the
			// sun's smooth glow showed as a dark ring past a light one. Now the lift tapers linearly in log over (lift + 1) stops
			// above the pivot: the output's slope there is 1 - lift / (lift + 1) > 0, never backwards. Same lift at the abyss.
			float wd = P.p7.x * smoothstep(15.0, 60.0, dist);
			float lst = P.p6.y * wd;
			float w = wd * (1.0 - clamp(log2(max(ye, 1e-5) / 0.024) / (lst + 1.0), 0.0, 1.0));
			// a lift with its falloff kept: a gain, and a log stretch below the abyss's own level (p8.y), so the top stays
			// brighter than the bottom as under the old curve; then part of the green goes (p8.z) toward the picked blue
			// floored so the net gain never drops below 1: the lift may only ever brighten (the abyss is never pushed to black;
			// at dusk the stretch alone took every pixel under the pivot to zero, mood test 28 Nov)
			// (deep water thread, 11 Dec: a hard ring round the light dome looking up from 250 m, once the open ocean's light
			// reached that deep) the floor was a max(): where the stretch met it the curve's slope jumped from 1 + stretch to
			// 1, so a smooth falloff of the water's light took a corner there and read as a disc's edge (AO_DEEP_LIFT=0: smooth).
			// Now a smooth maximum (rounded over KR = 1 stop x w), so the falloff bends instead of breaking; then clamped at the
			// floor (net gain >= 1) where the rounding's tail would dip under it. Above the pivot and far below the corner: as before.
			float lst_s = P.p8.y * w * log2(min(max(ye, 1e-5) / 0.024, 1.0));   // the stretch, stops (<= 0)
			float lfl = -P.p6.y * w;                                            // the floor, stops
			float KR = 1.0 * w;
			float lsm = 0.5 * (lst_s + lfl + sqrt((lst_s - lfl) * (lst_s - lfl) + KR * KR)) - 0.5 * (sqrt(lfl * lfl + KR * KR) + lfl);
			float st = exp2(max(lsm, lfl));
			g *= exp2(P.p6.y * w) * st;
			g.g *= 1.0 - P.p8.z * w;
		}
		// the veil: water and lens spread a share of every point's light softly round it (no threshold: nothing pops in or out, no light is made).
		// Bright sand breathes into the water before it, a far edge is a little softer than a near one's inside
		if (P.h0.x > 0.0) {
			vec3 v = P.h0.y * texture(glare0, uv).rgb + P.h0.z * texture(glare1, uv).rgb + P.h0.w * texture(glare2, uv).rgb + P.h1.x * texture(glare3, uv).rgb + P.h1.y * texture(glare4, uv).rgb;
			g = max(g + P.h0.x * (v - clamp(buf, vec3(0.0), vec3(P.h1.w))), vec3(0.0));
		}
		g *= vig;
		if (P.r0.w > 0.0) g = night_eye(g);
		if (P.f0.x > 0.0) g = mix(godot_film(g), look_film(g), P.f0.x);
		imageStore(color_out, px, vec4(living(g, buf), P.h1.z)); return;
	}

	// AgX: inset, log2 encoding over StopsBelow..StopsAbove around middle grey, sigmoid
	mat3 INSET = hm(0.842479062253094, 0.0423282422610123, 0.0423756549057051,
	                0.0784335999999992, 0.878468636469772, 0.0784336,
	                0.0792237451477643, 0.0791661274605434, 0.879142973793104);
	c = c * INSET;                                        // GLSL v * M = row vector times M, as HLSL mul(c, M)
	vec3 ci = c;
	float lo = log2(0.18) - StopsBelow;
	float hi = log2(0.18) + StopsAbove;
	c = (clamp(log2(max(c, vec3(1e-10))), lo, hi) - lo) / (hi - lo);
	c = agx_curve(c);
	if (HueKeep > 0.0) {                                  // v44: night only
		float m = max(max(ci.r, ci.g), ci.b);
		float xm = (clamp(log2(max(m, 1e-10)), lo, hi) - lo) / (hi - lo);
		float tm = agx_curve1(xm);
		vec3 hk = tm * ci / max(m, 1e-10);
		float ch = sat((m - min(min(ci.r, ci.g), ci.b)) / max(m, 1e-10));
		float kb = sat((log2(max(m, 1e-10)) - log2(0.18)) / 5.0);
		c = mix(c, hk, HueKeep * max(smoothstep(0.25, 0.70, ch), src) * kb * sat(wn / 0.5));
	}
	// look (ASC CDL): Punch 0 = AgX base, 1 = Punchy
	float luma = dot(c, LUMA);
	c = pow(max(c, vec3(0.0)), vec3(mix(1.0, 1.35, Punch)));
	c = luma + mix(1.0, 1.4, Punch) * Saturation * (c - luma);
	mat3 OUTSET = hm(1.19687900512017, -0.0528968517574562, -0.0529716355144438,
	                 -0.0980208811401368, 1.15190312990417, -0.0980434501171241,
	                 -0.0990297440797205, -0.0989611768448433, 1.15107367264116);
	c = pow(max(c * OUTSET, vec3(0.0)), vec3(2.2));      // display-linear; Godot encodes to sRGB
	imageStore(color_out, px, vec4(living(clamp(c, 0.0, 1.0), buf), P.h1.z));
}
