// Sky map 0.1.0 (sky thread, 28 Dec 2026): one picture of the whole sky, worked out slowly here and read once by all who show the sky (look/sky_map.gdshaderinc):
// the sky itself, the sea's mirror, the window of sky seen from under water. The Unreal clouds cost 5.6 ms because every pixel of every frame marched them; here a few
// thousand points a frame do, and the picture drifts with the wind between two whole ones (adapters/godot/sky_map.gd).
//   MODE 0  the light that air scatters more than once (32 x 32), after Hillaire 2020 (A Scalable and Production Ready Sky and Atmosphere Rendering Technique)
//   MODE 1  the clear air's light, by true single scattering plus MODE 0: Rayleigh, sea haze, ozone (which makes the blue hour blue), the planet's own shadow
//   MODE 2  the clouds: rgb = their light, a = how much of the sky behind comes through
// A map's x = the compass (Godot x, z), its y = the square root of the height over the horizon / 90 degrees: the horizon, where clouds are small, gets most of the rows.
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler3D cast_tex;        // the cloud bodies (tools/sky/grow_clouds.py)
layout(set = 0, binding = 1) uniform sampler2D ms_tex;
layout(set = 0, binding = 2) uniform sampler2D air_tex;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image2D out_img;
layout(set = 0, binding = 4, std140) uniform U {
	ivec4 area;          // x0, y0 of this piece, the whole map's size
	ivec4 what;          // MODE, clouds, rain shafts, -
	vec4 src[3];         // the sun and the two moons: toward it, lux over the air
	vec4 src_col[3];     // its colour (white = the sun); w of the sun = how strongly the sky over it lights the clouds when it is low; w of a moon = it has a colour of its own (0 = no): how brightly the air round it glows in it
	vec4 air;            // sea haze x clear, 1 / the map's unit (nits), its blue x, vividness
	vec4 light;          // brightness of a cloud's sunny side x, of its shade x, silver rim x, how far shade keeps the sky's colour
	vec4 body;           // softness of the skin, wisps, thickness, how far one sees (m)
	vec4 cirrus;         // amount, stretch, size m, seed
	vec4 alto;           // amount, cover, cell m, seed
	vec4 deck;           // cover, thickness, lump m, relief
	vec4 deck2;          // base m, light under it (nits, straight up), edge: from this compass (rad), how much of the compass (0 = all)
	vec4 wind;           // m/s x, z (Godot), seconds the high clouds have drifted, seed
	vec4 gain;           // the air x this (so its light on level ground is the clock's), how much of its green goes, the rainbow, how far light wanders inside a cloud (1 = white all through, less = a dark body with a lit rim)
	vec4 tint;           // ART: the mood's own colour and strength of the air's light (1, 1, 1 = true); how closed the sky is: what lights and veils the low clouds is then the grey deck, not blue air
	vec4 turn[3];        // from the world's axes to the stars' own; w of the first = the Milky Way's nits (over the map's unit)
	vec4 low;            // the night's own light, over the sea and overhead (nits over the map's unit); w = how dark the feet of the tall clouds are
	vec4 high;
	vec4 glow[3];        // layers of glowing air: colour (over the map's unit), height (rad)
	vec4 glow2[3];       // how wide (rad), toward this compass (rad), how much to that side, waves in it
	vec4 hang;           // the closed layer's depth: how far its bodies hang down (m, 0 = one flat sheet), how torn, how soft their skin (m), -
} u;
layout(set = 0, binding = 7) uniform sampler2D milky_tex;    // tools/sky/grow_milky_way.py, soft (StarField.soft_image)
struct Cloud { vec4 at; vec4 kind; };                        // centre x, base y, centre z, width (m) | body, turn, height of the box / width, thickness x
layout(set = 0, binding = 5, std430) readonly buffer B { Cloud c[]; } clouds;
struct Rain { vec4 at; vec4 kind; };                         // x, z, radius, base (m) | strength, slant, seed, how dark
layout(set = 0, binding = 6, std430) readonly buffer R { Rain r[]; } rains;

const float PI = 3.14159265;
const float RG = 6360.0; const float RT = 6460.0;            // km
const vec3 RAY = vec3(5.802, 13.558, 33.1) * 1e-3;           // per km
const float MIE_S = 3.996e-3; const float MIE_E = 4.44e-3;
const vec3 OZO = vec3(0.650, 1.881, 0.085) * 1e-3;
const float BODIES = 8.0;
const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);

void medium(float h, out vec3 ray, out float mie, out vec3 ext) {
	ray = RAY * exp(-h / 8.0); mie = MIE_S * u.air.x * exp(-h / 1.2);
	ext = ray + vec3(mie * MIE_E / MIE_S) + OZO * u.air.z * max(0.0, 1.0 - abs(h - 25.0) / 15.0);
}
float hit(vec3 o, vec3 d, float r) {                         // the way out to a sphere round the planet's middle, -1 = never
	float b = dot(o, d), c = dot(o, o) - r * r, q = b * b - c;
	if (q < 0.0) return -1.0;
	q = sqrt(q); return (-b - q > 0.0) ? -b - q : ((-b + q > 0.0) ? -b + q : -1.0);
}
// what is left of a light on its way in through the air to p; the planet's edge cuts it softly, as wide as the sun's disc
vec3 through(vec3 p, vec3 d) {
	float r = length(p), mu = dot(p, d) / r, edge = -sqrt(max(1.0 - RG * RG / (r * r), 0.0));
	float see = smoothstep(edge - 0.0047, edge + 0.0047, mu);
	if (see <= 0.0) return vec3(0.0);
	float L = hit(p, d, RT); vec3 od = vec3(0.0); float t0 = 0.0;
	for (int i = 0; i < 14; i++) {
		float t1 = L * pow(float(i + 1) / 14.0, 2.0), t = 0.5 * (t0 + t1); vec3 ra, ex; float mi;
		medium(max(length(p + d * t) - RG, 0.0), ra, mi, ex); od += ex * (t1 - t0); t0 = t1;
	}
	return exp(-od) * see;
}
float ph_ray(float c) { return 3.0 / (16.0 * PI) * (1.0 + c * c); }
float hg(float c, float g) { return (1.0 - g * g) / (4.0 * PI * pow(1.0 + g * g - 2.0 * g * c, 1.5)); }
vec3 ms_at(float h, float mu) { return textureLod(ms_tex, vec2(mu * 0.5 + 0.5, h / 100.0) * (31.0 / 32.0) + 0.5 / 32.0, 0.0).rgb; }

vec4 mode_ms(ivec2 px) {
	float mu = float(px.x) / 31.0 * 2.0 - 1.0, h = max(float(px.y) / 31.0 * 100.0, 0.002);
	vec3 p = vec3(0.0, RG + h, 0.0), s = vec3(sqrt(max(1.0 - mu * mu, 0.0)), mu, 0.0), L2 = vec3(0.0), F = vec3(0.0);
	for (int i = 0; i < 64; i++) {
		float z = 1.0 - (float(i) + 0.5) / 32.0, a = 2.399963 * float(i); vec3 d = vec3(sqrt(1.0 - z * z) * cos(a), z, sqrt(1.0 - z * z) * sin(a));
		float g = hit(p, d, RG), t = g > 0.0 ? g : hit(p, d, RT), dt = t / 20.0; vec3 T = vec3(1.0);
		for (int k = 0; k < 20; k++) {
			vec3 q = p + d * dt * (float(k) + 0.3), ra, ex; float mi; medium(length(q) - RG, ra, mi, ex);
			vec3 st = exp(-ex * dt), sc = ra + mi, w = T * sc * (1.0 - st) / max(ex, vec3(1e-9));
			L2 += w * through(q, s) / (4.0 * PI) / 64.0; F += w / 64.0; T *= st;
		}
		if (g > 0.0) { vec3 q = p + d * g; L2 += T * through(normalize(q) * (RG + 0.001), s) * max(dot(normalize(q), s), 0.0) * 0.06 / PI / 64.0; }
	}
	return vec4(L2 / (1.0 - F), 1.0);
}
vec3 dir_of(vec2 uv) { float e = uv.y * uv.y * 0.5 * PI, a = (uv.x - 0.5) * 2.0 * PI; return vec3(cos(a) * cos(e), sin(e), sin(a) * cos(e)); }
// The night sky's own light: what glows low over the sea and overhead, and the Milky Way, soft as this small map can hold it. It lies in the air's map, so everyone who reads the sky has it: the sea shines under it,
// clouds take it, the horizon melts into it. look/sky_stars.gdshaderinc lays the fine picture over it (the same numbers there: milky_way())
float air_wave(vec2 p) {      // soft long waves, 0 .. 1
	float r = 0.0, a = 0.6; for (int i = 0; i < 3; i++) { vec2 c = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(c, vec2(12.99, 78.23)), dot(c + vec2(1, 0), vec2(12.99, 78.23)), dot(c + vec2(0, 1), vec2(12.99, 78.23)), dot(c + 1.0, vec2(12.99, 78.23)))) * 4375.85); r += a * mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); a *= 0.5; p = p * 2.1 + 3.7; }
	return r / 1.05;
}
vec3 night(vec3 d) {
	vec3 g = mix(u.low.rgb, u.high.rgb, pow(clamp(d.y, 0.0, 1.0), 0.6));
	// the air glows by itself, in layers 90 km and higher up: green low, rose above it, stronger to one side, with slow waves in it (every real photo of a dark sky has it)
	float el = asin(clamp(d.y, 0.0, 1.0)), az = atan(d.z, d.x);
	for (int i = 0; i < 3; i++) if (u.glow2[i].x > 0.0) {
		float q = (el - u.glow[i].w) / u.glow2[i].x, side = 0.5 + 0.5 * cos(az - u.glow2[i].y); vec2 at = d.xz / (d.y + 0.16) * 1.6;
		float wv = 1.0 + u.glow2[i].w * (air_wave(vec2(dot(at, vec2(0.82, 0.57)) * 3.4, dot(at, vec2(-0.57, 0.82)) * 0.9) + float(i) * 7.3) - 0.5) * 2.0;
		g += u.glow[i].rgb * exp(-q * q) * mix(1.0, side * side * 1.6, u.glow2[i].z) * wv;
	}
	if (u.turn[0].w <= 0.0) return g;
	vec3 s = vec3(dot(u.turn[0].xyz, d), dot(u.turn[1].xyz, d), dot(u.turn[2].xyz, d)), P = normalize(vec3(0.46, -0.30, 0.83)), gc = normalize(vec3(1.0, 0.4, 0.0) - P * dot(vec3(1.0, 0.4, 0.0), P));
	float gb = asin(clamp(dot(s, P), -1.0, 1.0)), gl = atan(dot(s, cross(P, gc)), dot(s, gc));
	vec3 c = textureLod(milky_tex, vec2(0.5 - gl * 0.15915494, clamp(0.5 - gb / (2.0 * 0.7330383), 0.0, 1.0)), 0.0).rgb; c *= c * 2.2; float y = dot(c, LUM);
	return g + max(mix(vec3(y), c, 1.5), 0.0) * (0.55 + 0.8 * y) * (1.0 - smoothstep(0.56, 0.72, abs(gb))) * exp(-0.13 * (1.0 / (d.y + 0.025 * exp(-11.0 * d.y)) - 1.0)) * u.turn[0].w;
}

// how two moons' lights meet (30 Dec; Gary: "Should we blend the two lighting from warm and cold moon so it's coherent and they don't fight"): gold laid thinly over blue is grey. So a moon's own warm light turns to rose
// and then violet as it thins out away from its moon, as the last light of an evening does, and there it is already half the other one's colour
vec3 melt(float c) { return mix(vec3(0.86, 0.50, 2.6), vec3(1.0), pow(clamp(c, 0.0, 1.0), 70.0)); }
vec4 mode_air(ivec2 px, vec2 size) {
	vec3 d = dir_of(vec2((float(px.x) + 0.5) / size.x, float(px.y) / (size.y - 1.0))), p = vec3(0.0, RG + 0.02, 0.0), sum = vec3(0.0), warm = vec3(0.0);
	d.y = max(d.y, 0.0004);
	float L = hit(p, d, RT);
	for (int n = 0; n < 3; n++) {
		if (u.src[n].w <= 0.0) continue;
		vec3 s = u.src[n].xyz, T = vec3(1.0), got = vec3(0.0); float c = dot(d, s), pr = ph_ray(c), pm = hg(c, 0.78), t0 = 0.0; bool own = n > 0 && u.src_col[n].w > 0.0; float wide = own ? 0.2 : 1.0; if (own) pm = 0.2 * pm + 0.5 * hg(c, 0.92);      // (damp air close to a moon: its larger drops throw the light on almost straight, a small bright ring in the wide one. ART: wide = what it lifts all over the sky, held back, or its warm light over the night's blue makes the whole night grey)
		for (int k = 0; k < 40; k++) {
			float t1 = L * pow(float(k + 1) / 40.0, 2.2), dt = t1 - t0; vec3 q = p + d * (t0 + 0.4 * dt), ra, ex; float mi; t0 = t1;
			float h = max(length(q) - RG, 0.0); medium(h, ra, mi, ex);
			vec3 st = exp(-ex * dt), sun = through(q, s);
			vec3 S = sun * (ra * pr * wide + mi * pm) + ms_at(h, dot(normalize(q), s)) * (ra + mi) * wide;
			got += T * S * (1.0 - st) / max(ex, vec3(1e-9)); T *= st;
		}
		if (own) warm += got * u.src[n].w * u.src_col[n].rgb * melt(c) * u.src_col[n].w; else sum += got * u.src[n].w * u.src_col[n].rgb;
	}
	float y = dot(sum, LUM); sum = max(mix(vec3(y), sum, u.air.w), 0.0);      // ART: how vivid the air's colours are drawn (1 = true)
	// ART: the long way through ozone near a low sun leaves a green belt between gold and blue; painters and film leave it out
	sum.g = mix(sum.g, min(sum.g, 0.5 * (sum.r + sum.b)), u.gain.y);
	// a moon with a colour of its own keeps it in the air too (30 Dec; Gary: "Should the warm moon glow affect more things around it?"): the mood's blue lay over its glow as well, and it hung there like a sticker
	return vec4((sum * u.tint.rgb + warm) * u.air.y * u.gain.x + night(d), 1.0);
}
vec3 air_at(vec3 d) { return textureLod(air_tex, vec2(atan(d.z, d.x) / (2.0 * PI) + 0.5, sqrt(asin(clamp(d.y, 0.0, 1.0)) / (0.5 * PI)) * (1.0 - 1.0 / float(textureSize(air_tex, 0).y)) + 0.5 / float(textureSize(air_tex, 0).y)), 0.0).rgb; }

// ---- noise
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float n3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec2 p, int o) { float a = 0.5, s = 0.0; for (int i = 0; i < o; i++) { s += a * n2(p); p = mat2(1.62, 1.18, -1.18, 1.62) * p + 7.3; a *= 0.5; } return s / (1.0 - pow(0.5, float(o))); }
float puffs(vec3 p) {      // round heads side by side, as a cauliflower: 1 on a head, 0 in the folds between
	vec3 i = floor(p), f = fract(p); float d = 1.0;
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec3 c = vec3(x, y, z), q = i + c; vec3 e = c + 0.15 + 0.7 * vec3(h3(q), h3(q + 17.3), h3(q + 41.7)) - f; d = min(d, dot(e, e)); }
	return 1.0 - d;
}
float bulge(vec2 p) {       // the same in a sheet: soft round bodies side by side
	vec2 i = floor(p), f = fract(p); float d = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 c = vec2(x, y), e = c + 0.12 + 0.76 * h22(i + c) - f; float q = dot(e, e); d = -log2(exp2(-9.0 * d) + exp2(-9.0 * q)) / 9.0; }
	return 1.0 - smoothstep(0.02, 0.62, d);
}
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

// ---- the light on clouds: up to three lights at a height, and what comes from the sky above and the sea and air below
vec3 veil_at(vec3 d) { return mix(air_at(d), vec3(u.deck2.y) * vec3(0.80, 0.98, 1.10) * 0.95, u.tint.w); }      // the light of the air between us and a far cloud
vec3 Lsun[3]; vec3 Ltop; vec3 Lbase; vec3 Lglow; vec3 to_glow;
void lights(float h_km) { for (int n = 0; n < 3; n++) Lsun[n] = u.src[n].w > 0.0 ? through(vec3(0.0, RG + h_km, 0.0), u.src[n].xyz) * u.src[n].w * u.src_col[n].rgb * u.air.y * min(u.gain.x, 1.0) : vec3(0.0); }
// a moon with a colour of its own warms what stands close to it, and soon leaves the sky to the other one
vec3 lamp(int n, float c) { return n > 0 && u.src_col[n].w > 0.0 ? Lsun[n] * melt(c) * mix(0.12, 1.0, pow(clamp(c, 0.0, 1.0), 45.0)) : Lsun[n]; }
void ambient() {
	// when the sun is low or just gone, the sky over it is by far the brightest: it lights the side of a cloud that looks that way
	to_glow = normalize(vec3(u.src[0].x, 0.10, u.src[0].z)); Lglow = 0.30 * u.src_col[0].w * air_at(to_glow) * (1.0 - smoothstep(0.12, 0.40, u.src[0].y)) * smoothstep(-0.30, -0.12, u.src[0].y) * (1.0 - u.tint.w);
	vec3 up = air_at(vec3(0, 1, 0)), ring = vec3(0.0);
	for (int i = 0; i < 6; i++) { float a = float(i) * PI / 3.0; ring += air_at(normalize(vec3(cos(a), 0.35, sin(a)))) / 6.0; }
	Ltop = mix(up, ring, 0.5); vec3 sea = 0.06 / PI * (Lsun[0] * max(u.src[0].y, 0.0) + Lsun[1] * max(u.src[1].y, 0.0) + Lsun[2] * max(u.src[2].y, 0.0)) + 0.05 * Ltop;
	Lbase = 0.32 * ring + sea;
	Ltop = mix(Ltop, vec3(u.deck2.y) * vec3(0.80, 0.98, 1.16), u.tint.w); Lbase = mix(Lbase, vec3(u.deck2.y) * 0.22, u.tint.w);
	float a = dot(Ltop, LUM), b = dot(Lbase, LUM); Ltop = mix(vec3(a), Ltop, u.light.w); Lbase = mix(vec3(b), Lbase, u.light.w);
}
float front(vec2 p, vec2 q);
// ---- one cloud body. q = place in its box (0..1 across, height in widths)
float field(vec3 q, Cloud c, bool fine) {
	vec3 t = vec3(q.x, q.y / c.kind.z, q.z);
	if (any(lessThan(t, vec3(0.0))) || any(greaterThan(t, vec3(1.0)))) return -0.14;
	t.z = (clamp(t.z, 0.5 / 96.0, 1.0 - 0.5 / 96.0) + c.kind.x) / BODIES;
	float f = (textureLod(cast_tex, t, 0.0).r * 255.0 - 128.0) / 127.0 * 0.14;
	if (fine && f > -0.06 && f < 0.08) {                     // the skin: round heads on the crown, where warm air still pushes up; ragged, not round, on the flanks; the foot frays
		float big = clamp(c.at.w / 2600.0, 1.0, 1.8); vec3 w = q * 8.0 * big + c.at.w * 0.013;      // (a head is so many metres wide: a big cloud has more of them, not bigger ones)
		 w += 0.5 * (vec3(n3(w * 0.9), n3(w * 0.9 + 9.0), n3(w * 0.9 + 23.0)) - 0.5);
		float crown = smoothstep(0.30, 0.80, q.y / c.kind.z + 0.45 * (n3(q * 5.0 + c.kind.y) - 0.5)), foot = 1.0 - smoothstep(0.05, 0.16, q.y);
		float n = puffs(w) * 0.62 + puffs(w * 2.2 + 5.0) * 0.38, r = n3(w * 0.7 + 3.0) * 0.42 + n3(w * 1.7) * 0.30 + n3(w * 3.9) * 0.18 + n3(w * 8.3) * 0.10;
		f += ((n - 0.80) * (0.15 + 0.95 * crown) * (1.0 - foot) + (r - 0.55) * (1.5 + 0.3 * foot)) * u.body.y;
	}
	return f;
}
// how thick the cloud is at a depth: its outer skin is thin and lets light through, only the heart is full
float dens(float f, float soft) { return smoothstep(-soft, soft, f) * mix(0.30, 1.0, smoothstep(0.0, 0.055, f)); }
// what the wind has pulled loose: a few long soft threads along it, off the lee side and the foot only
float wisp(vec3 q, float f, vec2 lee, float id) {
	vec2 g = q.xz - 0.5; float a = dot(g, lee), b = dot(g, vec2(-lee.y, lee.x)), low = 1.0 - smoothstep(0.06, 0.24, q.y);
	float where_ = clamp(smoothstep(0.02, 0.36, a) * (1.0 - smoothstep(0.16, 0.34, q.y)) + 0.7 * low, 0.0, 1.0) * smoothstep(-0.115, -0.015, f) * smoothstep(0.02, 0.05, q.y); if (where_ <= 0.0) return 0.0;
	vec3 w = vec3(a * 3.2, b * 9.0, q.y * 13.0 - a * 3.0) + id; w += 0.9 * (vec3(n3(w * 0.6), n3(w * 0.6 + 9.0), n3(w * 0.6 + 23.0)) - 0.5);
	return where_ * smoothstep(0.42, 0.80, n3(w) * 0.65 + n3(w * vec3(1.6, 2.3, 2.3) + 5.0) * 0.35);
}
vec4 cumulus(vec3 d, Cloud c, float jit) {
	vec3 cc = c.at.xyz; cc.y -= dot(cc.xz, cc.xz) / (2.0 * 6.36e6);      // the sea curves away under it
	float W = c.at.w; mat2 R = rot(c.kind.y);
	vec3 o = -cc / W; o.xz = R * o.xz; vec3 v = d; v.xz = R * v.xz; o.xz += 0.5;
	vec3 hi = vec3(1.0, c.kind.z, 1.0), a = (vec3(0.0) - o) / v, b = (hi - o) / v, lo3 = min(a, b), hi3 = max(a, b);
	float t0 = max(max(lo3.x, lo3.y), max(lo3.z, 0.0)), t1 = min(hi3.x, min(hi3.y, hi3.z));
	if (t0 >= t1) return vec4(0.0, 0.0, 0.0, 1.0);
	float sig = 46.0 * u.body.z * c.kind.w, T = 1.0, t = t0 + 0.012 * jit; vec3 got = vec3(0.0);
	float lit = 1.0;      // what stands under a front stands in its shade
	if (u.deck.x > 0.0 && u.deck2.w > 0.0) { vec2 g = cc.xz + u.src[0].xz / max(u.src[0].y, 0.2) * max(u.deck2.x - cc.y - 0.4 * W, 0.0); lit = 1.0 - 0.5 * u.deck.x * front(g, g - u.wind.xy * u.wind.z * u.deck2.x / 800.0 + u.wind.w * 913.0); }
	float heavy = u.low.w * smoothstep(2800.0, 7000.0, W);      // kilometres of cloud over it: a rain cloud's foot is dark
	float edge = u.body.x * clamp(2200.0 / W, 0.5, 1.0);      // an edge is so many metres wide, not so much of the cloud: a big cloud is as crisp as a small one
	vec2 lee = R * normalize(u.wind.xy + vec2(1e-4, 0.0));
	vec3 glow = to_glow; glow.xz = R * glow.xz;
	bool scrap = c.kind.x > BODIES - 1.5;                     // a torn scrap under a storm
	vec3 s[3]; float cs[3];
	for (int n = 0; n < 3; n++) { s[n] = u.src[n].xyz; cs[n] = dot(d, s[n]); s[n].xz = R * s[n].xz; }
	for (int i = 0; i < 72 && t < t1 && T > 0.015; i++) {
		vec3 q = o + v * t; float f = field(q, c, true);
		// the edge is drawn where warm air pushes up, and lost along the foot and downwind, where the cloud dries out
		float soft = edge * (0.42 + 1.6 * (1.0 - smoothstep(0.05, 0.26, q.y)) + 0.9 * smoothstep(0.05, 0.42, dot(q.xz - 0.5, lee)));
		float reach = scrap ? soft : max(soft, 0.115); if (f < -reach) { t += max((-f - reach) * 0.75, 0.008); continue; }
		float dt = (f < -soft ? 0.022 : 0.012) + 0.02 * (1.0 - T), k = ((scrap ? smoothstep(-soft, soft, f) : dens(f, soft)) + (scrap ? 0.0 : 0.13 * wisp(q, f, lee, c.at.w * 0.013))) * sig, st = exp(-k * dt), up = clamp(q.y / (c.kind.z * 0.8), 0.0, 1.0);
		vec3 L = vec3(0.0);
		for (int n = 0; n < 3; n++) {
			if (u.src[n].w <= 0.0 || dot(Lsun[n], LUM) <= 1e-7) continue;
			float od = 0.0, l = 0.0;
			for (int m = 0; m < 6; m++) { float dl = 0.016 * pow(1.72, float(m)); od += dens(field(q + s[n] * (l + 0.5 * dl), c, m < 2), u.body.x * 1.2) * dl; l += dl; }
			od *= sig;
			// light that has bounced inside the cloud goes far deeper than the straight beam: three stages of it, each softer and rounder
			float fw = hg(cs[n], 0.72) * 4.0 * PI;
			float x = exp(-od) * (0.52 + 0.075 * u.light.z * fw) + (exp(-od * 0.22) * (0.30 + 0.012 * u.light.z * fw) + 0.15 * exp(-od * 0.05)) * u.gain.w;
			L += lamp(n, cs[n]) / PI * x * 0.98 * u.light.x * lit * mix(0.58, 1.06, smoothstep(-0.55, 0.45, dot(normalize(q - vec3(0.5, 0.3 * c.kind.z, 0.5)), s[n])));      // one side in the light, one in a shade that still glows: a cloud is never grey clay
		}
		L *= mix(0.66, 1.0, smoothstep(0.03, 0.26, q.y));      // the foot stands in the shade of all that is above it
		float deep = exp(-max(f, 0.0) * 9.0);
		L += mix(Lbase, Ltop, smoothstep(0.0, 0.9, up)) * mix(0.55, 1.0, deep) * u.light.y * mix(vec3(0.90, 0.93, 1.16), vec3(1.0), u.tint.w);      // ART: shade leans to violet (STYLE.md), but not under a closed sky
		if (Lglow.r > 0.0) { float od = 0.0; for (int m = 0; m < 3; m++) od += dens(field(q + glow * (0.03 + 0.07 * float(m)), c, m < 1), u.body.x * 2.0) * 0.07; L += Lglow * (0.7 * exp(-od * sig * 0.9) + 0.3 * exp(-od * sig * 0.15)); }
		if (heavy > 0.0) { float r = smoothstep(0.06, 0.60, q.y / c.kind.z + 0.16 * (n3(q * 7.0 + c.kind.y) - 0.5)); L *= mix(vec3(1.0), mix(vec3(0.050, 0.062, 0.082), vec3(1.0), r * r * (3.0 - 2.0 * r)), heavy); }
		got += T * (1.0 - st) * L; T *= st; t += dt;
	}
	float hz = exp(-length(cc) / u.body.w);                   // the air between us and it: the sky behind shows through instead
	return vec4(got * hz + veil_at(d) * (1.0 - T) * (1.0 - hz), T);
}
vec4 over(vec4 front, vec4 back) { return vec4(front.rgb + front.a * back.rgb, front.a * back.a); }

vec4 rain(vec3 d, Rain r) {      // a grey veil from a cloud's base down to the sea, slanted by the wind, in soft streaks
	vec2 c = r.at.xy, v = normalize(d.xz); float along = dot(c, v), off = dot(c, vec2(-v.y, v.x));
	if (along < 0.0) return vec4(0, 0, 0, 1);
	float y = d.y / max(length(d.xz), 1e-4) * along + along * along / 12.72e6; float h = y / r.at.w;
	off += r.kind.y * (1.0 - h) * r.at.w;
	float x = off / r.at.z; if (abs(x) > 1.6 || h > 1.12) return vec4(0, 0, 0, 1);
	// broad soft folds, denser and thinner by turns, and only a breath of single streaks: a curtain hangs from the whole foot and its rims fade out (29 Dec; before, even thin stripes stood side by side like a comb)
	float fold = n2(vec2(x * 2.6 + r.kind.z, h * 0.35)), st = 0.35 + 0.85 * smoothstep(0.15, 0.80, fold) + 0.22 * (n2(vec2(x * 8.0 + 1.7 * h + r.kind.z, h * 0.6)) - 0.5) + 0.10 * (n2(vec2(x * 23.0 + 3.0 * h + r.kind.z, h * 1.1)) - 0.5);
	float k = r.kind.x * exp(-x * x * 2.2) * max(st, 0.0) * (1.0 - smoothstep(0.62, 1.12, h)) * mix(0.80, 1.0, smoothstep(0.0, 0.9, h));      // (its top is lost in the cloud's foot, no edge there)
	float T = exp(-k), hz = exp(-along / u.body.w); vec3 L = mix(Lbase, Ltop, 0.35 + 0.55 * r.kind.w) * 0.62 * u.light.y;      // (a heavy curtain shades itself from the sea's warm light and keeps the sky's blue)
	for (int n = 0; n < 3; n++) L += Lsun[n] / PI * 0.05 * (1.0 - u.tint.w) * (1.0 + hg(dot(d, u.src[n].xyz), 0.6) * 6.0);
	L *= mix(vec3(1.0), vec3(0.74, 0.96, 1.30), r.kind.w);      // ART: a rain curtain is slate blue, not smoke
	return vec4(L * (1.0 - r.kind.w) * (1.0 - T) * hz, 1.0 - (1.0 - T) * hz);
}
vec2 plane(vec3 d, float h, out float dist) {                 // where a ray meets a height over the curved sea
	float R = 6.36e6; float b = R * d.y; dist = -b + sqrt(b * b + 2.0 * R * h + h * h); return d.xz * dist; }
float cirrus_d(vec2 p) {
	float a = atan(u.wind.y, u.wind.x) + 0.35; p = rot(-a) * p / u.cirrus.z + u.cirrus.w;
	vec2 w = vec2(fbm(p * 0.35, 3), fbm(p * 0.35 + 19.0, 3)) - 0.5; p += w * vec2(1.1, 0.9);
	float fine = fbm(vec2(p.x * 0.55, p.y * u.cirrus.y) + w * 3.0, 5), wide = fbm(p * vec2(0.22, 0.5) + 3.0, 3);
	return smoothstep(0.50, 0.80, wide) * smoothstep(0.30, 0.82, fine);
}
// ONE bank of thin cloud in the open sky: whole in its middle, its rows only a gentle relief there; toward the rim the rows come apart. far = how fine the rows look from here (0 near, 1 too fine to see)
float alto_d(vec2 p, float far) {
	vec2 g = p / (u.alto.z * 17.0) + u.alto.w; g += 0.35 * (vec2(n2(g * 1.7 + 3.0), n2(g * 1.7 + 27.0)) - 0.5);
	float big = 0.72 * n2(g) + 0.28 * n2(g * 2.1 + 9.0), bank = smoothstep(0.62 - 0.45 * u.alto.y, 0.96 - 0.45 * u.alto.y, big);
	if (bank <= 0.0) return 0.0;
	vec2 q = rot(0.6) * p / u.alto.z; q += 1.3 * (vec2(n2(q * 0.3 + 4.0), n2(q * 0.3 + 31.0)) - 0.5); q *= vec2(1.0, 0.55);
	float row = mix(0.72 * bulge(q) + 0.28 * bulge(q * 2.1 + 5.0), 0.55, far);
	return smoothstep(0.13, 0.46, bank * 1.22 - 0.64 * (1.0 - row) * (1.0 - bank)) * mix(0.55, 1.0, row) * smoothstep(0.0, 0.30, bank + (1.0 - far) * 0.85 * (1.0 - smoothstep(0.20, 0.60, bank)) * (fbm(q * 2.2 + 11.0, 6) - 0.58));      // the rim thins into threads
}
vec4 high(vec3 d, float h, bool ci) {
	float amt = ci ? u.cirrus.x : u.alto.x; if (amt <= 0.0 || d.y < 0.002) return vec4(0, 0, 0, 1);
	float t; vec2 p = plane(d, h, t); vec2 q = p - u.wind.xy * u.wind.z * h / 800.0;      // (drifts at the same pace over the sky as the low clouds, so one shift serves the whole map)
	float far = smoothstep(9.0, 26.0, t / u.alto.z), x = ci ? cirrus_d(q) : alto_d(q, far); if (x <= 0.0) return vec4(0, 0, 0, 1);
	float tau = amt * x / max(d.y + 0.08, 0.2), T = exp(-tau), hz = exp(-t * exp(-h / 5000.0) / u.body.w * 0.6) * (ci ? smoothstep(0.004, 0.05, d.y) : smoothstep(0.05, 0.17, d.y)); vec3 L = Ltop * 0.75 * u.light.y;
	for (int n = 0; n < 3; n++) if (u.src[n].w > 0.0) {
		float shade = 1.0; vec3 s = u.src[n].xyz;
		if (!ci) { float b = alto_d(q + s.xz / max(length(s.xz), 0.05) * u.alto.z * 0.34, far); shade = mix(1.0, exp(-1.5 * b), 0.7) + 0.35 * max(x - b, 0.0); }
		L += lamp(n, dot(d, s)) / PI * u.light.x * shade * (0.55 + (ci ? 0.16 : 0.10) * u.light.z * hg(dot(d, s), 0.7) * 4.0 * PI);
	}
	return vec4(L * (1.0 - T) * hz, 1.0 - (1.0 - T) * hz);
}
float deck_h(vec2 p) {      // broad hanging bodies first, smaller ones on them, hardly any tatters: a few clear shapes read better than many
	p /= u.deck.z; vec2 w = vec2(fbm(p * 0.5 + 3.0, 2), fbm(p * 0.5 + 41.0, 2)) - 0.5; p += 0.8 * w; p = rot(0.5) * p * vec2(1.0, 0.8);
	return clamp(-0.10 + 0.52 * bulge(p * 0.8) + 0.24 * bulge(p * 1.9 + 7.0) + 0.42 * n2(p * 0.45 + 3.0) + 0.26 * (fbm(p * 3.0, 4) - 0.5) - 0.20 * (0.6 - abs(2.0 * fbm(p * 1.2 + 1.2 * w + 5.0, 3) - 1.0)), 0.0, 1.0);
}
// how much of a front stands over a place (1 = under it)
// seen from the side far away a small tooth of its edge is a loose dash on the horizon: only the large curves go that far
float front(vec2 p, vec2 q) {
	float near = 1.0 - smoothstep(1.5, 6.0, length(p) / u.deck.z);
	vec2 to = vec2(cos(u.deck2.z), sin(u.deck2.z)); float s = dot(p, to) / 1000.0 + 5.0 * (u.deck2.w - 0.5) * 2.0; if (s > 4.75) return 1.0; if (s < -3.3) return 0.0;      // (no tooth reaches that far)
	return smoothstep(-0.9, 2.0, s + 2.4 * (fbm(q / u.deck.z * 0.5 + 9.0, 2) - 0.5) + 1.3 * (bulge(q / u.deck.z * 1.2 + 2.0) - 0.6) * (0.3 + 0.7 * near) + 0.35 * (bulge(q / u.deck.z * 2.6 + 5.0) - 0.6) * near + 1.0 * (fbm(q / u.deck.z * 3.4, 5) - 0.5) * near);
}
vec4 deck(vec3 d) {      // the closed or broken layer: from below a ceiling with soft lumps, light where it is thin
	if (u.deck.x <= 0.0 || d.y < 0.0005) return vec4(0, 0, 0, 1);
	float t; vec2 p = plane(d, u.deck2.x, t); vec2 q = p - u.wind.xy * u.wind.z * u.deck2.x / 800.0 + u.wind.w * 913.0; float x = deck_h(q);
	float far = smoothstep(4.0, 26.0, t / u.deck.z); x = mix(x, 0.5, (u.deck2.w > 0.0 ? 0.25 : 0.6) * far);
	float cov = u.deck.x, shelf = 0.0;
	if (u.deck2.w < 0.0) {      // a shelf: the sky is closed, and one darker, lower bank of it rolls in with a lit rim
		vec2 to = vec2(cos(u.deck2.z), sin(u.deck2.z)); float s = dot(p, to) / 1000.0 + 5.0 * (-u.deck2.w - 0.5) * 2.0 + 2.2 * (fbm(q / u.deck.z * 0.7 + 9.0, 4) - 0.5) + 0.9 * (x - 0.5);
		shelf = smoothstep(-0.35, 0.5, s) - 0.45 * exp(-(s + 0.45) * (s + 0.45) * 5.0) - 0.35 * smoothstep(2.0, 14.0, s);
	}
	if (u.deck2.w > 0.0) {      // a front: a line over the sea, the deck behind it; how far over our heads it has come = deck2.w (.5 = right above)
		cov *= front(p, q);
	}
	float side = smoothstep(1.5, 7.0, t / u.deck.z);      // the rim, seen from the side: only its large curve, no loose dashes
	float edge = 1.0 - cov, body = smoothstep(edge * 0.95 - 0.10, edge * 0.95 + 0.22, mix(x, 0.45, side * edge) + 0.45 * edge * (1.0 - side) * (fbm(q / u.deck.z * 5.0 + 3.0, 4) - 0.5)) * smoothstep(0.15, 0.5, cov); if (body <= 0.0) return vec4(0, 0, 0, 1);
	float tau = u.deck.y * body * mix(0.35, 1.75, x) , T = exp(-tau * 1.2);
	float thick = tau / max(u.deck.y, 1e-3); vec3 L = vec3(u.deck2.y) * mix(vec3(1.0), Ltop / max(dot(Ltop, LUM), 1e-9), 0.35 * u.light.w) * (1.0 + 2.0 * d.y) / 3.0;
	L *= exp(-u.deck.w * 1.5 * max(thick - 0.9, -0.35) - 0.95 * shelf);                      // thick lumps dark, thin seams light
	if (u.deck2.w > 0.0) L *= 1.0 - 0.60 * smoothstep(0.4, 0.95, cov / u.deck.x) * (1.0 - smoothstep(0.06, 0.55, d.y));
	if (u.deck2.w > 0.0) L *= 1.0 + 0.9 * (x - 0.5);      // its hanging bodies stay readable from the side      // a front is heaviest at its foot, where the rain hangs
	vec2 e = vec2(0.0); for (int n = 0; n < 3; n++) if (u.src[n].w > 0.0 && dot(Lsun[n], LUM) > 1e-7) {
		vec3 s = u.src[n].xyz; float b = deck_h(q + s.xz / max(length(s.xz), 0.1) * u.deck.z * 0.14);
		float rim = clamp((x - b) * 5.0, -0.6, 1.0), low = 1.0 - smoothstep(0.10, 0.45, s.y);
		L += Lsun[n] / PI * u.light.x * ((0.10 * exp(-tau * 0.35) + 0.30 * low * exp(-0.10 * tau) * max(rim + 0.35, 0.0)) + 0.05 * u.light.z * hg(dot(d, s), 0.75) * 4.0 * PI * exp(-tau * 0.55));
	}
	L += Lbase * 0.12 * u.light.y;
	L *= mix(vec3(1.0), vec3(0.80, 0.98, 1.16), u.tint.w);      // ART: a closed sky is slate, not newspaper grey
	float hz = exp(-t / (u.body.w * 1.3));
	return vec4(L * (1.0 - T) * hz + veil_at(d) * (1.0 - T) * (1.0 - hz), T);
}
// ---- the closed layer with depth (1 Jan 2027, storm with low sun): one marches up into bodies that hang from it, so near ones cover far ones, and a low sun finds them from the side, in under the layer's edge.
// (deck() above is a sheet with shades painted on it: under a storm it read as a grey blur)
float hangs(vec2 q) {      // how far down they hang here (0 to 1): long rolls lying across the wind, broken, smaller rags on them
	float a = atan(u.wind.y, u.wind.x); vec2 g = rot(a) * q / u.deck.z; vec2 w = vec2(fbm(g * 0.45 + 3.0, 2), fbm(g * 0.45 + 41.0, 2)) - 0.5; g += 1.3 * w;
	float roll = n2(g * vec2(1.05, 0.42) + 3.0), rag = fbm(g * vec2(2.3, 1.5) + 7.0, 3);
	return clamp(1.15 * roll + 0.75 * (rag - 0.5) - 0.12, 0.0, 1.0);
}
float hang_x(vec3 p, float fine, out float cov) {      // metres from a place up into the layer (under 0 = still below its skin); p.y = metres over the sea there
	vec2 q = p.xz - u.wind.xy * u.wind.z * u.deck2.x / 800.0 + u.wind.w * 913.0; cov = u.deck.x; if (u.deck2.w > 0.0) cov *= front(p.xz, q); if (cov <= 0.03) return -400.0;
	float x = p.y - u.deck2.x + u.hang.x * hangs(q) * smoothstep(0.0, 0.5, cov) - 0.5 * u.hang.x * (1.0 - cov);
	if (fine > 0.0) { vec3 g = vec3(q.x, p.y * 1.5, q.y); x += fine * u.hang.y * ((n3(g / 310.0) - 0.5) * 260.0 + (n3(g / 120.0 + 5.0) - 0.5) * 130.0 + (n3(g / 47.0 + 9.0) - 0.5) * 55.0); }
	return x;
}
float hang_d(vec3 p, float x, float cov) { return smoothstep(0.0, u.hang.z, x) * smoothstep(0.05, 0.45, cov) * (1.0 - smoothstep(u.deck2.x + 500.0, u.deck2.x + 900.0, p.y)); }      // how thick it is there
vec4 deep(vec3 d, float jit) {
	if (u.deck.x <= 0.0 || d.y < 0.0005) return vec4(0, 0, 0, 1);
	float t, t1, sig = u.deck.y / 260.0, T = 1.0, cov; plane(d, max(u.deck2.x - 1.3 * u.hang.x, 60.0), t); plane(d, u.deck2.x + 260.0, t1); vec3 got = vec3(0.0);
	t1 = min(t1, t + 70000.0); t += jit * 40.0;
	for (int i = 0; i < 110 && t < t1 && T > 0.015; i++) {
		vec3 p = d * t; p.y += dot(p.xz, p.xz) / 12.72e6; float fine = 1.0 - smoothstep(6000.0, 18000.0, t), x = hang_x(p, fine, cov), least = 22.0 + 0.007 * t;
		if (x < 0.0) { t += max(-x / (d.y + 1.1), least); continue; }
		float dt = least * (1.0 + 2.0 * (1.0 - T)), k = hang_d(p, x, cov); t += dt; if (k <= 0.002) continue;
		float low = clamp((u.deck2.x - p.y) / u.hang.x, 0.0, 1.0), st = exp(-k * sig * dt);
		vec3 L = vec3(u.deck2.y) * mix(vec3(1.0), Ltop / max(dot(Ltop, LUM), 1e-9), 0.35 * u.light.w) / 3.0 * (1.0 + 1.2 * d.y) * mix(1.25, 1.25 * exp(-u.deck.w * 1.6), smoothstep(0.1, 0.85, low)) * mix(vec3(1.0), vec3(0.80, 0.98, 1.16), u.tint.w);
		L += Lbase * 0.12 * u.light.y;
		for (int n = 0; n < 3; n++) if (u.src[n].w > 0.0 && dot(Lsun[n], LUM) > 1e-7) {
			vec3 s = u.src[n].xyz; float od = 0.0, l = 0.0, c2; vec3 to = vec3(s.x, s.y * 0.5, s.z);      // (half as high: the bright strip of sky under the sun shines in as well)
			for (int m = 0; m < 6 && od * sig < 80.0; m++) { float dl = 110.0 * pow(2.0, float(m)); vec3 g = p + to * (l + 0.5 * dl); float gx = hang_x(g, m < 1 ? fine : 0.0, c2); od += hang_d(g, gx, c2) * dl; l += dl; }
			od *= sig; float fw = hg(dot(d, s), 0.72) * 4.0 * PI;
			L += Lsun[n] / PI * u.light.x * (exp(-od) * (0.52 + 0.075 * u.light.z * fw) + (exp(-od * 0.22) * (0.30 + 0.012 * u.light.z * fw) + 0.15 * exp(-od * 0.05)) * u.gain.w);
			if (n == 0) L += Lglow * exp(-od * 0.10);
		}
		float a = T * (1.0 - st), h = exp(-t / (u.body.w * 1.3)); got += a * mix(veil_at(d), L, h); T *= st;
	}
	return vec4(got, T);
}
vec4 mode_clouds(ivec2 px, vec2 size) {
	vec3 d = dir_of((vec2(px) + 0.5) / size); vec4 sum = vec4(0, 0, 0, 1);
	float jit = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715))));
	lights(1.2); ambient(); int ri = 0;
	for (int i = 0; i < u.what.y && sum.a > 0.01; i++) {      // near to far
		Cloud c = clouds.c[i];
		while (ri < u.what.z && length(rains.r[ri].at.xy) < length(c.at.xz)) { sum = over(sum, rain(d, rains.r[ri])); ri++; }
		vec3 m = c.at.xyz + vec3(0.0, 0.5 * c.kind.z * c.at.w, 0.0); float rad = c.at.w * (0.72 + 0.5 * c.kind.z), al = dot(m, d);
		if (al > -rad && dot(m, m) - al * al < rad * rad) sum = over(sum, cumulus(d, c, jit));
	}
	while (ri < u.what.z) { sum = over(sum, rain(d, rains.r[ri])); ri++; }
	if (sum.a > 0.01) sum = over(sum, u.hang.x > 0.0 ? deep(d, jit) : deck(d));
	if (sum.a > 0.01) { lights(4.5); sum = over(sum, high(d, 4500.0, false)); }
	if (sum.a > 0.01) { lights(9.0); sum = over(sum, high(d, 9000.0, true)); }
	if (u.gain.z > 0.0) {      // the bow: sunlight turned back in the drops, 42 degrees round the point opposite the sun, only where there is a dark, wet sky behind it
		float a = degrees(acos(clamp(dot(d, -u.src[0].xyz), -1.0, 1.0))), wet = smoothstep(0.95, 0.35, sum.a) * (0.45 + 0.55 * fbm(vec2(atan(d.z, d.x) * 5.0, d.y * 4.0), 3));
		vec3 k = exp(-pow((vec3(a) - vec3(42.3, 41.5, 40.7)) / vec3(0.55, 0.5, 0.5), vec3(2.0))), k2 = exp(-pow((vec3(a) - vec3(50.6, 51.9, 53.1)) / vec3(0.9), vec3(2.0))) * 0.12;
		lights(0.5); sum.rgb += u.gain.z * wet * (k + k2 + 0.10 * smoothstep(41.0, 39.0, a) * smoothstep(0.0, 40.0, a)) * dot(Lsun[0], LUM) / PI * mix(vec3(1.0), Lsun[0] / max(dot(Lsun[0], LUM), 1e-6), 0.4);
	}
	return sum;
}
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy) + u.area.xy; if (any(greaterThanEqual(px, u.area.zw))) return;
	vec4 r = u.what.x == 0 ? mode_ms(px) : u.what.x == 1 ? mode_air(px, vec2(u.area.zw)) : mode_clouds(px, vec2(u.area.zw));
	imageStore(out_img, px, any(equal(floatBitsToUint(r) & uvec4(0x7f800000u), uvec4(0x7f800000u))) ? vec4(0, 0, 0, 1) : min(r, vec4(6e4)));
}
