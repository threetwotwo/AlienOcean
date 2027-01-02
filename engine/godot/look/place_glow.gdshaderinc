#ifndef PLACE_GLOW
#define PLACE_GLOW
#include "res://look/school_shade.gdshaderinc"
// The water's own light in a place with rock over it, 0.2.0 (water and light thread, 24 Dec 2026). The water a ray goes through shines by the light that reaches it: bright under a hole in the
// roof, dim in a side room, blue outside the door. The place's grid (adapters/godot/place_light.gd) holds it as a share of open water's at the same depth; here it is read at a spot, or summed
// along a ray. look/reef_light.gdshaderinc (what falls on a surface) includes this file.
global uniform vec4 reef_light_org;   // grid centre x, z, m between points, 1 = on
global uniform vec4 reef_light_lay;   // lowest layer's y, m between layers, layers, points across
global uniform vec4 reef_light_k;     // the light now over the light the grid was worked out in (1 for the live one); w >= 0: a place's own grid, worked out once, and how far the eye opens in its dark ("deep")
global uniform sampler3D place_glow_tex : filter_linear, repeat_disable;   // rgb: the share, premultiplied, a: 1 in water
vec3 place_here(vec3 p) {      // the share of open water's light at p; 1 outside the grid
	vec3 s = vec3(textureSize(place_glow_tex, 0)), g = vec3((p.xz - reef_light_org.xy) / reef_light_org.z + 0.5 * s.xy, (p.y - reef_light_lay.x) / reef_light_lay.y + 0.5); vec2 e = min(g.xy, s.xy - g.xy);
	vec4 t = textureLod(place_glow_tex, vec3(g.xy, clamp(g.z, 0.5, s.z - 0.5)) / s, 0.0);
	return mix(vec3(1.0), t.rgb / max(t.a, 0.05), smoothstep(1.0, 5.0, min(e.x, e.y)));
}
// The eye opens in the dark: what gets a hundredth of open water's light would be black in a picture. The lift is one number for a spot, so the light keeps its side; the water between opens
// half as far, or it would stand before the walls as a fog.
float place_lift(vec3 share, float k) { return pow(clamp(dot(share, vec3(0.2126, 0.7152, 0.0722)), 1e-4, 1.0), -reef_light_k.w * k); }
const float PLACE_WATER = 0.5;
vec3 place_speck(vec3 p) {      // a speck that drifts at p
	float sc = school_at.w > 0.5 ? school_water(p) : 1.0; if (reef_light_k.w < 0.0) return vec3(sc);
	vec3 s = place_here(p); return s * place_lift(s, PLACE_WATER) * sc;
}
vec3 place_body(vec3 p) {      // a thing that drifts at p and sends back the light that falls on it (froth, a bubble): the eye opens for it as for the walls, or it hangs there as a black speck
	float sc = school_at.w > 0.5 ? school_water(p) : 1.0; if (reef_light_k.w < 0.0) return vec3(sc);
	vec3 s = place_here(p); return s * place_lift(s, 1.0) * sc;
}
// What of the open water's own light is left behind a thing at p, in a place with its own grid: what has to stand there so that with the water before it, which the picture lays over it, the sum is the
// water drawn beside it (place_glow of the whole ray less that of the way to p, over what the way lets through). A creature fades into this (look/creature_light creature_behind). c: what a metre takes of
// green and blue, l: of brightness. Green and blue, for a near fish has no room for more (tests/test_shader_slots.gd); red goes with green. One number for both gave the Canyons' dark blue shade green fish
vec2 place_beyond(vec3 eye, vec3 p, vec2 c, float l) {
	vec3 d = p - eye; vec2 near = vec2(0.0), far = vec2(0.0); float L = clamp(length(d), 1e-3, 40.0), T = exp(-l * L); d = normalize(d); l = max(l, 0.02);
	for (int i = 0; i < 2; i++) near += 0.5 * place_here(eye - d * log(1.0 - (float(i) + 0.5) / 2.0 * (1.0 - T)) / l).gb;
	for (int i = 0; i < 4; i++) far += 0.25 * place_here(p - d * log(1.0 - (float(i) + 0.5) / 4.0) / l).gb;
	vec2 whole = mix(near, far, T), k = exp(-c * L); whole *= place_lift(whole.xxy, PLACE_WATER); near *= place_lift(near.xxy, PLACE_WATER);
	return clamp((whole - (1.0 - k) * near) / k, 0.2 * whole, 3.0 * whole);
}
vec3 place_glow(vec3 eye, vec3 d, float L, float c, float j) {      // the water along L m of a ray; c: what a metre takes, j: 0 to 1, another for each pixel
	float sc = school_haze(eye, d, L, c, j);      // a school of thousands shades the water too
#ifdef PLACE_OPEN
	return vec3(sc);      // (a program for places without a grid of their own: PlaceLight.on, HazeProgram)
#else
	if (reef_light_k.w < 0.0) return vec3(sc);      // no place's grid here
	vec3 sum = vec3(0.0); float T = 1.0 - exp(-c * min(L, 80.0));
	for (int i = 0; i < 8; i++) sum += place_here(eye - d * log(1.0 - (float(i) + j) / 8.0 * T) / c);      // as many looks where the light that arrives comes from
	sum /= 8.0; return sum * place_lift(sum, PLACE_WATER) * sc;
#endif
}
#endif
