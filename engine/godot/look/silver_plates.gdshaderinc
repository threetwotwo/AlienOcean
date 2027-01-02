// THE PLATES IN A SILVER FISH'S SKIN 0.1.0 (2 Jan 2027; Gary: "10/10 silver fish", "needs to be more silver/metallic"): one text for the fish close by, in a school (fish/creature_school) and far off
// (fish/far_fish). The numbers and the reasons are the close fish thread's, found on his photo of bigeye trevallies and six others. Until now the far fish had a silver of its own, last touched on 1 Jan: as
// a school came near its sergeant majors turned from blue grey to silver (tests/run_far_belong.sh L10, L11).
#ifndef SILVER_PLATES
#define SILVER_PLATES
#include "res://look/creature_light.gdshaderinc"
const vec3 PLATE_LUMA = vec3(0.2126, 0.7152, 0.0722);
const float COVER_CLEAR = 0.75;      // (a coat whose strongest colour is as light as this hides nothing of the plates under it: black hides them, blue is the plates themselves)
const float BLUE_PLATES = 0.5;      // (a blue grey cheek, a bluefin's blue scales: how much of their blue the plates' mirror keeps)
const float BELLY_PLATES = -0.3;      // (the plates in a belly lean up the more, the further its skin turns under: the lightest part of a silver fish in open water, under a side of dark steel; Gary's school photo, L 59 belly, 46 side, 53 back)
const vec3 PLATE_CAST = vec3(0.92, 1.03, 0.93);      // (what the plates throw back of a plain grey light: the garden's finish turns a plain grey to lavender, and no silver fish on any photo has a above 0, 2 Jan)
const float GREY_LEVEL = 0.45;      // (silver_grey: how much of it where the plates look level or up: a flank keeps some of the blue around it, a belly is the palest and least coloured part of every silver fish)
// how much of a pigment lies over them: yellow, orange and red take the blue. A fish's blue is no pigment, it is the plates themselves
float plate_dye(vec3 c) { return smoothstep(0.4, 0.8, 1.0 - c.b / max(max(c.r, c.g), 1e-3)); }
float plate_open(vec3 c) { return max(c.r, max(c.g, c.b)); }
float plate_tint(vec3 c) { return smoothstep(0.35, 0.55, 1.0 - min(c.r, min(c.g, c.b)) / max(plate_open(c), 1e-3)); }
// the share of a mirror in a coat c whose map says m
float plate_share(float m, float much, float dye, vec3 c) { return clamp(m * mix(min(much, 1.0), much, smoothstep(0.08, 0.3, m) * (1.0 - dye)), 0.0, 1.0) * smoothstep(0.02, 0.2, dot(c, PLATE_LUMA)); }
// the colour they mirror in, and what light they scatter
vec3 plate_mirror(vec3 c, float dye, float tint, float plain) { return mix(c, vec3(dot(c, PLATE_LUMA)), plain * (1.0 - dye) * (1.0 - BLUE_PLATES * tint)); }
vec3 plate_scatter(vec3 c, float sv, float dye, float tint, float keep) { return mix(c, dot(c, PLATE_LUMA) * PLATE_CAST, smoothstep(0.0, 0.4, sv) * (1.0 - tint)) * (1.0 - sv * (1.0 - keep) * (1.0 - 0.5 * dye)); }
// what they show of the water they face, greyed; up: how far up that look goes
vec3 plate_grey(vec3 env, float grey, float up) { return mix(env, dot(env, PLATE_LUMA) * PLATE_CAST, grey * mix(1.0, GREY_LEVEL, smoothstep(-0.3, 0.3, up))); }
// the light from above on them, at p
vec3 plate_lit(vec3 p) {
	float z = max(water_y - p.y, 0.0); vec3 up = vec3(0.0, 1.0, 0.0), bx = w_box_radiance(p, up);
	vec3 lit = bx.x >= 0.0 ? bx : p.y < water_y ? water_es0 * water_sun_in * wl_Td(z) * water_roof / PI * creature_share(up, z) + creature_fill_veiled(z, 1.0) : water_amb_ref;
	return mix(lit, dot(lit, PLATE_LUMA) * PLATE_CAST, 0.7);
}
// which way they face under a skin that faces n (world), turned to the eye (vw: the way to it); stand: how upright they stand in a back (shine_shape.z)
vec3 plate_face(vec3 n, vec3 vw, float stand) { vec3 s = normalize(n * vec3(1.0, n.y < 0.0 ? BELLY_PLATES : 1.0 - stand, 1.0)); return dot(s, vw) < 0.0 ? -s : s; }
// How much of it they throw to the eye: it comes in through a window over the fish, wide as far as the surface lets it through (41 degrees over the level line), and as bright from every side. How far a plate
// has to lean further up to throw some of it to the eye is the same whichever way the fish heads; laid out from the eye's own side only, a fish that turned or came head-on was a matt grey (Gary, 2 Jan)
// (and above it the band ends: toward the back the plates lie under ever more pigment, and the top of every trevally on the photos is dark over its bright band)
// leaning: a plate with its own lean, face: the form's. wide, spread, broad: shine_shape.x, shine_spread, shine_wide
float plate_throw(vec3 leaning, vec3 face, vec3 vw, float wide, float spread, float broad) {
	const float WINDOW = 0.6, ZENITH = 0.9;
	float w2 = wide * wide, wide2 = w2 + spread * spread, e = asin(clamp(reflect(-vw, leaning).y, -1.0, 1.0)), a = 0.5 * (max(WINDOW - e, 0.0) + max(e - ZENITH, 0.0)), b = 0.5 * max(WINDOW - asin(clamp(reflect(-vw, face).y, -1.0, 1.0)), 0.0);
	return w2 / wide2 * exp(-a * a / wide2) + broad * exp(-4.0 * b * b);
}
// its colour and strength on the way back through the coat: mir the mirror's colour, through: the share that comes through pigment (shine_shape.w; only over plates that are there: a red squirrelfish has next to
// none, and went pink). A dark back's pigment lies over its plates and takes the light twice: without that a bluefin's blue green back went pale
vec3 plate_back(vec3 mir, float open_, float sv, float dye, float through) {
	return max(sv, through * smoothstep(0.08, 0.45, sv)) * mix(mir / max(plate_open(mir), 1e-3), vec3(1.0), mix(0.35, 0.8, sv) * (1.0 - dye)) * min(open_ / COVER_CLEAR, 1.0);
}
#endif
