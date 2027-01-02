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
layout(set = 0, binding = 7) uniform highp sampler2DArray kept_tex;      // KeptShade's rings (repeat, nearest)
layout(r8, set = 0, binding = 9) uniform restrict writeonly image2D dst_kept;
layout(set = 0, binding = 5, std140) uniform P_ {
	mat4 inv_proj;     // view from clip
	mat4 inv_view;     // world from view
	mat4 shade_vp;
	vec4 water;        // x = still level, yzw = water_sun_w
	vec4 scatter;      // xyz = water_b, w = water_neutral_z
	vec4 caus_k;       // water_caus_k
	vec4 sun_org;      // water_sun_org
	vec4 shade_o; vec4 shade_t; vec4 shade_a;
	vec4 net;          // x = water_net_hue: how far red and blue part (1 = as water bends them), y = the frame the noise steps with (WorldRoot.noise_frame)
	vec4 misc;         // x = time, s (only the random turn of mover_shade's search goes by it: the net lies ready in its map), y = water_style, z = metres a pixel covers 1 m away, w = sea_view
	vec4 kept_u; vec4 kept_v; vec4 kept_t; vec4 kept_a; vec4 kept_b; vec4 kept_c; vec4 kept_d; vec4 kept_s; vec4 here; vec4 tilt;      // look/kept_shade.gdshaderinc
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
#define sea_here (P.here)
#define sea_here_tilt (P.tilt)
#define TIME (P.misc.x)
#define kept_u (P.kept_u)
#define kept_v (P.kept_v)
#define kept_t (P.kept_t)
#define kept_a (P.kept_a)
#define kept_b (P.kept_b)
#define kept_c (P.kept_c)
#define kept_d (P.kept_d)
#define kept_s (P.kept_s)
#define KEPT_PASS
#define CAUS_DEEP
#define water_net_knots 0.0
#define water_net_dark 1.0
//@SUN

// the net where red light lands and where blue does: water bends blue more (n 1.331 at 650 nm, 1.341 at 450 nm), so under a slanting sun each line's red lies further out than its blue. Half the way between them, m
const float PART = 0.5 * 0.010 / 1.336;      // x tan (1 + tan^2) of the sun's slant under water x depth
float net_hue(vec3 wpos, float depth, float pixel_m) {
	float tile = water_caus_k.x;
	float tx = tile / float(textureSize(water_caus_deep, 0).x), near = 1.0 - smoothstep(2.0 * tx, 6.0 * tx, pixel_m);      // (far off an edge is finer than a pixel)
	if (tile <= 1.5 || depth < CAUS_DEEP_FROM.x || near <= 0.0) return 0.0;
	vec2 t = water_sun_w.xz / max(water_sun_w.y, 0.2), d = t * (1.0 + dot(t, t)) * PART * P.net.x * depth;
	vec2 e = wpos.xz + t * depth, X = vec2(e.x, -e.y); d.y = -d.y;
	float r = caus_deep_net(X + d, depth, 0.0), b = caus_deep_net(X - d, depth, 0.0);
	return near * smoothstep(CAUS_DEEP_FROM.x, CAUS_DEEP_FROM.y, depth) * (r - b) / max(r + b, 0.05);
}
// how the thing at this pixel lies, from how far its neighbours are: of the two on each side the one that lies nearer in depth (the other may be another thing). Godot's own normals would have to be drawn for every thing first
vec3 seen_at(ivec2 q, ivec2 sz) { vec4 v = P.inv_proj * vec4((vec2(q) + 0.5) / vec2(sz) * 2.0 - 1.0, texelFetch(depth_tex, clamp(q, ivec2(0), sz - 1), 0).r, 1.0); return v.xyz / v.w; }
vec3 facing(ivec2 q, ivec2 sz, vec3 v) {
	vec3 a = seen_at(q + ivec2(1, 0), sz) - v, b = v - seen_at(q - ivec2(1, 0), sz), c = seen_at(q + ivec2(0, 1), sz) - v, d = v - seen_at(q - ivec2(0, 1), sz);
	vec3 n = cross(abs(a.z) < abs(b.z) ? a : b, abs(c.z) < abs(d.z) ? c : d); return dot(n, v) > 0.0 ? -n : n;
}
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
	float shade = mover_shade(wpos, TIME);
	if (P.net.x > 0.0) {      // (look/sun_screen.gdshaderinc sun_seen_shade, sun_seen_hue)
		float h = net_hue(wpos, depth, dist * P.misc.z);
		shade = (1.005 + 0.99 * clamp(shade, 0.0, 1.0)) * exp2(min(floor(abs(h) * 40.0 + 0.5), 28.0) - 14.0) * (h < 0.0 ? -1.0 : 1.0);
	}
	imageStore(dst, q, vec4(net, places, shade, dist));
	if (kept_v.w > 0.5) {
		vec3 n = normalize(mat3(P.inv_view) * facing(q, sz, v.xyz));
		float rnd = fract(52.9829189 * fract(dot(vec2(q), vec2(0.06711056, 0.00583715))) + P.net.y * 0.618034);
		imageStore(dst_kept, q, vec4(kept_shade(wpos, n, rnd, 10, 14)));
	}
}
