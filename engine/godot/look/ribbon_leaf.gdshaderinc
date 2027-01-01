// Ribbon leaf 0.7.0 (thread "Rebuild the seagrass", 22 Dec 2026): where a leaf of tape seagrass is. One place for its curve, the water's
// push, what it lies against and how what swims by has bent it (look/leaf_chain.glsl), used by what draws it (look/ribbon_grass.gdshader) and by
// what shades the sand under it (look/ribbon_shade.gdshader). The includer brings look/water_sway.gdshaderinc first. CPU copy for the checks:
// GrassField.leaf_curve (tests/test_grass_jitter.gd holds the two together, tests/test_grass_clip.gd lays it against the lagoon's rocks).
// One instance a leaf (adapters/godot/grass_field.gd leaf_frame), no matrix: basis x = (width, rise of the sand toward x, toward z), basis y =
// (wall x, length, wall z), basis z = (slope of the bed's top x, which leaf of its set it is, z). COLOR = the lean of its foot (xy) and of its tip (zw), a turn from
// upright in radians toward world x and z; INSTANCE_CUSTOM = phase, age 0..1, canopy height (m), tone.
// The wall (adapters/godot/leaf_room.gd): the way to the rock or coral beside the leaf, its length = 1 + the furthest the tip may lean that way (rad).
// From 3.5 on it is no wall: only the word that something solid stands within the leaf's reach (LeafRoom.FREE).
// Mesh: UV = across, height share; UV2 = width share, how far short of the end in leaf widths (the rows that round the tip, so a short
// leaf and a long one end in the same half circle).
uniform sampler2D chain_now : filter_linear, repeat_disable;     // how far what swims by has bent each leaf: N stretches of it side by side, CHAIN_ROW leaves a row (adapters/godot/leaf_chain.gd)
uniform sampler2D chain_was : filter_linear, repeat_disable;     // the same a frame ago
instance uniform int chain_at = -1;   // where this set's first leaf is in them; -1 = nothing is near it
#define CHAIN_N 10
#define CHAIN_ROW 128
uniform float thin_start = 6.0;       // m: beyond this fewer, wider leaves
uniform float thin_end = 26.0;
uniform float thin_min = 0.125;        // the share of leaves left at thin_end
uniform float thin_pow = 0.0;         // above 0 (the big outer beds, adapters/godot/meadow_beds.gd): (thin_start / distance) ^ this instead, so there are as many leaves on the same piece of screen however far off; a lens that looks closer brings them nearer
uniform float edge_share = 0.35;      // a leaf is a shallow channel, not a sheet: seen edge-on it still shows this share of its width
uniform float min_px = 1.5;           // no leaf is drawn thinner than this many pixels, also seen edge-on
uniform float vary = 1.0;             // 0 .. 1: how far one leaf differs from the next in width and in how it curls toward its end
uniform float twist = 0.7;           // rad: how far a leaf turns about itself, root to tip (each its own share)

float ribbon_h(mat4 mm, vec2 uv, vec2 uv2) { return uv.y - uv2.y * min(mm[0].x / mm[1].y, 0.12); }
float rank_of(float phase) { return fract(phase * (61.8034 / 6.28318530718)); }   // GrassField.rank (same sum)

// the water's push on this leaf: how far a quick and a slow part of it have been carried (m). ago: sway_ago(TIME). (look/leaf_chain.glsl has its own, which adds the waves up)
void sway2(vec2 at, float ago, float t0, float t1, out vec2 d0, out vec2 d1) { d0 = water_sway_ago(at, t0, ago); d1 = water_sway_ago(at, t1, ago); }

#define LIFE 5
uniform vec4 life_k[LIFE];      // the meadow's own life (PlantSway.life): waves that run over it with the current, and each leaf's own slow stir. kx, kz (rad/m), w (rad/s), phase now
uniform vec4 life_u[LIFE];      // how far each carries a tip: x, z (m); how much of a leaf's own phase is in it; 0

// <the leaf's own curve: look/leaf_chain.glsl is given these lines as they stand, so what is bent is what is drawn>
const float foot_share = 0.14;        // the share of its lean a leaf already has where it leaves the sand
const float stiff_lo = 0.6;           // s: the foot's answer to the water
float hash11(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
vec3 dir_of(vec2 b) { float m = length(b); return vec3(m > 1e-5 ? b.x * sin(m) / m : 0.0, cos(m), m > 1e-5 ? b.y * sin(m) / m : 0.0); }
vec2 soft_cap(vec2 b, float a, float c) { float m = length(b); return m > a ? b * ((a + (c - a) * tanh((m - a) / (c - a))) / m) : b; }
// how far the water turns a leaf (rad per m the water moved): a short leaf is stiff for its length and hardly turns, a long one is held only by
// how much it wants to float, and turns the same however long it is.
float give(float L) { return 2.4 * L * L / (L * L + 0.2); }
struct Pose { vec2 foot; vec2 tip; vec2 d0; vec2 d1; vec2 wall; float L; };
Pose pose_of(vec2 at, vec4 leans, float ph, vec2 wall, float L, float ago) {
	vec2 d0 = vec2(0.0), d1 = vec2(0.0); float stiff = 0.75 + 0.5 * hash11(ph * 2.71);
	if (sway_tau > 0.0) sway2(at, ago, stiff_lo / stiff, sway_tau / stiff, d0, d1);
	for (int i = 0; i < LIFE; i++) { float th = dot(life_k[i].xy, at) + life_k[i].w - life_k[i].z * ago + ph * life_u[i].z; d1 += life_u[i].xy * sin(th); d0 += life_u[i].xy * (0.45 * cos(th)); }     // the foot goes first, so it runs up the leaf
	return Pose(leans.xy, leans.zw, d0, d1, wall, L);
}
float rise_of(float h) { return mix(foot_share, 1.0, h * h * h * (4.0 - 3.0 * h)); }     // it rises for half its length, then rolls over once; its free end is straight, as nothing pulls beyond it
vec2 lean(float h, Pose q) {   // the turn from upright at height share h, as a vector (rad)
	float s = rise_of(h);
	vec2 b = soft_cap(mix(q.foot, q.tip, s) + (q.d0 * (1.0 - h) + q.d1 * h) * (h * give(q.L)), 1.45, 1.9);
	float w = length(q.wall);
	if (w > 0.0 && w < 3.5) { vec2 n = q.wall / w; float over = dot(b, n) - (w - 1.0) * s; b -= n * 0.5 * (over + sqrt(over * over + 0.004)); }   // it lies against the rock, never in it
	return b;
}
// </the leaf's own curve>

// what swims by has bent this leaf (look/leaf_chain.glsl): the turn added at height share h (rad). c: its row and column, z = 0: not at all
vec2 bent(float h, vec3 c, bool was) {
	if (c.z < 0.5) return vec2(0.0);
	vec2 uv = vec2((c.x * float(CHAIN_N) + clamp(h * float(CHAIN_N), 0.5, float(CHAIN_N) - 0.5)) / float(CHAIN_N * CHAIN_ROW), c.y);
	return was ? textureLod(chain_was, uv, 0.0).rg : textureLod(chain_now, uv, 0.0).rg;
}
vec3 way(float h, Pose q, vec3 c, bool was) { return dir_of(lean(h, q) + bent(h, c, was)); }
vec3 curve(float h, Pose q, vec3 c, bool was) {   // the sum of its directions from the foot up (4-point Gauss), m
	return h * q.L * (0.173927 * (way(h * 0.069432, q, c, was) + way(h * 0.930568, q, c, was)) + 0.326073 * (way(h * 0.330009, q, c, was) + way(h * 0.669991, q, c, was)));
}

uniform float mirror_far = 1.0;        // the water's mirror (adapters/godot/sea_mirror.gd) thins the bed as if it lay this many times as far off: its picture is a quarter of the screen each way (GrassField.set_mirror)

struct Leaf { vec3 p; vec3 up; vec3 across; float y; float far; vec2 turned; float laid; };   // place, upper face, across it, height over its foot (m), 0 near .. 1 far, how far waves and what swims by have turned it over from how it lies (rad)

Leaf ribbon_leaf(mat4 mm, vec4 leans, float ph, float h, float u, float profile, vec3 eye, mat4 proj, float vh, float time, bool in_mirror) {
	Leaf o;
	vec3 root = mm[3].xyz;
	float W = mm[0].x, L = mm[1].y; vec2 rise = mm[0].yz;
	bool ortho = proj[3][3] > 0.5;                                 // the sea floor map's and the shade map's cameras: no distance
	float dist = length(root - eye), seen = dist * (in_mirror ? mirror_far : 1.0);
	o.far = ortho ? 0.0 : smoothstep(thin_start, thin_end, seen);
	float k = thin_pow > 0.0 && !ortho ? clamp(pow(thin_start * max(0.7 * abs(proj[1][1]), 1.0) / max(seen, 0.01), thin_pow), thin_min, 1.0) : mix(1.0, thin_min, o.far);
	float rank = rank_of(ph), slim = thin_pow > 0.0 ? clamp(6.0 - 5.0 * rank / k, 0.0, 1.0) : 1.0;      // the next ones to go grow narrow first (over the last fifth), so none blinks out
	float keep = thin_pow > 0.0 ? step(1e-3, slim) : step(rank, k);
	o.across = vec3(1.0, 0.0, 0.0); o.up = vec3(0.0, 1.0, 0.0); o.y = 0.0; o.p = root; o.turned = vec2(0.0); o.laid = 0.0;
	if (keep < 0.5) return o;                                      // left out at this distance: all its corners in one point, and nothing more worked out for them
	float ago = sway_ago(time); bool was = ago < -1e-6;           // the look back (sway_ago says why)
	Pose q = pose_of(root.xz, leans, ph, mm[1].xz, L, ago);
	vec3 at = vec3(0.0); int id = chain_at + int(mm[2].y + 0.5);
	if (chain_at >= 0) { at = vec3(float(id % CHAIN_ROW), (float(id / CHAIN_ROW) + 0.5) / float(textureSize(chain_now, 0).y), 1.0); if (bent(1.0, at, was) == vec2(0.0)) at.z = 0.0; }
	o.turned = (q.d1 - sway_mean * sway_tau) * give(L) + bent(0.7, at, was); o.laid = smoothstep(0.1, 1.1, length(bent(0.7, at, was)));      // laid: what swims by has it down, and its neighbours with it
	vec3 c = curve(h, q, at, was);
	vec3 t = way(h, q, at, was);
	float rest = 0.02 * smoothstep(0.0, 0.2, h) + dot(rise, c.xz), dy = c.y - rest;           // a leaf that hangs that low lies on the sand, uphill as well
	c.y = rest + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h));
	// across the leaf: level where it hangs over, so its broad side faces up; it turns about its own length a little
	vec2 bt = q.tip + q.d1 * give(L) + bent(1.0, at, was);
	vec3 a0 = normalize(vec3(-bt.y, 0.0, bt.x) + vec3(1e-4, 0.0, 0.0));
	a0 = normalize(a0 - t * dot(a0, t));
	float tw = (hash11(ph * 5.71) - 0.5) * 2.0 * twist * (0.35 + 0.65 * h) + (hash11(ph * 3.3) - 0.5) * 0.6 * (1.0 - h);
	tw += vary * (hash11(ph * 9.17) - 0.5) * 2.6 * h * h * h;      // some curl over near the end, one edge up
	vec3 n0 = cross(a0, t);
	o.across = a0 * cos(tw) + n0 * sin(tw);
	o.up = cross(o.across, t);
	float px = (ortho ? 1.0 : dist) * 2.0 / (abs(proj[1][1]) * vh);
	float hw = 0.5 * W * mix(1.0, 0.72 + 0.56 * hash11(ph * 7.13), vary) * profile * pow(k, -0.75) * slim;
	vec3 wp = root + c + o.across * (u * hw);
	// never thinner than min_px, also edge-on: pushed out along the screen
	vec3 sp = cross(t, ortho ? vec3(0.0, -1.0, 0.0) : normalize(wp - eye)); float sl = length(sp);
	if (sl > 1e-3) { sp /= sl; float pr = dot(o.across, sp) * hw, need = max(0.5 * min_px * px * min(profile * 1.5, 1.0) * slim, edge_share * hw); wp += sp * (sign(pr) * max(need - abs(pr), 0.0)) * u; }
	o.p = wp;
	o.y = c.y;
	return o;
}
