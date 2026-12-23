#version 450
// Sea mirror picture 0.1.0 (adapters/godot/sea_mirror_effect.gd): the mirror camera's own picture with, in alpha, the water path from the
// level to what it sees: 0 = nothing of the water world there, else .1 + .9 exp(-path / 8 m). One capture instead of the two of 14 Dec.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(set = 0, binding = 1) uniform sampler2D colour_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D out_img;
layout(set = 0, binding = 3, std140) uniform P { mat4 inv_proj; mat4 inv_view; vec4 k; } p;   // k.x = the still level, k.yz = size
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy); if (i.x >= int(p.k.y) || i.y >= int(p.k.z)) return;
	float depth = texelFetch(depth_tex, i, 0).r;
	vec4 v = p.inv_proj * vec4((vec2(i) + 0.5) / p.k.yz * 2.0 - 1.0, depth, 1.0);
	vec3 w = (p.inv_view * vec4(v.xyz / v.w, 1.0)).xyz, c = p.inv_view[3].xyz, d = w - c;
	float t = abs(d.y) > 1e-5 ? clamp((p.k.x - c.y) / d.y, 0.0, 1.0) : 0.0;
	bool ok = depth > 1e-6 && w.y < p.k.x + 0.02;
	imageStore(out_img, i, vec4(ok ? min(texelFetch(colour_tex, i, 0).rgb, vec3(6e4)) : vec3(0.0), ok ? 0.1 + 0.9 * exp(-length(d) * (1.0 - t) / 8.0) : 0.0));
}
