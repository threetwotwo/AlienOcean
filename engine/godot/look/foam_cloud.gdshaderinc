#ifndef FOAM_CLOUD_INC
#define FOAM_CLOUD_INC
// The cloud foam (29 Dec 2026; Gary: "Soft cloudy wisps. Can you use cloud work?", "one unified splash/wake/foam system"): the sky's own clouds, laid on the water (tools/white_water/foam_cloud.py makes the tile). One tile, one law, for a gale's waves
// (look/sea_foam_shade), a ship's wake and what a swimmer leaves (look/sea_touch_white), each in its own size. r = how full (every value as often), g = the round heads on the full parts, ba = slope / 2 + .5
uniform sampler2D ww_veil : filter_linear_mipmap_anisotropic, repeat_enable;
vec4 ww_folds(vec2 x) {      // x: m along the wind and along the crests. How full it is here 0..1, slope both ways, heads
	vec4 b = texture(ww_veil, x / 16.0); return vec4(b.r, (b.ba - 0.5) * 2.0, b.g);
}
float ww_wisps(float full, float heads, float m) {      // the share m of the water is under it: a thin skin that lets the water through, a full heart (as look/sky_map dens)
	float x = clamp((full - 1.0 + m) / (0.30 + 0.45 * m), 0.0, 1.0); return 1.0 - exp(-1.7 * pow(x, 1.25) * (0.20 + 1.5 * heads));
}
#endif
