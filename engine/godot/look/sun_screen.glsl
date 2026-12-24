#version 450
// The sun under water once a pixel 0.2.0 (60 fps thread, 24 Dec 2026): see look/sun_screen.gdshaderinc. The maths is not copied: adapters/godot/
// sun_screen_effect.gd pastes look/caustic_waves, look/caustics, look/mover_shade and the open sea's part of look/port_view (.gdshaderinc) in place of the marker below.
// 0.2.0: from the air, a thing under the sea is drawn where the bent light shows it (port_view sea_seen), so its depth holds that place: sea_true finds the thing's own again.
// 0.1 lit the sand with the net and the shade of the place it seemed to lie at: other ribbons, and blue patches where that place was in shade.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;          // the scene's depth, full internal size (reverse z)
layout(set = 0, binding = 1) uniform sampler2D water_caus_map;     // CausticsMap's light net (repeat, linear)
layout(set = 0, binding = 2) uniform sampler2D water_sun_map;      // SunMap's picture (linear)
layout(set = 0, binding = 3) uniform sampler2D water_shade_tex;    // MoverShade's: r = the caster's depth along the beam, g = cover (nearest)
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 6) uniform sampler2D water_caus_deep;    // the deep light net (repeat, linear)
layout(set = 0, binding = 5, std140) uniform P_ {
	mat4 inv_proj;     // view from clip
	mat4 inv_view;     // world from view
	mat4 shade_vp;
	vec4 water;        // x = still level, yzw = water_sun_w
	vec4 scatter;      // xyz = water_b, w = water_neutral_z
	vec4 caus_k;       // water_caus_k
	vec4 sun_org;      // water_sun_org
	vec4 shade_o; vec4 shade_t; vec4 shade_a;
	vec4 misc;         // x = time, s (only the random turn of mover_shade's search goes by it: the net lies ready in its map), y = water_style, z = metres a pixel covers 1 m away, w = sea_view
} P;
#define PI 3.14159265
#define water_y (P.water.x)
#define water_sun_w (P.water.yzw)
#define water_b (P.scatter.xyz)
#define water_neutral_z (P.scatter.w)
#define water_caus_k (P.caus_k)
#define water_sun_org (P.sun_org)
#define water_shade_vp (P.shade_vp)
#define water_shade_o (P.shade_o)
#define water_shade_t (P.shade_t)
#define water_shade_a (P.shade_a)
#define water_style (P.misc.y)
#define sea_view (P.misc.w)
#define TIME (P.misc.x)
#define CAUS_DEEP
//@SUN

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy), sz = textureSize(depth_tex, 0);      // (the mirror's picture fills only a corner of dst)
	if (any(greaterThanEqual(q, sz))) return;
	float d = texelFetch(depth_tex, q, 0).r;
	if (d <= 0.0) { imageStore(dst, q, vec4(1.0, 1.0, 1.0, 0.0)); return; }   // nothing there
	vec4 v = P.inv_proj * vec4((vec2(q) + 0.5) / vec2(sz) * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	vec3 wpos = sea_true((P.inv_view * vec4(v.xyz, 1.0)).xyz, P.inv_view[3].xyz);
	float dist = length(wpos - P.inv_view[3].xyz), depth = water_y - wpos.y;
	float net = caustic_net(wpos, depth, water_sun_w, dist * P.misc.z, TIME);
	float places = sun_places(wpos.xz + water_sun_w.xz * (max(depth, 0.0) / max(water_sun_w.y, 0.2)));
	imageStore(dst, q, vec4(net, places, mover_shade(wpos, TIME), dist));
}
