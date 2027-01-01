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
uniform vec3 wet_org = vec3(0.0);      // the box's corner, m, in the thing's own axes
uniform vec3 wet_inv = vec3(0.0);      // 1 / its size
// held water, running water, minutes since the sea was over it
vec3 wet_here(vec3 p, vec3 n) { vec4 t = textureLod(wet_tex, (p + n * 0.012 - wet_org) * wet_inv, 0.0); return t.a > 0.02 ? t.rgb / t.a : vec3(0.0, 0.0, 9.0); }
vec3 wet_h(ivec3 c, int s) { return rain_h3(c.x + 17 * s, c.y * 31 + c.z, c.z * 7 + s); }
// one size of bead: cube side m. rgb = slope of the water's skin (away from the thing's own), a = how much of a bead is here
vec4 wet_bead(vec3 p, vec3 n, float side, float much, int seed, float px) {
	float fine = smoothstep(0.42, 0.16, px / side); if (fine <= 0.0 || much <= 0.0) return vec4(0.0);
	vec3 q = p / side + float(seed) * 3.7; ivec3 c = ivec3(floor(q)); vec3 h = wet_h(c, seed); float grow = smoothstep(h.z * 0.95, h.z * 0.95 + 0.28, much); if (grow <= 0.0) return vec4(0.0);
	vec3 d = fract(q) - 0.5 - (h - 0.5) * 0.34; float high = dot(d, n); vec3 t = d - n * high; float m = length(t), r = 0.33 * (0.55 + 0.45 * grow); r *= 1.0 + 0.16 * sin(7.0 * t.x / 0.3 + h.x * 40.0) * sin(6.0 * t.z / 0.3 + 5.0 * t.y / 0.3 + h.y * 40.0);      // (no drop on paint is a true circle)
	float cut = r * r - high * high; if (cut <= 0.0) return vec4(0.0); cut = sqrt(cut); float e = m / cut; if (e > 1.0) return vec4(0.0); float aa = clamp(px / side / cut, 0.02, 0.9);
	return vec4(t / max(m, 1e-4) * e * (0.35 + 1.15 * e * e), smoothstep(1.0, 1.0 - aa, e)) * vec4(vec3(1.0), 1.0) * fine;
}
// threads of running water on what stands steep: lanes that wander a little, each with drops that stick, let go and run
vec4 wet_run(vec3 p, vec3 n, vec3 up, float much, float px) {
	const float W = 0.055; float steep = 1.0 - abs(dot(n, up)); float fine = smoothstep(0.35, 0.14, px / W) * smoothstep(0.25, 0.5, steep); if (fine <= 0.0 || much <= 0.02) return vec4(0.0);
	float y = dot(p, up); vec3 f = p - up * y; ivec3 c = ivec3(floor(f / W)); vec3 h = wet_h(c, 9), h2 = wet_h(c, 10); if (h.z > much * 0.9) return vec4(0.0);
	vec3 side = normalize(cross(up, n) + vec3(1e-5)); float bend = 0.16 * sin(y * 21.0 + h.x * 30.0) + 0.09 * sin(y * 57.0 + h.y * 30.0), x = dot(fract(f / W) - 0.5 - (h - 0.5) * 0.3, side) + bend * 0.8;
	float long_ = mix(0.35, 0.9, h2.x), v = mix(0.05, 0.20, h2.y), t = rain_k.y * v / long_ + h2.z, go = t + 0.10 * sin(6.2832 * t) + 0.035 * sin(6.2832 * 3.0 * t), s = fract(y / long_ + go), wide = 0.13 * (0.7 + 0.6 * h.y);      // s: 0 at the head, up the trail to 1 (it sticks, and lets go)
	float yd = s * long_ / W, r2 = (x * x) / (wide * wide) + pow((yd - 0.22) / (yd > 0.22 ? 0.34 : 0.20), 2.0); vec4 o = vec4(0.0);
	if (r2 < 1.0) { float e = sqrt(r2); o = vec4((side * x / wide + up * (yd - 0.22) * 2.0) * (0.5 + 0.9 * e * e), smoothstep(1.0, 0.75, e)); }
	else { float tw = wide * 0.42 * (1.0 - 0.6 * s), a = smoothstep(1.0, 0.5, abs(x) / tw) * step(0.3, yd) * (1.0 - smoothstep(0.35, 0.95, s)); o = vec4(side * clamp(x / tw, -1.0, 1.0) * 0.55, a * 0.65); }      // (the thread it leaves, soon broken)
	return o * fine;
}
struct WetSkin { vec3 lean; float film; float bead; float held; float deep; };
// p, n, up in the thing's own axes; thirsty: 0 lacquer, glass, metal .. 1 cloth, stone, sand; px: m of skin in a pixel
WetSkin wet_skin(vec3 p, vec3 n, vec3 up, float thirsty, float px) {
	WetSkin o; vec3 w = wet_here(p, n); float beads = (1.0 - thirsty) * (1.0 - 0.55 * smoothstep(0.5, 1.6, w.y)); vec4 a = wet_bead(p, n, 0.0095, w.x * beads, 1, px), b = wet_bead(p, n, 0.021, w.x * beads * 0.85, 2, px), c = wet_bead(p, n, 0.042, (w.x * 0.45 + 0.25 * w.y) * beads * smoothstep(0.35, 0.8, dot(n, up)), 3, px), r = wet_run(p, n, up, min(w.y * 0.8 + 0.12 * w.x, 1.0) * (1.0 - 0.7 * thirsty), px);
	vec4 m = a; if (b.a > m.a) m = b; if (c.a > m.a) m = c; if (r.a > m.a * 0.8) m = r; o.lean = m.rgb * m.a; o.bead = m.a; o.held = w.x; o.deep = w.x * thirsty;
	// rain that strikes a wet top: rings in the film, seen on what lies level
	o.film = max(m.a, max(thirsty * smoothstep(0.55, 1.0, w.x) * 0.75, smoothstep(0.25, 1.1, w.y) * 0.85)); return o;
}
#endif
