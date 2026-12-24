#version 450
// The light at the surface round the eye 1.0.0, one picture a frame for the shafts (look/god_rays.gdshaderinc god_beam_tex): r g = the sand's light net 0.8 and 2 m down, x its
// mean, b = where a level says its sun lands (SunMap), x its base, a = what the sea's waves over 0.7 m gather at the floor under the eye, x plain sun:
// light on a small patch goes as exp(-s c), c = the surface's curvature over its own root mean square, s = depth x bend x that; past the first focus the beams cross and no
// longer gain (s saturates under 1). The half square keeps the mean at 1.
// Steps (PC.mode): 0 the net's tile, 512 px, to 64; 1 a mip of either; 2 the picture. adapters/godot/god_rays_effect.gd
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;            // 0: the net (CausticsMap); 1: the mip before; 2: the small net with its mips (repeat)
layout(set = 0, binding = 1) uniform sampler2DArray sea;       // the sea's slopes (FftSea), rg; layer 1 = waves 0.7 to 7.8 m
layout(set = 0, binding = 2) uniform sampler2D sun_map;        // SunMap
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform PC_ {
	vec4 org;      // centre x, z, size m, mode
	vec4 sun;      // SunMap.org: centre x, z, size m, base (0 = none)
	vec4 wave;     // x = the patch of layer 1, m, y = how far apart the slopes are read, m, z = that curvature's root mean square (SeaSpectrum.curve_rms, 0 = no sea), w = 1: there is a net
	vec4 far;      // x = s
} C;
const float TILE = 2.56, CELL = 7.0;      // look/caustic_waves CAUS_TILE, look/caustics CAUS_TB_CELL
float patch_w(vec2 x, float v) {          // caus_tb_w: the three turned copies of the tile, laid over each other in patches of 7 m
	vec2 q = x / CELL + vec2(13.7, 7.9) * v, i = floor(q), f = q - i; f = f * f * (3.0 - 2.0 * f); vec2 a = vec2(127.1, 311.7);
	vec4 h = fract(sin(vec4(dot(i, a), dot(i + vec2(1.0, 0.0), a), dot(i + vec2(0.0, 1.0), a), dot(i + vec2(1.0, 1.0), a))) * 43758.5453);
	return smoothstep(0.25, 0.75, mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y)) + 0.05;
}
float curve(vec2 X) {
	float e = C.wave.y, m = log2(max(e * 256.0 / C.wave.x, 1.0)); vec2 u = X / C.wave.x, o = vec2(e / C.wave.x, 0.0);
	return (textureLod(sea, vec3(u + o, 1.0), m).r - textureLod(sea, vec3(u - o, 1.0), m).r + textureLod(sea, vec3(u + o.yx, 1.0), m).g - textureLod(sea, vec3(u - o.yx, 1.0), m).g) / (2.0 * e);
}
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(dst); int mode = int(C.org.w);
	if (any(greaterThanEqual(q, sz))) return;
	vec2 uv = (vec2(q) + 0.5) / vec2(sz); vec4 c = vec4(0.0);
	if (mode == 0) {
		for (int k = 0; k < 16; k++) c += textureLod(src, uv + (vec2(k & 3, k >> 2) - 1.5) / 256.0, 0.0) / 16.0;      // 8 x 8 of its texels
	} else if (mode == 1) c = textureLod(src, uv, 0.0);
	else {
		vec2 e = C.org.xy + (uv - 0.5) * C.org.z, X = vec2(e.x, -e.y); c = vec4(1.0);
		if (C.wave.w > 0.5) {
			vec3 w = vec3(patch_w(X, 0.0), patch_w(X, 1.0), patch_w(X, 2.0)); w *= inversesqrt(dot(w, w));
			vec3 mean = max(textureLod(src, vec2(0.5), 9.0).rgb, vec3(0.1));
			c.rgb += w.x * (textureLod(src, X / TILE, 0.0).rgb / mean - 1.0)
				+ w.y * (textureLod(src, vec2(0.8 * X.x - 0.6 * X.y + 37.31, 0.6 * X.x + 0.8 * X.y + 11.87) / TILE, 0.0).rgb / mean - 1.0)
				+ w.z * (textureLod(src, vec2(0.28 * X.x - 0.96 * X.y + 5.17, 0.96 * X.x + 0.28 * X.y + 23.93) / TILE, 0.0).rgb / mean - 1.0);
			c.rgb = max(c.rgb, vec3(0.0));
		}
		c.b = 1.0;
		if (C.sun.w > 0.0) {
			vec2 s = (e - C.sun.xy) / C.sun.z + 0.5, r = min(s, 1.0 - s);
			c.b = mix(1.0, textureLod(sun_map, s, 0.0).r / C.sun.w, smoothstep(0.0, 0.1, min(r.x, r.y)));
		}
		if (C.wave.z > 0.0) { float s = C.far.x; c.a = min(exp(-s * clamp(curve(X) / C.wave.z, -4.0, 4.0) - 0.5 * s * s), 6.0); }
	}
	imageStore(dst, q, c);
}
