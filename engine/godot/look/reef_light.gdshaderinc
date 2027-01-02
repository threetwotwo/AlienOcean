// Reef light 0.1.0 (water and light thread, 22 Dec 2026): the fill at a point of the lagoon as it really stands there: under a ledge, in an
// arch, beside a wall. Read from the grid of light points adapters/godot/reef_light.gd keeps round the eye (look/reef_light.glsl: rays
// through the real shapes, checked against path tracing in tests/test_reef_light.gd). It takes the place of Godot's SDFGI under water and
// of style A's explicit sand bounce (w_nemo_bounce, a stand-in for a GI bounce that was too weak). Past the grid, above water and with
// the switch off (AO_REEF_LIGHT=0) this is w_fill_ratio, the fill of open water. Include after water_physics.
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"      // the grid's place and size, and the light of the water itself
global uniform vec4 reef_light_rim;   // rows at its rim (-x, -z, +x, +z) that no light has reached yet: the open water's fill stands there
global uniform sampler3D reef_light_tex : filter_linear, repeat_disable;   // six facings (+x -x +y -y +z -z) as slices; irradiance / pi, nits; a = open
// The eye in deep shade (24 Dec, "shade_white" of a level's light): under a ledge most light comes up from the water and is far bluer than the sky's, so rose and mauve stone read navy
// there. 0 = as it falls; 1 = the shade keeps how bright it is and takes the hue of the light that comes down at this depth, which is what the eye holds for white.
// "shade_lift": an eye reads into shade where a film goes black. 0 = as it falls; .5 = a face that gets a ninth of the open light is seen as if it got a third. Light above the open water's stays. A place with its own grid opens the eye by
// the spot ("deep", place_lift) and does not take this lift on top.
#include "res://look/shader_numbers.gdshaderinc"
vec3 shade_eye(vec3 fr, float z) {
	if (reef_shade_white + reef_shade_lift <= 0.0 || z <= 0.0) return fr;
	const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
	vec3 amb = max(water_amb_ref, vec3(1e-9)), down = max(w_fill_at(z, 1.0), vec3(1e-9));
	float r = dot(fr * amb, Y) / dot(down, Y);
	return max(mix(fr, r * down / amb, reef_shade_white) * (reef_light_k.w > 0.0 ? 1.0 : pow(clamp(r, 0.02, 1.0), -reef_shade_lift)), vec3(2e-4));
}
// the ratio ALBEDO carries (light() divides the same number back out: keep it in a varying). p, n: world position and normal
vec3 w_fill_open(vec3 p, vec3 n, float z, float up) {
	vec3 fr = w_ratio_at(z, up);
	if (reef_light_org.w < 0.5 || z <= 0.0) return shade_eye(fr, z);
	float sp = reef_light_org.z, dy = reef_light_lay.y, nl = reef_light_lay.z; vec2 nx = vec2(textureSize(reef_light_tex, 0).xy);
	vec3 q = p + n * vec3(0.4 * sp, 0.25 * dy, 0.4 * sp);   // off the face, into the water it looks at
	vec3 g = vec3((q.xz - reef_light_org.xy) / sp + 0.5 * nx, (q.y - reef_light_lay.x) / dy + 0.5);
	vec2 e = min(g.xy - reef_light_rim.xy, nx - reef_light_rim.zw - g.xy);
	float k = smoothstep(1.5, 6.0, min(e.x, e.y)) * smoothstep(-2.0, -0.7, q.y - reef_light_lay.x) * smoothstep(0.0, 0.1, z);
	if (k <= 0.0) return shade_eye(fr, z);
	g.z = clamp(g.z, 0.5, nl - 0.5);
	vec3 w = n * n, El = vec3(0.0), dark = reef_light_k.w < 0.0 ? 0.35 * w_fill_at(z, up) : vec3(0.0);   // dark: no open point near (a crack narrower than the grid)
	for (int a = 0; a < 3; a++) {
		float f = float(a * 2) + (n[a] < 0.0 ? 1.0 : 0.0);
		vec4 t = textureLod(reef_light_tex, vec3(g.xy / nx, (g.z + f * nl) / (6.0 * nl)), 0.0);
		El += w[a] * mix(dark, t.rgb / max(t.a, 1e-3), smoothstep(0.0, 0.08, t.a));
	}
	El *= reef_light_k.rgb / max(water_amb_ref, vec3(1e-9));
	if (reef_light_k.w > 0.0) El *= place_lift(place_here(q), 1.0);
	return shade_eye(max(mix(fr, El, k), vec3(2e-4)), z);
}
vec3 w_fill_here(vec3 p, vec3 n, float z, float up) { return w_fill_open(p, n, z, up) * (school_at.w > 0.5 ? school_hue(school_sky(school_left(p), n.y)) : vec3(1.0)); }      // and what a school of thousands leaves of it
// In a place with its own grid: the light that comes from side n to the point p, as a share of open water's there; for what a material takes from the water beside its
// plain fill (a mirror flank, a rim, light through a thin blade). 1 where there is no such grid.
vec3 place_share(vec3 p, vec3 n) {
	if (reef_light_k.w < 0.0) return vec3(1.0);
	float z = max(water_y - p.y, 0.0), up = 0.5 + 0.5 * n.y; return w_fill_here(p, n, z, up) / max(w_ratio_at(z, up), vec3(1e-6));
}
// What a pale edge, a wet film or a mirror may take of the open water's light at this spot, never more than all of it: fr is what w_fill_here gave for the side the light comes from.
// Without it the sky's own white stood on her and on Atlas in the dark of a cave (1 Jan 2027)
vec3 w_sheen_here(vec3 fr, float z, float up) { return min(fr / max(shade_eye(w_ratio_at(z, up), z), vec3(1e-6)), vec3(1.0)); }      // (the open water seen by the same eye, so out there it is 1)
// How open the sea lies round this spot, 0 to 1. Sun that went round a shadow (scattered by the water, through cloth, skin or hair) comes from there: our looks give a shadowed side a fixed share of
// the sun, right under open water, but in a closed hall they shone with sun that never came in (Atlas flat white, her suit as by day). light(): at = mix(sun_att, at, v_sea)
float w_sea_round(vec3 here) { return smoothstep(0.15, 0.70, dot(here, vec3(0.2126, 0.7152, 0.0722))); }
// The same, asked of the place itself. `here` comes with the eye's opening in it ("deep", place_lift), so in the First Cave's hall it reads as open sea and a third of the sun stood on Atlas there (2 Jan 2027: flat
// white, 244 of 255; with this 210 and his form shows). Where there is no such grid: as above. Her suit, hair and pack still take the one above: their look in the cave is Gary's pick of 1 Jan, and this one turns her hair nearly black
float w_sea_at(vec3 p, vec3 here) { return w_sea_round(reef_light_k.w < 0.0 ? here : place_here(p)); }
// The light itself (nits per unit albedo) from the six sides of one point, +x -x +y -y +z -z, for a body small beside the grid's steps: worked out at its corners (vertex()), mixed pixel by pixel
// with place_light_of. Asking place_share itself again and again doubled a near fish's program (9 times 10 looks into the grid; 24 Dec, tools/m1_weight). Only where there is such a grid
void place_sides(vec3 p, out vec3 e[6]) {
	vec3 n = vec3(1.0, 0.0, 0.0), step_m = vec3(0.4 * reef_light_org.z, 0.25 * reef_light_lay.y, 0.4 * reef_light_org.z), now = reef_light_k.rgb;
	float z = max(water_y - p.y, 0.0), nl = reef_light_lay.z; vec2 nx = vec2(textureSize(reef_light_tex, 0).xy);
	if (reef_light_k.w > 0.0) now *= place_lift(place_here(p), 1.0);
	for (int i = 0; i < 6; i++) {      // each as in w_fill_here, which mixes three of them
		vec3 q = p + n * step_m; vec3 g = vec3((q.xz - reef_light_org.xy) / reef_light_org.z + 0.5 * nx, (q.y - reef_light_lay.x) / reef_light_lay.y + 0.5); vec2 m = min(g.xy - reef_light_rim.xy, nx - reef_light_rim.zw - g.xy);
		float k = smoothstep(1.5, 6.0, min(m.x, m.y)) * smoothstep(-2.0, -0.7, q.y - reef_light_lay.x) * smoothstep(0.0, 0.1, z);
		vec4 t = textureLod(reef_light_tex, vec3(g.xy / nx, (clamp(g.z, 0.5, nl - 0.5) + float(i) * nl) / (6.0 * nl)), 0.0);
		vec3 fo = w_fill_at(z, 0.5 + 0.5 * n.y); e[i] = mix(fo, mix(reef_light_k.w < 0.0 ? 0.35 * fo : vec3(0.0), t.rgb / max(t.a, 1e-3) * now, smoothstep(0.0, 0.08, t.a)), k);
		e[i] = shade_eye(e[i] / max(water_amb_ref, vec3(1e-9)), z) * max(water_amb_ref, vec3(1e-9));      // the same eye as on the rock beside it
		n = n.x + n.y + n.z > 0.0 ? -n : -n.zxy;
	}
}
// The same by the live grid round the eye: from each side, what share of the open water's light is left at p (1 = nothing stands there). Until 26 Dec 2026 creatures did not ask it: under a table
// coral a fish stood in the light of open water before a wall that had none, as if it carried a lamp. Never more than 1: what a sunny wall beside it adds is left out, the open water's look was picked.
void live_sides(vec3 p, out vec3 e[6]) {
	place_sides(p, e); vec3 n = vec3(1.0, 0.0, 0.0), amb = max(water_amb_ref, vec3(1e-9)); float z = max(water_y - p.y, 0.0);
	for (int i = 0; i < 6; i++) { e[i] = min(e[i] / (shade_eye(w_fill_at(z, 0.5 + 0.5 * n.y) / amb, z) * amb), vec3(1.0)); n = n.x + n.y + n.z > 0.0 ? -n : -n.zxy; }
}
vec3 place_light_of(vec3 n, vec3 xp, vec3 xm, vec3 yp, vec3 ym, vec3 zp, vec3 zm) {
	vec3 w = n * n; return w.x * (n.x < 0.0 ? xm : xp) + w.y * (n.y < 0.0 ? ym : yp) + w.z * (n.z < 0.0 ? zm : zp);
}
// The water's own light on a pigment that drinks it and gives it back (fluor_k). In a place with its own grid it is the light of this very spot: a coral in a dark hall
// has nothing to give back. By the live grid only a share k of the shade (the look the coral trees were tuned with). fr: what w_fill_here gave
vec3 w_fill_pigment(vec3 fr, float z, float up, float k) {
	return w_fill_at(z, up) * mix(vec3(1.0), fr / max(w_ratio_at(z, up), vec3(1e-6)), reef_light_k.w >= 0.0 ? 1.0 : k);
}
// How much of that light the pigment gives back, as its blue share counts. From `far` metres on all of it: it is there to carry their pink through the water. Close to her (a fifth of `far`) hardly any water lies between: there only the share `near` of
// it, and never more than `full` x what the open water holds at this depth. A light spot's fill (sand in the sun beside it, the eye's own lift, "deep") is many times that, and in the coral trees teal and ochre corals
// burned to flat white close up (2 Jan 2027, found by the fish life thread). full 0 = no ceiling
float pigment_gives(vec3 blue, float z, float up, float d, float near, float full, float far) {
	const vec3 B = vec3(0.0, 0.3, 0.7); float b = dot(blue, B), q = full > 0.0 ? b / max(dot(w_fill_at(z, up), B) * full, 1e-9) : 0.0;
	return mix(near * b / sqrt(1.0 + q * q), b, smoothstep(0.2 * far, far, d));
}
// The screen AO beside the grid (22 Dec). The grid knows every hollow taller than its layers (0.35 m, look/reef_shape.glsl); what is smaller only
// the screen AO sees. Both count the same rock, so they are not multiplied: the darker of the two stands (share k; the rest keeps the contact
// shade inside what the grid has already darkened). fr: what w_fill_here gave
float ao_reef_part(vec3 fr, float z, float up) {      // what the grid has darkened already (1 = nothing); it changes as slowly as the grid does, so a material of small triangles asks for it at its corners
	if (reef_light_org.w < 0.5 || reef_ao_share <= 0.0) return 1.0;
	const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
	float vis = clamp(dot(fr, Y) / max(dot(w_ratio_at(z, up), Y), 1e-6), 0.02, 1.0);
	return mix(1.0, vis, reef_ao_share);
}
float ao_reef(float ao, vec3 fr, float z, float up) {
	if (reef_light_org.w < 0.5 || reef_ao_share <= 0.0) return ao;
	return min(ao / ao_reef_part(fr, z, up), 1.0);
}
// What ao_reef leaves is the shade between a thing's own fingers, folds and pores, and those are all of one paint: light that has gone in between them falls from one to
// the next before it comes out, so such a hollow is lighter than its openness says, and deeper in its own colour. The screen AO counts none of that (it knows no paint), and
// the grid can't (its points stand further apart than fingers do). a: what ao_reef gave, c: the paint -> how many times more light, per colour: exact for a round hollow
// (every part of its wall sees every other alike: 1 + c (1 - a) + (c (1 - a))^2 + ...); Jimenez and others' fit to path traced hollows (2016) gives nearly the same.
// "shade_deep" of a level's light (25 Dec, Gary: "unfinished. Compared to a movie still"): in the films a gap between two corals and the foot of a stone sink into a deep colour of
// their own, ours stayed a paler copy of the lit side (darkest tenth of the picture L* 36, theirs 2 to 15). An art choice: where a spot is closed in, the water's light falls off
// faster than its openness says. living 0 (sand, stone): red and green more than blue, so the shade under a thing turns blue-violet. living 1 (corals, fishes): a paint's strongest
// colour least, so a gap sinks into the paint's own deep colour (blue-violet there made pinks maroon). An open face (a = 1) and all that the sun lights keep their light. 0 = true
vec3 ao_own(float a, vec3 c, float living) {
	vec3 own = mix(vec3(1.0), 1.0 / (1.0 - clamp(c, 0.0, 0.9) * clamp(1.0 - a, 0.0, 1.0)), reef_ao_own);
	if (reef_shade_deep <= 0.0) return own;
	vec3 fall = mix(vec3(1.0, 1.25, 0.6), 1.6 - 0.9 * c / max(max(c.r, max(c.g, c.b)), 1e-3), living);
	return own * pow(vec3(clamp(a, 0.02, 1.0)), fall * reef_shade_deep);
}
// The sun in a closed-in spot. The screen's shade dims the soft light alone, and the sun is most of what lies on this reef: sunlit sand met a coral's foot in a knife line ("set down, not grown", four
// critics, 26 Dec), and a gap between two corals stayed as light as its rim. Under water a good part of the sun comes scattered from all round it, and in so far as a spot is closed in it gets less of
// that, too. a: the screen's shade there (1 = open), from: where it is darkest | where it begins, k: how much of the sun it takes (0 = true to a sun of one point), c: the paint. living 1: a paint's strongest colour
// goes last, so the gap sinks into the paint's own deep colour; 0 (sand): its own colour, a little warm (a red brown one read as a stain or a fringe, and .8 in a paint as blood red and ink: two blind judges, 27 Dec). It knows all that stands there, animals too, and reads nothing new
vec3 sun_in(float a, vec2 from, float k, vec3 c, float living) {
	return pow(vec3(1.0 - k * (1.0 - smoothstep(from.x, from.y, a))), mix(vec3(0.98, 1.05, 1.03), 1.4 - 0.55 * c / max(max(c.r, max(c.g, c.b)), 1e-3), living));
}
// The water in front of a deep hollow glows too, and that light reaches its back wall from where the eye looks in: the hole under a big table coral is blue green, not black (two judges, 27 Dec). Everything
// else in there is a product of small numbers (the shadow, the screen's shade, its power), so no share of those lifts it; this is a sum. lit: what the cast shadow lets through (1 = in the sun), c: the paint.
// In the camera's units, for SPECULAR_LIGHT of the sun's pass. "shade_water" of a level's light, an art lever; 0 = none
// It keeps to the thing's own hue, the water's blue green the more the greyer the thing is. A side turned from the sun counts as shade, whatever the shadow map says there: it flips along such a side, and the light lay in hard-edged patches (27 Dec)
// fr: how much of the water's light the spot gets (the fill's ratio, its shade included). Only where little of that is left: on an open shade side it lay as milk over the dark (two judges, 27 Dec)
vec3 shade_water_of(float lit, float ndl, vec3 c, vec3 w, vec3 fr) {      // w: the water's light from the side at that depth
	float hi = max(c.r, max(c.g, c.b)); vec3 hue = c / max(hi, 1e-4); float own = 1.0 - min(hue.r, min(hue.g, hue.b));
	return reef_shade_water * (1.0 - 0.85 * smoothstep(0.12, 0.55, dot(fr, vec3(0.333)))) * (1.0 - lit * smoothstep(0.0, 0.4, ndl)) * water_exposure * mix(vec3(0.03, 0.12, 0.13) * w, 0.12 * hue * dot(w, vec3(0.333)), 0.8 * own);
}
vec3 shade_water(float lit, float ndl, vec3 c, float z, vec3 fr) { return shade_water_of(lit, ndl, c, w_fill_at(z, 0.5), fr); }
