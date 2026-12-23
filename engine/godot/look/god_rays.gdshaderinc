// God rays 0.1.0 (engine thread): the light shafts under the water, ported from the Unreal lagoon as it ran at
// lagoonwater v98 (GodPhys 1, GodUnits 1, GodPick 1, GodLod 0, GodK 1, SubBand 0).
// Sources (ue_era): the god-ray node as built, lw/lagoonwater/logs/god_code_v53.txt (ocean setup_godrays + ocean v10's
// jitter + lagoonwater v3 / v8 / v29 / v32 patches), and lagoonwater_v98.py: GOD_FFT 3328-3353 (the caustic read),
// tb_weights_cached 2592-2612 (v66: the copy weights kept per 7 m cell along the ray; the same numbers),
// GOD_NEW_ADD 3374, NEW_FORM 3379, GOD_RET_NEW 2013 (v54 / v62: the node returns acc / a, metres), PHYS_CODE 2539-2547
// (the shafts = the physics sun's in-scatter per metre x that sum, gaps never below -0.9 of the sun's haze).
//
// Along the view ray: N steps over min(path, 5 / a) with a = 3 / Visibility (the old look's grey haze, which only
// weights the sum); each step is jittered per pixel, reads the light net's map (water_caus_map) at the point where
// that step's sunlight came through the surface, in ONE of the three tile-break copies picked by its weight (x the
// weights' sum), mixes the map's three depths by the step's depth and adds exp(-a s) x step x (c - 1). The net is
// the sand's own map at the same entry point, so a shaft ends on its bright line on the sand.
// Left out, as in Unreal at v98: the old painted colour path (GodPhys 0: WaterCol, Strength, ShadowMask, the 0.3 +
// 0.7 HG phase), GodLod, the three-read path (GodPick 0). The sub-band path (SubBand 1) was saved off in Unreal.
// Not Unreal: the per-pixel check path of the net (water_caus_k.x 0) has no map, so the rays are off there.
// Needs look/water_physics.gdshaderinc and look/caustics.gdshaderinc included first.

// 0.3.0: the haze that weights the shafts' sum (Unreal's Visibility, 15 m: the lagoon look) opens to clear ocean water over deep
// water (OPEN_VIS_M, from the seabed under the eye), so the shafts reach down into the abyss instead of fading in 5 m.
// The half-size pass (god_rays_post.glsl) gets the same number from GodRaysEffect.vis_m.
// water_eye_floor: declared in look/water_physics.gdshaderinc (w_fill uses it too)
// 0.5.0 (water and light thread, 22 Dec: "a floor that glows with no visible light coming down to it"): two things the lagoon's shafts lacked.
// GOD_LIT(q): 1 where the sun reaches the water at q, 0 behind rock (look/water_shade.gdshaderinc, the floor map's heights), so the sum
// also holds the beams between rocks and through an arch. The includer defines it; without it every point is lit.
// GOD_SUN(e): how much of the sun comes through the surface at e against the water round it: the sun map (adapters/godot/sun_map.gd), the same
// one every surface under water reads, so a shaft ends in its bright patch (1 without a map).
// god_wide: the gain of those broad beams beside the ripples' fine threads, seen alike from every side (GOD_SIDE: the fine threads keep the forward lobe, which leaves them all but unseen from the side; turned up they
// left a hatch at half size). An art gain, the lagoon's god_deep: 0 = off, WorldRoot.GOD_WIDE
#ifndef GOD_LIT
#define GOD_LIT(q) 1.0
#endif
#define GOD_SUN(e) (water_sun_org.w > 0.0 ? sun_places(e) / water_sun_org.w : 1.0)
global uniform float god_wide;
// god_haze: an even haze in all water the sun reaches, as a share of a full beam (a level's "sun": {"haze"}, adapters/godot/sun_map.gd): it stands still while the
// beams pass, and behind rock there is none. An art gain, 0 = none
global uniform float god_haze;
const float OPEN_VIS_M = 45.0;     // clear tropical ocean: ~3 / (beam attenuation 0.07 /m)
float god_vis_m() { return mix(15.0, OPEN_VIS_M, smoothstep(8.0, 20.0, water_eye_floor)); }   // 15 = GOD_VIS below

const float GOD_VIS = 15.0;        // MPC_Ocean Visibility, m (lw/lagoonwater/colour/calm_lagoon_colour_check_2026-11-06.md:65)
const int GOD_STEPS = 20;          // MPC_Ocean ShaftSteps (v98 note 457: "a 20-step ray"; v30's note 1107 said 12), clamp 4..48
const float GOD_FLOOR = 0.9;
const float GOD_DRIFT_M = 12.0;   // 0.4.2: depth over which a deep beam's cell of the net drifts to an unrelated one, m
const float GOD_TAP_M = 1.5;      // 0.4.2: one box tap per this much of a step's stretch of the entry point, m
const float GOD_CELL_M = 0.3;     // 0.4.3: the light net's cells (bright lines ~0.3 m apart), m
// 0.4.0 (water thread, 5 Dec, the reef Wall shots: near-black fans across the wall and the abyss): the gaps were floored against
// the lagoon's in-scatter along the path (w_G), but the eye's water over open water is the deep light field (w_deep_o), far
// dimmer, so a gap took away more light than the water held and crushed to black. Its callers now floor the shafts against
// the glow they draw: a gap dims at most this share of it (art: beams on the blue, never black)
const float GOD_GAP_GLOW = 0.35;       // PHYS_CODE 2539: dark gaps never below -0.9 of the sun's in-scatter
const float GOD_SIDE = 0.012;      // 0.5.0: 1 / sr per unit of god_wide, the same all round
const float GOD_DEEP_K = 24.0;     // 0.3.0: how much wider the deep shafts' pattern is than the map's (a 61 m tile: ~4 m beams)

// where a pixel's looks fall in their steps: a different start per pixel (interleaved gradient noise), moved on by the golden ratio each frame.
// frame8: the frame count mod 8 (0 without TAA)
float god_jitter(vec2 frag, float frame8) { return fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))) + frame8 * 0.618034); }
// 0.6.0 the same for the half size pass, texel q: four starts a quarter step apart in every 2 x 2 texels. god_acc_half's tent, two texels each way,
// weighs the four alike wherever it stands, so together they are four times the looks and leave no pattern (the noise above left a hatch
// across every broad shaft). The frame moves all four inside their quarter
float god_jitter4(ivec2 q, float frame8) { return (float((q.x & 1) * 2 + ((q.x ^ q.y) & 1)) + fract(0.5 + frame8 * 0.618034)) * 0.25; }

// the caustic sum along the ray, metres (the god-ray node's return with GodPhys 1, GodUnits 1).
// cam, dir: Godot world; len_m: the path to the scene; j: where in its step each look falls, 0 to 1 (god_jitter)
float god_acc(vec3 cam, vec3 dir, float len_m, float j) {
	if (cam.y >= water_y) return 0.0;                              // above water: nothing to add
	float a = 3.0 / max(god_vis_m(), 0.1);                              // haze per metre: 95% after Visibility metres
	float Lm = min(len_m, 5.0 / a);                                 // beyond that, under 1% of the haze is left to add
	// 0.3.0: over deep water (a = 3 / 45 m) 5 / a is 75 m: 20 steps 3.75 m apart drew grain; 3.5 / a (97%) with 24 steps
	float wopen = clamp((god_vis_m() - 15.0) / 30.0, 0.0, 1.0);    // 0 lagoon .. 1 open water (the compute pass has no globals)
	Lm = min(Lm, mix(5.0, 3.5, wopen) / a);
	// sun down: no shafts (Unreal: sunD.z < 0.02, the sun in air; here from the refracted sun, n 1.333)
	float sw = clamp(water_sun_w.y, 0.0, 1.0);
	if (1.0 - 1.333 * 1.333 * (1.0 - sw * sw) < 0.02 * 0.02 || water_sun_w.y <= 0.0) return 0.0;
	int N = clamp(GOD_STEPS + int(4.0 * wopen + 0.5), 4, 48);
	// the broad beams' gain over the fine threads', which god_rays_gx scales by the forward lobe
	float wide_k = god_wide * GOD_SIDE * (1.0 - wopen) * (4.0 * PI * pow(max(1.0 + W_G * W_G - 2.0 * W_G * dot(dir, water_sun_w), 1e-4), 1.5)) / (1.0 - W_G * W_G);
	float ds = Lm / float(N);
	float seg = 1.0 - exp(-a * ds);
	float acc = 0.0;
	// v66: each copy's 4 corner hashes, kept while the ray stays in the same 7 m cell
	vec2 cI0 = vec2(1e9), cI1 = vec2(1e9), cI2 = vec2(1e9);
	vec4 cH0 = vec4(0.0), cH1 = vec4(0.0), cH2 = vec4(0.0);
	const vec2 HA = vec2(127.1, 311.7);
	for (int i = 0; i < N; i++) {
		float s = (float(i) + j) * ds, w_s = seg;
		if (wopen < 0.5) {   // 0.5.0: the lagoon's steps spread by what reaches the eye (equal shares of the haze), so near water, where a beam is seen as a beam, is sampled finely
			float g = 1.0 - exp(-a * Lm), u0 = float(i) / float(N) * g, u1 = float(i + 1) / float(N) * g;
			s = -log(1.0 - mix(u0, u1, j)) / a; w_s = g / float(N) * exp(a * s); ds = (log(1.0 - u0) - log(1.0 - u1)) / a;
		}
		vec3 q = cam + dir * s;
		float d = water_y - q.y;                                    // depth of this point, m
		if (d <= 0.0) continue;
		// lagoonwater v3: the caustics of the waves, at this point's depth, where its sunlight came in
		vec2 eg = q.xz + water_sun_w.xz * (d / max(water_sun_w.y, 0.2));
		vec2 e = vec2(eg.x, -eg.y);                                 // the island's frame (as caustic_net)
		float u = clamp(log2(max(d, 1e-3) / CAUS_D0) / CAUS_DSTEP, 0.0, 2.0);
		// v8: the same three copies as the surface above e
		vec3 tb;
		{ vec2 q_ = e / CAUS_TB_CELL; vec2 i_ = floor(q_); vec2 f_ = q_ - i_; f_ = f_ * f_ * (3.0 - 2.0 * f_);
		  if (any(notEqual(i_, cI0))) { cI0 = i_; cH0 = fract(sin(vec4(dot(i_, HA), dot(i_ + vec2(1.0, 0.0), HA), dot(i_ + vec2(0.0, 1.0), HA), dot(i_ + vec2(1.0, 1.0), HA))) * 43758.5453); }
		  tb.x = smoothstep(0.25, 0.75, mix(mix(cH0.x, cH0.y, f_.x), mix(cH0.z, cH0.w, f_.x), f_.y)) + 0.05; }
		{ vec2 q_ = e / CAUS_TB_CELL + vec2(13.7, 7.9); vec2 i_ = floor(q_); vec2 f_ = q_ - i_; f_ = f_ * f_ * (3.0 - 2.0 * f_);
		  if (any(notEqual(i_, cI1))) { cI1 = i_; cH1 = fract(sin(vec4(dot(i_, HA), dot(i_ + vec2(1.0, 0.0), HA), dot(i_ + vec2(0.0, 1.0), HA), dot(i_ + vec2(1.0, 1.0), HA))) * 43758.5453); }
		  tb.y = smoothstep(0.25, 0.75, mix(mix(cH1.x, cH1.y, f_.x), mix(cH1.z, cH1.w, f_.x), f_.y)) + 0.05; }
		{ vec2 q_ = e / CAUS_TB_CELL + vec2(27.4, 15.8); vec2 i_ = floor(q_); vec2 f_ = q_ - i_; f_ = f_ * f_ * (3.0 - 2.0 * f_);
		  if (any(notEqual(i_, cI2))) { cI2 = i_; cH2 = fract(sin(vec4(dot(i_, HA), dot(i_ + vec2(1.0, 0.0), HA), dot(i_ + vec2(0.0, 1.0), HA), dot(i_ + vec2(1.0, 1.0), HA))) * 43758.5453); }
		  tb.z = smoothstep(0.25, 0.75, mix(mix(cH2.x, cH2.y, f_.x), mix(cH2.z, cH2.w, f_.x), f_.y)) + 0.05; }
		tb *= inversesqrt(dot(tb, tb));
		// v32 / v33 (GodPick 1): one copy a step, picked by its weight, x the weights' sum: the same average
		float W = tb.x + tb.y + tb.z;
		float r = fract(j * 3.1123 + float(i) * 0.5698403) * W;
		int pick = (r < tb.x) ? 0 : ((r < tb.x + tb.y) ? 1 : 2);
		vec2 pp = pick == 0 ? e : (pick == 1 ? caus_tb_x1(e) : caus_tb_x2(e));
		// 0.4.1 (look thread; Gary 5 Dec, "this are supposed to be god rays?": fine scratchy hatching looking down the reef wall): one step
		// moves the entry point e by de, often far more than the map's cm-fine filaments, so each step read one point of
		// them and each pixel's jitter picked different points: the sum aliased into hairlines. The map is now averaged over
		// the step's own stretch of e (a box of 4 taps along de), so the sum no longer depends on where in the step the
		// jitter fell, and only the shafts' metre-scale shape is left. Short steps (the lagoon's) read one tap as before.
		vec2 dxz = (dir.xz - water_sun_w.xz / max(water_sun_w.y, 0.2) * dir.y) * ds;
		vec2 de = vec2(dxz.x, -dxz.y);
		// 0.4.2 (60 fps thread, Mac 6 Dec: 0.4.1 added ~5.3 ms at keyframe_view): the box took 4 taps on every step longer than
		// 1 cm, so the lagoon's short steps paid 4x too. Now one tap per GOD_TAP_M of the stretch (1..4): the lagoon's ~1.2 m
		// steps read one tap as before 0.4.1 (half size + TAA clear them), the long open-water steps still get the box.
		vec3 tex;
		int nt = clamp(int(ceil(length(de) / GOD_TAP_M)), 1, 4);
		if (nt > 1) {
			tex = vec3(0.0);
			float inv = 1.0 / float(nt);
			for (int k = 0; k < nt; k++) {
				vec2 ek = e + de * ((float(k) + 0.5) * inv - 0.5);
				vec2 pk = pick == 0 ? ek : (pick == 1 ? caus_tb_x1(ek) : caus_tb_x2(ek));
				tex += textureLod(water_caus_map, pk / CAUS_TILE, 0.0).rgb;
			}
			tex *= inv;
		} else tex = textureLod(water_caus_map, pp / CAUS_TILE, 0.0).rgb;
		// 0.4.3 (Gary 6 Dec, reef wall looking down: scratchy hatching): when a step's entry point moves past many of the net's
		// ~0.3 m cells (|de| per tap > GOD_CELL_M), each step reads unrelated cells and the sum is per-pixel jitter noise that
		// half size + TAA leave as a diagonal hatch. The true average over the stretch keeps only sqrt(cell / spacing) of one
		// cell's contrast: scale the read to that, so the sum is the integral's own (smooth) value, not noise. Any location.
		float de_k = min(1.0, sqrt(GOD_CELL_M * float(nt) / max(length(de), 1e-3)));
		vec3 cs = vec3(1.0) + W * de_k * (tex - 1.0);
		cs = max(cs, vec3(0.0));
		float c = (u < 1.0) ? mix(cs.r, cs.g, u) : mix(cs.g, cs.b, u - 1.0);
		// 0.3.0: below the map's last depth (5 m) its 2.56 m tile is far finer than a step (up to 3.75 m in open water), so
		// the steps read unrelated cells: grain, tile stripes, and a flat sum. Deeper, the shafts read the deepest layer
		// spread GOD_DEEP_K times wider (the small waves' foci have blurred out; the long waves' broad beams are left), the
		// same entry point all down a beam, so a beam stays one straight shaft.
		float wdp = smoothstep(5.0, 12.0, d);
		if (wdp > 0.0) {
			// zero-mean by build: the beam's cell minus an unrelated cell (the map's mean is not 1 at 5 m: 0.91 measured,
			// and moves with the sea; a biased sum x the deep gain turned into a grey veil), x 1/sqrt2 to keep the contrast
			// 0.4.2 (Gary 6 Dec, artifacts looking down in the tests): one beam kept one cell of the net all the way down, so
			// looking along the beam (the antisolar point below her) every pixel read one cell through 50 m of water and the
			// shafts pinched into a hard X. A real shaft's foci drift with depth: the beam's cell now cross-fades to an
			// unrelated one every GOD_DRIFT_M of depth, so a beam is straight over its first tens of metres and the view down it
			// averages several cells into a soft star.
			vec2 pd = pp / (CAUS_TILE * GOD_DEEP_K);
			float kz = d / GOD_DRIFT_M; float kf = floor(kz); float kt = smoothstep(0.6, 1.0, kz - kf);   // the cell holds for 60% of each stretch (2 reads), then cross-fades (4)
			vec2 o0 = fract(vec2(0.618034, 0.381966) * kf) * 7.0, o1 = fract(vec2(0.618034, 0.381966) * (kf + 1.0)) * 7.0;
			float g0 = textureLod(water_caus_map, pd + o0, 0.0).b - textureLod(water_caus_map, pd + o0 + vec2(0.37, 0.61), 0.0).b;
			float g1 = kt > 0.0 ? textureLod(water_caus_map, pd + o1, 0.0).b - textureLod(water_caus_map, pd + o1 + vec2(0.37, 0.61), 0.0).b : 0.0;
			float cdp = 1.0 + W * 0.7071 * mix(g0, g1, kt) * inversesqrt(1.0 - 2.0 * kt * (1.0 - kt));
			c = mix(c, cdp, wdp);
		}
		float near_k = clamp(d / CAUS_D0, 0.0, 1.0) * clamp(1.5 - s * 0.02, 0.0, 1.0), lit = GOD_LIT(q);
		c = mix(1.0, c, near_k);
		float sm = GOD_SUN(eg), add = lit * c * sm - 1.0;
		// 0.6.0 the bright places' own beams (GOD_SUN), from the surface down to what they light. The gain lifts the beams alone: the shade
		// behind rock keeps its own weight. Not the beam the eye itself swims in: that is a veil, not a shaft.
		// 0.7.0 (22 Dec, the lead: "open water behind the fish goes from 46 to 58 L* within seconds"): the light a wave gathers into a beam is
		// missing beside it, so beams and gaps both count and the water as a whole gets no lighter (tests/test_sun_map.gd U5). Until now only what
		// lay above plain sun counted: every passing wave lit the whole water. What a level needs of that light it asks for as god_haze
		if (wide_k > 0.0 && wdp < 1.0) add += wide_k * (1.0 - wdp) * smoothstep(0.3, 2.5, s) * lit * (sm - 1.0 + god_haze);
		add *= mix(smoothstep(1.5, 6.0, s), 1.0, wopen);      // in the lagoon no shaft stands between the eye and what is near (22 Dec, critics: a pale column in front of a ledge)
		acc += exp(-a * s) * w_s * add;                       // v3: the map's average is 1; form = 1 (NEW_FORM)
	}
	return acc / a;                                                 // v62 GodUnits 1: metres (seg / a = the step)
}

// The shafts in nits (PHYS_CODE: gsun = b x ScatK x the sun at the eye's depth x the phase, per metre; x the sum;
// gaps floored at -0.9 x the sun's haze on this ray). z0: the eye's depth m; L: the path to the scene.
// GlowK is not applied, as in Unreal (GlowK scales the glow only).
// 0.3.0 (look thread, 29 Nov; Gary: "god rays should also appear when looking down, especially into the abyss"): the shafts'
// phase had only the particles' forward lobe (HG g 0.9: 0.002 /sr looking straight away from the sun), so looking down the
// sum was there (radial shafts to the anti-sun point, +-0.6 m) but scattered next to nothing toward the eye. Water's own
// molecules scatter nearly evenly (Rayleigh-like, 3/16pi (1 + cos^2)), and in clear open water they carry a good share of the
// back-scatter: god_back = that share of b on the shafts (WorldRoot.god_back, AO_GOD_BACK). Toward the sun it adds ~nothing.
global uniform float god_back;
// 0.3.0 art direction (realism gives ~1/8 of what reads on screen over the abyss; Abzu's down shafts are the target):
// god_deep = the shafts' gain over deep water (WorldRoot.god_deep, AO_GOD_DEEP), faded in by the seabed under the eye.
global uniform float god_deep;
const float GOD_GAP = 0.35;
vec3 god_rays_gx(vec3 cam, vec3 dir, float L, float gx) {
	float z0 = water_y - cam.y;
	float muw = max(water_sun_w.y, 0.05);                           // as w_glow (Unreal: max(-tr.z, 0.2))
	vec3 Es = water_es0 * w_Td(z0) / muw;
	float ct = dot(dir, water_sun_w);
	float ph = (1.0 - W_G * W_G) / (4.0 * PI * pow(max(1.0 + W_G * W_G - 2.0 * W_G * ct, 1e-4), 1.5));
	ph += god_back * 3.0 / (16.0 * PI) * (1.0 + ct * ct);
	float bt = max(water_eye_floor > 0.0 ? water_eye_floor : water_y - water_floor_y, z0);
	float Lp = L;
	if (dir.y > 1e-3) Lp = min(Lp, z0 / dir.y);
	if (dir.y < -1e-3) Lp = min(Lp, (bt - z0 + 1.0) / -dir.y);
	// clear water's scattering only: the lagoon's added silt had made the same shafts three times as bright (22 Dec)
	vec3 gsun = max(water_b - water_silt.x, vec3(0.0)) * Es * ph * mix(1.0, god_deep, smoothstep(8.0, 20.0, water_eye_floor));
	// only the unscattered beam draws shafts (water_physics w_direct_share), and the net's cells blur with depth as the caustics'
	// do (CAUS_FADE_M): looking down along the beam at 40 m one dark column of the net ran down to the antisolar point as a hard
	// black wedge under her (Gary 5 Dec). Shafts stay full in the lagoon and fade out through the twilight.
	float dzg = max(z0 - CAUS_DEPTHS[2], 0.0) / CAUS_FADE_M;
	gsun *= w_direct_share(z0) * inversesqrt(1.0 + dzg * dzg);
	// 0.3.0: the shafts' light also crosses the water between the shaft and the eye, and down-rays meet it deeper (the
	// sun's Kd on the way down): tint by that path's colour at the sum's mean distance (the haze weights' centre, 1 / a). The lagoon's
	// short rays barely change; the open-water shafts turn from lilac (the eye-depth sun) to the water's blue.
	float Lmean = min(Lp, god_vis_m() / 3.0);
	// colour only: the loss itself is already in the sum's haze weights, so the tint is taken relative to blue
	vec3 kt = max(water_a + water_b - w_kd_at(z0) * dir.y, vec3(0.0));
	gsun *= exp(-max(kt - kt.b, vec3(0.0)) * Lmean);
	// 0.3.0 art direction: bright beams on the blue, not black gaps (over the reef wall the gaps crushed to black):
	// the dark side of the sum counts GOD_GAP of itself
	float gxe = gx > 0.0 ? gx : GOD_GAP * gx;
	return max(gsun * gxe, -GOD_FLOOR * gsun * w_G(water_a + water_b - w_kd_at(z0) * dir.y, Lp));
}
vec3 god_rays(vec3 cam, vec3 dir, float L, vec2 frag, float frame8) {
	if (water_caus_k.x < 0.5) return vec3(0.0);                     // no map (the net's per-pixel check path)
	return god_rays_gx(cam, dir, L, god_acc(cam, dir, L, god_jitter(frag, frame8)));
}

// 0.2.0 (perf thread, 28 Nov): the same sum read from the half-size texture adapters/godot/god_rays_effect.gd fills after the
// opaque pass (god_acc there, once per 2 x 2 pixels). Of the 4 half-size texels round this pixel, each is weighted by how near it
// lies (bilinear) and by how alike its path length is to this pixel's own (a shaft sum changes with the path, so a texel that
// ran on to the far water beside a near rock's edge must not lend the rock its shaft). god_half 1 = this, 0 = per pixel.
global uniform sampler2D god_tex : filter_nearest;
global uniform float god_half;
float god_acc_half(vec2 frag, float L) {
	ivec2 hs = textureSize(god_tex, 0);
	vec2 h = (frag - 1.0) * 0.5;                                   // half-size texel q stands for pixel 2q + 1 (its centre at 2q + 1.5)
	// 0.3.0: 4 x 4 texels with a tent 2 texels wide (was the 2 x 2 bilinear): the march's per-pixel jitter left a hatch at
	// half size that 8 TAA frames did not clear; the shafts are metres wide, so a 2-texel blur takes the hatch, not the shafts
	vec2 hc = h - 0.25;
	ivec2 q0 = ivec2(floor(hc)) - ivec2(1);
	float acc = 0.0, wsum = 0.0, far = 5.0 * god_vis_m() / 3.0;
	for (int k = 0; k < 16; k++) {
		ivec2 o = ivec2(k & 3, k >> 2);
		vec2 t = texelFetch(god_tex, clamp(q0 + o, ivec2(0), hs - 1), 0).rg;
		vec2 dd = abs(vec2(q0 + o) - hc);
		float wb = max(2.0 - dd.x, 0.0) * max(2.0 - dd.y, 0.0);
		// path lengths within a few % count fully (the sum ends at 5 / a, god_acc: beyond that all are alike). 0.8.0: until now only the row that lay nearest counted,
		// so far water and the surface toward the horizon, where the path grows from row to row, kept the march's pattern as fine level lines
		float dl = (min(t.y, far) - min(L, far)) / max(min(L, far), 0.5), wd = 1.0 / (1.0 + 150.0 * dl * dl);
		float w = wb * wd + 1e-6;
		acc += t.x * w; wsum += w;
	}
	return acc / wsum;
}
vec3 god_rays_auto(vec3 cam, vec3 dir, float L, vec2 frag, float frame8) {
	if (water_caus_k.x < 0.5) return vec3(0.0);
	if (god_half > 0.5) return god_rays_gx(cam, dir, L, god_acc_half(frag, L));
	return god_rays(cam, dir, L, frag, frame8);
}
