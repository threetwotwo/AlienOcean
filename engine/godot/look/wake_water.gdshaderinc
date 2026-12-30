// A ship's wake, drawn (adapters/godot/wake_water.gd; 30 Dec 2026). Gary: "The wake trails need upgrades". The net, the holes and the rim are in the map, where moving water made them (look/wake_water.glsl); here only what is finer than its texels is added:
// torn edges, small holes, heads, from the cloud tile all white water wears. Include after sea_foam_shade. still = where the water rests, island m; fp = m a pixel covers.
#include "res://look/foam_cloud.gdshaderinc"
float wake_dome(vec2 still_) { return textureLod(wake_form, wake_uv(still_), 0.0).r; }
void wake_foam(inout SeaFoam f, vec2 still_, float fp, float air_) {      // air_: how bright the water full of air is seen from this side
	float in_ = wake_in(still_); if (in_ <= 0.0) return;
	float px = wake_at.z / 1024.0, s_ = wake_at.z / 254.0, lod = max(log2(fp / px), 0.0); vec4 t0 = textureLod(wake_top, wake_uv(still_), lod + 1.0) * in_; if (t0.r + t0.g < 0.004) return;
	float n1 = 1.0 - smoothstep(0.10, 0.60, fp / s_), n2 = 1.0 - smoothstep(0.02, 0.14, fp / s_); vec4 d1 = n1 > 0.0 ? ww_folds(still_ / (0.42 * s_)) : vec4(0.5, 0.0, 0.0, 0.5), d2 = n2 > 0.0 ? ww_folds(still_.yx / (0.105 * s_) + 3.1) : vec4(0.5, 0.0, 0.0, 0.5);
	vec2 q = still_ + s_ * (0.22 * n1 * d1.yz + 0.05 * n2 * d2.zy); vec4 w = textureLod(wake_top, wake_uv(q), lod) * in_;      // (bent a hand's width by the finer grain: no thread runs as smooth as a drawn line)
	float e = max(px, fp); vec2 g = vec2(textureLod(wake_top, wake_uv(q + vec2(e, 0.0)), lod).r - textureLod(wake_top, wake_uv(q - vec2(e, 0.0)), lod).r, textureLod(wake_top, wake_uv(q + vec2(0.0, e)), lod).r - textureLod(wake_top, wake_uv(q - vec2(0.0, e)), lod).r) / (2.0 * e);
	// how high it lies against what is round it (some 2 m): foam pushed together and the tops of the domes stand up and take the light, the creases between them lie in their own shade
	float up_ = 1.0 * (w.r - textureLod(wake_top, wake_uv(q), max(lod, 0.0) + 3.0).r) + 0.9 * wake_dome(q) / s_ + 0.34 * (d1.w - 0.5) * n1 + 0.16 * (d2.w - 0.5) * n2, rise = smoothstep(-0.45, 0.55, up_);
	// its border: the sea round it breaks and pulls at it, so it frays in strips and bays some metres long. By the map alone it ended like the hem of a cloth
	vec4 d0 = ww_folds((still_ + 1.4 * s_ * d1.yz * n1) / (2.3 * s_) + 5.7); float hem_ = 1.0 - smoothstep(0.30, 0.95, textureLod(wake_top, wake_uv(q), max(lod, 0.0) + 4.0).r);
	float some_ = smoothstep(0.04, 0.42, w.r), full = w.r + 0.95 * hem_ * (d0.x - 0.62) + some_ * (0.62 * (d1.x - 0.5) * n1 + 0.34 * (d2.x - 0.5) * n2) + 0.12 * up_ + 0.30 * w.a * w.r, thin = smoothstep(0.26, 0.92, full), heart = clamp(smoothstep(0.55, 1.20, full) * mix(0.25, 1.0, rise) + 0.45 * w.a * smoothstep(0.5, 1.1, w.r), 0.0, 1.0), foam = thin * mix(0.60, 0.97, smoothstep(0.55, 1.1, full)) * smoothstep(0.02, 0.12, w.r), own = foam / max(max(foam, f.foam), 1e-4);
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
	vec2 wd = sea_wind.xy, wp = vec2(-wd.y, wd.x), sl = -clamp(0.16 * s_ * g, vec2(-0.7), vec2(0.7)) - 0.45 * (d1.yz * n1 + 0.6 * d2.zy * n2) * mix(0.5, 1.0, heart);
	if (foam >= f.foam) f.body = vec4(dot(-sl, wd), dot(-sl, wp), mix(0.36, 1.0, rise), foam);
	f.milk = max(f.milk, 0.9 * w.g);
#endif
	f.thick = mix(f.thick, foam * mix(0.30, 1.0, heart), own); f.young = mix(f.young, clamp(w.a + 0.3 * heart, 0.0, 1.0), own); f.foam = max(f.foam, foam); 
	// the water full of air: from above the longest lived and widest part of a wake (a frigate's, plans/whitewater/refs/real_ships/20: pale green lumps like cloud, a third as bright as foam, dark green between, white only as thin threads where it sinks). It lies just under
	// the surface, so its light has a short way to go
	float lump_ = clamp(0.62 + 0.9 * wake_dome(q) / s_ + 0.9 * (d0.x - 0.5) + 0.45 * (d1.x - 0.5) * n1 + 0.25 * (d1.w - 0.5) * n1, 0.12, 1.35);
	f.plume = max(f.plume, air_ * smoothstep(0.0, 0.8, w.g) * lump_); f.young = max(f.young, 0.42 * smoothstep(0.0, 0.5, w.g) * (1.0 - foam));
}
