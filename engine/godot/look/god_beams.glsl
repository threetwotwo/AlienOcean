#version 450
// The light at the surface round the eye 1.2.0, one picture a frame for the shafts (look/god_rays.gdshaderinc god_beam_tex): r g = the sand's light net 0.8 and 2 m down, x its
// mean, b = where a level says its sun lands (SunMap), x its base, a = the sun traced through the sea's own waves to the floor under the eye, x plain sun:
// one ray a texel goes in, is bent by the slope of the wave it meets (all waves over 0.7 m, and in deep water those down to a hand's width) and leaves its light in the four texels where
// it lands. So beams close, cross and fray where the drawn waves make them, and no light is made or lost. (1.0.0 estimated it from the surface's curvature, which cannot
// cross: beams 9 m down in the gardens held half the contrast of traced sunlight.)
// Steps (PC.mode): 0 the net's tile, 512 px, to 64; 1 a mip of either; 2 the picture; 3 the rays, before 2; 4 the patches' shares, only when the eye has gone 32 texels. adapters/godot/god_rays_effect.gd
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;            // 0: the net (CausticsMap); 1: the mip before; 2: the small net with its mips (repeat)
layout(set = 0, binding = 1) uniform sampler2DArray sea;       // the sea's slopes (FftSea), rg; layer 1 = waves 0.7 to 7.8 m, 2 = 0.08 to 0.7 m
layout(set = 0, binding = 2) uniform sampler2D sun_map;        // SunMap
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 4, std430) restrict buffer Lit { uint lit[]; };       // what the rays left: a word holds the light of a texel (low half) and of its right neighbour (high half), so a ray takes two adds, not four; emptied before each frame
layout(set = 0, binding = 5) uniform sampler2D patches;        // 2: the shares of the net's three turned copies (4)
layout(push_constant, std430) uniform PC_ {
	vec4 org;      // centre x, z, size m, mode
	vec4 sun;      // SunMap.org: centre x, z, size m, base (0 = none)
	vec4 wave;     // xy = the patches of layers 1 and 2, m, z = 1: there is a sea, w = 1: there is a net
	vec4 far;      // x = 2: over how many metres the sun map is spread for the beams (a level's "beam_soft", 0 = not); 3: how far a ray moves for a slope of 1 on its way to the floor, m, y = the share of the small waves (the net holds them in shallow water), zw = 2: where the picture's first texel lies in `patches`
} C;
const float TILE = 2.56, CELL = 7.0;      // look/caustic_waves CAUS_TILE, look/caustics CAUS_TB_CELL
float patch_w(vec2 x, float v) {          // caus_tb_w: the three turned copies of the tile, laid over each other in patches of 7 m
	vec2 q = x / CELL + vec2(13.7, 7.9) * v, i = floor(q), f = q - i; f = f * f * (3.0 - 2.0 * f); vec2 a = vec2(127.1, 311.7);
	vec4 h = fract(sin(vec4(dot(i, a), dot(i + vec2(1.0, 0.0), a), dot(i + vec2(0.0, 1.0), a), dot(i + vec2(1.0, 1.0), a))) * 43758.5453);
	return smoothstep(0.25, 0.75, mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y)) + 0.05;
}
const float ONE = 512.0;                  // plain sun in the buffer's whole numbers; half a word holds 127 x
void land(ivec2 p, vec2 w, int n) { if (all(greaterThanEqual(p, ivec2(0))) && all(lessThan(p, ivec2(n)))) { uvec2 u = uvec2(w * ONE + 0.5); atomicAdd(lit[p.y * n + p.x], u.x | (u.y << 16)); } }
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(dst); int mode = int(C.org.w);
	if (any(greaterThanEqual(q, sz))) return;
	vec2 uv = (vec2(q) + 0.5) / vec2(sz); vec4 c = vec4(0.0);
	if (mode == 0) {
		for (int k = 0; k < 16; k++) c += textureLod(src, uv + (vec2(k & 3, k >> 2) - 1.5) / 256.0, 0.0) / 16.0;      // 8 x 8 of its texels
	} else if (mode == 1) c = textureLod(src, uv, 0.0);
	else if (mode == 3) {
		float tx = C.org.z / float(sz.x); vec2 e = C.org.xy + (uv - 0.5) * C.org.z, X = vec2(e.x, -e.y);
		vec2 g = textureLod(sea, vec3(X / C.wave.x, 1.0), max(log2(tx * 256.0 / C.wave.x), 0.0)).rg;
		if (C.far.y > 0.0) g += C.far.y * textureLod(sea, vec3(X / C.wave.y, 2.0), max(log2(tx * 256.0 / C.wave.y) - 1.5, 0.0)).rg;      // (finer than a texel: ripples a hand wide fray the beams)
		vec2 at = vec2(q) + vec2(g.x, -g.y) * C.far.x / tx, i = floor(at), f = at - i; ivec2 p = ivec2(i);      // down a wave's front the ray leans in under its crest
		vec2 w = vec2(1.0 - f.x, f.x); land(p, w * (1.0 - f.y), sz.x); land(p + ivec2(0, 1), w * f.y, sz.x);
		return;
	}
	else if (mode == 4) {
		vec2 e = C.org.xy + (uv - 0.5) * C.org.z, X = vec2(e.x, -e.y); vec3 w = vec3(patch_w(X, 0.0), patch_w(X, 1.0), patch_w(X, 2.0)); c.rgb = w * inversesqrt(dot(w, w));
	} else {
		vec2 e = C.org.xy + (uv - 0.5) * C.org.z, X = vec2(e.x, -e.y); c = vec4(1.0);
		if (C.wave.w > 0.5) {
			vec3 w = texelFetch(patches, q + ivec2(C.far.zw), 0).rgb;
			vec3 mean = max(textureLod(src, vec2(0.5), 9.0).rgb, vec3(0.1));
			c.rgb += w.x * (textureLod(src, X / TILE, 0.0).rgb / mean - 1.0)
				+ w.y * (textureLod(src, vec2(0.8 * X.x - 0.6 * X.y + 37.31, 0.6 * X.x + 0.8 * X.y + 11.87) / TILE, 0.0).rgb / mean - 1.0)
				+ w.z * (textureLod(src, vec2(0.28 * X.x - 0.96 * X.y + 5.17, 0.96 * X.x + 0.28 * X.y + 23.93) / TILE, 0.0).rgb / mean - 1.0);
			c.rgb = max(c.rgb, vec3(0.0));
		}
		c.b = 1.0;
		if (C.sun.w > 0.0) {
			vec2 s = (e - C.sun.xy) / C.sun.z + 0.5, r = min(s, 1.0 - s);
			float lit_here = textureLod(sun_map, s, 0.0).r;
			// "beam_soft": water scatters a beam on by a few degrees, so a wide one seen along its side has no wall. Two rings of four round the middle: a bell C.far.x m wide
			if (C.far.x > 0.0) {
				vec2 a = vec2(C.far.x / C.sun.z, 0.0), d = 0.38 * a.xx;
				lit_here = 0.2 * lit_here + 0.13 * (textureLod(sun_map, s + d, 0.0).r + textureLod(sun_map, s - d, 0.0).r + textureLod(sun_map, s + vec2(d.x, -d.y), 0.0).r + textureLod(sun_map, s + vec2(-d.x, d.y), 0.0).r)
					+ 0.07 * (textureLod(sun_map, s + a.xy, 0.0).r + textureLod(sun_map, s - a.xy, 0.0).r + textureLod(sun_map, s + a.yx, 0.0).r + textureLod(sun_map, s - a.yx, 0.0).r);
			}
			c.b = mix(1.0, lit_here / C.sun.w, smoothstep(0.0, 0.1, min(r.x, r.y)));
		}
		if (C.wave.z > 0.0) { int n = q.y * sz.x + q.x; c.a = float((lit[n] & 0xffffu) + (q.x > 0 ? lit[n - 1] >> 16 : 0u)) / ONE; }
	}
	imageStore(dst, q, c);
}
