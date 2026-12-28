#version 450
// The touched water 0.1.0, step 3: every wave runs on at its own true speed for the time since the last picture, exactly (a turn, so it is steady at any frame rate).
// w2 = (g + s k2) k tanh(k depth), s = skin tension / density. In: the transform of height + i flow. Out: that again, and the slope x + i slope y, ready for the way back.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray work;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray done;
layout(push_constant, std430) uniform Pass { float scale; float none; float dt; float depth; } P;
const float SIZE[3] = float[](5.0, 20.0, 72.0), CUT[4] = float[](0.0, 0.5, 1.9, 1e9);
const int N = 256;
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID); ivec2 n = id.xy - ivec2(greaterThanEqual(id.xy, ivec2(N / 2))) * N; int l = id.z;
	float L = SIZE[l] * P.scale; vec2 kv = 6.2831853 * vec2(n) / L; float k = length(kv);
	if (k < 1e-5) { imageStore(done, id, vec4(0.0)); return; }
	vec2 z = imageLoad(work, id).xy, m = imageLoad(work, ivec3((ivec2(N) - id.xy) & (N - 1), l)).xy;
	vec2 h = 0.5 * vec2(z.x + m.x, z.y - m.y), f = 0.5 * vec2(z.y + m.y, m.x - z.x);
	float th = tanh(min(k * P.depth, 12.0)), w = sqrt((9.81 + 7.3e-5 * k * k) * k * th), c = cos(w * P.dt), s = sin(w * P.dt), a = k * th / w;
	vec2 h1 = h * c + f * (a * s), f1 = f * c - h * (s / a);
	// which square carries it: each what is longer than its own CUT and shorter than the next one's (a clean cut: this runs every step, and a soft one would eat the waves between); the finest a texel can hold fades out
	float lam = 6.2831853 / k, fine = lam * float(N) / L, hold = (lam >= CUT[l] * P.scale && lam < CUT[l + 1] * P.scale) ? pow(clamp((fine - 2.2) / 0.8, 0.0, 1.0), min(P.dt * 60.0, 8.0)) : 0.0;
	// ripples tire (the water's thickness and the skin on it), the shortest first
	hold *= exp(-P.dt * (0.05 + 1.5e-4 * k * k));
	h1 *= hold / float(N * N); f1 *= hold / float(N * N);
	vec2 ih = vec2(-h1.y, h1.x);      // i h: the slope along x is i kx h
	imageStore(done, id, vec4(h1.x - f1.y, h1.y + f1.x, kv.x * ih - kv.y * h1));
}
