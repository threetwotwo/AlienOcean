// White water that boils, drawn (30 Dec 2026): what a ship leaves behind her (adapters/godot/wake_water.gd) and what a gale's own breakers leave (adapters/godot/sea_water.gd). One law made both maps (look/wake_water.glsl), one hand draws them: where they meet they are one foam.
// Gary: "The wake trails need upgrades"; "Want to fix the others open sea foams? Coherence". The net, the holes, the threads are in the maps, where moving water made them; here only what is finer than their texels is added: torn edges, small holes, heads, from the
// cloud tile all white water wears. Include after sea_foam_shade. still = where the water rests, island m; fp = m a pixel covers.
#include "res://look/foam_cloud.gdshaderinc"
#ifdef SEA_BOIL
global uniform sampler2D sea_water : filter_linear_mipmap, repeat_disable;      // foam, air under it, how hard it boils m/s, the roller of a breaking crest
global uniform sampler2D sea_wide : filter_linear_mipmap, repeat_enable;         // the far sea: foam, the roller, seconds since it broke, how fast the breaker runs
global uniform vec4 sea_wide_at;                                               // the middle, island x, y, its size m, seconds since its last step
global uniform vec4 sea_water_at;                                              // the middle, island x, y, its size m, 1 = there is one
#endif
// what the maps hold round this spot, m wide: foam, air, how fresh, 1 = the open sea's own and 0 = a ship's wake. far = what is known beyond the sea's map
vec4 boil_at(vec2 q, float m, vec4 far) {
	vec4 o = vec4(0.0);
#ifdef SEA_BOIL
	vec2 u = (q - sea_water_at.xy) / sea_water_at.z + 0.5; vec4 s = textureLod(sea_water, u, log2(max(m * 1024.0 / sea_water_at.z, 1.0))); s.r *= 1.0 - 0.6 * smoothstep(0.1, 0.8, s.a);      // (the roller itself is drawn by sea_boil_read, with its own heads and creases)

	o = mix(far, vec4(s.rg, smoothstep(0.25, 1.3, s.b), 1.0), sea_water_at.w * clamp(10.0 * min(min(u.x, u.y), min(1.0 - u.x, 1.0 - u.y)), 0.0, 1.0));
#endif
#ifdef WAKE_HERE
	float in_ = wake_in(q); if (in_ > 0.0) { vec4 w = textureLod(wake_top, wake_uv(q), log2(max(m * 1024.0 / wake_at.z, 1.0))) * in_; o = vec4(max(o.rgb, w.rga), o.a * (1.0 - in_)); }
#endif
	return o;
}
#ifdef WAKE_HERE
float boil_dome(vec2 q) { return wake_in(q) * textureLod(wake_form, wake_uv(q), 0.0).r; }
#else
float boil_dome(vec2 q) { return 0.0; }
#endif
#ifdef SEA_BOIL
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
void boil_foam(inout SeaFoam f, vec2 still_, float fp, float air_, vec4 far) {
	fp *= 1.4;      // (nearly a pixel and a half: with the tile's finest folds drawn to the last pixel the foam curdled, speck beside speck. Foam is soft)      // air_: how bright the water full of air is seen from this side
#ifdef SEA_BOIL
	float s_ = 0.66, fine = max(fp, 0.2);
#else
	if (wake_in(still_) <= 0.0) return; float s_ = wake_at.z / 254.0, fine = max(fp, wake_at.z / 1024.0);
#endif
	vec4 t0 = boil_at(still_, 12.0 * fine, far); if (t0.r + t0.g < 0.002) return;      // (what lies round it, read once: it says whether there is anything, how high the foam stands over it and where its border is)
	vec2 on_ = still_ - sea_foam_run; float n1 = 1.0 - smoothstep(0.10, 0.60, fp / s_), n2 = 1.0 - smoothstep(0.02, 0.14, fp / s_);
#ifdef SEA_BOIL
	float nn = 1.0 - smoothstep(0.045, 0.16, fp); n1 *= 1.0 - nn; n2 *= 1.0 - nn;      // (near by the bubbles' own lace, beyond it the cloud's folds)
#endif
	vec4 d1 = n1 > 0.0 ? ww_folds(on_ / (0.42 * s_)) : vec4(0.5, 0.0, 0.0, 0.5), d2 = n2 > 0.0 ? ww_folds(on_.yx / (0.105 * s_) + 3.1) : vec4(0.5, 0.0, 0.0, 0.5);
	vec2 q = still_ + s_ * (0.13 * n1 * d1.yz + 0.03 * n2 * d2.zy); vec4 w = boil_at(q, fine, far); float m_ = w.r; w.r -= 0.5 * w.a * max(w.r - 0.75, 0.0);      // (where the water was beaten white a moment ago the map holds more foam than covers it: drawn as it was, those places were flat white scraps with a cut rim. Bent a hand's width by the finer grain: no thread runs as smooth as a drawn line)
	float e = 1.5 * fine; vec2 g = vec2(boil_at(q + vec2(e, 0.0), fine, far).r, boil_at(q + vec2(0.0, e), fine, far).r) / e - w.r / e;
#ifdef SEA_BOIL
	// (and a gale draws what has grown thin out into threads down the wind, longer than they are wide: the tile's own run, which lies along the crests in the crests' foam, lies along the wind here)
	vec2 w0_ = normalize(sea_wind.xy + vec2(1e-6, 0.0)), o0_ = on_ + 1.4 * s_ * d1.yz * n1; vec4 d0 = ww_folds(vec2(dot(o0_, vec2(-w0_.y, w0_.x)), dot(o0_, w0_) / 1.5) / (2.0 * s_) + 5.7); vec2 sd_ = vec2(-w0_.y, w0_.x) * d0.y + w0_ * d0.z / 1.5;
#else
	vec4 d0 = ww_folds((on_ + 1.4 * s_ * d1.yz * n1) / (2.3 * s_) + 5.7); const vec2 sd_ = vec2(0.0);
#endif
	// how high it lies against what is round it (some 2 m): foam pushed together and the tops of the domes stand up and take the light, the creases between them lie in their own shade
	// (d0.w: the tile's round heads, half a metre wide; they are what is left of the form a hundred metres off, where the finer grain has gone. Without them water beaten white a moment ago was one flat white)
	float wide_ = w.a * (0.5 + 0.5 * w.b) * (1.0 - 0.6 * n1), up_ = clamp(m_ - t0.r, -0.5, mix(0.42, 0.10, w.a * w.b)) + 0.9 * wide_ * (d0.w - 0.5) + 0.9 * boil_dome(q) / s_ + (0.34 + 0.30 * w.b) * (d1.w - 0.5) * n1 + (0.16 + 0.20 * w.b) * (d2.w - 0.5) * n2, rise = smoothstep(-0.45, 0.55, up_);
	// its border: the sea round it breaks and pulls at it, so it frays in strips and bays some metres long. By the map alone it ended like the hem of a cloth
 float hem_ = 1.0 - smoothstep(0.30, 0.95, t0.r);
	float some_ = smoothstep(0.04, 0.42, w.r), full = w.r + 0.95 * hem_ * (d0.x - 0.62) + some_ * (w.a * mix(1.30, 0.35, w.b) * (d0.x - 0.54) + 0.46 * (d1.x - 0.5) * n1 + 0.18 * (d2.x - 0.5) * n2) + 0.12 * up_ + (0.30 - 0.12 * w.a) * w.b * w.r, thin = mix(smoothstep(0.26, 0.92, full), clamp(w.r, 0.0, 1.0), smoothstep(0.35, 2.2, fp)), heart = clamp(smoothstep(0.55, 1.20, full) * mix(0.25, 1.0, rise) + 0.45 * w.b * (1.0 - w.a) * smoothstep(0.5, 1.1, w.r), 0.0, 1.0), foam = thin * mix(0.60, 0.97, smoothstep(0.55, 1.1, full)) * smoothstep(0.02, 0.12, w.r), own = foam / max(max(foam, f.foam), 1e-4);
	float lift_ = 0.0; vec2 hole_ = vec2(1.0);
#ifdef SEA_BOIL
	vec2 ls_ = vec2(0.0);
	if (nn > 0.0) {
		vec4 l = foam_lace(on_, clamp(smoothstep(0.25, 1.12, full), 0.0, 1.0) * smoothstep(0.02, 0.12, w.r), fp, hole_); ls_ = nn * l.zw; lift_ = nn * (l.y - 0.5);
		foam = mix(foam, 0.97 * l.x, nn); rise = mix(rise, (foam_crease(clamp(0.02 + 1.20 * l.y * mix(0.8, 1.0, rise), 0.03, 1.0)) - 0.36) / 0.64, nn); heart = mix(heart, smoothstep(0.15, 0.75, l.y) * smoothstep(0.2, 0.8, full), nn); own = foam / max(max(foam, f.foam), 1e-4);
	}
#else
	const vec2 ls_ = vec2(0.0);
#endif
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
	vec2 wd = sea_wind.xy, wp = vec2(-wd.y, wd.x), sl = -clamp(0.16 * s_ * g, vec2(-0.7), vec2(0.7)) - 0.45 * (0.62 * d1.yz * n1 + 0.3 * d2.zy * n2 + 0.8 * wide_ * sd_) * mix(0.5, 1.0, heart) - 1.3 * ls_;
	if (foam >= f.foam) f.body = vec4(dot(-sl, wd), dot(-sl, wp), mix(0.36, 1.0, rise), foam);
	f.milk = max(f.milk, 0.9 * w.g);
#endif
#ifdef SEA_BOIL
	const float thin_ = 0.7;
#else
	const float thin_ = 0.0, nn = 0.0;
#endif
	f.thick = mix(f.thick, mix(foam, 1.0, thin_ * nn * step(0.02, foam)) * mix(0.30, 1.0, heart), own);      // (near by foam says itself how much water shines through; dimmed for it twice, its rims were grey)
	f.young = mix(f.young, clamp(w.b + 0.3 * heart, 0.0, 1.0), own); f.foam = max(f.foam, foam);
#ifdef SEA_BOIL
	f.foam *= mix(1.0, hole_.y, nn);      // (the thickness is one for both, the roller and what it leaves: each thin in its own places, together they closed to a field of snow)
#endif
	// the water full of air: from above the longest lived and widest part of a wake (a frigate's, plans/whitewater/refs/real_ships/20: pale green lumps like cloud, a third as bright as foam, dark green between, white only as thin threads where it sinks). It lies just under
	// the surface, so its light has a short way to go
	float lump_ = clamp(0.62 + 0.9 * boil_dome(q) / s_ + 0.9 * (d0.x - 0.5) + 0.45 * (d1.x - 0.5) * n1 + 0.25 * (d1.w - 0.5) * n1 + 0.5 * lift_, 0.12, 1.35);
#ifdef SEA_BOIL
	lump_ *= mix(1.0, mix(0.62, 1.20, hole_.x * hole_.x), nn);      // (the air hangs under the raft: most by its rim, little under the heart of a window)
#endif
	f.plume = max(f.plume, air_ * smoothstep(0.0, mix(0.8, 0.5, w.a), w.g) * lump_); f.young = max(f.young, 0.42 * smoothstep(0.0, 0.5, w.g) * (1.0 - foam));
}

#ifdef SEA_BOIL
// The storm sea's own foam (in the place of sea_foam_shade's sea_foam_read_j). Two bodies: the roller, white water that tumbles down the front of a breaking crest and runs with it; and what it leaves behind, boiling water that carries its foam: boil_foam. far_: what is known
// of the sea beyond the map's 200 m: how much the waves draw it together there.
SeaFoam sea_boil_read(vec2 Xl, vec3 P, vec3 cam, vec3 jc0, vec3 jc1, vec2 jl, out vec4 far_) {
	SeaFoam o = SeaFoam(0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, vec4(0.0, 0.0, 1.0, 0.0), 0.0); far_ = vec4(0.0); if (sea_foam_on < 0.5 || sea_on < 0.5 || sea_foam_k.x < -5.0 || (sea_prof & 16) != 0) return o;
	vec3 vr = P - cam; float vl = max(length(vr), 1e-3); vec3 vu = vr / vl; float mu = max(abs(vu.z), 0.02), fpa = vl * max(max(length(dFdx(vu)), length(dFdy(vu))) * SEA_READ, 1e-7), fp = max(max(fpa, 0.25 * fpa / mu), 1e-5), U = sea_wind.z; vec2 along = vu.xy * (fpa / mu);
	vec2 wd = normalize(sea_wind.xy + vec2(1e-6, 0.0)), wp = vec2(-wd.y, wd.x), u = (Xl - sea_water_at.xy) / sea_water_at.z + 0.5; o.storm = clamp((U - 15.5) / 10.9, 0.0, 1.0); float edge = sea_water_at.w * clamp(10.0 * min(min(u.x, u.y), min(1.0 - u.x, 1.0 - u.y)), 0.0, 1.0);
	float lod_ = log2(max(fp * 1024.0 / sea_water_at.z, 1.0)), cap = mix(textureLod(sea_water, u, lod_).a, textureLod(sea_water, u, max(lod_, 2.0) + 0.6).a, 0.6); cap = edge * smoothstep(0.06, 0.72, cap);      // (half of it read wide: its rim is then metres broad and the tile can fray it. By its own sharp rim it was cut out of paper)
	if (edge < 1.0) {      // beyond the map: the wide one, by the same law
		vec2 uf = (Xl - sea_wide_at.xy) / max(sea_wide_at.z, 1.0) + 0.5; float lf_ = log2(max(fp * 1024.0 / max(sea_wide_at.z, 1.0), 1.0)); vec4 a_ = textureLod(sea_wide, uf, lf_) * step(1.0, sea_wide_at.z); float r_ = textureLod(sea_wide, uf - wd * a_.a * sea_wide_at.w / max(sea_wide_at.z, 1.0), lf_).g * step(1.0, sea_wide_at.z);      // (the roller runs on between two steps)
		vec2 qf_ = Xl - sea_foam_run; qf_ = vec2(dot(qf_, wd) / 3.0, dot(qf_, wp)) / 2.6; float fold_ = clamp(0.5 + 0.6 * (ww_folds(qf_ + 3.3).x - 0.5) + 1.7 * (ww_folds(qf_ / 5.3 + 7.1).x - 0.5), 0.0, 1.0);
		far_ = vec4(a_.r * mix(0.34 + 1.20 * fold_, 1.0, smoothstep(1.5, 6.0, fp)), 0.8 * a_.r, 0.0, 0.35);      // (the boiling's work, by the wide folds of the tile: its texels are too coarse to boil)
		cap = max(cap, (1.0 - edge) * smoothstep(0.06, 0.72, r_));
	}
	if (cap > 0.004) {
		// the roller (sea_foam_shade 0.15.0, Gary: "Better"): stiff patches of the tile that melt into one another, each with its own moment, all running at the one speed of a gale's breakers. Laid out in the world, not on the water: a crest squeezes what is drawn on the water like a comb
		vec2 pw = vec2(dot(P.xy, wd), dot(P.xy, wp)), lq = pw / 6.5; lq += (lq.x + lq.y) * 0.36602540; vec2 l0 = floor(lq), lf = lq - l0, l1 = lf.x > lf.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0), gx_ = 1.7 / 16.0 * dFdx(pw), gy_ = 1.7 / 16.0 * dFdy(pw), ts = vec2(0.0), fine_ = pw, xf = pw;
		float run_ = clamp(0.27 * U, 5.0, 9.0), ws = 0.0, w2 = 1e-5, best = 0.0, hs = 0.0, tx_ = 0.0, near_ = 1.0 - smoothstep(0.02, 0.12, fp), by_ = 1.0 - smoothstep(0.012, 0.050, fp), own_ = 1.0; vec3 share = lf.x > lf.y ? vec3(1.0 - lf.x, lf.x - lf.y, lf.y) : vec3(1.0 - lf.y, lf.y - lf.x, lf.x);
		for (int k = 0; k < 3; k++) {
			vec2 id = l0 + (k == 0 ? vec2(0.0) : k == 1 ? l1 : vec2(1.0)); vec3 h_ = fract(sin(vec3(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)), dot(id, vec2(419.2, 371.9)))) * 43758.5453);
			float ph = sea_clock / 1.2 + h_.x, n_ = floor(ph); ph -= n_; vec2 at_ = 1.7 * (pw - vec2(run_ * 1.2 * (ph - 0.5), 0.0)) + 16.0 * h_.yz + vec2(5.31, 3.17) * mod(n_, 32.0); vec4 q = textureGrad(ww_veil, at_ / 16.0, gx_, gy_); q = vec4(q.r, (q.ba - 0.5) * 2.0, q.g);
			float w = share[k] * share[k] * (1.0 - abs(2.0 * ph - 1.0)) + 1e-4; tx_ += w * (q.x - 0.5); ts += w * q.yz; hs += w * (q.w - 0.5); ws += w; w2 += w * w; if (w > best) { best = w; fine_ = 2.5 * at_; xf = at_ / 1.7; }
		}
		tx_ *= 0.76 / sqrt(w2); ts *= 0.86 / sqrt(w2); float sure_ = clamp(2.0 * best / ws - 1.0, 0.0, 1.0); vec4 g = mix(vec4(0.5, 0.0, 0.0, 0.5), ww_folds(fine_), sure_); vec2 sl_ = vec2(0.0);
		tx_ = 0.47 + tx_ * 0.90 + 0.55 * (g.x - 0.5) * (1.0 - smoothstep(0.05, 0.20, fp)); by_ = sure_ * (1.0 - smoothstep(0.045, 0.16, fp)); vec2 no_; vec4 l_ = by_ > 0.0 ? foam_lace(xf, 1.0, fp, no_) : vec4(0.0); own_ = mix(1.0, 0.02 + 1.20 * l_.y, by_); sl_ = 1.3 * by_ * l_.zw;
		float top_ = 0.97 * smoothstep(0.94 - 1.14 * cap, 1.36 - 1.10 * cap, tx_), high_ = smoothstep(-0.34, 0.40, hs * 0.86 / sqrt(w2) + 0.5 * (tx_ - 0.5) + 0.35 * (g.w - 0.5)), deep_ = clamp(own_ * mix(high_, 1.0, 0.5 * by_), 0.0, 1.0); if (by_ > 0.0) top_ = mix(top_, 0.97 * foam_lace(xf, clamp(1.1 * top_, 0.0, 1.0), fp, no_).x, by_);      // (heads stand up, the creases between them lie in their own shade, also where the roller is thickest: there it was one flat white)
		o.foam = top_; o.fresh = top_; o.young = clamp(1.5 * top_ + 0.5, 0.0, 1.0); o.thick = top_ * mix(0.25, 1.0, deep_); o.milk = 0.75 * smoothstep(0.05, 0.9, cap); o.body = vec4(1.6 * ts + 0.24 * g.yz * near_ + sl_, mix(mix(0.30, 1.0, deep_), foam_crease(clamp(deep_, 0.03, 1.0)), by_), top_);
	}
	o.plume = o.milk; return o;
}
#endif
