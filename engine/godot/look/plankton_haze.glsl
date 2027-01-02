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
layout(set = 0, binding = 7) uniform sampler3D flow;
#define L S.size.xyz
float wisp(vec3 q) { vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); float a = textureLod(noise, (i + f + 0.5) / 64.0, 0.0).x; q = q * 2.3 + vec3(5.2, 1.3, 2.9); i = floor(q); f = fract(q); f = f * f * (3.0 - 2.0 * f); return (0.6 * a + 0.24 * textureLod(noise, (i + f + 0.5) / 64.0, 0.0).x) / 0.84; }
// Where the water here came from, read round and smooth (a cubic of eight reads): read straight from cell to cell every wisp had a kink at each cell's rim
vec4 from(vec3 y) {
	vec3 n = vec3(textureSize(flow, 0)), q = y / L * n - 0.5, i = floor(q), f = q - i, f2 = f * f, f3 = f2 * f, w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, g1 = 1.0 - w0 - w1, g0 = w0 + w1, a = (i - 0.5 + w1 / g0) / n, b = (i + 1.5 + w3 / g1) / n;
	vec4 s = vec4(0.0); for (int k = 0; k < 8; k++) { bvec3 c = bvec3((k & 1) != 0, (k & 2) != 0, (k & 4) != 0); vec3 w = mix(g0, g1, c); s += w.x * w.y * w.z * textureLod(flow, mix(a, b, c), 0.0); }
	return s;
}
float one(vec3 q) { vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return textureLod(noise, (i + f + 0.5) / 64.0, 0.0).x; }
// two of them, the second turned out of the first one's rows: alone its folds ran along the rows, and faint wisps looked like square scribbles
const mat3 TURN = mat3(0.36, 0.48, -0.80, -0.80, 0.60, 0.00, 0.48, 0.64, 0.60);
float soft(vec3 q) { return clamp(0.5 + 0.78 * (one(q) + one(TURN * q * 1.13 + vec3(3.1, 7.7, 1.9)) - 1.0), 0.0, 1.0); }
// wisps: soft folds in three sizes, the finer the fainter; what the picture cannot hold any more goes over into its mean
float wisps(vec3 q, float px) {
	float a = 1.0 - abs(2.0 * soft(q) - 1.0), b = 1.0 - abs(2.0 * soft(q.yzx * 2.17 + vec3(5.2, 1.3, 2.9)) - 1.0), c = 1.0 - abs(2.0 * soft(q.zxy * 4.9 + vec3(1.7, 9.2, 4.1)) - 1.0);
	a = mix(a, 0.6, smoothstep(0.4, 0.9, px)); b = mix(b, 0.6, smoothstep(0.35, 0.8, px * 2.17)); c = mix(c, 0.6, smoothstep(0.35, 0.8, px * 4.9)); return 0.48 * a * a + 0.32 * b * b + 0.20 * c * c;
}
// PLANKTON LIVES IN CLOUDS (2 Jan 2027, after Gary's pictures of a glowing bay, "These look prettty good"): the water holds much of it here and little there, so a wake is ragged patches with dark water between them and
// not one smooth smoke. Two sizes, a forearm and a hand wide, carried and drawn out with the water (0 .. about 2, mean about 1)
float clouds(vec3 q, float px) { float a = soft(q * 2.6 + 3.7), b = mix(soft(q.zxy * 7.1 + 1.3), 0.5, smoothstep(0.3, 0.8, px * 7.1)); return 0.16 + 2.3 * smoothstep(0.34, 0.74, 0.62 * a + 0.38 * b); }
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(q, imageSize(to)))) return;
	int k = int(S.full.z); ivec2 p = min(q * k + k / 2, ivec2(S.full.xy) - 1);
	vec4 v = S.inv_proj * vec4((vec2(p) + 0.5) / S.full.xy * 2.0 - 1.0, texelFetch(depth_tex, p, 0).r, 1.0); v.xyz /= v.w; float seen = length(v.xyz), far = seen;
	vec3 o = S.inv_view[3].xyz, d = normalize((S.inv_view * vec4(v.xyz, 0.0)).xyz); d = mix(d, vec3(1e-5), lessThan(abs(d), vec3(1e-5)));
	if (o.y > S.sea.x && o.y + d.y * far < S.sea.x + 0.6) far = 1e3;      // from over the sea: what stands in the depth picture is its surface, and the glow lies under it
	bool above = o.y > S.sea.x;
	if (o.y > S.sea.x && d.y < -0.02) {      // from over the sea each ripple bends the look another way: the glow lies broken into flakes that swim about
		vec3 h = o + d * ((S.sea.x - o.y) / d.y); vec2 g = vec2(0.0); float tt = S.size.w, px = length(h - o) * S.inv_proj[1][1] * 2.0 / S.full.y * S.full.z / sqrt(-d.y);
		for (int i = 0; i < 2; i++) { float f = i == 0 ? 3.1 : 7.9, w = (i == 0 ? 0.16 : 0.13) * (1.0 - smoothstep(0.3, 1.1, px * f)); vec3 u = vec3(h.x * f + tt * 0.35, tt * (i == 0 ? 0.9 : 1.5), h.z * f * 1.6); g += w * (vec2(one(u), one(u + vec3(17.3, 5.1, 9.7))) * 2.0 - 1.0); }
		vec3 n = normalize(vec3(g.x, 1.0, g.y)), r = refract(d, n, 0.75); if (dot(r, r) > 0.5) { o = h - r * length(h - o); d = mix(r, vec3(1e-5), lessThan(abs(r), vec3(1e-5))); }
	}
	vec3 a = (S.mid.xyz - 0.49 * L - o) / d, b = (S.mid.xyz + 0.49 * L - o) / d, lo = min(a, b), hi = max(a, b); float t = max(max(lo.x, max(lo.y, lo.z)), 0.02), end = min(min(hi.x, min(hi.y, hi.z)), far);
	vec3 ex = normalize(cross(d, abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))) * S.mid.w, ey = cross(d, ex);
	float pat = 0.0, sum = 1e-6, hug = 0.0, deep = 0.0;
	float frs = 0.0, trl = 0.0, j = (float((q.x & 1) * 2 ^ (q.y & 1) * 3) + fract(52.9829189 * fract(dot(vec2(q) + 5.588238 * S.full.w, vec2(0.06711056, 0.00583715))))) * 0.25, M = 4.0 * S.mid.w, ds = 0.8 * S.mid.w; ivec3 n = textureSize(map, 0);
	// (j: where in each step a dot reads. Four neighbours share the step between them, and laid over the picture, 4 x 4 dots wide, they make one even tone: with the noise alone fine stripes lay over every dim part. And a wisp thinner than what the steps can follow goes out, as one thinner than a dot does)
	for (int i = 0; i < 96 && t < end; i++) {      // from one coarse cell to the next
		vec3 x = o + d * (t + 1e-3), c = floor(x / M), out_ = ((c + step(0.0, d)) * M - o) / d; float t1 = min(min(out_.x, min(out_.y, out_.z)), end);
		// a read near a cell's rim blends with its neighbour, so the neighbours count: the map is read smoothly at the middle of the stretch and at the cell itself
		vec3 mid = o + d * 0.5 * (t + t1); float m = max(texelFetch(map, ((ivec3(c) % n) + n) % n, 0).x, textureLod(map, mid / L, 0.0).x);
		if (m > 0.004) {
			int s = max(1, int(ceil((t1 - t) / ds))); float w = (t1 - t) / float(s);
			for (int u = 0; u < s; u++) {
				float tt = t + (float(u) + j) * w; vec3 y = o + d * tt; vec4 g = textureLod(dye, y / L, 0.0); g.g = min(g.g, 2.0);
				if (max(g.r, g.g) < 0.004) continue;
				vec4 fl = from(y); float part = fl.w, tight = max(length(ex - textureLod(flow, (y + ex) / L, 0.0).xyz + textureLod(flow, (y - ex) / L, 0.0).xyz + ex), length(ey - textureLod(flow, (y + ey) / L, 0.0).xyz + textureLod(flow, (y - ey) / L, 0.0).xyz + ey)) / (2.0 * S.mid.w);      // how many times closer the wisps lie than they were made
				float fine = max(tight, 1.0) * max(tt * S.full.z * S.inv_proj[1][1] * 2.0 / S.full.y, 0.12 * w), nz = wisps((y - fl.xyz) * (0.5 / S.mid.w), fine * (0.5 / S.mid.w));
				float fil = 0.10 + 2.6 * smoothstep(0.16, 0.85, nz) * smoothstep(0.16, 0.85, nz); float dl = w * exp(-S.gain.w * tt) * smoothstep(0.05, 1.2, tt) * mix(0.12, 1.0, smoothstep(0.1, 0.8, far - tt));      // (what lies right before a body does not veil it: it stays dark against the light behind it. A wild animal's whole wake goes white-blue without a lid on it, and the animal is lost in it: the light at its skin stays over the light of its wake)
				float cl = mix(1.0, clouds(y - fl.xyz, fine), S.sea.y); dl *= cl;
				float lit = (0.25 * g.g + 0.10 * smoothstep(0.05, 0.8, g.r)) * dl; float wt = lit * (1.0 + 20.0 * part); pat += fil * wt; sum += wt; hug += wt * clamp((g.b - 1.0) * 4.0, 0.0, 1.0); deep += wt * tt;      // (a tail is metres deep: a plain mean along the look levels every curl)
				frs += 0.25 * g.g * dl * mix(S.gain.z, 1.0, clamp((g.b - 1.0) * 3.0, 0.0, 1.0)); trl += 0.18 * smoothstep(0.05, 0.8, g.r) * dl * (1.0 + 3.0 * part); frs += 0.32 * smoothstep(0.03, 0.4, g.r) * part * dl;      // (the turning water goes on shearing after the tail has passed)
			}
		}
		t = max(t1, t + 1e-3);
	}
	// how full it is and what pattern it has are two things: added up first, a deep tail was one flat blue with every wisp drowned in it
	float p2 = 0.10 + 0.90 * min(pow(pat / sum, 1.9), 3.0);
	float skin = smoothstep(0.25, 0.7, hug / sum), heart = smoothstep(0.03, 0.20, frs) * smoothstep(0.4, 2.4, p2) * (1.0 - 0.9 * skin) * smoothstep(0.4, 1.4, far - deep / sum);      // (and not between the eye and a body: its shape stays dark)
	// the hottest folds of the torn water go far past the rest: what makes cyan and white of them (look/agx_post living()). Not what hugs a body: that was a fat white ring round each dolphin
	p2 *= (above ? mix(2.6, 0.5, skin) : 1.0) + (above ? 17.0 : 9.0) * heart * S.sea.y;      // (from over the sea nothing tells where a body is: what shines at its skin stood as a round spot on its back)
	imageStore(to, q, vec4(p2 * 0.57 * S.gain.x * (1.0 - exp(-frs / 0.11)) + p2 * S.gain.y * (1.0 - exp(-trl / 0.13)), seen, 0.0, 0.0));
}
