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

bool skin_is(float k) { return abs(skin_kind - k) < 0.5; }

// The share of the sun this skin takes at n.l = nl; `today` = the style's own law
float skin_nl(float nl, float today) {
	if (skin_is(1.0)) return clamp((nl + 0.04) / 1.04, 0.0, 1.0);
	if (skin_is(2.0)) return clamp((nl + 0.45) / 1.45, 0.0, 1.0) * 0.92;
	return today;
}

// Light that comes through from the far side, already in the paint's own deep colour (c = the paint): what passes a thin skin has met its pigment twice
vec3 skin_through(float nl, vec3 c) {
	float k = skin_is(3.0) ? 0.60 * clamp(0.10 - nl, 0.0, 1.0) : skin_is(2.0) ? 0.35 * clamp(0.10 - nl, 0.0, 1.0) : 0.0;
	return k * c / max(max(c.r, max(c.g, c.b)), 1e-3);
}

// The wet film's highlight of the sun (GGX): wide enough to stay a soft patch on a finger and never a spark; x light / PI
float skin_wet(vec3 n, vec3 l, vec3 v) {
	if (!skin_is(2.0)) return 0.0;
	float a = 0.045, d = max(dot(n, normalize(l + v)), 0.0), q = d * d * (a - 1.0) + 1.0;      // a = roughness^4: roughness 0.46
	return skin_k * 0.040 * a / (q * q) * smoothstep(0.0, 0.25, dot(n, l));
}

// Seen against the eye: x = how much of the water's own light the outline throws back, y = how much paint is left
vec2 skin_rim(float nv) {
	float e = 1.0 - clamp(nv, 0.0, 1.0);
	if (skin_is(2.0)) return vec2(skin_k * 0.16 * e * e * e * e, 1.0);
	if (skin_is(4.0)) return vec2(skin_k * 0.26 * e * e, mix(0.72, 1.0, e));
	return vec2(0.0, 1.0);
}

// Under slime the paint is deeper, as any wet thing is
vec3 skin_paint(vec3 c) { return skin_is(2.0) ? c * mix(vec3(1.0), c / max(max(c.r, max(c.g, c.b)), 1e-3), 0.45) * 0.95 : c; }
