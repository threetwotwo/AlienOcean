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
global uniform float sky_mist;         // 1 / how far one sees through the damp air on the sea, m (0 = clear)
global uniform vec4 sky_moon2;       // the moon that is not the key light: where it stands, its light on what faces it, lux (0 = none)
global uniform vec4 sky_moon2_c;     // its colour, luminance 1; half its drawn width, radians
vec2 sky_map_uv(vec3 d, float rows) { return vec2(atan(d.z, d.x) * 0.15915494 + 0.5, clamp(sqrt(asin(clamp(d.y, 0.0, 1.0)) * 0.63661977), 0.5 / rows, 1.0 - 0.5 / rows)); }
vec4 sky_clouds(vec3 v) {             // rgb nits, a = what comes through
	if (sky_mood_on <= 0.0 || sky_map_k.x <= 0.0) return vec4(0.0, 0.0, 0.0, 1.0);
	vec2 p = v.xz / max(v.y, 0.004); float y = max(v.y, 0.0);
	vec4 a = textureLod(sky_map_tex, vec3(sky_map_uv(v.y > 0.004 ? normalize(vec3(p.x - sky_map_drift.x, 1.0, p.y - sky_map_drift.y)) : v, sky_map_unit.w), sky_map_k.y), 0.0);
	vec4 b = textureLod(sky_map_tex, vec3(sky_map_uv(v.y > 0.004 ? normalize(vec3(p.x - sky_map_drift.z, 1.0, p.y - sky_map_drift.w)) : v, sky_map_unit.w), sky_map_k.z), 0.0);
	vec4 c = mix(a, b, sky_map_k.w); return vec4(c.rgb * sky_map_unit.x, c.a);
}
// 0.2.0 (29 Dec; Gary, on the clouds mirrored far out: "looks too perfect. like a mirror"): the clouds as a rough sea shows them. The ripples too small to draw each turn the mirrored ray up or down by twice their own tilt and hardly to the
// side, and seen flat only those that lean toward the eye show at all (Rayleigh's spread, so the ray never dips): a cloud becomes a tall soft streak. s = how steep the ripples are, along one axis. Five looks, one compass, no arc sines
vec4 sky_clouds_rough(vec3 v, float s) {
	if (sky_mood_on <= 0.0 || sky_map_k.x <= 0.0) return vec4(0.0, 0.0, 0.0, 1.0);
	vec2 h = v.xz / max(length(v.xz), 1e-4), side = vec2(-h.y, h.x) * 0.15915494; float az = atan(h.y, h.x) * 0.15915494 + 0.5, lo = 0.5 / sky_map_unit.w; vec4 sum = vec4(0.0);
	const float Q[5] = float[](0.65, 1.35, 2.05, 2.90, 4.20);
	const float C[5] = float[](-2.6, 1.5, -0.7, 2.6, -1.5);      // how those ripples lean to the side: it turns the mirrored ray by that lean times how high it goes, ART: drawn twice as strong as it is (1 Jan; Gary: "Check reflection near horizon". Without it a cloud's upright edge stood in the sea as if cut with a knife)
	for (int i = 0; i < 5; i++) {
		float e = clamp(v.y + s * Q[i], 0.004, 0.98), l = sqrt(1.0 - e * e) / e, turn = az + C[i] * s * (e + max(v.y, 0.0)) * 0.15915494; vec2 a = h * l - sky_map_drift.xy, b = h * l - sky_map_drift.zw; float ta = inversesqrt(dot(a, a)), tb = inversesqrt(dot(b, b));      // (the tangent of the height, once the wind has carried the clouds on)
		sum += mix(textureLod(sky_map_tex, vec3(turn - dot(side, sky_map_drift.xy) * ta, clamp(sqrt(ta / (1.0 + 0.28 * ta * ta) * 0.63661977), lo, 1.0 - lo), sky_map_k.y), 0.0),
			textureLod(sky_map_tex, vec3(turn - dot(side, sky_map_drift.zw) * tb, clamp(sqrt(tb / (1.0 + 0.28 * tb * tb) * 0.63661977), lo, 1.0 - lo), sky_map_k.z), 0.0), sky_map_k.w);
	}
	return vec4(sum.rgb * 0.2 * sky_map_unit.x, sum.a * 0.2);
}
vec3 sky_air_true(vec3 old, vec3 v) {
	if (sky_mood_on <= 0.0 || sky_map_unit.y <= 0.0) return old;
	float n = sky_map_unit.z; vec2 uv = vec2(atan(v.z, v.x) * 0.15915494 + 0.5, sqrt(asin(clamp(v.y, 0.0, 1.0)) * 0.63661977) * (1.0 - 1.0 / n) + 0.5 / n);
	return mix(old, textureLod(sky_air_tex, uv, 0.0).rgb * sky_map_unit.x, sky_map_unit.y);
}
#endif
