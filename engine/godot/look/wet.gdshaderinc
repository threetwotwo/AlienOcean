// WET SKIN 0.1.0 (1 Jan 2027, rain thread; Gary: "how rain interacts with surfaces. We need wet surfaces sim. For water/rain."): one hand for everything that is wet above the sea.
// The water itself is worked out in look/wet_body.glsl, a small box of cells round each thing (adapters/godot/wet_body.gd). Here it is drawn:
//   what drinks water (cloth, stone, sand) grows darker and deeper (Lekner & Dorf 1988, as look/wet_ground); what does not (lacquer, glass, metal) keeps its colour and gathers it in beads;
//   a film lies over both and mirrors the sky; where more comes than the skin can hold it runs down in threads, a drop at the head of each, and leaves small beads behind.
// Beads are balls: a place in space belongs to a cube, each cube holds one ball, and the skin cuts it where it cuts it. So they need no picture and no seams, and no two are of one size.
// Photographs: water on car paint (Carl Revell "Beading and reflections", "Water droplets"), on a window in the evening sun (Wikimedia Commons, CC BY 4.0). Judging only.
#ifndef WET_SKIN
#define WET_SKIN
#include "res://look/rain_air.gdshaderinc"
uniform sampler3D wet_tex : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D wet_was : filter_linear, repeat_disable, hint_default_black; uniform float wet_mix = 1.0;      // the water is worked out 15 times a second: the step before, and how far we are from it to the last one (shown as it came it jumped, Gary 2 Jan: "Jittery")
uniform vec3 wet_org = vec3(0.0);      // the box's corner, m, in the thing's own axes
uniform vec3 wet_inv = vec3(0.0);      // 1 / its size
uniform vec3 wet_sea = vec3(0.0, 0.0, -1e4);      // the sea's face at this thing, as it lies now: how it rises to x and z, and its height where both are nought
// where the sea stands at this place. Beside a rock that has its own pool (look/rock_sheet, WET_WASH) never over the pool's water there: a plane laid against a rock some metres wide stood a hand over the troughs, and the dancing light of under water lay on bare stone (2 Jan 2027)
#ifdef WET_WASH
float wet_sea_y(vec3 p) { float y = dot(wet_sea, vec3(p.xz, 1.0)); if (wash_at.w < 0.5) return y; vec2 u = (vec2(p.x, -p.z) - wash_at.xy) / wash_at.z, d = abs(u); const vec2 o = vec2(0.007, 0.003); float q = 0.5 * (textureLod(wash_top, u + 0.5 + o, 0.0).a + textureLod(wash_top, u + 0.5 - o, 0.0).a) + wash_more.y; return mix(min(y, q), y, smoothstep(0.42, 0.48, max(d.x, d.y))); }      // (rounded about as the drawn net is, look/sea_touch wash_z: by the pool's own peak in a cleft the dry stone beside it lay under water, a black spot in a storm)
#else
float wet_sea_y(vec3 p) { return dot(wet_sea, vec3(p.xz, 1.0)); }
#endif
#ifdef WET
vec3 wet_lit(vec3 p) {      // the sun falls on what a trough lays bare as on anything in the air, and lies under the water by as much as the water here is deep: so the net of light begins softly at the line
	float y = p.y; vec3 q = p - ship_lens.xyz; float in_ = ship_lens.w * ship_lens.w - dot(q, q); if (ship_lens.w > 0.0 && in_ > 0.0) { float b = dot(q, water_sun_w); y += water_sun_w.y * (sqrt(b * b + in_) - b); }      // (inside the ship's ball is air: what counts is where the sun's ray came in through the glass, over the water or under it)
	return vec3(p.x, max(y, water_y + 0.02 - max(wet_sea_y(p) - y, 0.0)), p.z);
}
#undef SUN_POS
#define SUN_POS(p) wet_lit(p)
#endif
uniform vec2 wet_wash = vec2(-1e4, 99.0);      // a thing without a box: how high the last wave washed over it (m, in the world), how long ago (s)
float wet_wash_at(float y) { return wet_wash.x > y ? min(sqrt((wet_wash.x - y) / (1.26 * max(wet_wash.y, 0.02))), 1.0) * exp(-0.05 * wet_wash.y) : 0.0; }      // the sheet it left, thinning from its top (Jeffreys, as in look/wet_body.glsl)
// is this place out of the water: 1, or under it: 0. The sea's face at a thing is known as a plane only, and a storm's short waves stand a hand's width over or under it. Looked at from the air it goes over slowly with the depth, so what a
// trough lays bare is not cut off by a dark band; the drawn sea itself makes the sharp line. Looked at from below the line is the plane's
float wet_over(vec3 p, vec3 eye) { float h = p.y - wet_sea_y(p); return mix(smoothstep(-0.02, 0.03, h), smoothstep(-0.34, -0.03, h), smoothstep(-0.05, 0.10, eye.y - wet_sea_y(p))); }
uniform vec2 wet_own = vec2(0.0);      // how wet a thing without a box is, all of it alike: held, running
// held water, running water, the sheet the sea has left
vec3 wet_here(vec3 p, vec3 n) { if (wet_inv.x <= 0.0) return vec3(wet_own, 0.0); vec3 u = (p + n * 0.012 - wet_org) * wet_inv; vec4 t = mix(textureLod(wet_was, u, 0.0), textureLod(wet_tex, u, 0.0), wet_mix); return t.a > 0.02 ? t.rgb / t.a : vec3(0.0); }
vec3 wet_h(ivec3 c, int s) { return rain_h3(c.x + 17 * s, c.y * 31 + c.z, c.z * 7 + s); }
// one size of bead: cube side m. rgb = slope of the water's skin (away from the thing's own), a = how much of a bead is here (its outline last: 1 deep inside)
// The cubes lie askew to the thing (WET_TURN), each size its own way, so no flat side cuts them in rows; the space they stand in is bent a little and every ball is drawn out one way, so none is a true circle.
const mat3 WET_TURN = mat3(vec3(0.7071, 0.5, 0.5), vec3(-0.3536, 0.8536, -0.3536 * 1.0824), vec3(-0.6124, 0.1464, 0.7766));
vec4 wet_bead(vec3 p, vec3 n, float side, float much, int seed, float px) {
	float fine = smoothstep(0.45, 0.18, px / side); if (fine <= 0.0 || much <= 0.0) return vec4(0.0);
	vec3 q = WET_TURN * p / side + float(seed) * 3.7; if (seed > 1) q = (WET_TURN * q).yzx; q += 0.07 * sin(q.yzx * 4.1 + 1.3); ivec3 c = ivec3(floor(q)); vec3 h = wet_h(c, seed); float grow = smoothstep(h.z * 0.92, h.z * 0.92 + 0.3, much); if (grow <= 0.0) return vec4(0.0);
	vec3 m_ = WET_TURN * n; if (seed > 1) m_ = (WET_TURN * m_).yzx; m_ = normalize(m_);
	float r = mix(0.22, 0.47, h.x * h.x) * (0.6 + 0.4 * grow); vec3 d = fract(q) - 0.5 - (h.yzx - 0.5) * (1.0 - 2.0 * r) * 0.95; float high = dot(d, m_); vec3 t = d - m_ * high, a_ = normalize(h - 0.5 + vec3(1e-3)); a_ -= m_ * dot(a_, m_); float al = dot(t, a_);
	float m2 = dot(t, t) + (0.9 * h.y) * al * al, cut = r * r - high * high; if (cut <= 0.0 || m2 > cut) return vec4(0.0); cut = sqrt(cut); float e = sqrt(m2) / cut; float aa = clamp(1.6 * px / side / cut, 0.03, 0.9);
	vec3 o = t / max(length(t), 1e-4) * e * (0.25 + 1.1 * e * e); if (seed > 1) o = transpose(WET_TURN) * (transpose(WET_TURN) * o.zxy); else o = transpose(WET_TURN) * o; return vec4(o, smoothstep(1.0, 1.0 - aa, e)) * fine;
}
// threads of running water on what stands steep: lanes that wander a little, each with drops that stick, let go and run
vec4 wet_run(vec3 p, vec3 n, vec3 up, float much, float px) {
	const float W = 0.040; float steep = 1.0 - abs(dot(n, up)); float fine = smoothstep(0.35, 0.14, px / W) * smoothstep(0.25, 0.5, steep); if (fine <= 0.0 || much <= 0.02) return vec4(0.0);
	float y = dot(p, up); vec3 f = p - up * y; ivec3 c = ivec3(floor(f / W)); vec3 h = wet_h(c, 9), h2 = wet_h(c, 10); if (h.z > much * 0.85) return vec4(0.0);
	vec3 side = normalize(cross(up, n) + vec3(1e-5)); float bend = 0.16 * sin(y * 21.0 + h.x * 30.0) + 0.09 * sin(y * 57.0 + h.y * 30.0), x = dot(fract(f / W) - 0.5 - (h - 0.5) * 0.3, side) + bend * 0.8;
	float long_ = mix(0.35, 0.9, h2.x), v = mix(0.05, 0.20, h2.y), t = rain_k.y * v / long_ + h2.z, go = t + 0.10 * sin(6.2832 * t) + 0.035 * sin(6.2832 * 3.0 * t), s = fract(y / long_ + go), wide = 0.15 * (0.6 + 0.7 * h.y);      // s: 0 at the head, up the trail to 1 (it sticks, and lets go)
	float yd = s * long_ / W, r2 = (x * x) / (wide * wide) + pow((yd - 0.22) / (yd > 0.22 ? 0.34 : 0.20), 2.0); vec4 o = vec4(0.0);
	if (r2 < 1.0) { float e = sqrt(r2); o = vec4((side * x / wide + up * (yd - 0.22) * 2.0) * (0.5 + 0.9 * e * e), smoothstep(1.0, 0.75, e)); }
	else { float tw = wide * (0.28 + 0.24 * h2.z) * (1.0 - 0.5 * s), a = smoothstep(1.0, 0.5, abs(x) / tw) * step(0.3, yd) * (1.0 - smoothstep(0.35, 0.95, s)); o = vec4(side * clamp(x / tw, -1.0, 1.0) * 0.95, a * 0.50); }      // (the thread it leaves, soon broken)
	return o * fine;
}
// OUT OF THE SEA the sky lights a thing and lies mirrored in it, no longer the water. wet_sky: what lies in a mirror that looks toward r (the sky above, the sea's dark face below); wet_fill: the light on a face that looks n (up 0..1),
// over the scene's own ambient, as w_fill_here gives it under water
#ifdef WET
vec3 wet_sky(vec3 r) { return sky_dome_nits(normalize(vec3(r.x, abs(r.y) + 0.02, r.z))) * mix(0.22, 1.0, smoothstep(-0.10, 0.06, r.y)); }
vec3 wet_light(vec3 n, float up) { vec3 zen = sky_dome_nits(vec3(0.0, 1.0, 0.0)), by = sky_dome_nits(normalize(vec3(n.x, 0.5, n.z))); vec3 l = mix(by * 0.24, mix(by, zen, up), up); return sky_on_white(l, 0.65); }      // (the eye takes a grey sky for white: lit by its full blue the ship's orange turned mustard. How bright it counts is sky_white's: by plain luminance her white seats were black under the lavender sky of the blue hour, ships thread, 2 Jan)
vec3 wet_fill(vec3 n, float up) { return wet_light(n, up) / max(water_amb_ref, vec3(1e-9)); }
// what lies under the line has the sky's light too where it is looked at from the air (the sea takes its share in look/sea_top); looked at from below it has the water's, as before. k: 1 = over the line
float wet_air(float k, vec3 p, vec3 eye) { return max(k, smoothstep(-0.05, 0.10, eye.y - wet_sea_y(p))); }
#endif
// A thing that bends as it moves (the girl, her hair) has no box of cells: how wet it is is one number for all of it, and its beads lie on its sheet
uniform float wet_sheet = 0.0;      // m of skin for the whole width of the sheet
// the bright spot every drop wears on its shoulder: the top of the sky, mirrored where the drop leans that way (N, V in the world)
#ifdef WET
vec3 wet_glint(vec3 N, vec3 V) { return sky_dome_nits(vec3(0.0, 1.0, 0.0)) * 0.75 * smoothstep(0.86, 0.97, dot(N, normalize(vec3(-V.x * 0.55, 0.80, -V.z * 0.55)))); }
#endif
// THE SHEET a wave leaves (2 Jan, second go; Gary: "Jittery and doesn't look right"): one smooth skin of water. Nothing in it is finer than a finger: it is drawn out downward, its edge lets go in long soft tongues, and it moves slowly.
// s: how thick (look/wet_body.glsl). rgb = the lean of its skin, a = is it here. Photographs: a hull as the wave falls off it, water on car paint. Judging only.
float wet_n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); ivec3 c = ivec3(int(i.x), int(i.y), 7); return mix(mix(wet_h(c, 3).x, wet_h(c + ivec3(1, 0, 0), 3).x, f.x), mix(wet_h(c + ivec3(0, 1, 0), 3).x, wet_h(c + ivec3(1, 1, 0), 3).x, f.x), f.y); }
vec4 wet_film(vec3 p, vec3 n, vec3 up, float s, float px) {
	if (s <= 0.04) return vec4(0.0); vec3 side = cross(up, n); float flat_ = length(side); side = flat_ > 0.05 ? side / flat_ : vec3(1.0, 0.0, 0.0); vec3 down = normalize(cross(side, n) + vec3(1e-5)); down *= dot(down, up) > 0.0 ? -1.0 : 1.0;      // (along the skin)
	vec3 f = p - up * dot(p, up); float x = dot(f, abs(side.x) > abs(side.z) ? vec3(1.0, 0.0, 0.45) : vec3(0.45, 0.0, 1.0)), y = dot(p, up);      // (two readings, by the way the skin looks; the sheet hides where they meet)
	float tear = wet_n(vec2(x / 0.075, y / 0.50)), here = smoothstep(0.0, 0.18, s - (0.08 + 0.26 * tear)); if (here <= 0.0) return vec4(0.0);
	float fine = smoothstep(0.03, 0.006, px) * clamp(flat_ * 1.5, 0.25, 1.0); vec2 q = vec2(x / 0.065, (y + rain_k.y * 0.20) / 0.42), e = vec2(0.2, 0.0); float a = wet_n(q);
	return vec4((side * (wet_n(q + e) - a) * 2.0 * s + down * here * (1.0 - here) * 1.4) * fine, here);
}
// WHAT RUNS OUT OF STONE: a sea rock just after a wave is dark and shiny all over, and out of its cracks and off its ledges run threads of white water, broad at first, gone after a few seconds (photographs: Porto Moniz, Madeira, Dietmar Rabich, CC BY-SA 4.0).
// s: the sheet; deep_: how much of a hollow this is (0 .. 1). How white it is here
float wet_stream(vec3 p, vec3 n, vec3 up, float s, float deep_, float px) {
	float steep = smoothstep(0.25, 0.65, length(cross(up, n))), much = smoothstep(0.16, 0.62, s) * steep; if (much <= 0.0) return 0.0;
	vec3 f = p - up * dot(p, up), side = cross(up, n); float x = dot(f, abs(side.x) > abs(side.z) ? vec3(1.0, 0.0, 0.45) : vec3(0.45, 0.0, 1.0)), y = dot(p, up); x += 0.030 * sin(y * 8.0 + x * 5.0) + 0.012 * sin(y * 23.0 + 2.0);
	float lane = 0.6 * wet_n(vec2(x / 0.050, y / 1.50)) + 0.4 * wet_n(vec2(x / 0.011 + 5.0, y / 1.10)) + 0.25 * deep_, at = 0.92 - 0.30 * much, thread = smoothstep(at, at + 0.22, lane);
	float t = rain_k.y * 0.90, close_ = smoothstep(0.009, 0.003, px), fall = mix(0.5, 0.6 * wet_n(vec2(x / 0.011, (y + t) / 0.16)) + 0.4 * wet_n(vec2(x / 0.005 + 3.0, (y + t * 1.25) / 0.07)), close_);      // (water torn white by its fall: fine strands, never a whole white band)
	return thread * smoothstep(0.62 - 0.45 * thread, 0.95 - 0.35 * thread, fall + 0.12) * much;
}
struct WetSkin { vec3 lean; float film; float bead; float held; float deep; float edge; float sheet; };
// p, n, up in the thing's own axes; thirsty: 0 lacquer, glass, metal .. 1 cloth, stone, sand; px: m of skin in a pixel
WetSkin wet_skin(vec3 p, vec3 n, vec3 up, float thirsty, float px) {
	WetSkin o; vec3 w = wet_here(p, n); float beads = (1.0 - thirsty) * (1.0 - 0.55 * smoothstep(0.5, 1.6, w.y)); vec4 a = wet_bead(p, n, 0.0058, w.x * beads * 1.9, 0, px), b = wet_bead(p, n, 0.0125, w.x * beads * 1.35, 1, px), c = wet_bead(p, n, 0.026, w.x * beads * 0.8, 2, px), e = wet_bead(p, n, 0.052, (w.x * 0.60 + 0.2 * w.y) * beads * smoothstep(0.1, 0.8, dot(n, up)), 3, px), r = wet_run(p, n, up, min(w.y * 0.8 + 0.12 * w.x, 1.0) * (1.0 - 0.7 * thirsty), px);
	vec4 m = a; if (b.a > 0.0) m = b; if (c.a > 0.0) m = c; if (e.a > 0.0) m = e; if (r.a > m.a * 0.8) m = r; vec4 f = thirsty > 0.9 ? vec4(0.0) : wet_film(p, n, up, w.z, px); m *= 1.0 - f.a; o.lean = m.rgb * m.a + f.rgb * f.a * 0.5; o.bead = m.a; o.edge = clamp(length(m.rgb) / 1.35, 0.0, 1.0) * m.a; o.held = w.x; o.deep = w.x * thirsty;
	// rain that strikes a wet top: rings in the film, seen on what lies level
	o.sheet = thirsty > 0.9 ? w.z : f.a; o.film = max(max(m.a, f.a), max(thirsty * smoothstep(0.55, 1.0, w.x) * 0.75, smoothstep(0.25, 1.1, w.y) * 0.85)); return o;
}
// beads on a sheet: uv times wet_sheet is metres; the lean comes back along the sheet (x, y), a the bead
vec4 wet_sheet_beads(vec2 uv, float much, float px, float big) {      // big: how large the beads are
	vec3 p = vec3(uv * wet_sheet / big, 0.0), n = vec3(0.0, 0.0, 1.0); px /= big; vec4 a = wet_bead(p, n, 0.0050, much, 0, px), b = wet_bead(p, n, 0.0095, much * 0.8, 1, px), c = wet_bead(p, n, 0.018, much * 0.45 * step(0.9, big), 2, px); return c.a > 0.0 ? c : b.a > 0.0 ? b : a;
}
#ifdef WET_GLASS
// drops and threads on clear glass, added over what is seen through it: rgb = nits, a = how much of what lies behind they hide. A drop is a strong lens: the whole sky lies in its foot and the dark sea in its head (the photograph of a
// car window in the evening sun shows it in every drop). V: the line of sight; n: out of the glass; M: its own axes in the world. In a dry ball, or under water, nothing at all.
vec4 wet_glass(vec3 p, vec3 n, mat3 M, vec3 V, float px) {
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) * M); WetSkin q = wet_skin(p, n, up, 0.0, px); q.bead *= mix(0.60, 1.0, smoothstep(0.2, 0.7, q.edge)); q.bead = max(q.bead, q.sheet * clamp(0.05 + 0.8 * length(q.lean), 0.0, 0.6)); if (q.bead <= 0.003) return vec4(0.0);      // (a whole sheet on glass is seen only by its rim and its small waves)
	vec3 l = M * q.lean, d = normalize(V - l * 1.15), N = normalize(M * n + l); if (dot(N, V) > 0.0) N = -N; vec3 r = reflect(V, N); float f = 0.02 + 0.98 * pow(1.0 - clamp(-dot(N, V), 0.0, 1.0), 5.0);
	vec3 low = sky_dome_nits(normalize(vec3(d.x, 0.15, d.z))) * 0.16, thru = mix(low, sky_dome_nits(normalize(vec3(d.x, abs(d.y) + 0.02, d.z))), smoothstep(-0.10, 0.10, d.y)) * (1.0 - 0.65 * smoothstep(0.62, 1.0, q.edge));
	vec3 back = sky_dome_nits(normalize(vec3(r.x, abs(r.y) + 0.02, r.z))) * mix(0.2, 1.0, smoothstep(-0.1, 0.06, r.y)); float a = q.bead * 0.88; return vec4(thru * (1.0 - f) * a + (back * f + wet_glint(N, V)) * q.bead, a);
}
#endif
#endif
