#[compute]
#version 450
// Reef light 0.1.0 (water and light thread, 22 Dec 2026): the lagoon's own bounced light on a grid of points round the eye (adapters/godot/
// reef_light.gd). Each point looks out along RAYS directions through the shapes that really stand there (the floor map's tops, and the undersides seen
// from just over the floor), and each ray ends as light does in a lagoon: at the sky inside Snell's window, back down from the surface past it
// (total reflection), on sand or rock from above (the floor map's own radiance: the drawn, sunlit, coloured floor), or on a wall or an
// underside lit by the sun and by this grid's last result (so light bounces on). Kept: irradiance / pi (nits per unit paint) for six
// facings, slices of one volume, a = 1 where the point is in open water, 0 inside rock. Checked against path tracing: tests/test_reef_light.gd.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D map_light;    // SeaFloorMap radiance (nits), a 0 = nothing
layout(set = 0, binding = 1) uniform sampler2D map_top;      // top height = r / g, a 0 = nothing
layout(set = 0, binding = 2) uniform sampler2D map_under;    // lowest underside over the floor = r / g, u mirrored, a 0 = none
layout(set = 0, binding = 3) uniform sampler3D prev;         // the last pass
layout(set = 0, binding = 4, rgba16f) uniform writeonly image3D outp;
layout(set = 0, binding = 5, std140) uniform U {
	vec4 map_org;     // floor map centre x, z, size m, seed
	vec4 vol_org;     // volume centre x, z, spacing xz m, layer step m
	ivec4 n;          // points in x, z, layers, first layer of this dispatch
	vec4 water;       // still level y, base layer y, weight of this pass, rays
	vec4 sun;         // toward the refracted sun, w free
	vec4 sun_e;       // its irradiance on level ground just under the surface (lux, rgb), w free
	vec4 sun_loss;    // and its loss per m of depth (rgb)
	vec4 sky;         // sky irradiance just under the surface (lux, rgb), w = floor y
	vec4 loss;        // the diffuse light's loss per m of way (rgb), w free
	vec4 mean;        // the floor's mean radiance (nits), w = first row of this dispatch
	vec4 untint;      // the drawn sand's sunlight is tinted (Gary's warm sand, a look of the sand alone): x this, its bounce is the sun's own white. w = the height sand ends at
	vec4 rescale;     // the lagoon's light now over its light when the floor map was drawn (rgb); w 1 = no rays, only the grid itself x rgb
};
const float PI = 3.14159265;
const int STEPS = 12;
vec2 muv(vec2 xz) { return (xz - map_org.xy) / map_org.z + 0.5; }
float top_y(vec2 uv) { vec4 h = textureLod(map_top, uv, 0.0); return h.a > 0.5 ? h.r / max(h.g, 1e-4) : sky.w; }
float under_y(vec2 uv) { vec4 h = textureLod(map_under, vec2(1.0 - uv.x, uv.y), 0.0); return h.a > 0.9 ? h.r / max(h.g, 1e-4) : -1e4; }
bool in_map(vec2 uv) { return all(greaterThan(uv, vec2(0.004))) && all(lessThan(uv, vec2(0.996))); }
bool solid(vec3 p) {   // inside rock (or sand): under its top, and not in the open water beneath an underside
	vec2 uv = muv(p.xz); if (!in_map(uv)) return p.y < sky.w;
	if (p.y >= top_y(uv)) return false;
	float b = under_y(uv); return b < -1e3 || p.y > b || p.y < sky.w;
}
vec3 grid(vec3 p, vec3 nr) {   // the last pass read at p for facing nr
	vec3 g = vec3((p.xz - vol_org.xy) / vol_org.z + 0.5 * vec2(n.xy), (p.y - water.y) / vol_org.w + 0.5);
	g.z = clamp(g.z, 0.5, float(n.z) - 0.5);
	vec3 sz = vec3(n.x, n.y, n.z * 6), w = nr * nr, s = vec3(0.0); 
	if (any(lessThan(g.xy, vec2(0.5))) || any(greaterThan(g.xy, vec2(n.xy) - 0.5))) return vec3(-1.0);
	for (int a = 0; a < 3; a++) {
		int f = a * 2 + (nr[a] < 0.0 ? 1 : 0);
		vec4 t = textureLod(prev, (g + vec3(0.0, 0.0, float(f * n.z))) / sz, 0.0);
		if (t.a < 0.02) return vec3(-1.0);   // no open point near: nothing known here
		s += w[a] * t.rgb / t.a;
	}
	return s;
}
float sun_at(vec3 p) {   // the sun comes from above: a column whose top is over the ray stands in its way, roof or not
	vec3 s = sun.xyz / max(sun.y, 0.25); float up = max(water.x - p.y, 0.0);
	for (int k = 0; k < 5; k++) { vec3 q = p + s * up * (float(k) * 0.22 + 0.03); vec2 uv = muv(q.xz); if (in_map(uv) && q.y < top_y(uv) - 0.02) return 0.0; }
	return 1.0;
}
// the light along a ray from p (nits)
vec3 sun_lux(float y) { return sun_e.rgb * exp(-sun_loss.rgb * max(water.x - y, 0.0)); }
vec3 trace(vec3 p, vec3 d, float j) {
	vec3 T = vec3(1.0);
	for (int leg = 0; leg < 3; leg++) {
		bool upw = d.y > 0.0;
		float tend = upw ? (water.x - p.y) / max(d.y, 1e-3) : (p.y - sky.w + 0.6) / max(-d.y, 1e-3);
		float tmax = min(tend, 24.0), t0 = 0.0;
		vec3 q0 = p;
		for (int i = 0; i < STEPS; i++) {
			float u = (float(i) + 0.35 + 0.65 * j) / float(STEPS); if (i == STEPS - 1) u = 1.0;
			float t = tmax * mix(u, u * u, clamp(tmax / 6.0, 0.0, 1.0));
			vec3 q = p + d * t;
			if (solid(q)) {
				float a = t0, b = t; for (int k = 0; k < 4; k++) { float m = 0.5 * (a + b); if (solid(p + d * m)) b = m; else a = m; }   // the crossing
				vec3 h = p + d * a; vec2 uv = muv(p.xz + d.xz * b);
				T *= exp(-loss.rgb * a);
				if (!in_map(uv)) return T * mean.rgb;
				vec4 m = textureLod(map_light, uv, 0.0); float ty = top_y(uv); vec3 M = m.a > 0.5 ? m.rgb * rescale.rgb * (ty < untint.w ? untint.rgb : vec3(1.0)) : mean.rgb;
				if (h.y > ty - 0.12 && d.y < 0.0) return T * M;             // from above: the drawn floor itself
				vec3 open_l = (sun_lux(ty) + sky.rgb) / PI;                         // what an open level face there gets, for the paint
				vec3 paint = clamp(M / open_l, vec3(0.12), vec3(0.8));
				float by = under_y(uv);
				vec3 nr; if (by > -1e3 && h.y < by + 0.06 && d.y > 0.0) nr = vec3(0.0, -1.0, 0.0);              // an underside
				else if (by > -1e3 && h.y < sky.w + 0.1 && d.y < 0.0) { nr = vec3(0.0, 1.0, 0.0); paint = clamp(mean.rgb / ((sun_lux(sky.w) + sky.rgb) / PI), vec3(0.12), vec3(0.8)); }   // the sand under a roof
				else {
					float e = 1.5 * map_org.z / float(textureSize(map_top, 0).x);
					vec2 g = vec2(top_y(muv(h.xz + vec2(e, 0.0))) - top_y(muv(h.xz - vec2(e, 0.0))), top_y(muv(h.xz + vec2(0.0, e))) - top_y(muv(h.xz - vec2(0.0, e)))) / (2.0 * e);
					nr = normalize(vec3(-g.x, 0.35, -g.y)); if (dot(nr, d) > 0.0) nr = normalize(vec3(-d.x, 0.0, -d.z) + 1e-4);
				}
				vec3 E = grid(h + nr * 0.3, nr); if (E.x < 0.0) E = 0.3 * mean.rgb;
				float ndl = max(dot(nr, sun.xyz), 0.0) / max(sun.y, 0.2);
				if (ndl > 0.0) E += ndl * sun_at(h + nr * 0.1) * sun_lux(h.y) / PI;
				return T * paint * E;
			}
			t0 = t; q0 = q;
		}
		T *= exp(-loss.rgb * tmax);
		if (tmax < tend - 1e-3 || !upw) return T * mean.rgb * (upw ? 0.6 : 1.0);   // far off: the lagoon's own level light
		if (d.y > 0.661) return T * sky.rgb / (PI * 0.5635);         // Snell's window: the sky's light gathered into it
		p = p + d * tmax; p.y = water.x - 1e-3; d.y = -d.y;          // total reflection
	}
	return T * mean.rgb;
}
mat3 turn(float s) {
	float a = 6.2831853 * fract(s * 0.61803399), b = 6.2831853 * fract(s * 0.41421356), ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b);
	return mat3(ca, 0.0, -sa, 0.0, 1.0, 0.0, sa, 0.0, ca) * mat3(1.0, 0.0, 0.0, 0.0, cb, sb, 0.0, -sb, cb);
}
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID.x, int(gl_GlobalInvocationID.y) + int(mean.w + 0.5), int(gl_GlobalInvocationID.z) + n.w);
	if (id.x >= n.x || id.y >= n.y || id.z >= n.z) return;
	if (rescale.w > 0.5) { for (int f = 0; f < 6; f++) { ivec3 o = ivec3(id.xy, id.z + f * n.z); imageStore(outp, o, texelFetch(prev, o, 0) * vec4(rescale.rgb, 1.0)); } return; }
	vec3 p = vec3(vol_org.x + (float(id.x) + 0.5 - 0.5 * float(n.x)) * vol_org.z, water.y + float(id.z) * vol_org.w, vol_org.y + (float(id.y) + 0.5 - 0.5 * float(n.y)) * vol_org.z);
	p.y = min(p.y, water.x - 0.04);
	bool ok = true;
	if (solid(p)) { float t = top_y(muv(p.xz)); if (t - p.y < 0.85 * vol_org.w && t < water.x - 0.1) p.y = t + 0.05; else ok = false; }   // just under a top: moved out onto it
	vec3 E[6]; float w[6]; for (int f = 0; f < 6; f++) { E[f] = vec3(0.0); w[f] = 0.0; }
	if (ok) {
		int R = int(water.w); mat3 m = turn(map_org.w); float j = fract(map_org.w * 0.7548777);
		for (int i = 0; i < R; i++) {
			float y = 1.0 - (2.0 * float(i) + 1.0) / float(R), r = sqrt(max(1.0 - y * y, 0.0)), a = 2.39996323 * float(i);
			vec3 d = m * vec3(r * cos(a), y, r * sin(a)); if (abs(d.y) < 0.02) d = normalize(vec3(d.x, 0.02 * (d.y < 0.0 ? -1.0 : 1.0), d.z));
			vec3 L = trace(p, d, fract(j + float(i) * 0.61803399));
			for (int f = 0; f < 6; f++) { float c = max((f & 1) == 0 ? d[f >> 1] : -d[f >> 1], 0.0); E[f] += c * L; w[f] += c; }
		}
	}
	for (int f = 0; f < 6; f++) {
		ivec3 o = ivec3(id.xy, id.z + f * n.z);
		vec4 was = texelFetch(prev, o, 0);
		vec4 now = ok ? vec4(E[f] / max(w[f], 1e-4), 1.0) : vec4(0.0);
		imageStore(outp, o, was.a > 0.5 && ok ? mix(was, now, water.z) : now);
	}
}
