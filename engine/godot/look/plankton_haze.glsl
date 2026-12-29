#version 450
// Plankton haze 1.0.0 (29 Dec 2026): the soft light of the stirred water along each view ray, a third of the picture's size each way, after the opaque pass (look/plankton_water.glsl
// makes the water; the sums and their soft ceilings are the Unreal lab's, fluidlab_vortex_v47 VOLUME_HLSL). It walks a coarse map and takes fine steps only where something glows.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(set = 0, binding = 1) uniform sampler3D dye;
layout(set = 0, binding = 2) uniform sampler3D water;
layout(set = 0, binding = 3) uniform sampler3D map;
layout(set = 0, binding = 4) uniform sampler3D noise;
layout(set = 0, binding = 5, rgba16f) uniform writeonly image2D to;
layout(set = 0, binding = 6, std140) uniform See {
	mat4 inv_proj; mat4 inv_view;
	vec4 mid;      // the box's middle, m of a plankton cell
	vec4 size;     // its size, the time
	vec4 full;     // the whole picture's size, how many of its pixels one here is wide, frame
	vec4 sea;      // the still sea's height
	vec4 gain;     // of the flash, of the after-glow, how much of it away from a skin, 1/m the water takes
} S;
#define L S.size.xyz
float wisp(vec3 q) { vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); float a = textureLod(noise, (i + f + 0.5) / 64.0, 0.0).x; q = q * 2.3 + vec3(5.2, 1.3, 2.9); i = floor(q); f = fract(q); f = f * f * (3.0 - 2.0 * f); return (0.6 * a + 0.24 * textureLod(noise, (i + f + 0.5) / 64.0, 0.0).x) / 0.84; }
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(q, imageSize(to)))) return;
	int k = int(S.full.z); ivec2 p = min(q * k + k / 2, ivec2(S.full.xy) - 1);
	vec4 v = S.inv_proj * vec4((vec2(p) + 0.5) / S.full.xy * 2.0 - 1.0, texelFetch(depth_tex, p, 0).r, 1.0); v.xyz /= v.w; float seen = length(v.xyz), far = seen;
	vec3 o = S.inv_view[3].xyz, d = normalize((S.inv_view * vec4(v.xyz, 0.0)).xyz); d = mix(d, vec3(1e-5), lessThan(abs(d), vec3(1e-5)));
	if (o.y > S.sea.x && o.y + d.y * far < S.sea.x + 0.6) far = 1e3;      // from over the sea: what stands in the depth picture is its surface, and the glow lies under it
	vec3 a = (S.mid.xyz - 0.49 * L - o) / d, b = (S.mid.xyz + 0.49 * L - o) / d, lo = min(a, b), hi = max(a, b); float t = max(max(lo.x, max(lo.y, lo.z)), 0.02), end = min(min(hi.x, min(hi.y, hi.z)), far);
	float frs = 0.0, trl = 0.0, j = fract(52.9829189 * fract(dot(vec2(q) + 5.588238 * S.full.w, vec2(0.06711056, 0.00583715)))), M = 4.0 * S.mid.w, ds = 0.8 * S.mid.w; ivec3 n = textureSize(map, 0);
	for (int i = 0; i < 96 && t < end; i++) {      // from one coarse cell to the next
		vec3 x = o + d * (t + 1e-3), c = floor(x / M), out_ = ((c + step(0.0, d)) * M - o) / d; float t1 = min(min(out_.x, min(out_.y, out_.z)), end);
		// a read near a cell's rim blends with its neighbour, so the neighbours count: the map is read smoothly at the middle of the stretch and at the cell itself
		vec3 mid = o + d * 0.5 * (t + t1); float m = max(texelFetch(map, ((ivec3(c) % n) + n) % n, 0).x, textureLod(map, mid / L, 0.0).x);
		if (m > 0.004) {
			int s = max(1, int(ceil((t1 - t) / ds))); float w = (t1 - t) / float(s);
			for (int u = 0; u < s; u++) {
				float tt = t + (float(u) + j) * w; vec3 y = o + d * tt; vec4 g = textureLod(dye, y / L, 0.0); g.g = min(g.g, 2.0);
				if (max(g.r, g.g) < 0.004) continue;
				vec3 vel = textureLod(water, y / L, 0.0).xyz; float nz = 0.0;      // wisps that go with the water: two turns that take over from each other (the flow map way, v201)
				for (int h = 0; h < 2; h++) { float f = fract(S.size.w / 1.2 + 0.5 * float(h)), cyc = floor(S.size.w / 1.2 + 0.5 * float(h)); nz += (1.0 - abs(2.0 * f - 1.0)) * wisp((y - vel * f * 1.2) * 7.0 + vec3(0.37, 0.71, 0.19) * mod(cyc, 64.0) + 7.3 * float(h)); }
				float fil = mix(1.0, pow(clamp(1.9 * nz - 0.45, 0.0, 1.0), 1.6) * 2.4, 0.8), dl = w * exp(-S.gain.w * tt) * smoothstep(0.05, 1.2, tt) * mix(0.12, 1.0, smoothstep(0.1, 0.8, far - tt));      // (what lies right before a body does not veil it: it stays dark against the light behind it. A wild animal's whole wake goes white-blue without a lid on it, and the animal is lost in it: the light at its skin stays over the light of its wake)
				frs += 0.25 * g.g * fil * dl * mix(S.gain.z, 1.0, clamp((g.b - 1.0) * 3.0, 0.0, 1.0)); trl += 0.18 * smoothstep(0.05, 0.8, g.r) * mix(1.0, fil, 0.6) * dl;
			}
		}
		t = max(t1, t + 1e-3);
	}
	imageStore(to, q, vec4(0.57 * S.gain.x * (1.0 - exp(-frs / 0.11)) + S.gain.y * (1.0 - exp(-trl / 0.13)), seen, 0.0, 0.0));
}
