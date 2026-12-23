#version 450
// God rays at half size 0.1.0 (perf thread, 28 Nov 2026; Gary: 60 fps without cutting the look). The light shafts' sum along
// each view ray (look/god_rays.gdshaderinc god_acc, the lagoonwater v98 port) was worked out for every drawn pixel inside
// look/underwater_view's full-screen pass: 20 caustic-map reads per pixel. Shafts are soft and smooth across the screen, so
// here the same function runs once per 2 x 2 pixels, after the opaque pass (adapters/godot/god_rays_effect.gd), and the
// underwater view reads the result back per pixel with a depth-aware pick (god_rays_half() in look/god_rays.gdshaderinc).
// The maths is not copied: god_rays_effect.gd pastes god_acc and the constants it needs from the .gdshaderinc files in place
// of the GOD_ACC marker below, so there is one copy of the shafts.
// Output (rg16f): r = the sum (metres, as god_acc returns), g = the path length it was taken over (m, to the scene or max_path).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;        // the scene's depth, full internal size (reverse z)
layout(set = 0, binding = 1) uniform sampler2D water_caus_map;   // CausticsMap's light net (repeat, linear)
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 3, std140) uniform P_ {
	mat4 inv_proj;     // view from clip
	mat4 inv_view;     // world from view (the camera's transform)
	vec4 cam;          // xyz = the eye as the underwater view takes it (over the wave below it, clamped under the surface), w = frame mod 8
	vec4 water;        // x = still level, yzw = water_sun_w
	vec4 misc;         // x = max_path, yz = full internal size, w = 1 when the light net map is on
	vec4 extra;        // x = the haze visibility that weights the sum, m (GodRaysEffect.vis_m), y = god_wide, z = 1: rock shades the water, w = 1: movers shade it too
	vec4 floor_org;    // the floor map: centre x, z, size m, 1 = valid
	vec4 sun_org;      // the sun map (adapters/godot/sun_map.gd): centre x, z, size m, the share away from its places (0 = none)
	mat4 shade_vp;     // the movers' shade map (adapters/godot/mover_shade.gd): clip from world,
	vec4 shade_o;      // its camera,
	vec4 shade_t;      // and the beam's direction of travel; w = how far the camera sits back, m
	vec4 more;         // x = god_haze
} P;
layout(set = 0, binding = 4) uniform sampler2D floor_top_tex;    // SeaFloorMap's heights: y = r / g, a 0 = nothing
layout(set = 0, binding = 5) uniform sampler2D sun_tex;          // SunMap's picture
layout(set = 0, binding = 6) uniform sampler2D shade_tex;        // MoverShade's: r = the caster's depth along the beam, g = cover
#define god_wide (P.extra.y)
#define god_haze (P.more.x)
#define PI 3.14159265
#define water_y (P.water.x)
#define water_sun_w (P.water.yzw)
float god_vis_m() { return P.extra.x; }

// 1 = the sun reaches the water at q: as w_sun_at in look/water_shade.gdshaderinc
float god_lit(vec3 q) {
	if (P.extra.z < 0.5 || P.floor_org.w < 0.5) return 1.0;
	vec3 s = water_sun_w / max(water_sun_w.y, 0.25);
	float up = max(water_y - q.y, 0.0), lit = 1.0;
	for (int k = 0; k < 3; k++) {
		vec3 p = q + s * up * (float(k) * 0.4 + 0.06);
		vec2 uv = (p.xz - P.floor_org.xy) / P.floor_org.z + 0.5;
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) continue;
		vec4 h = textureLod(floor_top_tex, uv, 0.0);
		if (h.a > 0.5) lit = min(lit, 1.0 - smoothstep(0.0, 0.25, h.r / max(h.g, 1e-4) - p.y));
	}
	return lit;
}
// what moves over the water cuts the shafts as it cuts the light on the sand (the same map as look/mover_shade.gdshaderinc, one look: twenty
// steps a ray, each at its own spot, soften it)
float god_mover(vec3 q) {
	if (P.extra.w < 0.5) return 1.0;
	vec4 c = P.shade_vp * vec4(q, 1.0);
	vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.08, min(r.x, r.y));
	if (k <= 0.0) return 1.0;
	vec2 h = textureLod(shade_tex, uv, 0.0).rg;
	return h.g > 0.5 && dot(q - P.shade_o.xyz, P.shade_t.xyz) - P.shade_t.w - h.r > 0.05 ? 1.0 - k : 1.0;
}
#define GOD_LIT(q) (god_lit(q) * god_mover(q))
// as sun_places in look/caustics.gdshaderinc, against the share away from the places
float god_sun(vec2 e) {
	if (P.sun_org.w <= 0.0) return 1.0;
	vec2 uv = (e - P.sun_org.xy) / P.sun_org.z + 0.5, r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.1, min(r.x, r.y));
	return k > 0.0 ? mix(1.0, textureLod(sun_tex, uv, 0.0).r / P.sun_org.w, k) : 1.0;
}
#define GOD_SUN(e) god_sun(e)

//@GOD_ACC

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = imageSize(dst);
	if (any(greaterThanEqual(q, hs))) return;
	vec2 full = P.misc.yz;
	// the full-size pixel this half-size texel stands for: the bottom-right of its 2 x 2 (as CORTAO's half size), clamped
	ivec2 p = min(q * 2 + 1, ivec2(full) - 1);
	vec2 uv = (vec2(p) + 0.5) / full;
	float depth = texelFetch(depth_tex, p, 0).r;
	vec4 vp = P.inv_proj * vec4(uv * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	float L = min(length(vp.xyz), P.misc.x);
	vec3 d = normalize((P.inv_view * vec4(vp.xyz, 0.0)).xyz);
	if (d.y > 1e-3 && P.cam.y < water_y) L = min(L, (water_y - P.cam.y) / d.y);   // a ray up ends at the surface, so all its steps lie in the water (look/sea_under reads them too)
	float acc = P.misc.w > 0.5 ? god_acc(P.cam.xyz, d, L, god_jitter4(q, P.cam.w)) : 0.0;
	imageStore(dst, q, vec4(acc, L, 0.0, 0.0));
}
