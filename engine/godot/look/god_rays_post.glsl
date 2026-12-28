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
	vec4 god_beam_org; vec4 god_beam_k; vec4 god_loss; vec4 god_rock_o; vec4 god_rock_t; vec4 water_shade_o; vec4 water_shade_t; vec4 god_soft; vec4 god_spread;
} P;
#define water_y (P.water.x)
#define water_sun_w (P.water.yzw)
#define god_beam_org P.god_beam_org
#define god_beam_k P.god_beam_k
#define god_loss P.god_loss
#define god_soft P.god_soft
#define god_spread P.god_spread.x
float god_lit_at(vec3 q, int i, vec4 soft, float most);
#define GOD_LIT(q, i, soft, most) god_lit_at(q, i, soft, most)
//@GOD_SUM_HERE
layout(set = 0, binding = 6) uniform sampler2D rock_cells;       // look/god_shade_cells.glsl
layout(set = 0, binding = 7) uniform sampler2D mover_cells;
// 1 = lit for certain, 0 = dark, -1 = near an edge: ask the picture
float god_sure(sampler2D cells, mat4 vp, vec4 o, vec4 t, vec3 q, float slack) {
	vec4 c = vp * vec4(q, 1.0); vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv); float in_ = min(r.x, r.y);
	if (in_ <= 0.0) return 1.0;
	vec2 s = textureLod(cells, uv, 0.0).rg; float way = dot(q - o.xyz, t.xyz) - t.w - slack;
	return way < s.x - 0.1 ? 1.0 : in_ > 0.04 && way > s.y + 0.3 ? 0.0 : -1.0;      // (a tenth more than half floats round off)
}
float god_lit_at(vec3 q, int i, vec4 soft, float most) {
	float l = P.god_rock_o.w > 0.5 ? god_sure(rock_cells, P.god_rock_vp, P.god_rock_o, P.god_rock_t, q, 0.1) : 1.0;
	if (l < 0.0) l = god_rock_cut(god_rock_tex, P.god_rock_vp, P.god_rock_o, P.god_rock_t, soft, most, q, 0.1, i);
	if (l <= 0.0 || P.water_shade_o.w < 0.5) return l;
	vec4 t = vec4(P.water_shade_t.xyz, P.misc.w); float m = god_sure(mover_cells, P.water_shade_vp, P.water_shade_o, t, q, 0.05);
	return l * (m < 0.0 ? god_rock_cut(water_shade_tex, P.water_shade_vp, P.water_shade_o, t, soft, most, q, 0.05, i) : m);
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
