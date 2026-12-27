#[compute]
#version 450
// Reef light 0.1.0 (water and light thread, 22 Dec 2026): the lagoon's own bounced light on a grid of points round the eye (adapters/godot/
// reef_light.gd). Each point looks out along RAYS directions through the shapes that really stand there (the floor map's tops, and where each column
// under them is rock and where water), and each ray ends as light does in a lagoon: at the sky inside Snell's window, back down from the surface past it
// (total reflection), on sand or rock from above (the floor map's own radiance: the drawn, sunlit, coloured floor), or on a wall or an
// underside lit by the sun and by this grid's last result (so light bounces on). Kept: irradiance / pi (nits per unit paint) for six
// facings, slices of one volume, a = 1 where the point is in open water, 0 inside rock, HIGH on ground above the grid (rgb is x a). Checked against path tracing: tests/test_reef_light.gd.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D map_light;    // SeaFloorMap radiance (nits), a 0 = nothing
layout(set = 0, binding = 1) uniform sampler2D map_top;      // top height = r / g, a 0 = nothing
layout(set = 0, binding = 2) uniform sampler2DArray map_solid;   // where the column over a spot is solid, up to four stretches (bottom y, top y, bottom, top; two layers); unused = top under bottom. adapters/godot/reef_shape.gd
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
	vec4 glow;        // the water's own light: what each m of it scatters (rgb, the share of the forward peak left out: that light stays on its way), w = how far forward (HG g)
	vec4 rescale;     // the lagoon's light now over its light when the floor map was drawn (rgb); w 1 = no rays, only the grid itself x rgb
};
const float PI = 3.14159265;
const int STEPS = 12;
// A dune or a hill that rises over the grid's top layer (2.6 m over the floor) had no open point at all, so it took the light of a crack: its sand turned brown and dark along a zigzag of cells (the way
// out of the calm garden, 27 Dec 2026). The top layer's points there stand on the hill instead; they count little beside a point in the water, so a wall's own light stays, and fully where they are alone
const float HIGH = 0.12;
vec2 muv(vec2 xz) { return (xz - map_org.xy) / map_org.z + 0.5; }
float top_y(vec2 uv) { vec4 h = textureLod(map_top, uv, 0.0); return h.a > 0.5 ? h.r / max(h.g, 1e-4) : sky.w; }
bool in_map(vec2 uv) { return all(greaterThan(uv, vec2(0.004))) && all(lessThan(uv, vec2(0.996))); }
const vec2 OPEN = vec2(1.0, -1e4);
vec2 rock_at(vec3 p) {   // the solid stretch (bottom y, top y) that holds p; OPEN = p is in the water
	vec2 uv = muv(p.xz); if (!in_map(uv)) return p.y < sky.w ? vec2(-1e4, sky.w) : OPEN;
	if (p.y >= top_y(uv)) return OPEN;
	if (p.y < sky.w) return vec2(-1e4, sky.w);
	for (int k = 0; k < 2; k++) {
		vec4 s = textureLod(map_solid, vec3(uv, float(k)), 0.0);
		if (p.y > s.x && p.y < s.y) return s.xy;
		if (p.y > s.z && p.y < s.w) return s.zw;
	}
	return OPEN;
}
bool solid(vec3 p) { return rock_at(p).y > -1e3; }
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
// what the lit water itself sends along t m of a ray (nits): the sun, the sky and the floor's light scattered once. A shaded wall looks out
// into blue water, not into a gap; without this its shade was grey (22 Dec, two blind critics)
vec3 own(vec3 p, vec3 d, float t) {
	float ct = dot(d, sun.xyz), g = glow.w, y = clamp(p.y + d.y * min(0.5 * t, 4.0), sky.w, water.x);
	float v = sun_at(p + d * min(0.5 * t, 3.0));   // the water between shelves and under a roof stands in shade too
	vec3 J = v * sun_lux(y) / max(sun.y, 0.2) * (1.0 - g * g) / (4.0 * PI * pow(1.0 + g * g - 2.0 * g * ct, 1.5)) + mix(0.3, 1.0, v) * (0.096 * sky.rgb + 0.5 * mean.rgb);
	return glow.rgb * J * (1.0 - exp(-loss.rgb * t)) / loss.rgb;
}
vec3 trace(vec3 p, vec3 d, float j) {
	vec3 T = vec3(1.0), W = vec3(0.0);   // W: the water's own light so far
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
				vec3 h = p + d * a; vec2 uv = muv(p.xz + d.xz * b); vec2 rk = rock_at(p + d * b);
				W += T * own(p, d, a); T *= exp(-loss.rgb * a);
				if (!in_map(uv)) return W + T * mean.rgb;
				vec4 m = textureLod(map_light, uv, 0.0); float ty = top_y(uv); vec3 M = m.a > 0.5 ? m.rgb * rescale.rgb * (ty < untint.w ? untint.rgb : vec3(1.0)) : mean.rgb;
				bool on_top = h.y > rk.y - 0.12 && d.y < 0.0;
				if (on_top && rk.y > ty - 0.03) return W + T * M;         // from above: the drawn floor itself
				vec3 open_l = (sun_lux(ty) + sky.rgb) / PI;                         // what an open level face there gets, for the paint
				vec3 paint = clamp(M / open_l, vec3(0.12), vec3(0.8));
				vec3 nr; if (rk.x > -1e3 && h.y < rk.x + 0.06 && d.y > 0.0) nr = vec3(0.0, -1.0, 0.0);              // an underside
				else if (on_top) { nr = vec3(0.0, 1.0, 0.0); if (rk.y < untint.w) paint = clamp(mean.rgb / ((sun_lux(sky.w) + sky.rgb) / PI), vec3(0.12), vec3(0.8)); }   // the sand or a shelf under a roof
				else {
					float e = 1.5 * map_org.z / float(textureSize(map_top, 0).x);
					vec2 g = vec2(top_y(muv(h.xz + vec2(e, 0.0))) - top_y(muv(h.xz - vec2(e, 0.0))), top_y(muv(h.xz + vec2(0.0, e))) - top_y(muv(h.xz - vec2(0.0, e)))) / (2.0 * e);
					nr = normalize(vec3(-g.x, 0.35, -g.y)); if (dot(nr, d) > 0.0 || dot(g, g) < 0.1) nr = normalize(vec3(-d.x, 0.0, -d.z) + 1e-4);   // a wall under a roof has no step above it
				}
				vec3 E = grid(h + nr * 0.3, nr); if (E.x < 0.0) E = 0.3 * mean.rgb;
				float ndl = max(dot(nr, sun.xyz), 0.0) / max(sun.y, 0.2);
				if (ndl > 0.0) E += ndl * sun_at(h + nr * 0.1) * sun_lux(h.y) / PI;
				return W + T * paint * E;
			}
			t0 = t; q0 = q;
		}
		W += T * own(p, d, tmax); T *= exp(-loss.rgb * tmax);
		if (tmax < tend - 1e-3 || !upw) return W + T * mean.rgb * (upw ? 0.6 : 1.0);   // far off: the lagoon's own level light
		if (d.y > 0.661) return W + T * sky.rgb / (PI * 0.5635);         // Snell's window: the sky's light gathered into it
		p = p + d * tmax; p.y = water.x - 1e-3; d.y = -d.y;          // total reflection
	}
	return W + T * mean.rgb;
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
	vec2 rk = rock_at(p);
	float share = 1.0;      // what the point counts beside its neighbours (a)
	if (rk.y > -1e3) {
		float t = rk.y, all = top_y(muv(p.xz));
		if (t - p.y < 0.85 * vol_org.w && t < water.x - 0.1 && !solid(vec3(p.x, t + 0.05, p.z))) p.y = t + 0.05;      // just under a top: moved out onto it
		else if (id.z + 1 == n.z && all < water.x - 0.1) { p.y = all + 0.05; share = HIGH; }      // ground higher than the grid: its top layer climbs onto it
		else ok = false;
	}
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
		vec4 now = ok ? vec4(E[f] / max(w[f], 1e-4), 1.0) * share : vec4(0.0);
		imageStore(outp, o, ok && abs(was.a - share) < 0.02 ? mix(was, now, water.z) : now);
	}
}
