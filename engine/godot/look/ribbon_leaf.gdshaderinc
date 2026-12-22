// Ribbon leaf 0.3.0 (thread "Rebuild the seagrass", 22 Dec 2026): where a leaf of tape seagrass is. One place for its curve, the water's
// push and the swimmer's, used by what draws it (look/ribbon_grass.gdshader) and by what shades the sand under it
// (look/ribbon_shade.gdshader). The includer brings look/water_sway.gdshaderinc first. CPU copy for the no-jitter check:
// GrassField.ribbon_pos (tests/test_grass_jitter.gd holds the two together).
// One instance a leaf (adapters/godot/grass_field.gd): basis x = width, basis y = length, COLOR = the lean of its foot (xy) and of its tip
// (zw), a turn from upright in radians toward world x and z; INSTANCE_CUSTOM = phase, age 0..1, canopy height (m), tone.
// Mesh: UV = across, height share; UV2 = width share, how far short of the end in leaf widths (the rows that round the tip, so a short
// leaf and a long one end in the same half circle).
#define PUSHERS 32
uniform vec4 pushers[PUSHERS];        // xyz world, w = radius x strength (0 = unused); GrassField, every frame
uniform vec4 push_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform float thin_start = 6.0;       // m: beyond this fewer, wider leaves
uniform float thin_end = 26.0;
uniform float thin_min = 0.125;        // the share of leaves left at thin_end
uniform float edge_share = 0.35;      // a leaf is a shallow channel, not a sheet: seen edge-on it still shows this share of its width
uniform float min_px = 1.5;           // no leaf is drawn thinner than this many pixels, also seen edge-on
uniform float foot_share = 0.14;       // the share of its lean a leaf already has where it leaves the sand
uniform float twist = 0.45;           // rad: how far a leaf turns about itself, root to tip (each its own share)
uniform float stiff_lo = 0.6;         // s: the foot's answer to the water

// how far the water turns a leaf (rad per m the water moved): a short leaf is stiff for its length and hardly turns, a long one is held only by
// how much it wants to float, and turns the same however long it is.
float give(float L) { return 2.4 * L * L / (L * L + 0.2); }

float ribbon_h(mat4 mm, vec2 uv, vec2 uv2) { return uv.y - uv2.y * min(length(mm[0].xyz) / length(mm[1].xyz), 0.12); }
float hash11(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float rank_of(float phase) { return fract(phase * (61.8034 / 6.28318530718)); }   // GrassField.rank (same sum)
vec3 dir_of(vec2 b) { float m = length(b); return vec3(m > 1e-5 ? b.x * sin(m) / m : 0.0, cos(m), m > 1e-5 ? b.y * sin(m) / m : 0.0); }
vec2 soft_cap(vec2 b, float a, float c) { float m = length(b); return m > a ? b * ((a + (c - a) * tanh((m - a) / (c - a))) / m) : b; }

// the water's push on this leaf: how far a quick and a slow part of it have been carried (m)
void sway2(vec2 at, float ago, float t0, float t1, out vec2 d0, out vec2 d1) {   // ago: sway_ago(TIME)
	d0 = sway_mean * t0; d1 = sway_mean * t1;
	float a0 = 1.0 / (t0 * t0), a1 = 1.0 / (t1 * t1);
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w - w * ago, c = cos(th), s = sin(th), w2 = w * w;
		d0 += sway_u[i].xy * ((c / t0 - w * s) / (a0 + w2));
		d1 += sway_u[i].xy * ((c / t1 - w * s) / (a1 + w2));
	}
}

vec2 lean(float h, vec2 foot, vec2 tip, vec2 d0, vec2 d1, float L) {   // the turn from upright at height share h, as a vector (rad)
	float s = mix(foot_share, 1.0, h * h * h * (4.0 - 3.0 * h));     // it rises for half its length, then rolls over once; its free end is straight, as nothing pulls beyond it
	return soft_cap(mix(foot, tip, s) + (d0 * (1.0 - h) + d1 * h) * (h * give(L)), 1.45, 1.9);
}

struct Leaf { vec3 p; vec3 up; vec3 across; float y; float far; };   // place, upper face, across it, height over its foot (m), 0 near .. 1 far

Leaf ribbon_leaf(mat4 mm, vec4 leans, float ph, float h, float u, float profile, vec3 eye, mat4 proj, float vh, float time) {
	Leaf o;
	vec3 root = mm[3].xyz;
	float W = length(mm[0].xyz), L = length(mm[1].xyz);
	bool ortho = proj[3][3] > 0.5;                                 // the sea floor map's and the shade map's cameras: no distance
	float dist = length(root - eye);
	o.far = ortho ? 0.0 : smoothstep(thin_start, thin_end, dist);
	float k = mix(1.0, thin_min, o.far);
	float keep = step(rank_of(ph), k);
	vec2 foot = leans.xy, tip = leans.zw, d0 = vec2(0.0), d1 = vec2(0.0);
	float stiff = 0.75 + 0.5 * hash11(ph * 2.71);
	if (sway_tau > 0.0) sway2(root.xz, sway_ago(time), stiff_lo / stiff, sway_tau / stiff, d0, d1);
	vec3 rt = root + dir_of(mix(foot, tip, 0.45)) * L * 0.92;      // about where the tip rests
	if (keep > 0.5 && length(rt - push_bound.xyz) < push_bound.w + L) for (int i = 0; i < PUSHERS; i++) {
		vec4 p = pushers[i];
		if (p.w <= 0.0) continue;
		vec3 d = rt - p.xyz; float r = p.w + 0.5 * L, dl = length(d.xz), s = clamp(1.0 - length(d) / r, 0.0, 1.0);
		if (s > 0.0) { vec2 q = d.xz / sqrt(dl * dl + 0.0225) * s * s * (3.0 - 2.0 * s) * 2.4 / give(L) * clamp(p.w / 0.3, 0.0, 1.0); d0 += q * 0.6; d1 += q; }
	}
	// the curve: the sum of its directions from the foot up (4-point Gauss)
	vec3 c = h * L * (0.173927 * (dir_of(lean(h * 0.069432, foot, tip, d0, d1, L)) + dir_of(lean(h * 0.930568, foot, tip, d0, d1, L)))
		+ 0.326073 * (dir_of(lean(h * 0.330009, foot, tip, d0, d1, L)) + dir_of(lean(h * 0.669991, foot, tip, d0, d1, L))));
	vec3 t = dir_of(lean(h, foot, tip, d0, d1, L));
	float rest = 0.02 * smoothstep(0.0, 0.2, h), dy = c.y - rest;           // a leaf that hangs that low lies on the sand
	c.y = rest + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h));
	// across the leaf: level where it hangs over, so its broad side faces up; it turns about its own length a little
	vec2 bt = tip + d1 * give(L);
	vec3 a0 = normalize(vec3(-bt.y, 0.0, bt.x) + vec3(1e-4, 0.0, 0.0));
	a0 = normalize(a0 - t * dot(a0, t));
	float tw = (hash11(ph * 5.71) - 0.5) * 2.0 * twist * (0.35 + 0.65 * h) + (hash11(ph * 3.3) - 0.5) * 0.6 * (1.0 - h);
	vec3 n0 = cross(a0, t);
	o.across = a0 * cos(tw) + n0 * sin(tw);
	o.up = cross(o.across, t);
	float px = (ortho ? 1.0 : dist) * 2.0 / (abs(proj[1][1]) * vh);
	float hw = 0.5 * W * profile * pow(k, -0.75);
	vec3 wp = root + c + o.across * (u * hw);
	// never thinner than min_px, also edge-on: pushed out along the screen
	vec3 sp = cross(t, ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - eye)); float sl = length(sp);
	if (sl > 1e-3) { sp /= sl; float pr = dot(o.across, sp) * hw, need = max(0.5 * min_px * px * min(profile * 1.5, 1.0), edge_share * hw); wp += sp * (sign(pr) * max(need - abs(pr), 0.0)) * u; }
	o.p = keep < 0.5 ? root : wp;
	o.y = c.y;
	return o;
}
