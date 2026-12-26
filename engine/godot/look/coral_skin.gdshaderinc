// Coral skin 0.1.0 (hero corals thread, 24 Dec 2026): how a coral answers light, by what it is made of. Until now every coral, rock and shell wore one matt skin; with the colour taken out a soft coral,
// a stony one, a sea fan and a sponge could not be told apart (study of Abzu, Kena and Subnautica, plans/look/subnautica2_dec23/POLISH.md line 6).
// It changes light only: no pattern, no texture, no colour of its own, so nothing here can turn into noise.
//   1 stone  a thin living film on limestone: the light stops where it stops, a crisp edge between lit and shade
//   2 flesh  soft corals, leathers: slime over jelly. Light creeps round and through it, and its wet skin shows a broad soft highlight and the bright water at its rim
//   3 fan    horn twigs a few mm thick: the sun behind one comes through it
//   4 sponge a felt of fine spikes: no highlight, dim where you look straight at it and pale along its outline
// skin_kind is set per drawn piece (world_dress/dress_cell.gd, reef_cell.gd; the kinds are in world_dress/coral_skin.gd). 0 = as before, bit for bit.
instance uniform float skin_kind = 0.0;
uniform float skin_k : hint_range(0.0, 2.0) = 1.0;      // how strong the wet and felt parts are

uniform float skin_slime = 1.0;      // 0 = a program for corals without slime (kind 2 is never drawn with it): 400 of a hard coral's 11,400 instructions were the highlight of a film it does not wear (world_dress/reef_cell.gd)

bool skin_is(float k) { return !(k == 2.0 && skin_slime == 0.0) && abs(skin_kind - k) < 0.5; }

// The share of the sun this skin takes at n.l = nl; `today` = the style's own law
float skin_nl(float nl, float today) {
	if (skin_is(1.0)) { float s = clamp(nl, 0.0, 1.0); return mix(s, 0.86 * smoothstep(-0.02, 0.50, nl), 0.6); }      // rough limestone throws light back evenly up to its edge (Oren and Nayar), so its lit side is flat and its shade starts at once
	if (skin_is(2.0)) return clamp((nl + 0.32) / 1.32, 0.0, 1.0) * 0.94;
	return today;
}

// Light that comes through from the far side, already in the paint's own deep colour (c = the paint): what passes a thin skin has met its pigment twice
vec3 skin_through(float nl, vec3 c) {
	float k = skin_is(3.0) ? 0.60 * clamp(0.10 - nl, 0.0, 1.0) : skin_is(2.0) ? 0.20 * clamp(0.10 - nl, 0.0, 1.0) : 0.0;
	return k * c / max(max(c.r, max(c.g, c.b)), 1e-3);
}

// The wet film's highlight of the sun (GGX): wide enough to stay a soft patch on a finger and never a spark; x light / PI
// turn = skin_turn(n): how much the skin turns inside one pixel. A highlight narrower than that would blink as the swimmer moves, so it widens and dims by the same measure (Tokuyoshi and Kaplanyan 2019)
float skin_turn(vec3 n) { vec3 x = dFdx(n), y = dFdy(n); return skin_is(2.0) ? min(0.5 * (dot(x, x) + dot(y, y)), 0.25) : 0.0; }
float skin_wet(vec3 n, vec3 l, vec3 v, float turn) {
	if (!skin_is(2.0)) return 0.0;
	float d = max(dot(n, normalize(l + v)), 0.0), a = 0.045 + turn, q = d * d * (a - 1.0) + 1.0, b = 0.010 + turn, p = d * d * (b - 1.0) + 1.0;      // roughness^4: the slime's body 0.46, its film 0.32
	return skin_k * (0.040 * a / (q * q) + 0.012 * b / (p * p)) * smoothstep(0.0, 0.25, dot(n, l));
}

// Seen against the eye: x = how much of the water's own light the outline throws back, y = how much paint is left
vec2 skin_rim(float nv) {
	float e = 1.0 - clamp(nv, 0.0, 1.0);
	if (skin_is(2.0)) return vec2(skin_k * 0.16 * e * e * e * e, 1.0);
	if (skin_is(4.0)) return vec2(skin_k * 0.60 * e * e, mix(0.66, 1.0, e));
	return vec2(0.0, 1.0);
}

// The bright round window of sky overhead, seen in the slime: x water's own light. n, v, up in one space
float skin_window(vec3 n, vec3 v, vec3 up, float turn) {
	if (!skin_is(2.0)) return 0.0;
	float f = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	return skin_k / (1.0 + 12.0 * turn) * smoothstep(0.55 - turn, 0.85 + turn, dot(reflect(-v, n), up)) * (0.10 + 0.50 * f * f * f);
}

// Under slime the paint is deeper, as any wet thing is
vec3 skin_paint(vec3 c) { return skin_is(2.0) ? c * mix(vec3(1.0), c / max(max(c.r, max(c.g, c.b)), 1e-3), 0.20) * 0.95 : c; }

// A soft rim of light on hard corals too (garden thread's trial beside the Nemo stills, 25 Dec 2026: every outline there is pale): the fine bodies standing on the skin catch the light along the outline.
// Not on a sea fan: its twigs are all outline and would glow. ao = the screen's shade, 1 = open
uniform float velvet_edge : hint_range(0.0, 3.0) = 1.2;
float velvet_rim(float nv, float ao) { return skin_is(3.0) ? 0.0 : velvet_edge * pow(1.0 - clamp(nv, 0.0, 1.0), 2.2) * ao; }
