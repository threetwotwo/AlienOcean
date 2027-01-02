#version 450
// Rock wash 0.1.0 (2 Jan 2027, white water; Gary, of the rock with white water round its foot: "Right direction. Continue"): the water that climbs a rock in the surf, overtops it, and runs back.
// A pool of real shallow water over the rock's own shape (seen from above), N x N over some two rocks' widths. At its rim it IS the sea: eased into the height and the speed of the waves that are drawn there. Near the rock it is free, so it piles up before it, runs up its slopes,
// goes round and over, and drains back through the gullies, and nobody says how high or how fast. Checked against measured run-up (tests/test_rock_wash.gd).
// How deep the open water is here: g / w^2 of the sea's main waves. At that depth shallow water carries them at their own true pace and turns in them as fast as the deep sea does.
// Water on a steep face: its speed is the speed ALONG the face, so a sheet on a wall falls with g and not with g times the slope.
// STAGE 6 (only a body that moves) its top as it lies now. 0 how the sea's water goes round in its waves. 1 the sea to ease into. 2 speeds, 3 heights (both several times a picture). 4 white water: where it breaks, where it tears down over stone. 5 what the sea and the rock are drawn from
// Staggered: u stands between a texel and its right neighbour, v between it and the one above (Stelling and Duinmeijer 2003: keeps its water, dry ground needs no care)
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Pass { int stage; int p0; int p1; int p2; } Q;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2D bed;          // the rock's height over the still sea m, how free the water is here 0..1
layout(rgba32f, set = 0, binding = 1) uniform restrict image2D now_;                  // depth m, u, v m/s, the stone under it m (by it, so that nobody asks twice)
layout(rgba32f, set = 0, binding = 2) uniform restrict image2D next_;
layout(rgba32f, set = 0, binding = 3) uniform restrict image2D orbit;                 // how far the waves push the water that rests here x, y m; how fast x, y m/s
layout(rgba32f, set = 0, binding = 4) uniform restrict image2D sea;                   // the sea here: height m, speed x, y m/s
layout(rgba16f, set = 0, binding = 5) uniform restrict image2D top;                   // how much higher than the sea's own waves m, depth of the water m, white 0..1, how high the run-off still hangs on the face m over the still sea
layout(rgba16f, set = 0, binding = 8) uniform restrict image2D flow;        // how high the run-off still hangs on the stone, over the still sea m, how it runs x, y m/s, how steep it lies
layout(rgba32f, set = 0, binding = 9) uniform restrict readonly image2D form;        // a body that moves (a ship): its top seen from above in its own frame: height m (-99 = nothing there), how far off its outline m
layout(set = 0, binding = 6) uniform sampler2DArray sea_disp;
layout(set = 0, binding = 7, std140) uniform Params {
	vec4 at;        // middle island x, y; size m; a picture's time s
	vec4 k;         // a small step's time s; the open water's depth m; 1 = start anew; a clock s
	vec4 patch_;    // the sea's sets of waves m
	vec4 test;      // a single wave instead of the sea: height from the still level m, waves a metre (rad), its turn (rad/s), 1 = this
	vec4 way;       // the way it goes x, y; how many sets of the sea's waves; how fast the run-off falls m/s
	// A body that moves (2 Jan 2027; Gary: "Climbing surfaces"): the pool goes along with it, so all speeds in it are measured against the body, and what lies on its deck stays there by itself, is left behind when it speeds up and runs to the lower side when it heels
	vec4 X; vec4 Y; vec4 Z; vec4 O;      // its frame in the world (Godot's axes; O.y over the still sea); O.w 1 = it moves, 0 = a rock
	vec4 V;         // its speed x, y (island) m/s, how much faster than a picture ago
	vec4 mid;       // the middle of its outline in its own frame x, z; how wide the outline's map is m; how much of its own way the sea round it meets it with (the rest is its bow wave's, adapters/godot/hull_wave.gd)
	vec4 ball[16];  // O.w = 2: a body that bends (a swimmer) is told as balls at every step: x, y (island), its middle over the still sea m, its radius (0 = none)
};
const int N = 256;
const float G = 9.81, EPS = 0.002;

// how much of its way along the stone is level: only a thin sheet follows the stone's slope (taken from the water's own slope this fed every ripple in deep water, and the pool went wild)
float runs(float h, float b, float h2, float b2, float u) { return u * max((u > 0.0 ? b + h : b2 + h2) - max(b, b2), 0.0); }      // water through the face between two texels m2/s
float level_(float rise, float h, float dx) { float s = rise / dx * exp(-h * h * 12.0); return 1.0 / sqrt(1.0 + s * s); }
vec2 form_(vec2 l) { vec2 u = vec2(l.x - mid.x, mid.y - l.y) / mid.z + 0.5, c = clamp(u, vec2(0.002), vec2(0.998)); vec2 f = imageLoad(form, ivec2(c * float(N))).xy; float out_ = length(u - c) * mid.z; return vec2(out_ > 0.0 ? -99.0 : f.x, f.y + out_); }
ivec2 in_(ivec2 p) { return clamp(p, ivec2(0), ivec2(N - 1)); }
float B(ivec2 p) { return imageLoad(bed, in_(p)).r; }
vec2 place(ivec2 p) { return at.xy + ((vec2(p) + 0.5) / float(N) - 0.5) * at.z; }
vec3 wave(vec2 X) {
	if (test.w > 0.5) { float a = test.x * smoothstep(0.0, 4.0, k.w), f = test.y * dot(X, way.xy) - test.z * k.w; return vec3(-a * sin(f) * way.xy, a * cos(f)); }
	vec3 d = vec3(0.0); for (int c = 0; c < int(way.z); c++) { float L = patch_[c]; d += textureLod(sea_disp, vec3(X / L, float(c)), max(log2(0.5 * 256.0 / L), 0.0)).xyz; } return d;      // (waves of half a metre and more: the finer ones only ride on it)
}
vec2 orbit_at(vec2 x) {      // m/s, between texels
	vec2 q = ((x - at.xy) / at.z + 0.5) * float(N) - 0.5; ivec2 i = ivec2(floor(q)); vec2 f = q - vec2(i);
	return mix(mix(imageLoad(orbit, in_(i)).zw, imageLoad(orbit, in_(i + ivec2(1, 0))).zw, f.x), mix(imageLoad(orbit, in_(i + ivec2(0, 1))).zw, imageLoad(orbit, in_(i + ivec2(1, 1))).zw, f.x), f.y);
}
// how unevenly water takes air: lumps some hands wide that come and go (gradient noise, two sizes; -1 .. 1)
uvec3 pcg3(uvec3 v) { v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return v; }
float lump(vec3 q) {
	ivec3 i = ivec3(floor(q)); vec3 f = q - vec3(i), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); float v[8];
	for (int k = 0; k < 8; k++) { ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2); v[k] = dot(vec3(pcg3(uvec3(i + o + 32768)) & 0xFFFFu) / 32767.5 - 1.0, f - vec3(o)); }
	vec4 m = mix(vec4(v[0], v[1], v[2], v[3]), vec4(v[4], v[5], v[6], v[7]), u.z); vec2 a = mix(m.xz, m.yw, u.x); return mix(a.x, a.y, u.y);
}
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy); const ivec2 X1 = ivec2(1, 0), Y1 = ivec2(0, 1); float dx = at.z / float(N), dt = k.x; bool fresh = k.z > 0.5;
	bool rides = O.w > 0.5;
	if (Q.stage == 6) {      // the body as it lies now, seen from above: which spot of its top is over this spot of the sea?
		if (O.w > 1.5) {
			vec2 x = place(p); float b = -k.y, off = 1e3; for (int i = 0; i < 16; i++) { vec4 q = ball[i]; if (q.w <= 0.0) break; float d = length(x - q.xy); off = min(off, max(d - q.w, 0.0)); if (d < q.w) b = max(b, q.z + sqrt(q.w * q.w - d * d)); }
			float rim = min(min(float(p.x), float(N - 1 - p.x)), min(float(p.y), float(N - 1 - p.y))) - 2.0; imageStore(bed, p, vec4(b, 1.0 - off / (off + max(rim, 0.0) * dx + 1e-3), fresh ? b : imageLoad(bed, p).r, 0.0)); return;
		}
		vec2 x = place(p), w = vec2(x.x, -x.y) - O.xz, l = vec2(0.0), f = vec2(-99.0, 0.0); float y = 0.0, det = X.x * Z.z - Z.x * X.z, b = -k.y;
		for (int i = 0; i < 5; i++) { vec2 c = w - y * Y.xz; l = vec2(c.x * Z.z - c.y * Z.x, X.x * c.y - X.z * c.x) / det; f = form_(l); if (f.x > -90.0) y = f.x; }
		if (f.x > -90.0) b = max(O.y + l.x * X.y + f.x * Y.y + l.y * Z.y, b); float rim = min(min(float(p.x), float(N - 1 - p.x)), min(float(p.y), float(N - 1 - p.y))) - 2.0;
		imageStore(bed, p, vec4(b, 1.0 - f.y / (f.y + max(rim, 0.0) * dx + 1e-3), fresh ? b : imageLoad(bed, p).r, 0.0)); return;      // (and where it lay a picture ago)
	}
	if (Q.stage == 0) {
		vec2 x = place(p), d = wave(x).xy, o = imageLoad(orbit, p).xy, v = (d - o) / max(at.w, 1e-3); if (rides) { float e = 2.0 * dx; v -= (V.x * (wave(x + vec2(e, 0.0)).xy - wave(x - vec2(e, 0.0)).xy) + V.y * (wave(x + vec2(0.0, e)).xy - wave(x - vec2(0.0, e)).xy)) / (2.0 * e); }      // (the pool itself moved on over the waves)
		imageStore(orbit, p, vec4(d, fresh ? vec2(0.0) : clamp(v, vec2(-12.0), vec2(12.0)))); return;
	}
	if (Q.stage == 1) {
		vec2 x = place(p), X = x; vec3 d; for (int i = 0; i < 4; i++) { d = wave(X); X = x - d.xy; } d = wave(X);
		vec2 v = orbit_at(X) - (rides ? V.xy * mid.w : vec2(0.0)); imageStore(sea, p, vec4(d.z, v, 0.0)); if (fresh) { float b = B(p); if (rides) v *= 1.0 - imageLoad(bed, p).g; imageStore(now_, p, vec4(max(d.z - b, 0.0), d.z - b > EPS ? v : vec2(0.0), b)); }
		else if (rides) {      // the body has moved under its water. A thin sheet is carried along; deep water keeps its level and lets the body rise through it; where the body has gone the sea closes
			vec4 a = imageLoad(now_, p); float b = B(p), h = a.x, thin = 1.0 - smoothstep(0.25, 0.70, h); h = mix(max(a.w + h - b, 0.0), h, thin); if (a.w - b > 0.5) { h = max(d.z - b, 0.0); a.yz = v; }
			if (b - a.w > 0.5) h = min(h, max(d.z - b, 0.0)); a.yz -= V.zw * mix(mid.w, 1.0, thin); imageStore(now_, p, vec4(h, a.yz, b));
		}
		return;
	}
	if (Q.stage == 2) {
		vec4 a = imageLoad(now_, p); float b = a.w, e = b + a.x; vec2 nu = vec2(0.0); vec4 W = imageLoad(now_, in_(p - X1)), S = imageLoad(now_, in_(p - Y1));
		for (int s = 0; s < 2; s++) {      // the face to the right, then the one above
			ivec2 D = s == 0 ? X1 : Y1, C = s == 0 ? Y1 : X1; if (p[s] >= N - 1) continue; vec4 r = imageLoad(now_, p + D); float br = r.w, er = br + r.x, bm = max(b, br); if (max(e, er) - bm < EPS) continue;
			float u = a[1 + s], hf = max((abs(u) < 1e-3 ? max(e, er) : (u > 0.0 ? e : er)) - bm, 0.0), sl = (er - e) / dx, hm = max(0.5 * (a.x + r.x), EPS);
			// what comes along brings its own speed with it: as much as WATER comes through each face (speed times the depth at that face). By the depth of the texel instead, a thin sheet that fell off a ledge pushed like a river, and the sea had a hole a metre deep under every fall
			vec4 L = s == 0 ? W : S, R2 = imageLoad(now_, in_(p + 2 * D)); float um = L[1 + s], up = r[1 + s], ql = 0.5 * (runs(L.x, L.w, a.x, b, um) + runs(a.x, b, r.x, br, u)) / hm, qr = 0.5 * (runs(a.x, b, r.x, br, u) + runs(r.x, br, R2.x, R2.w, up)) / hm;
			vec4 c0 = imageLoad(now_, in_(p - C)), c1 = imageLoad(now_, in_(p + C)), c2 = imageLoad(now_, in_(p + D - C)), c3 = imageLoad(now_, in_(p + D + C)); int w = 2 - s;
			float vd = 0.5 * (runs(c0.x, c0.w, a.x, b, c0[w]) + runs(c2.x, c2.w, r.x, br, c2[w])) / hm, vu = 0.5 * (runs(a.x, b, c1.x, c1.w, a[w]) + runs(r.x, br, c3.x, c3.w, r[w])) / hm;
			float go = max(ql, 0.0) * (u - um) + min(qr, 0.0) * (up - u) + max(vd, 0.0) * (u - c0[1 + s]) + min(vu, 0.0) * (c1[1 + s] - u);
			go = clamp(go / dx, -abs(u) / dt, abs(u) / dt);
			u += dt * (-go - G * sl * level_(br - b, hm, dx)); u /= 1.0 + dt * 0.012 * abs(u) / pow(max(hf, 0.008), 1.3333);      // (stone's roughness, Manning .035)
			nu[s] = clamp(u, -0.24 * dx / dt, 0.24 * dx / dt);      // (no texel ever gives away more than it has)
		}
		imageStore(next_, p, vec4(a.x, nu, b)); return;
	}
	if (Q.stage == 3) {
		vec4 a = imageLoad(next_, p); float b = a.w, e = b + a.x, h = a.x;
		for (int s = 0; s < 2; s++) for (int o = 0; o < 2; o++) {      // what comes in on the left, what goes out on the right
			ivec2 D = s == 0 ? X1 : Y1, l = o == 0 ? p - D : p; if (l[s] < 0 || l[s] >= N - 1) continue; vec4 q = o == 0 ? imageLoad(next_, l) : a, r = o == 0 ? a : imageLoad(next_, l + D); float bl = q.w, br = r.w, el = bl + q.x, er = br + r.x, u = q[1 + s], lv = level_(br - bl, max(0.5 * (q.x + r.x), EPS), dx);
			if (u == 0.0) continue; float hf = max((u > 0.0 ? el : er) - max(bl, br), 0.0); h += (o == 0 ? 1.0 : -1.0) * dt / dx * u * lv * hf;
		}
		// (how hard the sea takes the water back: nothing at the rock, more and more all the way out. Hard and narrow it threw the wave that comes back from the rock into it again: the rock stood in a tub)
		h = max(h, 0.0); vec4 T = imageLoad(sea, p); float s_ = 1.0 - imageLoad(bed, p).g, r = s_ > 0.995 ? 1.0 : 1.0 - exp(-dt * (1.2 * s_ + 30.0 * pow(s_, 8.0))), deep = max(T.x - b, 0.0);
		if (deep > EPS) { h = mix(h, deep, r); a.y = mix(a.y, 0.5 * (T.y + imageLoad(sea, in_(p + X1)).y), r); a.z = mix(a.z, 0.5 * (T.z + imageLoad(sea, in_(p + Y1)).z), r); }
		if (!(abs(h) + abs(a.y) + abs(a.z) < 1e4)) a = vec4(0.0, 0.0, 0.0, b), h = max(T.x - b, 0.0);
		imageStore(now_, p, vec4(h, a.yzw)); return;
	}
	if (Q.stage == 4) {
		vec4 a = imageLoad(now_, p), l = imageLoad(now_, in_(p - X1)), d = imageLoad(now_, in_(p - Y1)); float T = at.w; vec2 v = 0.5 * vec2(a.y + l.y, a.z + d.z); float h = a.x, sp = length(v), c = 0.0, wt = 0.0;
		vec2 q = vec2(p) - v * T / dx; ivec2 i = ivec2(floor(q)); vec2 f = q - vec2(i);
		for (int n = 0; n < 4; n++) { ivec2 o = ivec2(n & 1, n >> 1); vec4 s = imageLoad(now_, in_(i + o)); s.w = imageLoad(top, in_(i + o)).z; float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * min(s.x * 50.0, 1.0); c += w * s.w; wt += w; } c = wt > 1e-3 ? c / wt : 0.0;
		float shut = -((a.y - l.y) + (a.z - d.z)) / dx, e = a.w + h; vec2 sl = vec2(B(in_(p + X1)) + imageLoad(now_, in_(p + X1)).x - B(in_(p - X1)) - l.x, B(in_(p + Y1)) + imageLoad(now_, in_(p + Y1)).x - B(in_(p - Y1)) - d.x) / (2.0 * dx);
		float free_ = smoothstep(0.3, 0.8, imageLoad(bed, p).g), shal = smoothstep(1.6, 0.2, h);
		float beat = 5.0 * smoothstep(1.5, 5.0, shut) * (0.3 + 0.7 * shal) + 2.6 * smoothstep(1.2, 3.2, sp) * smoothstep(0.35, 0.06, h) + 2.5 * smoothstep(0.45, 0.9, length(sl)) * smoothstep(0.5, 1.5, sp) * shal;
		// (beaten evenly the white was one flat cloth with round holes. Water takes air in lumps, and as it runs on it draws them out into streaks along its way: so the source is uneven and the pool's own water does the drawing)
		if (beat * free_ > 0.05) { float s_ = clamp(at.z / 34.0, 0.22, 1.3); vec2 X = place(p) - (O.w > 0.5 ? at.xy : vec2(0.0)); float n_ = lump(vec3(X / s_, k.w * 1.3)) + 0.55 * lump(vec3(X / (0.37 * s_) + 7.0, k.w * 2.6)), full = clamp(0.62 + 1.5 * n_, 0.0, 1.0); c += max(full - c, 0.0) * (1.0 - exp(-T * beat * free_ * (1.0 + n_))); } c *= exp(-T / mix(1.1, 1.5, smoothstep(0.1, 0.8, h))); if (h < EPS) c *= exp(-T * 3.0);
		imageStore(next_, p, vec4(h, a.yz, fresh ? 0.0 : c)); return;
	}
	vec4 a = imageLoad(next_, p); float b = B(p), h = a.x, e = b + h; imageStore(now_, p, vec4(a.xyz, b)); vec4 T = imageLoad(sea, p); vec4 was = imageLoad(top, p); float hang = fresh ? -9.0 : imageLoad(flow, p).x;
	// what the sea's own net draws: never steeper than 45 degrees, from below. Where water falls off a ledge the net takes the lower water and goes through under the stone, the fall is drawn on the stone itself (look/rock_sheet.gdshaderinc).
	// (the net is some hands wide: hung from the ledge down to the sea it stood there like folded cloth)
	float m = h > 0.03 ? e : 99.0, round_ = 0.0; const float R[7] = float[](1.0, 2.0, 3.5, 6.0, 10.0, 17.0, 28.0);
	if (h > 0.03 || b > T.x - 1.0) for (int k = 0; k < 7; k++) for (int n = 0; n < 8; n++) { float w = (float(n) + 0.5 * float(k & 1)) * 0.785398; vec2 o = R[k] * vec2(cos(w), sin(w)); ivec2 q = in_(p + ivec2(round(o))); float g = imageLoad(next_, q).x; if (k > 0 && k < 4) round_ += step(0.05, g) / 24.0; if (g > 0.30) m = min(m, B(q) + g + (h > 0.03 ? 1.0 : 0.25) * length(o) * dx); else if (h > 0.03 && g < 0.03 && B(q) < e - 0.05) m = min(m, max(B(q), b) + 0.04 + 0.6 * length(o) * dx); }      // (and where water that lies on stone ends on lower, dry stone it runs out thin, at thirty degrees: it stood there with a cut edge, like glass)
	// (in dry stone it stays low: risen there, a corner of the net stuck out of the rock as a white splinter)
	m = m > 90.0 ? T.x : m; vec2 lie = vec2(B(in_(p + 2 * X1)) - B(in_(p - 2 * X1)), B(in_(p + 2 * Y1)) - B(in_(p - 2 * Y1))) / (4.0 * dx); float steep = smoothstep(0.5, 1.0, length(lie)); float low = smoothstep(mix(0.30, 1.10, steep), mix(0.06, 0.45, steep), h) * smoothstep(-0.6, 0.2, b - T.x + 0.4);      // (water that runs up a steep face is the stone's as well: the net came up it in triangles)
	low = max(low, smoothstep(0.50, 0.25, round_) * smoothstep(0.0, 0.3, b - T.x));      // (and a puddle in a hollow no wider than the net's squares is the stone's: the net stood up in it as a white pearl)
	 m = min(m, mix(m, b - 0.40, low));      // (a sheet thinner than a hand is the stone's too, and where the stone is dry no sea lies on it)
	hang = h > 0.03 ? max(e, hang - way.w * at.w) : hang - way.w * at.w;
	imageStore(top, p, vec4(m - T.x, h, a.w, m)); vec2 v = 0.5 * (a.yz + vec2(imageLoad(next_, in_(p - X1)).y, imageLoad(next_, in_(p - Y1)).z)); // how fast the water shoots up there m/s: a sea stopped by stone has nowhere else to go. From about 1.5 m/s it leaves the surface and flies (look/spray_parcels.glsl)
	float shoots = fresh || at.w <= 0.0 || h < 0.10 || (rides && abs(b - imageLoad(bed, p).b) > 0.3) ? 0.0 : max(min(h - was.y, rides ? e - imageLoad(bed, p).b - was.y : 99.0), 0.0) / at.w * smoothstep(0.3, 0.8, imageLoad(bed, p).g) * smoothstep(0.6, 2.4, k.w);      // (a pool that has just begun finds its level first: what it threw then hung over the ship as a cloud)
	 imageStore(flow, p, vec4(max(hang, -9.0), v, shoots));
}
