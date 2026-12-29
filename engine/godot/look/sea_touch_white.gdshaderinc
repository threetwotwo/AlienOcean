// The white the touched water carries, drawn (look/sea_touch.gdshaderinc). Include after sea_foam_shade: it uses its noise and hands it its own foam.
// 0.2.0 (28 Dec 2026). Gary: "10/10 sea foam too. For wakes or floating things". Behind a real ferry the water is white from edge to edge where the screws have been, then it opens: holes that grow and run together, pale green
// where air still hangs under them, threads at last (plans/bubbles_dec27/storm/REAL_STORM.md RS8). The same lace as the open sea's (look/sea_foam_lace), in the body's own size: a swimmer's cells are a hand wide, a ship's a metre
// 0.3.0 (29 Dec 2026, Gary: "Also improve wake foam too. Same idea"). The photographs again, from nearer: what the screws have just beaten is no skin with holes in it. It is a heap of crumbs, white on top and dark in the creases, a hand to a metre wide, and
// between them the water itself is pale sea green with air. The lace comes later and farther back, when the crumbs have run together. (Drawn as lace from the start a wake was torn paper on a blue floor). A ship's only: a swimmer's splash keeps its fine lace, which Gary took on 28 Dec
#ifndef SEA_FROM      // (from below only its shade is seen, and the lace gives that)
// 0.5.0 (the same day, after the ferry's wake again: "Unreal era foam did not have wobble"): finer. A wake is white from edge to edge at the stern and thins into dashes a hand long, never into flakes a metre wide with a cut edge (that was torn paper)
vec2 wake_crumbs(vec2 p, float c, float fp) {      // p in the body's own size. Out: cover, how high it stands and how it is lit
	vec2 w = vec2(sf_vs(p / 1.7 + 2.3, 91u), sf_vs(p / 1.7 + 8.9, 92u)), o = p + 0.22 * w; float k1 = 1.0 - smoothstep(0.20, 0.60, fp), k2 = 1.0 - smoothstep(0.09, 0.26, fp), k3 = 1.0 - smoothstep(0.035, 0.11, fp), k4 = 1.0 - smoothstep(0.015, 0.045, fp);
	float n1 = mix(0.5, sf_vn(o / vec2(0.64, 0.42), 93u), k1), n2 = mix(0.5, sf_vn(o / vec2(0.27, 0.18) + 0.5 * w, 94u), k2), n3 = mix(0.5, sf_vn(o / vec2(0.115, 0.075), 95u), k3), n4 = mix(0.5, sf_vn(o / vec2(0.048, 0.032), 96u), k4);
	float n = 0.5 + 1.6 * (0.24 * (n1 - 0.5) + 0.32 * (n2 - 0.5) + 0.27 * (n3 - 0.5) + 0.17 * (n4 - 0.5)), s = 0.07 + 0.30 * (0.32 * (1.0 - k2) + 0.27 * (1.0 - k3) + 0.17 * (1.0 - k4)), th = mix(0.80, 0.10, smoothstep(0.0, 0.78, c));
	// it boils: domes a stride wide push up in it and slide apart, so it has a lit side and a shaded one
	vec2 sun = normalize(water_sun_air.xz + 1e-4), q = p / 2.3 + 0.12 * w; float k0 = 1.0 - smoothstep(0.8, 2.3, fp), dome = k0 > 0.0 ? mix(0.55, sl_puff(q, 97u), k0) : 0.55, lee = k0 > 0.0 ? k0 * (dome - sl_puff(q + 0.10 * sun, 97u)) : 0.0;
	n += 0.16 * (dome - 0.60);
	return vec2(smoothstep(th - s, th + s, n), clamp(0.52 + 1.5 * (n - 0.5) + 0.35 * (dome - 0.55) + 1.4 * lee, 0.0, 1.0));
}
#endif
void touch_foam(inout SeaFoam f, vec2 x, float fp) {
	vec4 w = touch_white(x); if (w.x < 0.004) return;
	vec2 p = x - 0.4 * w.zw; float sz = max(sea_touch_at2.z, 1.0), size = 0.115 * pow(sz, 1.6);      // (the pattern rides with the water that carries it)
	float c = clamp(w.x * (0.80 + 0.45 * (sf_vn(p / (0.42 * sz), 3u) - 0.5) * (1.0 - smoothstep(0.4, 1.6, fp / (0.42 * sz)))), 0.0, 1.2); c *= mix(1.0, smoothstep(0.10, 0.60, c), clamp(1.6 * w.y, 0.0, 1.0)); float gather = 0.75 * smoothstep(0.7, 0.15, w.x);      // thick here, thin there; the older the more it has drawn together. (New foam has a ragged edge and no net round it: a net takes time)
#ifndef SEA_FROM
	float big = smoothstep(1.5, 3.0, sz); vec2 lc = vec2(0.0), wd = normalize(sea_wind.xy + vec2(1e-6, 0.0)); if (big < 1.0) lc = foam_lace(p, c, fp, size, 1.25, gather, vec2(0.0));
	if (big > 0.0) lc = mix(lc, foam_streaks(vec2(2.4 * dot(p, wd), dot(p, vec2(-wd.y, wd.x))), clamp(1.15 * c, 0.0, 1.0), clamp(w.y, 0.0, 1.0), 0.15), big);      // (what is left of a ship's wake lies as the open sea's foam does, in streaks, look/sea_foam_lace)
	float beaten = big * smoothstep(0.16, 0.50, w.x) * clamp(0.35 + 1.3 * w.y + 0.65 * smoothstep(0.35, 0.80, w.x), 0.0, 1.0); if (beaten > 0.0) lc = mix(lc, wake_crumbs(p / size, c, fp / size), beaten);
#else
	const float beaten = 0.0; vec2 lc = foam_lace(p, c, fp, size, 1.25, gather, vec2(0.0));
#endif
	float cover = clamp(lc.x * smoothstep(0.004, 0.05, w.x), 0.0, 1.0), young = clamp(w.y * 0.6 + 0.5 * smoothstep(0.5, 1.1, c), 0.0, 1.0), near1 = 1.0 - smoothstep(0.0012, 0.0040, fp / sqrt(sz));
	if (near1 > 0.0) { float b = sf_hole((p + 0.004 * vec2(sf_vs(p / 0.012, 11u), sf_vs(p / 0.012 + 9.0, 11u))) / 0.0085, 0.45, 0.95); cover *= mix(1.0, mix(0.45, 1.0, smoothstep(0.62 - 0.75 * c, 1.0 - 0.55 * c, b)), near1); }      // from close by its single bubbles, a centimetre and less: else it is flat paint
	cover *= mix(0.80 + 0.26 * lc.y, mix(0.18, 0.62, smoothstep(0.55, 1.1, c) * clamp(0.4 + w.y, 0.0, 1.0)) + 0.85 * smoothstep(0.05, 0.55, lc.y), beaten); cover = min(cover, 1.0);      // it is a skin of bubbles, not paint: thin places let the water through
	f.thick = mix(f.thick, lc.y, cover / max(max(cover, f.foam), 1e-4)); f.young = mix(f.young, young, cover / max(max(cover, f.foam), 1e-4)); f.foam = max(f.foam, cover * mix(0.80, 1.0, young));
#ifndef SEA_FROM
	f.churn = beaten; if (big > 0.0) { vec2 q = p + 0.35 * sz * vec2(sf_vs(p / (0.8 * sz), 12u), sf_vs(p / (0.8 * sz) + 5.0, 12u)); float n = 0.5 * sf_vn(q / (0.9 * sz), 8u) + 0.3 * sf_vn(q / (0.30 * sz), 9u) + 0.2 * sf_vn(q / (0.11 * sz), 10u); f.air = big * smoothstep(0.06, 0.75, w.x + 0.45 * (n - 0.5)) * mix(0.35, 1.0, clamp(1.4 * w.y, 0.0, 1.0)) * mix(0.35, 1.0, smoothstep(0.35, 0.7, n)); }
#endif
	f.plume = max(f.plume, 0.90 * smoothstep(0.03, mix(0.85, 0.60, smoothstep(1.5, 3.5, sz)), w.x * (0.55 + 0.9 * sf_vn(p / (1.1 * sz), 7u))));      // the air just under it
}
