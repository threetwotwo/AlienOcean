#version 450
// God rays at half size 1.0.0: the shafts' three sums along each view ray (look/god_rays.gdshaderinc, whose god_sum is pasted in at the marker), once per 2 x 2 pixels, after
// the opaque pass. Output rgba16f: lit, open, all (m), and the way they were taken over (m).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;      // full internal size (reverse z)
layout(set = 0, binding = 1) uniform sampler2D god_beam_tex;
layout(set = 0, binding = 2) uniform sampler2D god_rock_tex;
layout(set = 0, binding = 3) uniform sampler2D water_shade_tex;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 5, std140) uniform P_ {
	mat4 inv_proj; mat4 inv_view; mat4 god_rock_vp; mat4 water_shade_vp;
	vec4 cam;           // the eye as the underwater view takes it, w = the frame's step of the shade's look-up (0 when nothing averages frames)
	vec4 water;         // x = still level, yzw = water_sun_w
	vec4 misc;          // x = longest way, yz = full internal size, w = the movers' camera's way back
	vec4 god_beam_org; vec4 god_beam_k; vec4 god_loss; vec4 god_rock_o; vec4 god_rock_t; vec4 water_shade_o; vec4 water_shade_t;
} P;
#define water_y (P.water.x)
#define water_sun_w (P.water.yzw)
#define god_beam_org P.god_beam_org
#define god_beam_k P.god_beam_k
#define god_loss P.god_loss
float god_lit_at(vec3 q, int i);
#define GOD_LIT(q, i) god_lit_at(q, i)
//@GOD_SUM_HERE
float god_lit_at(vec3 q, int i) {
	float l = P.god_rock_o.w > 0.5 ? god_rock_cut(god_rock_tex, P.god_rock_vp, P.god_rock_o, P.god_rock_t, q, 0.1, i) : 1.0;
	return l > 0.0 && P.water_shade_o.w > 0.5 ? l * god_cut(water_shade_tex, P.water_shade_vp, P.water_shade_o.xyz, vec4(P.water_shade_t.xyz, P.misc.w), q, 0.05) : l;
}
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(q, imageSize(dst)))) return;
	ivec2 p = min(q * 2 + 1, ivec2(P.misc.yz) - 1);
	vec4 v = P.inv_proj * vec4((vec2(p) + 0.5) / P.misc.yz * 2.0 - 1.0, texelFetch(depth_tex, p, 0).r, 1.0); v.xyz /= v.w;
	float L = min(length(v.xyz), P.misc.x); vec3 d = normalize((P.inv_view * vec4(v.xyz, 0.0)).xyz);
	if (d.y > 1e-3 && P.cam.y < water_y) L = min(L, (water_y - P.cam.y) / d.y);
	// only the shade's edges need it: four looks a quarter step apart in every 2 x 2 texels, which the reader's tent weighs alike wherever it stands
	float j = (float((q.x & 1) * 2 + ((q.x ^ q.y) & 1)) + fract(0.5 + P.cam.w)) * 0.25;
	imageStore(dst, q, vec4(god_sum(P.cam.xyz, d, L, j), L));
}
