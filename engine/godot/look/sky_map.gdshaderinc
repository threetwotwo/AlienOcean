// Sky map 0.1.0 (sky thread, 28 Dec 2026): how the sky's clouds and its true air are read (they are worked out in look/sky_map.glsl, kept by adapters/godot/sky_map.gd).
// One read serves all who show the sky; off (sky_map_k.x and .w 0) every caller gets exactly what it had before.
#ifndef SKY_MAP_INC
#define SKY_MAP_INC
#include "res://look/sky_mood_number.gdshaderinc"
global uniform sampler2DArray sky_map_tex : filter_linear, repeat_enable;      // three pictures of the clouds: two shown, one being drawn
global uniform sampler2D sky_air_tex : filter_linear, repeat_enable;           // the clear air's light
global uniform vec4 sky_map_k;        // clouds on, the older picture's number, the newer one's, how far the newer has come in
global uniform vec4 sky_map_drift;    // how far the wind has carried each since it was drawn (older x, z, newer x, z), in heights of the clouds
global uniform vec4 sky_map_unit;     // nits of 1 in the maps now, share of the true air (0 = the old dome), rows of the air map, rows of the cloud map
vec2 sky_map_uv(vec3 d, float rows) { return vec2(atan(d.z, d.x) * 0.15915494 + 0.5, clamp(sqrt(asin(clamp(d.y, 0.0, 1.0)) * 0.63661977), 0.5 / rows, 1.0 - 0.5 / rows)); }
vec4 sky_clouds(vec3 v) {             // rgb nits, a = what comes through
	if (sky_mood_on <= 0.0 || sky_map_k.x <= 0.0) return vec4(0.0, 0.0, 0.0, 1.0);
	vec2 p = v.xz / max(v.y, 0.004); float y = max(v.y, 0.0);
	vec4 a = textureLod(sky_map_tex, vec3(sky_map_uv(v.y > 0.004 ? normalize(vec3(p.x - sky_map_drift.x, 1.0, p.y - sky_map_drift.y)) : v, sky_map_unit.w), sky_map_k.y), 0.0);
	vec4 b = textureLod(sky_map_tex, vec3(sky_map_uv(v.y > 0.004 ? normalize(vec3(p.x - sky_map_drift.z, 1.0, p.y - sky_map_drift.w)) : v, sky_map_unit.w), sky_map_k.z), 0.0);
	vec4 c = mix(a, b, sky_map_k.w); return vec4(c.rgb * sky_map_unit.x, c.a);
}
vec3 sky_air_true(vec3 old, vec3 v) {
	if (sky_mood_on <= 0.0 || sky_map_unit.y <= 0.0) return old;
	float n = sky_map_unit.z; vec2 uv = vec2(atan(v.z, v.x) * 0.15915494 + 0.5, sqrt(asin(clamp(v.y, 0.0, 1.0)) * 0.63661977) * (1.0 - 1.0 / n) + 0.5 / n);
	return mix(old, textureLod(sky_air_tex, uv, 0.0).rgb * sky_map_unit.x, sky_map_unit.y);
}
#endif
