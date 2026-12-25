// The light of a place, worked out once (water and light thread, 24 Dec 2026): called by tools/blockout/place_light.py, which builds it. A grid of points in the water between the level's real
// rock; each looks out along RAYS directions, as the lagoon's live grid does (look/reef_light.glsl, the same rules for the water, the surface and the sky), but through a solid that may have
// roofs, holes and halls. What a ray meets: the sky inside Snell's window, back down past it, rock and sand lit by the sun and by the last pass (so the light goes from wall to wall), and
// the water on the way, lit by the sun where a beam comes in and by the last pass elsewhere. Kept: irradiance / pi for six facings (+x -x +y -y +z -z), a = 1 where a point stands in water.
//   place_light in.bin out.bin
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <algorithm>
struct V { float x, y, z; };
static V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V operator*(V a, V b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }
static V operator*(V a, float k) { return {a.x * k, a.y * k, a.z * k}; }
static V operator/(V a, V b) { return {a.x / b.x, a.y / b.y, a.z / b.z}; }
static float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V norm(V a) { return a * (1.f / std::sqrt(std::max(dot(a, a), 1e-12f))); }
static V ex(V k, float t) { return {std::exp(-k.x * t), std::exp(-k.y * t), std::exp(-k.z * t)}; }
static const float PI = 3.14159265f;
struct Head { int32_t n[3]; float o[3], c; int32_t g[3]; float go[3], gs, gy; int32_t rays, passes; float water_y; V sun, sun_e, sun_loss, sky, loss, glow; float hg; V rock, sand, room; float room_r, scatter; };   // n, o, c: the solid (cells, first cell's middle, size); g, go, gs, gy: the points (counts, first point, m across, m up)
static Head h; static std::vector<uint8_t> kind; static std::vector<float> dist, beam; static std::vector<int8_t> nrm; static std::vector<float> now, was;
static inline size_t at(int i, int j, int k) { return (size_t(j) * h.n[2] + k) * h.n[0] + i; }      // x fastest, then z, then y
static inline bool cell(V p, int &i, int &j, int &k) { i = (int)std::floor((p.x - h.o[0]) / h.c + .5f); j = (int)std::floor((p.y - h.o[1]) / h.c + .5f); k = (int)std::floor((p.z - h.o[2]) / h.c + .5f); return i >= 0 && j >= 0 && k >= 0 && i < h.n[0] && j < h.n[1] && k < h.n[2]; }
static inline float beam_at(V p) { int i, j, k; return cell(p, i, j, k) ? beam[at(i, j, k)] : 1.f; }
static V sun_lux(float y) { return h.sun_e * ex(h.sun_loss, std::max(h.water_y - y, 0.f)); }
static size_t pt(int f, int j, int k, int i) { return (((size_t(f) * h.g[1] + j) * h.g[2] + k) * h.g[0] + i) * 4; }
static bool grid(V p, const float w[6], V &out) {      // the last pass at p, its facings weighed by w
	float gx = (p.x - h.go[0]) / h.gs, gy = (p.y - h.go[1]) / h.gy, gz = (p.z - h.go[2]) / h.gs; int i0 = (int)std::floor(gx), j0 = (int)std::floor(gy), k0 = (int)std::floor(gz); V s{0, 0, 0}; float a = 0;
	for (int q = 0; q < 8; q++) {
		int i = i0 + (q & 1), j = std::clamp(j0 + ((q >> 1) & 1), 0, h.g[1] - 1), k = k0 + (q >> 2); if (i < 0 || k < 0 || i >= h.g[0] || k >= h.g[2]) continue;
		float b = ((q & 1) ? gx - i0 : 1 - gx + i0) * (((q >> 1) & 1) ? gy - j0 : 1 - gy + j0) * ((q >> 2) ? gz - k0 : 1 - gz + k0); if (b <= 0 || was[pt(0, j, k, i) + 3] < .5f) continue;
		for (int f = 0; f < 6; f++) if (w[f] > 0) { const float *t = &was[pt(f, j, k, i)]; s = s + V{t[0], t[1], t[2]} * (w[f] * b); } a += b;
	}
	if (a < 1e-3f) return false; out = s * (1.f / a); return true;
}
static const float ALL[6] = {1 / 6.f, 1 / 6.f, 1 / 6.f, 1 / 6.f, 1 / 6.f, 1 / 6.f};
// A room with silt in its still water ("scatter" of a level's light, x clear water's): the silt takes that light out of the sun's beam and throws it to the sides, so the beam itself lights the walls,
// the sand and what grows round it, each from its own side. Without it the drawn beam shone and lit nothing (25 Dec)
static V own(V p, V d, float t, V &T) {      // what the lit water sends along t m of a ray; T: what is left of the light from behind it
	V W{0, 0, 0}; int n = std::clamp((int)std::ceil(t / 2.5f), 1, 8); float s = t / n, ct = dot(d, h.sun), g = h.hg, ph = (1 - g * g) / (4 * PI * std::pow(1 + g * g - 2 * g * ct, 1.5f));
	V l = ex(h.loss, s), one{1, 1, 1};
	for (int k = 0; k < n; k++) { V q = p + d * (s * (k + .5f)), J = sun_lux(q.y) * (beam_at(q) * (dot(q - h.room, q - h.room) < h.room_r * h.room_r ? h.scatter * (.5f * ph + .5f / (4 * PI)) : ph) / std::max(h.sun.y, .2f)), m; if (grid(q, ALL, m)) J = J + m; W = W + T * h.glow * J * ((one - l) / h.loss); T = T * l; }
	return W;
}
static V trace(V p, V d) {
	V T{1, 1, 1}, W{0, 0, 0};
	for (int leg = 0; leg < 3; leg++) {
		float tend = d.y > 0 ? (h.water_y - p.y) / std::max(d.y, 1e-3f) : 1e9f, t = 0; int i, j, k; bool hit = false, out = false;
		for (int s = 0; s < 220; s++) {
			if (t >= std::min(tend, 90.f)) break;
			V q = p + d * t; if (!cell(q, i, j, k)) { out = q.y < h.water_y - .5f; break; }
			size_t c = at(i, j, k); if (kind[c]) { hit = true; break; } t += std::max(dist[c] - .87f * h.c, .35f * h.c);
		}
		t = std::min(t, std::min(tend, 90.f)); W = W + own(p, d, t, T);
		if (hit) {
			size_t c = at(i, j, k); V n = norm(V{(float)nrm[c * 3], (float)nrm[c * 3 + 1], (float)nrm[c * 3 + 2]}), q = p + d * t; if (dot(n, d) > 0) n = norm(n - d * dot(n, d) - d * .2f);
			float w[6]; const float v[3] = {n.x, n.y, n.z}; for (int f = 0; f < 6; f++) w[f] = (v[f >> 1] > 0) == !(f & 1) ? v[f >> 1] * v[f >> 1] : 0;
			V E, o = q + n * (1.2f * h.c); if (!grid(q + n * (.4f * h.gs), w, E)) E = {0, 0, 0};
			E = E + sun_lux(q.y) * (std::max(dot(n, h.sun), 0.f) / std::max(h.sun.y, .2f) * beam_at(o) / PI);
			return W + T * (kind[c] == 2 ? h.sand : h.rock) * E;
		}
		if (out || t < tend - 1e-3f) { V J = sun_lux(p.y) * (1 / (4 * PI)) + h.sky * .15f; return W + T * h.glow * J / h.loss; }      // out of the place: open water
		if (d.y > .661f) return W + T * h.sky * (1.f / (PI * .5635f));
		p = p + d * t; p.y = h.water_y - 1e-3f; d.y = -d.y;
	}
	return W;
}
int main(int, char **a) {
	FILE *f = fopen(a[1], "rb"); if (!f || fread(&h, sizeof h, 1, f) != 1) return 1; size_t N = size_t(h.n[0]) * h.n[1] * h.n[2], P = size_t(h.g[0]) * h.g[1] * h.g[2];
	kind.resize(N); dist.resize(N); nrm.resize(N * 3); beam.assign(N, 1); std::vector<float> pos(P * 4); if (fread(kind.data(), 1, N, f) != N || fread(dist.data(), 4, N, f) != N || fread(nrm.data(), 1, N * 3, f) != N * 3 || fread(pos.data(), 4, P * 4, f) != P * 4) return 1; fclose(f);
	float sx = h.sun.x / h.sun.y, sz = h.sun.z / h.sun.y;      // the sun's beams, from the top layer down: what a cell gets is what the cells up the beam let through
	for (int j = h.n[1] - 1; j >= 0; j--) {
		#pragma omp parallel for
		for (int k = 0; k < h.n[2]; k++) for (int i = 0; i < h.n[0]; i++) {
			size_t c = at(i, j, k); if (kind[c]) { beam[c] = 0; continue; } if (j == h.n[1] - 1 || h.o[1] + (j + 1) * h.c > h.water_y) continue;
			float u = i + sx, v = k + sz; int i0 = (int)std::floor(u), k0 = (int)std::floor(v); float s = 0;
			for (int q = 0; q < 4; q++) { int x = i0 + (q & 1), z = k0 + (q >> 1); float b = ((q & 1) ? u - i0 : 1 - u + i0) * ((q >> 1) ? v - k0 : 1 - v + k0); s += b * (x < 0 || z < 0 || x >= h.n[0] || z >= h.n[2] ? 1.f : beam[at(x, j + 1, z)]); } beam[c] = s;
		}
	}
	now.assign(P * 24, 0); was = now;
	std::vector<float> top; auto mean = [&](size_t c) { float m = 0; for (int q = 0; q < 6; q++) m += was[(q * P + c) * 4 + 1]; return m / 6; };
	for (int pass = 0; pass < h.passes; pass++) {
		float dark = 0;      // the last time round a dark point looks along eight times as many rays: what light it has comes through a hole that few rays find
		if (pass == h.passes - 1 && pass > 0) { for (size_t c = 0; c < P; c++) if (pos[c * 4 + 3] > .5f) top.push_back(mean(c)); if (!top.empty()) { std::nth_element(top.begin(), top.begin() + top.size() * 9 / 10, top.end()); dark = .2f * top[top.size() * 9 / 10]; } }
		#pragma omp parallel for schedule(dynamic, 64)
		for (long c = 0; c < (long)P; c++) {
			if (pos[c * 4 + 3] < .5f) continue; V p{pos[c * 4], pos[c * 4 + 1], pos[c * 4 + 2]}, E[6]; float w[6]; for (int q = 0; q < 6; q++) { E[q] = {0, 0, 0}; w[q] = 0; }
			float r1 = 6.2831853f * std::fmod(c * .7548777f, 1.f), ca = std::cos(r1), sa = std::sin(r1);
			const int rays = mean(c) < dark ? 8 * h.rays : h.rays;
			for (int r = 0; r < rays; r++) {
				float y = 1 - (2 * r + 1.f) / rays, q = std::sqrt(std::max(1 - y * y, 0.f)), t = 2.39996323f * r, X = q * std::cos(t), Z = q * std::sin(t); V d{ca * X - sa * Z, y, sa * X + ca * Z}; if (std::fabs(d.y) < .02f) { d.y = d.y < 0 ? -.02f : .02f; d = norm(d); }
				V L = trace(p, d); const float v[3] = {d.x, d.y, d.z}; for (int s = 0; s < 6; s++) { float k = std::max((s & 1) ? -v[s >> 1] : v[s >> 1], 0.f); E[s] = E[s] + L * k; w[s] += k; }
			}
			for (int s = 0; s < 6; s++) { float *o = &now[(size_t(s) * P + c) * 4]; o[0] = E[s].x / w[s]; o[1] = E[s].y / w[s]; o[2] = E[s].z / w[s]; o[3] = 1; }
		}
		double m = 0, e = 0; for (size_t c = 0; c < P * 24; c += 4) { m += now[c + 1]; e += std::fabs(now[c + 1] - was[c + 1]); } printf("pass %d: %.1f %% new light\n", pass, 100 * e / std::max(m, 1e-9)); fflush(stdout); was = now;
	}
	f = fopen(a[2], "wb"); fwrite(now.data(), 4, now.size(), f); fwrite(beam.data(), 4, N, f); fclose(f); return 0;
}
