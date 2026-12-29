// God rays 1.8.0 (24 Dec 2026, thread "Fix the in-game god rays"; Gary: "they look like artificially put spotlights with a lot of artifacts. Ensure physically
// correct and performant god rays that don't try too hard to match key frames"). Replaces the lagoonwater v98 port (0.8.0) with its gains.
//
// WHAT A SHAFT IS. The water already glows with the sun's light scattered toward the eye (look/water_physics w_glow), as if the sun came evenly through a flat
// surface and nothing stood in its way. In truth the waves gather and thin it (F, x plain sun, mean 1) and rock and fish cut it (V, 1 lit, 0 in shade).
// The shafts are that difference and nothing else, summed along the view ray with the water's own loss:
//     lit  = sum of V (F - 1) w ds        waves: beams and gaps, together they add no light
//     open = sum of V w ds,  all = sum of w ds        shade: the glow's sun share is taken where V = 0
// So they need no brightness of their own: scattering, phase, sun and loss are the glow's. A beam is strong toward the sun and faint from the side, because
// water throws light forward. Until 0.8.0 three gains stood in for that (god_wide, god_back 1.5 = about 35 x what water sends sideways, god_deep): they showed every
// broad beam alike from all round, which is what a spotlight in smoke does. They are gone, and so are the hand placed cones (opening_shafts) and cards.
//
// WHERE F AND V COME FROM. One picture of the light at the surface round the eye (god_beam_tex, look/god_beams.glsl, made once a frame): r g = the sand's own light net
// 0.8 and 2 m down, b = where a level says its sun lands (SunMap), a = the sun traced through the drawn sea's waves to the floor under the eye. It has mips, and each look reads the one as wide as its own stretch of water, so the sum is the
// true average: no point samples of threads finer than a step, nothing to jitter, no grain. V = one look into a depth picture taken along the sun
// (adapters/godot/rock_shade.gd), so a cave's roof with a hole in it makes its beam by itself.
// The includer has look/water_physics.gdshaderinc before this. The part between GOD_SUM and GOD_END is pasted into look/god_rays_post.glsl too: one copy.
global uniform sampler2D god_beam_tex : repeat_disable, filter_linear_mipmap;
global uniform sampler2D god_rock_tex : repeat_disable, filter_nearest;
global uniform vec4 god_beam_org;   // centre x, z, size m, w: 1 / how far the sea's waves have gathered their light at the eye's floor (0: there is no picture)
global uniform vec4 god_beam_k;     // x: the long waves' curvature x bend, /m of depth (0: no sea drawn); y: metres of a texel; z: the sun's share the glow already holds here (a roof takes the rest); w: a pixel's width at 1 m
global uniform vec4 god_loss;       // x: loss on the way to the eye, y: the sun's on its way down (green, /m); z: 1 / the metres the haze needs to come in, w: the share that does
global uniform mat4 god_rock_vp;
global uniform vec4 god_rock_o;     // the depth camera, w = 0: there is no picture
global uniform vec4 god_soft;       // how a rock's shade widens: x = m to either side a metre behind it, by the waves; y = light the water scatters on by a few degrees, /m; z = as x, for that light; w = the share of the level's glow gain that its beams take ("glow_beams" / "glow"); none named: 1 / "glow", water's true strength
global uniform float god_spread;    // how far a beam widens a metre down, by the ripples a level leaves out of its drawn sea ("sun_ripple"); 0 = all its waves are drawn and traced
global uniform vec4 god_rock_t;     // the beam's way, w = how far back the camera sits
global uniform vec4 water_shade_o;  // the movers' (adapters/godot/mover_shade.gd)
global uniform vec4 water_shade_t;
global uniform mat4 water_shade_vp;
global uniform sampler2D water_shade_tex : repeat_disable, filter_nearest;
#define god_shade_back 40.0

#include "res://look/place_glow.gdshaderinc"

//@GOD_SUM
const int GOD_STEPS = 24;
const float GOD_D0 = 0.8, GOD_DSTEP = 1.321928;    // the light net's depths (look/caustic_waves CAUS_D0, CAUS_DSTEP)
const float GOD_NET_M = 4.0;       // m past 2 m over which its hand wide cells melt (the sun's disc and the small waves spread the light by about a degree) and the sea's own waves take over

// 1 = lit, 0 = something stands between q and the sun: a depth picture taken along the beam, four texels blended
float god_cut(sampler2D tex, mat4 vp, vec3 o, vec4 t, vec3 q, float slack) {
	vec4 c = vp * vec4(q, 1.0);
	vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.04, min(r.x, r.y));
	if (k <= 0.0) return 1.0;
	vec2 sz = vec2(textureSize(tex, 0)), p = uv * sz - 0.5, i = floor(p), f = p - i, at = (i + 1.0) / sz;      // the corner the four share: each gather returns them all
	vec4 h = step(vec4(0.5), textureGather(tex, at, 1)) * smoothstep(vec4(0.0), vec4(0.2), dot(q - o, t.xyz) - t.w - slack - textureGather(tex, at, 0));
	return 1.0 - k * mix(mix(h.w, h.z, f.x), mix(h.x, h.y, f.x), f.y);
}

// What stands still, as the sun sees it through the waves: each wave sends its light down a little askew, so the sun under water is a spot some degrees wide and a rock's shade is sharp under
// the rock and softer the farther it falls (.6 m from full light to full shade 10 m down in the calm garden). The water itself also throws light on by a few degrees: the beam's strength counts
// that light (god_light, DE_F), so its share of the shade is drawn as wide as the sand's shade has it (MoverShade's second lobe). Until 1.2.0 all of it was one texel sharp at any distance:
// beams between high walls had ruler edges. First five looks as wide as the shade can be here (the rock may stand anywhere up to the surface): all clear or all dark is the answer; else the rock's own distance gives
// the width and four more, each of four texels blended, the share. The picture knows only the first thing the sun meets: under a crown a trunk close by was taken for the branch far above it, its edge
// melted by as much, and light lay in front of the bark (27 Dec). `most` (m) says how far off the thing can stand, where the eye knows better (god_sum). The looks turn from step to step of the ray, alike for all pixels: no grain
const float GOD_LOBE = 0.1230;    // tan of half MoverShade.LOBE_DEG (14), a hair more: god_soft.z of a place that asks for no wider rims
const float GOD_RIM_M = 1.3;      // m, the widest rim where a place asks for wider ones: every look draws the hole in the roof once more, a little aside, and copies farther off than the hole is wide stood apart as pale ghosts
const float GOD_SOFT_M = 3.0;      // m, the widest look (the cells of look/god_shade_cells.glsl know this far)
float god_rock_cut(sampler2D tex, mat4 vp, vec4 o, vec4 t, vec4 soft, float most, vec3 q, float slack, int i) {
	float up = (water_y - q.y) / max(water_sun_w.y, 0.2), far = 1.0 - exp(-soft.y * max(up, 0.0)), wide = (far > 0.02 ? max(soft.x, soft.z) : soft.x) * up; wide = min(wide, soft.z > GOD_LOBE ? GOD_RIM_M : GOD_SOFT_M);
	if (up <= 0.0) return 1.0;
	vec4 c = vp * vec4(q, 1.0); vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.04, min(r.x, r.y)); if (k <= 0.0) return 1.0;
	vec2 sz = vec2(textureSize(tex, 0)); float px = 0.5 * length(vec3(vp[0].x, vp[1].x, vp[2].x)) * sz.x;      // texels a metre
	if (wide * px < 1.0) return god_cut(tex, vp, o.xyz, t, q, slack);
	int many = soft.z > GOD_LOBE ? 12 : 4;      // a place whose rims are wider ("beam_edge") asks three times as often: with four looks a small gap was found at one step of the ray and missed at the next, and its light hung in the water as loose pale blobs (28 Dec)
	float way = dot(q - o.xyz, t.xyz) - t.w - slack, a = 2.39996 * float(i), n = 0.0, h = 0.0, all_ = float(many);
	for (int j = 0; j <= many; j++) {
		float b = a + (many == 4 ? 1.5708 : 2.39996) * float(j); vec2 s = textureLod(tex, uv + vec2(cos(b), sin(b)) * (j == many ? 0.0 : wide * px * float(j + 1) / all_) / sz, 0.0).rg;
		if (s.g > 0.5 && way > s.r) { n += 1.0; h += way - s.r; }
	}
	if (n < 0.5) return 1.0;
	if (n > all_ + 0.5) return 1.0 - k;
	h = min(h / n, most) * px; float dark = 0.0;
	if (many > 4) h = min(h, wide * px / max(max(soft.x, soft.z), 1e-4));      // the wider rims reach no farther than the first looks went, all drawn in alike
	for (int j = 0; j < many; j++) {
		float b = a + 0.7 + 2.39996 * float(j), u = (float(j) + fract(0.5 + 0.618034 * float(i))) / all_, lit = 1.0 - far;      // of the looks, the scattered light has its share
		float w = u < lit ? soft.x * sqrt(u / lit) : soft.z * sqrt((u - lit) / far); vec2 p = uv * sz - 0.5 + vec2(cos(b), sin(b)) * w * h, e = floor(p), f = p - e, at = (e + 1.0) / sz;
		vec4 g = step(vec4(0.5), textureGather(tex, at, 1)) * smoothstep(vec4(0.0), vec4(0.2), way - textureGather(tex, at, 0));
		dark += mix(mix(g.w, g.z, f.x), mix(g.x, g.y, f.x), f.y);
	}
	return 1.0 - k * dark / all_;
}

// x plain sun over a stretch of the ray, `len` m of it round its middle q (d m deep), in n looks `wide` m across at the surface; slide: how far the place where its sun came in moves with a metre of
// the ray. Only that place changes from look to look: how far the net has closed at this depth, the mip and the picture's rim are one for the stretch, and worked out once (until 1.6.0 for every look,
// which was most of what a look cost). A plain read of the mip that wide, the same on every machine: 1.1.0 asked for 16 x anisotropic reads, a mean along the ray only, which the cloud's renderer
// (lavapipe) leaves out without a word, so no picture ever showed them, and which cost an M1 up to six times the samples
float god_gather(vec3 q, float d, vec2 slide, float len, int n, float wide) {
	if (god_beam_org.w <= 0.0) return 1.0;
	vec2 uv = (q.xz + water_sun_w.xz * (d / max(water_sun_w.y, 0.2)) - god_beam_org.xy) / god_beam_org.z + 0.5, r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.12, min(r.x, r.y));
	if (k <= 0.0) return 1.0;
	float mip = clamp(log2(max(wide / god_beam_k.y, 1.0)), 0.0, 6.0), u = clamp(log2(max(d, 1e-3) / GOD_D0) / GOD_DSTEP, 0.0, 1.0);
	float past = max(d - 2.0, 0.0) / GOD_NET_M, net = clamp(d / GOD_D0, 0.0, 1.0) / (1.0 + past * past);
	// the sea's own waves: a = the sun traced through them to the eye's floor, as light, so its mips stay true averages (their mean is 1 at any width). Less near the surface, as the beams have only begun to close
	float s = god_beam_k.x * d; s = min(s / sqrt(1.0 + s * s) * god_beam_org.w, 1.0);
	vec2 go = slide * (len / (float(n) * god_beam_org.z)); uv -= go * (0.5 * float(n) - 0.5); float f = 0.0;
	for (int i = 0; i < n; i++) { vec4 b = textureLod(god_beam_tex, uv, mip); f += (1.0 + (mix(b.r, b.g, u) - 1.0) * net) * b.b * (1.0 + (b.a - 1.0) * s); uv += go; }
	return mix(1.0, f / float(n), k);
}

// A read is as wide across the ray as along it, and it is the width across that draws the streaks: a ray of sunlight seen toward the sun is a hand or two wide. Read half a metre and more wide, as until 1.4.0,
// thin streaks melted into one white cone (Gary, 27 Dec, "check photo references": in photos dozens of thin straight ones fan out from the sun). So the reads stand a quarter metre apart, five a step at most (eight until 1.6.0: 1 % more swing from the side, none toward the sun, and no eye could tell the two pictures of the calm garden apart).
// Each is .6 of their distance wide: its soft rim reaches the next, so none of the way is left out. (Three narrow reads a step held the strength as well, but the gaps between them drew each streak of the
// calm garden as a row of dashes.) This keeps 93 % of an exact sum's swing toward the sun and 81 % from the side, where 1.4.0 kept 48 and 41 (tests/test_god_rays.gd G2)
const float GOD_READ_M = 0.25;
const int GOD_READS = 5;
const float GOD_ACROSS = 0.6;

// lit, open, all (m). cam, dir: Godot world; len_m: the way to the scene; j: where in its step the shade is looked up, 0 to 1
vec3 god_sum(vec3 cam, vec3 dir, float len_m, float j) {
	float sw = clamp(water_sun_w.y, 0.0, 1.0);
	if (cam.y >= water_y || 1.0 - 1.776889 * (1.0 - sw * sw) < 4e-4) return vec3(0.0);     // over the water, or the sun is down
	if (dir.y > 1e-3) len_m = min(len_m, (water_y - cam.y) / dir.y);
	float kw = god_loss.x - god_loss.y * dir.y, ks = max(kw, 0.04);      // the light grows toward the surface, so a ray up loses less
	float g = 1.0 - exp(-ks * min(len_m, 3.5 / ks)); vec3 sum = vec3(0.0); float s0 = 0.0;
	// the light thrown on by a few degrees comes into a shade from its lit side, so an eye that looks along the sun cannot see it there under the sun's own bright peak: it would have to be thrown back by as much.
	// Toward the sun the shade closes to the width the waves give it; an angle off the sun as wide as that light's own halves it, from the side it is whole
	vec4 soft = god_soft; float off = length(cross(dir, water_sun_w)); soft.z *= dot(dir, water_sun_w) > 0.0 ? off / (off + max(soft.z, 1e-4)) : 1.0;
	// an eye that looks toward the sun sees what stands before it: nothing nearer the sun than the end of its ray matters for the shade there. Past 30 degrees off the sun this says nothing
	float ahead = dot(dir, water_sun_w) > 0.0 ? 1.0 / max(1.0 - 4.0 * off * off, 1e-3) : 1e3;
	// a ray seen end-on slides over nothing, so it was read as fine as the picture is: at the sun of the calm garden it stood as a white scrap with a cut edge ("torn paper" to two judges, 28 Dec). There it is as wide
	// as the ripples left out of the drawing make it. From 13 degrees off the sun the reads are wide enough as they are, and the fan keeps its strength (softened everywhere it faded)
	float end_on = god_spread * (1.0 - smoothstep(0.06, 0.22, off + (dot(dir, water_sun_w) > 0.0 ? 0.0 : 1.0)));
	vec2 slide = dir.xz - water_sun_w.xz / max(water_sun_w.y, 0.2) * dir.y;       // how the place where its sun came in moves with a metre of the ray
	for (int i = 0; i < GOD_STEPS; i++) {        // each step holds the same share of what reaches the eye: fine near, wide far
		float s1 = -log(1.0 - g * float(i + 1) / float(GOD_STEPS)) / ks, ds = s1 - s0, m = 0.5 * (s0 + s1);
		float thin = exp(-m * god_loss.z), full = exp(-kw * m) * ds, w = full * (1.0 - god_loss.w * (2.0 * thin - thin * thin));
		vec3 q = cam + dir * (s0 + ds * j); float lit = GOD_LIT(q, i, soft, (len_m - s0 - ds * j) * ahead), over = length(slide) * ds, f = 0.0;
		int n = clamp(int(ceil(over / GOD_READ_M)), 1, GOD_READS);
		if (lit > 0.0) { vec3 p = cam + dir * m; f = god_gather(p, max(water_y - p.y, 0.0), slide, ds, n, max(max(over / float(n) * GOD_ACROSS, m * god_beam_k.w), end_on * max(water_y - p.y, 0.0))); }
		// a level may ask for clear water near the eye ("clear"): that takes the even veil off things. Beams and gaps carry none (together they add nothing), so they keep true water
		sum += vec3(full * lit * (f - 1.0) * float(lit > 0.0), w * lit, w); s0 = s1;
	}
	return sum;
}
//@GOD_END
#define GOD_LIT(q, i, soft, most) ((god_rock_o.w > 0.5 ? god_rock_cut(god_rock_tex, god_rock_vp, god_rock_o, god_rock_t, soft, most, q, 0.1, i) : 1.0) * (water_shade_o.w > 0.5 ? god_rock_cut(water_shade_tex, water_shade_vp, water_shade_o, vec4(water_shade_t.xyz, god_shade_back), soft, most, q, 0.05, i) : 1.0))

const float GOD_GAP_GLOW = 0.9;    // a gap or a shade never takes more than this share of the glow that is drawn
// an even haze in lit water, a level's own choice ("sun": {"haze"}, adapters/godot/sun_map.gd), an ART GAIN and no shaft: it gives the lagoon's open water its turquoise. In
// shade there is none
global uniform float god_haze;
// The beams' colour (Gary, 28 Dec: "I think the color of the God rays should follow the world light"). It is the light that lands on the sand beside them: the sun's colour at this hour
// (water_sun_hue: near white at noon, gold when it stands low) x the place's own sunlight (water_lit_tint), and the water takes of it what it takes of all light. Until 1.7.0 a beam got a
// plain white sun at every hour. No gold of its own: a fixed one looked painted on in the garden. Unit luminance, so it turns the colour and adds no strength.
// The eye reads things under water with their red given back (w_c_eye, water_view_red); of that a beam gets GOD_RED. None: a sun with less blue whose red the water ate stood green in the First
// Cave; all of it: hard white strips in the garden
global uniform vec3 water_sun_hue;
const float GOD_RED = 0.5;
const float GOD_HAZE_SR = 0.107;   // 1 / sr: the gain of a haze of 1 (kept at what the water had until 0.8.0, tests/test_god_rays.gd G5)

// the shafts' light, nits, from the three sums. L: the way to the scene, here: what the glow was multiplied by for a place with its own light grid (place_glow; 1 elsewhere)
// what is still a beam at the eye's depth z0: light scattered on by a few degrees (DE_F of all of it) stays in a beam metres wide, only the rest is lost to the haze
vec3 god_sun(float z0) { return water_glow_k * water_fog_k / max(god_beam_k.z, 0.02) * water_es0 * w_Td(z0) / max(water_sun_w.y, 0.05) * pow(w_direct_share(z0), 1.0 - DE_F); }
// sun: god_sun at the eye, ph: the sun's lobe toward the eye (w_sun_phase), both the haze's own already
vec3 god_light_from(vec3 sun, vec3 ph, float z0, vec3 dir, float L, vec3 sum, vec3 here) {
	float ct = dot(dir, water_sun_w); vec3 side = w_b_glow() * ph;       // what the glow holds of it, per metre
	// near the sun's own direction water sends far more on (the forward peak, W_G). The glow leaves that light out, so a beam shows it on top, but a gap can only
	// take its own share (x plain sun) of the glow that is there: with the peak on both sides a gap 10 % thin stood as a black hole near the sun
	vec3 ahead = max(water_b * (1.0 - W_G * W_G) / (4.0 * PI * pow(max(1.0 + W_G * W_G - 2.0 * W_G * ct, 1e-4), 1.5)), side);
	float share = god_beam_k.z, lift = 1.0, dim = 1.0, open = 0.0, shade = sum.y - share * sum.z;
	if (reef_light_k.w >= 0.0) {      // the grid already holds the shade and the light thrown about, so only what the sun brings over it is a beam, and a gap between two beams goes no
		// darker than the grid (it took the light thrown about in the First Cave as well: black bands beside the beams); the eye opens for both alike (place_lift)
		float s = clamp(dot(here, vec3(0.2126, 0.7152, 0.0722)), 1e-4, 1.0), k = min(reef_light_k.w * PLACE_WATER, 0.9);
		lift = pow(s, -k / (1.0 - k)); dim = s / lift; open = k; shade = max(sum.y + min(sum.x, 0.0) - dim * sum.z, 0.0); sum.x = max(sum.x, 0.0);
		// that light is the beam itself, straight from the sun, and the streaks in it are the waves' share of the same light: both have one strength. With the level's whole glow on the one and true
		// strength on the other, a gap between the Coral Trees' branches stood as a smooth white cone 7.5 times too bright and no streak showed in it (27 Dec)
		shade *= min(god_soft.w, 1.0);
	}
	// "glow" of a level is an art gain on the water's light, and a place that needs much of it (6 between the Canyons' walls) got beams as many times too strong for the rock beside them:
	// each edge read as a strip pasted on. A beam may keep less of it, and the gaps between two beams no more than the beams; a rock's shade takes from the glow that is drawn, so it keeps it all
	// A level that names no share ("glow_beams" left out) gets beams of water's true strength: "glow" makes up for light scattered many times, which has lost its way, and a beam is light scattered
	// once. With the gain on both, the beams under the Coral Trees (7.5) burned white patches onto the trunk that stands before the sun (27 Dec)
	vec3 beam = (sum.x > 0.0 ? ahead * god_soft.w : side * min(god_soft.w, 1.0)) * sum.x + side * shade;
	// The eye opens for the dark it sees, and where a beam stands it is not dark: it opens for the grid's light and the beam's together. Until 1.7.0 it opened as if the beam were not there: in the dark of
	// the First Cave a strong beam got up to three times its light, all of it over the film's white, so it stood as an even tube with no streak in it. A faint ray over bright water keeps what it had
	if (reef_light_k.w >= 0.0) {
		float kw = max(god_loss.x - god_loss.y * dir.y, 0.04), way = (1.0 - exp(-kw * L)) / kw;      // the open water's own light on this way, whole: "clear" thins what is drawn of it, not what is there
		lift = pow(min(dim + dot(beam, vec3(0.2126, 0.7152, 0.0722)) / max(dot(side, vec3(0.2126, 0.7152, 0.0722)) * way, 1e-9), 1.0), -open);
	}
	vec3 hue = water_sun_hue * water_lit_tint; hue /= max(dot(hue, vec3(0.2126, 0.7152, 0.0722)), 1e-6);
	vec3 c = lift * sun * (max(beam, vec3(0.0)) * hue + min(beam, vec3(0.0)));      // a gap is glow taken away: the glow's colour
	c += sun * max(water_b - water_silt.x, vec3(0.0)) * GOD_HAZE_SR * god_haze * sum.y * (1.0 - smoothstep(8.0, 20.0, water_eye_floor));
	// the sums were weighed in green: the other colours by their own loss over the mean way
	vec3 kt = w_c_obj() - w_kd_at(z0) * dir.y; if (dir.y > 1e-3) L = min(L, z0 / dir.y);
	if (c.r > 0.0) kt.r -= GOD_RED * (w_c_obj().r - w_c_eye().r);
	return c * exp(-(kt - kt.g) * min(0.5 * L, 0.8 / max(kt.g, 0.04)));
}

// The sums at half size each way (adapters/godot/god_rays_effect.gd): 4 x 4 texels under a tent two wide, each weighed by how alike its way is to this pixel's
global uniform sampler2D god_tex : filter_nearest;
global uniform float god_half;      // 1 = the half size picture is drawn this frame, 0 = no shafts (the eye out of the water, or the shafts off)
vec3 god_sum_half(vec2 frag, float L) {
	ivec2 hs = textureSize(god_tex, 0); vec2 hc = (frag - 1.0) * 0.5 - 0.25;     // texel q stands for pixel 2 q + 1
	ivec2 q0 = ivec2(floor(hc)) - ivec2(1); vec3 acc = vec3(0.0); float wsum = 0.0, far = 3.5 / 0.04;
	for (int k = 0; k < 16; k++) {
		ivec2 o = ivec2(k & 3, k >> 2); vec4 t = texelFetch(god_tex, clamp(q0 + o, ivec2(0), hs - 1), 0);
		vec2 dd = abs(vec2(q0 + o) - hc); float dl = (min(t.a, far) - min(L, far)) / max(min(L, far), 0.5);
		float w = max(2.0 - dd.x, 0.0) * max(2.0 - dd.y, 0.0) / (1.0 + 150.0 * dl * dl) + 1e-6;
		acc += t.rgb * w; wsum += w;
	}
	return acc / wsum;
}
vec3 god_light(vec3 cam, vec3 dir, float L, vec3 sum, vec3 here) { float z0 = water_y - cam.y; return god_light_from(god_sun(z0), w_sun_phase(z0, dot(dir, water_sun_w), max(water_sun_w.y, 0.05)), z0, dir, L, sum, here); }
vec3 god_sum_auto(vec3 cam, vec3 dir, float L, vec2 frag) {
	return (sea_prof & 16384) != 0 ? god_sum(cam, dir, L, 0.5) : god_half > 0.5 ? god_sum_half(frag, L) : vec3(0.0);      // (sea_prof: look/sea_waves.gdshaderinc)
}
// The same for whoever may be a small picture of its own (what Atlas sees, adapters/godot/atlas_lens.gd; `rows` = VIEWPORT_SIZE.y). The half size picture is her eye's: laid over his it showed the ship's and
// the reef's shade from where she sits. So a picture with far fewer rows than hers has no shafts, which nobody misses at 352 x 204. (From 26 to 28 Dec 2026 it summed them from its own place: that stood in
// the program of her haze too and made it 1.75 times as long. Never sum here: tests/test_sea_programs.gd SP3.)
vec3 god_sum_view(vec3 cam, vec3 dir, float L, vec2 frag, float rows) {
	if (rows < 1.2 * float(textureSize(god_tex, 0).y)) return vec3(0.0);
	return god_sum_auto(cam, dir, L, frag);
}
vec3 god_rays_auto(vec3 cam, vec3 dir, float L, vec2 frag, vec3 here) { return god_light(cam, dir, L, god_sum_auto(cam, dir, L, frag), here); }
