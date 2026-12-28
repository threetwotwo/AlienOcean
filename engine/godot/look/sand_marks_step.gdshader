// SAND MARKS, ONE STEP 0.1.0 (28 Dec 2026, sand thread): sand that has been touched. Ported from the Unreal era's sand lab (project files seabed/held/sand_lab_v31.py, seabed_sand v54;
// numpy twin seabed/plans/hero_model/bed.py) and its design (plans/better_sand/DESIGN.md: "ONE field every creature writes into ... stores only the DIFFERENCE from the grown floor").
// Drawn into an RGBA16F atlas of tiles (adapters/godot/sand_marks.gd), two pictures that read each other, only while something moves the sand and then twice a second.
//   R  mm the sand stands over (rim) or under (pit) the floor as it was grown      G  0..1 how freshly turned it is; 2 + mm: a body lies on it, and so much of it stands inside the body
//   B  mm of sand in the water over this spot, on its way down                     A  R smoothed over about 3 cm: how deep a spot lies among its neighbours
// What is taken is put, cell by cell: sand inside a body is passed on outward, a stride a pass, until it lies beside it (so any number of fingers may overlap); no sand runs in under a body that
// lies there; a blow lifts sand that comes down again; slopes over the angle of rest run out.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://look/sand_marks_layout.gdshaderinc"
#define MOST 32
uniform sampler2D was : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;      // 64 x 64 random numbers
uniform ivec2 corner;             // the tile's first texel in the atlas
uniform ivec2 round_it[9];        // the first texels of the eight tiles round it and its own; -1: none there
uniform vec2 at0;                 // m, world x z of the tile's drawn corner
uniform float dt = 0.0;           // s of moving sand in this pass
uniform float beat = 0.0;         // s of healing in this pass (0 on most)
uniform float when = 0.0;         // passes drawn so far: another grain falls each time
uniform float fresh_start = 0.0;  // 1: a new tile, untouched
uniform int count = 0;
uniform vec4 pa[MOST];            // m in the tile: from x z, to x z
uniform vec4 pb[MOST];            // press: radius m, its middle over the floor at both ends mm, 0        blow: radius m, pit mm, lifted mm, 1 (2: it only comes down here, what was lifted elsewhere; 3: it is only taken, and lies on somebody's back)
uniform vec4 pc[MOST];            // blow: how wide it lands m, how far off x z m

float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float n2(vec2 p) { return textureLod(noise, p / 64.0, 0.0).r; }      // a value a unit, smooth between: read, not worked out (a third of this program was noise)
vec4 at(ivec2 q) {                // past the tile's own cells its neighbour's are read, so sand runs over the border as anywhere
	ivec2 t = ivec2(q.x < SM_GUTTER ? -1 : (q.x >= SM_TILE - SM_GUTTER ? 1 : 0), q.y < SM_GUTTER ? -1 : (q.y >= SM_TILE - SM_GUTTER ? 1 : 0)), c = round_it[t.y * 3 + t.x + 4];
	return c.x >= 0 ? texelFetch(was, c + q - t * (SM_TILE - 2 * SM_GUTTER), 0) : texelFetch(was, corner + clamp(q, ivec2(0), ivec2(SM_TILE - 1)), 0);
}
#define AT(o) (deep ? texelFetch(was, corner + q + (o), 0) : at(q + (o)))      // most cells lie far enough inside their tile
float share(vec2 w) { return 0.055 + 0.07 * n2(w / 0.012); }      // of the sand inside a body, to each of the eight cells a stride away; the same number from both ends, so nothing is lost
#define STRIDE 5
// sand moves in whole grains of 1/64 mm: a 16 bit picture holds those exactly down to 3 cm, thinner flows were rounded away in it (4 % of all that was moved, 28 Dec). round() is the same both ways, so what one cell gives the other gets
float grain(float mm) { return round(mm * 64.0) / 64.0; }

void fragment() {
	ivec2 q = ivec2(FRAGCOORD.xy) - corner; bool deep = all(greaterThanEqual(q, ivec2(SM_GUTTER + 6))) && all(lessThan(q, ivec2(SM_TILE - SM_GUTTER - 6))); vec4 s = AT(ivec2(0));
	if (fresh_start > 0.5) { s = vec4(0.0); }
	else {
		// sand steeper than its angle of rest runs out, as much as its neighbour takes in; damp grains hold a little better here than there, so a rim breaks unevenly
		float run = clamp(dt * 120.0, 0.0, 1.0), dh = 0.0, moved = 0.0, mine = max(s.g - 2.0, 0.0); bool lies = s.g > 1.5; vec2 w = (vec2(q) + 0.5) * SM_CELL + at0;
		if (run > 0.0) for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
			if (i == 0 && j == 0) continue;
			float far = (i != 0 && j != 0) ? 1.41421 : 1.0; vec4 o = AT(ivec2(i, j));
			if (!lies && o.g < 1.5) {
				float d = o.r - s.r, hold = REPOSE * SM_CELL * 1000.0 * far * (0.80 + 0.18 * n2((w + 0.5 * SM_CELL * vec2(float(i), float(j))) / 0.011));
				float ex = grain(sign(d) * max(abs(d) - hold, 0.0) * (far > 1.2 ? 0.055 : 0.11) * run); dh += ex; moved += abs(ex);
			}
			float give = max(AT(ivec2(i, j) * STRIDE).g - 2.0, 0.0);
			if (give + mine > 0.0) { float sh = share(w + 0.5 * SM_CELL * float(STRIDE) * vec2(float(i), float(j))); dh += grain(give * sh) - grain(mine * sh); moved += give * sh; }
		}
		s.r += dh; s.g = max(min(s.g, 1.0), 0.7 * smoothstep(0.02, 0.25, moved));
		float down = min(floor(s.b * (1.0 - exp(-dt / FALL_S)) * 64.0 + fract(h2(vec2(q) * 1.37) + when * 0.618034)) / 64.0, s.b); s.b -= down; s.r += down; s.g = max(s.g, 0.45 * smoothstep(0.0, 0.03, down));      // (a thin fall comes as single grains, now here, now there)
		if (beat > 0.0) {      // the water works it flat again: small marks first, all of it in some minutes; pit and rim go alike, so nothing is lost
			float mean = 0.25 * (AT(ivec2(1, 0)).r + AT(-ivec2(1, 0)).r + AT(ivec2(0, 1)).r + AT(-ivec2(0, 1)).r);
			s.r += (mean - s.r) * 4.0 * SPREAD * beat / (SM_CELL * SM_CELL); s.r *= exp(-beat / HEAL_S); s.g *= exp(-beat / FRESH_S);
		}
	}
	vec2 p = (vec2(q) + 0.5 - float(SM_GUTTER)) * SM_CELL, wp = p + at0;
	float lid = 1e5;      // mm, the underside of whatever lies here
	for (int k = 0; k < count; k++) {
		vec4 a = pa[k], b = pb[k], c = pc[k]; vec2 ab = a.zw - a.xy, ap = p - a.xy; float u = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0); vec2 off = ap - ab * u; float d = length(off);
		if (b.w < 0.5) {
			float rr = b.x * b.x - d * d;
			if (rr > 0.0) lid = min(lid, mix(b.y, b.z, u) - sqrt(rr) * 1000.0);
		} else {
			float r2 = d * d / (b.x * b.x), lump = 0.55 + 0.9 * n2(wp / 0.016) * (0.6 + 0.8 * n2(wp / 0.0065 + 7.0));
			if (r2 < 9.0) { float g = exp(-r2), hat = (1.0 - r2) * g; if (b.w < 1.5 || b.w > 2.5) s.r -= grain(b.y * hat * mix(1.0, lump, step(hat, 0.0)) + b.z * g); s.g = max(s.g, smoothstep(0.02, 0.3, (b.y + b.z) * g)); }
			vec2 o = off - c.yz; float l2 = dot(o, o) / (c.x * c.x); if (l2 < 9.0 && b.w < 2.5) s.b += grain(b.z * (b.x * b.x) / (c.x * c.x) * exp(-l2) * lump);
		}
	}
	if (s.r > lid - 0.2) s.g = 2.0 + max(s.r - lid, 0.0);
	float soft = 0.25 * (AT(ivec2(6, 0)).a + AT(-ivec2(6, 0)).a + AT(ivec2(0, 6)).a + AT(-ivec2(0, 6)).a);
	s.a = fresh_start > 0.5 ? 0.0 : mix(soft, min(s.r, lid), 0.06);
	COLOR = s;
}
