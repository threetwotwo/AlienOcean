// The white the touched water carries, drawn (look/sea_touch.gdshaderinc). Include after sea_foam_shade: it uses its noise and hands it its own foam.
// 0.2.0 (28 Dec 2026). Gary: "10/10 sea foam too. For wakes or floating things". Behind a real ferry the water is white from edge to edge where the screws have been, then it opens: holes that grow and run together, pale green
// where air still hangs under them, threads at last (plans/bubbles_dec27/storm/REAL_STORM.md RS8). The same lace as the open sea's (look/sea_foam_lace), in the body's own size: a swimmer's cells are a hand wide, a ship's a metre
// 0.4.0: SEA_TOUCH_CLOUD (adapters/godot/sea_touch.gd CLOUD): the everyday sea too draws what a body leaves as cloud foam
// 0.5.0 (2 Jan 2027; Gary: "Girl doesn’t make her own wake yet?"): SEA_WAKES: the net, its holes and threads are in the pool's own map now, where moving water made them (look/sea_touch_wake.glsl); here only the bubbles are added that are finer than its texels, by the same hand as the storm's near foam
#ifdef SEA_WAKES
#include "res://look/foam_near.gdshaderinc"
#include "res://look/foam_grains.gdshaderinc"
#endif
#ifdef SEA_TOUCH_CLOUD
#include "res://look/foam_cloud.gdshaderinc"
#endif
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
const float FILM_ = 0.14;      // (over a storm's dark water the film is grey, and milk does its work there)
#else
const float FILM_ = 0.46;
#endif
void touch_foam(inout SeaFoam f, vec2 x, vec2 world_, float fp, float air_, float wash_) {      // world_: the spot itself (x may be where its water rests); air_: how much hangs under the surface there (touch_all)
	vec4 w = touch_white(x); w.x = max(w.x, 1.05 * wash_); w.y = max(w.y, 0.8 * wash_); f.plume = max(f.plume, 0.90 * smoothstep(0.02, 0.85, air_));
#if defined(SEA_WAKES) && (defined(WHITE_WATER) || defined(WHITE_HOLE))
	f.milk = max(f.milk, 0.8 * smoothstep(0.02, 0.85, air_));      // (before the way out below: after it the air ended with a cut edge where the last foam ended)
#endif
#ifdef SEA_WAKES
	// 0.6.0 (2 Jan 2027; Gary: "Improve white water"): where the white water solver runs its foam is no longer a pattern on the water but rafts of bubbles the water itself has carried there
	float gi_ = grain_in(world_);
	if (gi_ > 0.0) {
		vec3 more_; vec4 g_ = grain_foam(world_, fp, more_); float foam_ = gi_ * 0.98 * g_.x * mix(0.72, 1.0, more_.y), own_; f.foam *= 1.0 - grain_core(world_); own_ = foam_ / max(max(foam_, f.foam), 0.10); w.x *= 1.0 - gi_;      // (near the stone there is one foam, this one: a cap of the open sea's own lay before it as a flat grey rag)
		f.plume = max(f.plume, 0.95 * gi_ * (1.0 - wash_in(world_)) * smoothstep(0.0, 0.62, 8.0 * textureLod(grain_map, (world_ - grain_at.xy) / grain_at.z + 0.5, 5.0).r));      // (and a hand wide round it, pale with sunken bubbles: cut off at the foam's own edge it was a sticker; it goes as the foam goes, or a pale disc stays behind)
		f.plume = max(f.plume, mix(0.62, 0.95, wash_in(world_)) * gi_ * smoothstep(0.02, 0.9, more_.z) * mix(0.55, 1.0, smoothstep(0.02, 0.60, air_)));
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
		f.milk = max(f.milk, 0.55 * gi_ * smoothstep(0.02, 0.9, more_.z));
#endif
		if (foam_ > f.foam) { vec2 wd = sea_wind.xy; f.body = vec4(dot(g_.zw, wd), dot(g_.zw, vec2(-wd.y, wd.x)), foam_crease(g_.y), foam_); }
		f.thick = mix(f.thick, mix(0.30, 1.0, more_.y), own_); f.young = mix(f.young, clamp(0.45 + 0.55 * more_.x, 0.0, 1.0), own_); f.foam = max(f.foam, foam_);
	}
#endif
	if (w.x < 0.004) return;
#ifdef SEA_WAKES
	{
		float sz_ = max(sea_touch_at2.z, 1.0), k_ = 2.3 / min(sz_, 2.0), old_ = 1.0 - smoothstep(0.05, 0.55, w.y), m_ = smoothstep(0.05, 1.15, w.x) * mix(1.0, 0.74, old_);      // (old foam opens into lace and lets the water through: as thick and white to its end as where it was beaten, it was paint)
		 vec2 hem_; vec4 l_ = foam_lace((x - 0.35 * w.zw * smoothstep(1.5, 3.5, sz_)) * k_, m_, fp * k_, hem_);      // (round a rock or a ship the bubbles ride with the water and are drawn out along its way, not holes that slide over it)
		 l_.x *= mix(1.0, 0.45 + 0.55 * hem_.y, 0.9 * old_);
		float far_ = smoothstep(0.02, 0.08, fp / sz_), foam_ = mix(0.97 * l_.x, m_ * mix(0.7, 0.95, m_), far_) * smoothstep(0.02, 0.10, w.x); 
		foam_ = max(foam_, (1.0 - far_) * FILM_ * smoothstep(0.04, 0.60, w.x) * hem_.x * hem_.x * (0.55 + 0.9 * l_.y)); f.plume = max(f.plume, 0.95 * smoothstep(0.02, 0.60, air_) * smoothstep(0.004, 0.10, w.x) * mix(mix(0.50, 1.15, hem_.x * hem_.x), 0.8, far_));      // (round every patch a thin film of single bubbles, and most air under it there: cut straight from white to blue it was torn paper)
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
		f.milk = max(f.milk, 0.55 * smoothstep(0.04, 0.60, w.x) * mix(hem_.x * hem_.x, 0.5, far_));
#endif
		float own_ = foam_ / max(max(foam_, f.foam), 0.10), rise_ = clamp(0.02 + 1.2 * l_.y, 0.03, 1.0);
		if (foam_ > f.foam) { vec2 wd = sea_wind.xy, sl = 1.3 * l_.zw * (1.0 - far_); f.body = vec4(dot(sl, wd), dot(sl, vec2(-wd.y, wd.x)), mix(foam_crease(rise_), 1.0, far_), foam_); }
		f.thick = mix(f.thick, mix(0.35, 1.0, smoothstep(0.1, 0.7, l_.y)), own_); f.young = mix(f.young, clamp(0.4 + 0.6 * w.y, 0.0, 1.0), own_); f.foam = max(f.foam, foam_); return;
	}
#endif
	vec2 p = x - 0.4 * w.zw; float sz = max(sea_touch_at2.z, 1.0), size = 0.115 * pow(sz, 1.6);      // (the pattern rides with the water that carries it)
	float c = clamp(w.x * (0.80 + 0.45 * (sf_vn(p / (0.42 * sz), 3u) - 0.5) * (1.0 - smoothstep(0.4, 1.6, fp / (0.42 * sz)))), 0.0, 1.2); c *= mix(1.0, smoothstep(0.10, 0.60, c), clamp(1.6 * w.y, 0.0, 1.0)); float gather = 0.75 * smoothstep(0.7, 0.15, w.x);      // thick here, thin there; the older the more it has drawn together. (New foam has a ragged edge and no net round it: a net takes time)
#if defined(WHITE_VEIL) || defined(SEA_TOUCH_CLOUD)
	// 0.3.0 (29 Dec; Gary: "one unified splash/wake/foam system", "Soft cloudy wisps. Can you use cloud work?"): on a sea that wears the cloud foam a wake wears it too: the same tile, the same law, in the body's own size (a swimmer's wisps a hand or two wide, a ship's some metres)
	{
		float k_ = 0.7 / size, near_ = 1.0 - smoothstep(0.02, 0.12, fp * k_); vec4 v = ww_folds(p * k_), g = ww_folds(p * k_ * 4.3 + 2.7); float full_ = v.x + 0.16 * (g.x - 0.5) * near_, m_ = clamp(c, 0.0, 1.0);
		float wisp_ = 0.95 * ww_wisps(full_, mix(v.w, g.w, 0.35 * near_), m_) * smoothstep(0.004, 0.05, w.x), young_ = clamp(w.y * 0.6 + 0.5 * smoothstep(0.5, 1.1, c), 0.0, 1.0), deep_ = smoothstep(1.0 - m_, 1.0 - 0.35 * m_, full_), own_ = wisp_ / max(max(wisp_, f.foam), 1e-4);
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
		if (wisp_ >= f.foam) f.body = vec4(v.yz + 0.8 * g.yz * near_, mix(0.45, 1.0, deep_), wisp_);
		f.milk = max(f.milk, 0.75 * smoothstep(0.05, 0.9, w.x));
#endif
		f.thick = mix(f.thick, wisp_ * mix(0.35, 1.0, deep_), own_); f.young = mix(f.young, young_, own_); f.foam = max(f.foam, wisp_);
		f.plume = max(f.plume, 0.90 * smoothstep(0.03, mix(0.85, 0.60, smoothstep(1.5, 3.5, sz)), w.x * (0.55 + 0.9 * v.x))); return;
	}
#endif
	vec2 lc = foam_lace(p, c, fp, size, 1.25, gather, vec2(0.0));
	float cover = clamp(lc.x * smoothstep(0.004, 0.05, w.x), 0.0, 1.0), young = clamp(w.y * 0.6 + 0.5 * smoothstep(0.5, 1.1, c), 0.0, 1.0), near1 = 1.0 - smoothstep(0.0012, 0.0040, fp / sqrt(sz));
	if (near1 > 0.0) { float b = sf_hole((p + 0.004 * vec2(sf_vs(p / 0.012, 11u), sf_vs(p / 0.012 + 9.0, 11u))) / 0.0085, 0.45, 0.95); cover *= mix(1.0, mix(0.45, 1.0, smoothstep(0.62 - 0.75 * c, 1.0 - 0.55 * c, b)), near1); }      // from close by its single bubbles, a centimetre and less: else it is flat paint
	cover *= 0.80 + 0.26 * lc.y;      // it is a skin of bubbles, not paint: thin places let the water through
	f.thick = mix(f.thick, lc.y, cover / max(max(cover, f.foam), 1e-4)); f.young = mix(f.young, young, cover / max(max(cover, f.foam), 1e-4)); f.foam = max(f.foam, cover * mix(0.80, 1.0, young));
	f.plume = max(f.plume, 0.90 * smoothstep(0.03, mix(0.85, 0.60, smoothstep(1.5, 3.5, sz)), w.x * (0.55 + 0.9 * sf_vn(p / (1.1 * sz), 7u))));      // the air just under it
}
