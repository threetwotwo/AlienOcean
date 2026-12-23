// Light on one thing, followed ray by ray (tools/light_truth/coral_light.py compiles and calls it). Per vertex: its open share, whether it sees the sun, and the
// light other parts of the same thing throw at it, from the sun and from an even light all round, with every bounce in the paint's own colour.
// out, 8 floats a vertex: [0] open share (cosine weighted), [1] sees the sun, [2..4] from sunlit parts (x the sun straight on), [5..7] from parts in the even light (x that light)
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float lo[3], hi[3]; int left, right, start, count; } Box;
typedef struct { const float *tri, *nrm, *col; int *ids; float *mid; Box *box; int boxes; } Mesh;

static _Thread_local int sort_axis;
static const float *sort_mid;
static int by_mid(const void *a, const void *b) {
	float x = sort_mid[3 * *(const int *)a + sort_axis], y = sort_mid[3 * *(const int *)b + sort_axis];
	return x < y ? -1 : x > y;
}

static int build(Mesh *m, int start, int count) {
	int me = m->boxes++; Box b = {{1e9, 1e9, 1e9}, {-1e9, -1e9, -1e9}, -1, -1, start, count};
	for (int i = start; i < start + count; i++) for (int v = 0; v < 9; v++) {
		float x = m->tri[9 * m->ids[i] + v]; int k = v % 3;
		if (x < b.lo[k]) b.lo[k] = x;
		if (x > b.hi[k]) b.hi[k] = x;
	}
	if (count > 4) {
		int axis = 0;
		for (int k = 1; k < 3; k++) if (b.hi[k] - b.lo[k] > b.hi[axis] - b.lo[axis]) axis = k;
		sort_axis = axis; sort_mid = m->mid; qsort(m->ids + start, count, sizeof(int), by_mid);
		b.left = build(m, start, count / 2); b.right = build(m, start + count / 2, count - count / 2);
	}
	m->box[me] = b;
	return me;
}

static float dot(const float *a, const float *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static void cross(const float *a, const float *b, float *o) { o[0] = a[1] * b[2] - a[2] * b[1]; o[1] = a[2] * b[0] - a[0] * b[2]; o[2] = a[0] * b[1] - a[1] * b[0]; }

// the first triangle along the ray, -1 = none (any: whichever is met first in the tree is enough)
static int hit(const Mesh *m, const float *o, const float *d, float *far, float *hu, float *hv, int any) {
	int stack[64], n = 0, found = -1; float inv[3] = {1 / d[0], 1 / d[1], 1 / d[2]}, best = *far;
	stack[n++] = 0;
	while (n) {
		const Box *b = m->box + stack[--n]; float t0 = 0, t1 = best;
		for (int k = 0; k < 3; k++) {
			float a = (b->lo[k] - o[k]) * inv[k], c = (b->hi[k] - o[k]) * inv[k];
			t0 = fmaxf(t0, fminf(a, c)); t1 = fminf(t1, fmaxf(a, c));
		}
		if (t0 > t1) continue;
		if (b->left >= 0) { stack[n++] = b->left; stack[n++] = b->right; continue; }
		for (int i = b->start; i < b->start + b->count; i++) {
			const float *p = m->tri + 9 * m->ids[i]; float e1[3], e2[3], s[3], h[3], q[3];
			for (int k = 0; k < 3; k++) { e1[k] = p[3 + k] - p[k]; e2[k] = p[6 + k] - p[k]; s[k] = o[k] - p[k]; }
			cross(d, e2, h); float det = dot(e1, h);
			if (fabsf(det) < 1e-14f) continue;
			float u = dot(s, h) / det; if (u < 0 || u > 1) continue;
			cross(s, e1, q); float v = dot(d, q) / det; if (v < 0 || u + v > 1) continue;
			float t = dot(e2, q) / det;
			if (t > 1e-5f && t < best) { best = t; found = m->ids[i]; *hu = u; *hv = v; if (any) return found; }
		}
	}
	*far = best;
	return found;
}

static float chance(unsigned *s) {
	*s = *s * 1664525u + 1013904223u; unsigned x = *s; x ^= x >> 16; x *= 0x45d9f3bu; x ^= x >> 16;
	return (x >> 8) / 16777216.f;
}

static void round_normal(const float *n, unsigned *seed, float *d) {   // cosine weighted
	float a = 6.2831853f * chance(seed), r2 = chance(seed), r = sqrtf(r2), z = sqrtf(1 - r2), t[3], b[3], pick[3] = {fabsf(n[0]) < .9f, fabsf(n[0]) >= .9f, 0};
	cross(pick, n, t); float l = 1 / sqrtf(dot(t, t));
	for (int k = 0; k < 3; k++) t[k] *= l;
	cross(n, t, b);
	for (int k = 0; k < 3; k++) d[k] = r * cosf(a) * t[k] + r * sinf(a) * b[k] + z * n[k];
}

void light(int triangles, const float *tri, const float *nrm, const float *col, int points, const float *at, const float *facing, const float *sun, int rays, int bounces, float off, float *out) {
	Mesh m = {tri, nrm, col, malloc(sizeof(int) * triangles), malloc(sizeof(float) * 3 * triangles), malloc(sizeof(Box) * 2 * triangles), 0};
	for (int i = 0; i < triangles; i++) { m.ids[i] = i; for (int k = 0; k < 3; k++) m.mid[3 * i + k] = (tri[9 * i + k] + tri[9 * i + 3 + k] + tri[9 * i + 6 + k]) / 3; }
	build(&m, 0, triangles);
#pragma omp parallel for schedule(dynamic, 64)
	for (int v = 0; v < points; v++) {
		float *o = out + 8 * v, start[3], u, w; const float *n = facing + 3 * v; unsigned seed = v * 7919u + 17u;
		memset(o, 0, sizeof(float) * 8);
		for (int k = 0; k < 3; k++) start[k] = at[3 * v + k] + n[k] * off;
		float far = 1e3f; o[1] = dot(n, sun) > 0 && hit(&m, start, sun, &far, &u, &w, 1) < 0;
		for (int i = 0; i < rays; i++) {
			float p[3], g[3], c[3] = {1, 1, 1};
			memcpy(p, start, sizeof p); memcpy(g, n, sizeof g);
			for (int b = 0; b < bounces; b++) {
				float d[3], t = 1e3f; round_normal(g, &seed, d);
				int h = hit(&m, p, d, &t, &u, &w, 0);
				if (h < 0) { if (b == 0) o[0] += 1; else for (int k = 0; k < 3; k++) o[5 + k] += c[k]; break; }
				const float *hn = nrm + 9 * h, *hc = col + 9 * h; float l;
				for (int k = 0; k < 3; k++) g[k] = hn[k] * (1 - u - w) + hn[3 + k] * u + hn[6 + k] * w;
				l = 1 / sqrtf(dot(g, g)); for (int k = 0; k < 3; k++) g[k] *= l;
				if (dot(g, d) > 0) break;   // the inside of a face
				for (int k = 0; k < 3; k++) { p[k] += d[k] * t + g[k] * off; c[k] *= hc[k] * (1 - u - w) + hc[3 + k] * u + hc[6 + k] * w; }
				float facing_sun = dot(g, sun), f2 = 1e3f, u2, w2;
				if (facing_sun > 0 && hit(&m, p, sun, &f2, &u2, &w2, 1) < 0) for (int k = 0; k < 3; k++) o[2 + k] += c[k] * facing_sun;
			}
		}
		for (int k = 0; k < 8; k++) if (k != 1 && rays) o[k] /= rays;
	}
	free(m.ids); free(m.mid); free(m.box);
}
