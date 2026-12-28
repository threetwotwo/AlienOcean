// The white the touched water carries, drawn (look/sea_touch.gdshaderinc). Include after sea_foam_shade: it uses its noise and hands it its own foam
// the white itself: closed where it is thick, then holes that grow and run together, threads at last. The pattern rides with the water that carries it
void touch_foam(inout SeaFoam f, vec2 x, float fp) {
	vec4 w = touch_white(x); if (w.x < 0.004) return;
	vec2 p = x - 0.4 * w.zw; p += 0.035 * vec2(sf_vs(p / 0.11, 5u), sf_vs(p / 0.11 + 31.0, 5u)) + 0.010 * vec2(sf_vs(p / 0.035, 9u), sf_vs(p / 0.035 + 17.0, 9u));
	float sz = max(sea_touch_at2.z, 1.0), raft = 0.5 + (sf_vn(p / (0.34 * sz), 3u) - 0.5) * 1.05 * (1.0 - smoothstep(0.4, 1.6, fp / (0.34 * sz))) + (sf_vn(p / 0.12, 4u) - 0.5) * 0.60 * (1.0 - smoothstep(0.05, 0.19, fp)), c = clamp(w.x * (0.15 + 1.5 * raft), 0.0, 1.2);      // thick here, thin there
	float near1 = 1.0 - smoothstep(0.008, 0.030, fp), near2 = 1.0 - smoothstep(0.003, 0.012, fp), near3 = 1.0 - smoothstep(0.0009, 0.0028, fp);
	float big = near1 > 0.0 ? sf_hole(p / 0.060, 0.45, 0.95) : 1.0, small = near2 > 0.0 ? sf_hole(p / 0.021, 0.45, 0.95) : 1.0;      // 1 = on the wall between holes
	float open1 = 1.15 - 1.25 * c, open2 = 0.95 - 1.1 * c, soft = 0.10 + 6.0 * fp;
	float lace = mix(clamp(1.3 * c, 0.0, 1.0), smoothstep(open1 - soft, open1 + soft, big), near1) * mix(1.0, smoothstep(open2 - 0.15, open2 + 0.15, small), near2 * 0.8);
	float fine = near3 > 0.0 ? sf_hole((p + 0.004 * vec2(sf_vs(p / 0.012, 11u), sf_vs(p / 0.012 + 9.0, 11u))) / 0.0085, 0.45, 0.95) : 1.0; lace *= mix(1.0, smoothstep(0.62 - 0.75 * c, 1.0 - 0.55 * c, fine), near3 * 0.85);      // from close by its single bubbles, a centimetre and less: else it is flat paint
	float cover = clamp(lace * smoothstep(0.02, 0.22, c) * mix(0.35, 1.0, smoothstep(0.1, 0.8, c)), 0.0, 1.0), young = clamp(w.y * 0.6 + 0.5 * smoothstep(0.5, 1.1, c), 0.0, 1.0);
	cover *= 0.86 + 0.20 * mix(0.5, sf_vn(p / 0.016, 6u), near2) - 0.18 * near1 * (1.0 - sf_vn(p / 0.05, 7u)) * (1.0 - 0.5 * w.y);      // it is a skin of bubbles, not paint
	f.young = mix(f.young, young, cover / max(max(cover, f.foam), 1e-4)); f.foam = max(f.foam, cover * mix(0.75, 1.0, young));
	f.plume = max(f.plume, clamp(0.75 * w.x, 0.0, 0.85) * (0.6 + 0.4 * raft));      // the air just under it
}
