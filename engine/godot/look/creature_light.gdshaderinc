// Creature light 0.1.0 (look thread, 28 Nov 2026; blind critique r1 row 6/7: "fish not in the light field", no caustics on fish):
// creatures lit by the same water physics as the seabed. The sun's beam is corrected to the creature's own depth and carries the
// light net (look/sun_under.gdshaderinc), so a fish swimming over sunlit sand wears the same moving net the sand does; the water's
// fill rides in the albedo as the seabed's does (w_fill_ratio: Godot's ambient / SDFGI is the field at z_ref, this adds the depth's
// own change) and the direct light divides it back out.
// Godot's built-in light is replaced (a light() function), so this also draws the PBR specular: GGX with Smith visibility and
// Schlick Fresnel, f0 = mix(0.04, albedo, metallic), x the light's specular amount, as Godot's own light does.
// Use: include after your uniforms; at the end of vertex() (after any swim displacement): cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
//   in fragment(), after ALBEDO / METALLIC / ROUGHNESS are set:
//   cl_fill = creature_fill(cl_wpos, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); ALBEDO *= cl_fill;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
// creatures are drawn into the mover shade map (adapters/godot/mover_shade.gd): they must not bind it (Vulkan drops the frame's
// material sets: the water vanished), so they take no movers' shade (they keep the rocks' shadows from Godot's map)
#define MS_NO_SHADE
#define SCHOOL_BY_CORNER
#include "res://look/sun_under.gdshaderinc"
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;   // NetK, as the seabed's (1 = the Unreal picture)
uniform float cl_debug = 0.0;   // checks: 1 = show fract(world position), 2 = show the sun's net factor
// Style candidates (plans/look/STYLE_AB.md, AO_STYLE; set per material by fish/creature_school_mesh.gd from the export's
// alien_ocean.style extras). Both 0 = today's light, unchanged.
// cl_backlight: light through a thin sheet (fin membranes): the light from behind x cl_bl (the includer writes cl_bl in
//   fragment(), e.g. the share x the membrane's see-through). Godot draws BACKLIGHT only in its own light(), which this replaces,
//   so the export's fin backlight (PR #229) had gone dark on the shaded face: the school's black fin triangles.
// cl_bands: the sun's diffuse in two soft bands of the same thresholds on every class (abzu, H6): lit side full, shade side cl_shade.
// cl_flat: (abzu) the share of the surface normal turned to the world's up for the AMBIENT and the water fill only: the whole
//   body takes the water's light from above as one flat field (the sand's bounce from below lit and mirrored the bellies cream);
//   the sun's two bands still follow the true normal (cl_n, written by the includer in fragment()). No specular at all with bands.
// cl_rim: (nemo) a bright rim of the sun's light on the silhouette (Fresnel-like, pow(1 - n.v, 3)), tinted cl_rim_col.
uniform float cl_backlight = 0.0;
uniform float cl_bands = 0.0;
uniform float cl_flat = 0.0;
uniform float cl_rim = 0.0;
// cl_sheen: (nemo, 24 Dec) the wet film's own broad light of the sun on a fish seen close: one soft patch on the shoulder, on the body's smooth form (the includer gives that in cl_n), over
//   the small sharp glints of the scales. The approved garden picture has it and ours did not: the top of the fish was one flat orange. A bell, not the glints' law: that one's long
//   tail lay over the whole flank and turned the yellow milky. x the surface's own share of the highlight (cl_spec_own: 0.5 on skin), as bright as white paper in the sun at 1.
uniform float cl_sheen = 0.0;
const float CL_SHEEN_WIDTH = 0.18;      // the bell's slope (0.26 washed the whole back of an orange fish pale under a high sun)
const float CL_SHEEN_COAT = 0.6;          // DEFAULT: how much of the coat's own hue the wet shine carries
uniform vec3 cl_rim_col : source_color = vec3(0.75, 0.92, 1.0);
// cl_shadow: (bands) the share of the received sun shadow in the lit band. abzu 0: in a dense school the soft filter's penumbra
//   (fish under fish) is per-pixel noise in a still, a speckle over flat paint whatever the threshold; the fish's shade is its band.
uniform float cl_shadow = 1.0;
// (nemo, round A2) the same share for the smooth sun (no bands): blind Fable A1 "pixel speckle at the tail roots" = the soft shadow
//   filter's per-pixel penumbra noise where fish shade fish (shadows off in a diagnostic render: the speckle went, fish C5px 2.18 ->
//   1.89 x target; screen AO and the light net off changed nothing). Under water a fish 0.3-1 m below another takes a faint, wide
//   shadow (forward scattering widens the sun's disc, the water's fill lights the rest), so the received shadow keeps this share of
//   its depth and its filter noise falls with it. 1 = today's.
// cl_spec_rough_min: (nemo, round A2) the sun's GGX lobe on at least this roughness: the back's export roughness 0.3 x 0.6 drew a
//   clipped white oval on the near fish's back (A1 "plastic white highlights"); a wider lobe is the set's sheen (peak ~ 1 / a^2). 0 = today's.
uniform float cl_spec_rough_min = 0.0;
uniform float cl_shade = 0.22;      // abzu shade band: share of the sun on the side turned away (lit - ~20 L* with the water's fill)
// cl_veil_bounce: (nemo, style A refine 12 Dec) the light that reaches the fish from below is the sand AS SEEN THROUGH THE WATER
//   between them (the view's own model: sand x exp(-c L) + the water's glow along that path, look/underwater_view), not the sand's
//   raw colour. ROOT CAUSE of the cream bellies: the fill (w_fill / Godot's GI) brings the sand's bounce up with the art light's
//   neutral loss (white down to water_neutral_z), so a belly 1-2 m over the sand took the sand's own cream unveiled, while every
//   view of that sand passes the water's true blue-green loss: the fish read warmer than the floor under them.
//   1 = the sand's bounce veiled (rides in cl_fill as a ratio, so Godot's GI below is corrected, the direct light unchanged).
// cl_mir (varying, written by the includer in fragment()): a silver mirror's colour (rgb) and share (a): the sun's specular takes
//   its f0 from it (a dielectric body otherwise: the environment's mirror is the includer's emission, creature_water_env).
uniform float cl_veil_bounce = 0.0;
// cl_own_fill: (nemo) the water's fill drawn by this model alone, as the seabed's emission path (water_fill_ao 0): Godot's GI, SSIL
//   and ambient see an albedo of 0 (the includer writes the diffuse albedo in cl_dalb and the fill x it x AO as emission), and the
//   direct diffuse rides in SPECULAR_LIGHT x cl_dalb (Godot multiplies DIFFUSE_LIGHT by ALBEDO). For the cream bellies: the GI's
//   lower hemisphere is the real sunlit sand, unveiled, and SSIL adds the neighbouring cream fish; a ratio could not correct it.
//   Godot's SPECULAR is 0 there too (its GI reflection mirrored the sunlit sand: dark specks read rust): the sun's highlight takes
//   cl_spec_own, and the includer adds the dielectric's reflection of the water (creature_water_env) itself.
uniform float cl_own_fill = 0.0;
uniform float cl_spec_own = 0.5;
// cl_f0: the dielectric's reflectance straight on. 0.04 is skin in AIR (n 1.4 against 1). Under water the step is 1.4 against 1.33 and the clean
// interface gives 0.0006; slime and scale edges scatter more. The fish take 0.012 (ESTIMATE): in air's 0.04 the sun drew hard white blobs on a
// snapper's snout, wet plastic (22 Dec).
uniform float cl_f0 = 0.04;
// A SMALL THING IN WATER (1 Jan 2027, small fish thread; Gary: "fish looks pasted"). Four fifths of what water scatters only leaves its way by a few degrees (look/water_physics DE_F), and the view counts that
// light as still on its way: right for a reef, which gets from its left what it loses to its right. A fish 11 m off is a degree wide: its light is spread over the water round it and the water's over the fish.
// So it keeps exp(-b f L) of its own light and takes the rest from the water behind it. cl_small: 0 = as a wall, 1 = this. It comes in with distance as all haze of the place does (water_silt): the first metres
// stay clear. Written for bodies with their own fill (cl_own_fill); fragment(): EMISSION = creature_in_water(EMISSION, INV_VIEW_MATRIX[3].xyz, CL_BEYOND_BLUE) at the end; light() takes its share by itself.
uniform float cl_small_thing = 0.0;
// Two numbers set by eye, ART. The share of the clear first metres: beside Gary's own photo of a trevally school (28 Dec; look/fish_close_dec23/your_trevally_school_28dec.jpg), where a fish 2 m off is crisp
// and one 8 m off is half water (0.5 until 2 Jan 2027, when the water behind a fish was still the wrong one and more of it turned low fish grey; 0.2 for an hour: a sergeant major's yellow back went pale at arm's length and a half). The view gives red back to everything for the reefs' sake
// (water_view_red); a small thing loses a sixth of that again, or an 11 m far snapper is orange (the garden's first view, sandboxes/grey_far/PASS.md L14; plans/look/dream_dec22 garden_big_shapes).
const float CL_SMALL_CLEAR = 0.4;      // the share of the place's clear first metres (water_silt) that holds for a small thing
const float CL_SMALL_RED = 0.14;      // the share of red's true extra loss that it does not get back
// what of its own light reaches the eye (x, y, z), before the haze over the whole picture. red: how much red it has left
vec3 creature_kept(vec3 p, vec3 eye, out float red) {
	red = 1.0; if (cl_small_thing <= 0.0 || cl_own_fill < 0.5 || p.y >= water_y || eye.y >= water_y) return vec3(1.0);
	float L = distance(p, eye), y = water_silt.y * CL_SMALL_CLEAR, e = y > 0.0 ? exp(-L / y) : 0.0; vec3 way = water_b * L; if (y > 0.0) way -= w_thin() * y * (2.0 * (1.0 - e) - 0.5 * (1.0 - e * e));
	red = exp(-cl_small_thing * CL_SMALL_RED * water_view_red * max(water_a.r - water_a.g, 0.0) * (L - water_silt.y * (1.0 - exp(-L / max(water_silt.y, 1e-3)))));
	return exp(-cl_small_thing * DE_F * w_de() * max(way, vec3(0.0)));
}
// cl_env_tir (round A12): creature_water_env adds the surface's total-internal-reflection mirror of the water below outside Snell's
// window (0 = today's: only the glow up to the surface).
uniform float cl_env_tir = 0.0;
varying vec3 cl_dalb;
varying vec4 cl_wpos_own;      // (two in one, slots) xyz: where this spot of the creature is; w, for who fades into the water behind (CL_FADES): in a place with its own grid, what is left there of the open water's own green behind it (and blue: the includer says where, CL_BEYOND_BLUE, a number it hands from corner to pixel)
#define cl_wpos cl_wpos_own.xyz
varying vec4 cl_fill_bl;      // two in one: a shader has 32 slots in all and a school fish fills them
#define cl_fill cl_fill_bl.xyz
#define cl_bl cl_fill_bl.w
// the light on this creature from all sides, +x +y -y (rgb each), -x, +z, and -z in three of their fourth numbers: in a place with its own grid the light itself (look/reef_light place_sides), by the
// live grid what share of the open water's is left (live_sides). cl_pl4.w: how much of the sun comes past what stands still (creature_rock); cl_pl3.w is the includer's. CREATURE_PLACE in vertex(), after cl_wpos
global uniform sampler3D school_side_tex : filter_linear, repeat_disable;      // in a school of thousands: what comes level from +x, -x, +z, -z. A silver side is bright toward open water and dark toward the school's heart; with one number for all sides it was grey paint (Gary, 2 Jan 2027: "needs to be more silver/metallic")
vec4 school_round(vec3 p) { vec3 q = (p - school_at.xyz) / school_size.xyz, c = clamp(q, 0.0, 1.0); return mix(textureLod(school_side_tex, c, 0.0), vec4(1.0), smoothstep(0.0, 0.6, length((q - c) * school_size.xyz) / max(school_size.x, school_size.z))); }
varying vec4 cl_pl0; varying vec4 cl_pl1; varying vec4 cl_pl2; varying vec4 cl_pl3; varying vec4 cl_pl4;
#ifdef CL_FADES      // the includer asks creature_behind (look/place_glow place_beyond; 1 in open water)
#define CL_BEYOND { vec2 by = reef_light_k.w >= 0.0 && !IN_SHADOW_PASS ? place_beyond(INV_VIEW_MATRIX[3].xyz, cl_wpos, w_c_obj().gb, dot(w_c_obj(), vec3(0.2126, 0.7152, 0.0722))) : vec2(1.0); cl_wpos_own.w = by.x; CL_BEYOND_BLUE = by.y; }
#else
#define CL_BEYOND cl_wpos_own.w = 1.0;
#endif
#define CREATURE_PLACE { CL_BEYOND cl_pl0 = vec4(1.0); cl_pl1 = vec4(1.0); cl_pl2 = vec4(1.0); cl_pl3.xyz = vec3(1.0); cl_pl4 = vec4(1.0); \
	if (!IN_SHADOW_PASS) { bool pl_own = reef_light_k.w >= 0.0, pl_fs = reef_fish_shade > 0.5; if (pl_fs) cl_pl4.w = creature_rock(cl_wpos, distance(cl_wpos, INV_VIEW_MATRIX[3].xyz) < CL_ROCK_NEAR); \
	if (pl_own || (pl_fs && reef_light_org.w > 0.5)) { vec3 pl[6]; if (pl_own) place_sides(cl_wpos, pl); else live_sides(cl_wpos, pl); cl_pl0 = vec4(pl[0], pl[5].x); cl_pl1 = vec4(pl[2], pl[5].y); cl_pl2 = vec4(pl[3], pl[5].z); cl_pl3.xyz = pl[1]; cl_pl4.xyz = pl[4]; } \
	if (school_at.w > 0.5 && cl_wpos.y < water_y) { vec4 sc = school_left(cl_wpos), sd = school_round(cl_wpos); vec3 back = school_hue(sd.w); cl_pl0 *= vec4(school_hue(sd.x), back.r); cl_pl3.xyz *= school_hue(sd.y); cl_pl4 *= vec4(school_hue(sd.z), sc.r); cl_pl1 *= vec4(school_hue(sc.g), back.g); cl_pl2 *= vec4(school_hue(sc.a), back.b); } } }      // in a school of thousands
// The sun past rock and coral, 1 = all of it: read from the picture of what stands still as the sun sees it (adapters/godot/rock_shade.gd; the shafts use it too). Fish take only cl_shadow of the
// received shadow (0.25 since 13 Dec: the soft filter's grain where fish shade fish), and with it three quarters of the sun came through any rock. This picture holds no fish and has no grain, so
// the rock's shade counts whole. Five looks a corner of the body, 9 cm apart, as soft as a rock's edge is some metres down
global uniform sampler2D god_rock_tex : filter_nearest, repeat_disable;
global uniform mat4 god_rock_vp;
global uniform vec4 god_rock_o;
global uniform vec4 god_rock_t;
const float CL_ROCK_SLACK = 0.12;      // m: what stands nearer to it than this along the beam is the ground it lies on
const float CL_ROCK_NEAR = 10.0;      // m from the eye: farther off the soft edge is less than a pixel or two wide, and one look does
float creature_rock(vec3 p, bool near) {
	if (god_rock_o.w < 0.5 || p.y >= water_y) return 1.0;
	vec4 c = god_rock_vp * vec4(p, 1.0); vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv); float k = smoothstep(0.0, 0.04, min(r.x, r.y)), n = 0.0;
	if (k <= 0.0) return 1.0;
	vec2 px = 1.0 / vec2(textureSize(god_rock_tex, 0)); float way = dot(p - god_rock_o.xyz, god_rock_t.xyz) - god_rock_t.w - CL_ROCK_SLACK;
	int all = near ? 5 : 1;
	for (int i = 0; i < all; i++) { vec2 s = textureLod(god_rock_tex, uv + (i == 0 ? vec2(0.0) : vec2(i < 3 ? 1.0 : -1.0, (i & 1) == 0 ? 0.6 : -0.6)) * px, 0.0).rg; n += s.g > 0.5 ? smoothstep(0.0, 0.2, way - s.r) : 0.0; }
	return 1.0 - (1.0 - reef_shade_open) * k * n / float(all);      // (what the water scatters into every shadow reaches a fish too)
}
varying vec4 cl_mir;
#ifdef CL_FLESH      // a surface of two kinds (a fin: web, and skin on its foot): its share of the sun's highlight pixel by pixel, written by the includer in fragment(), in the normal's slot
varying vec4 cl_nk;
#define cl_n cl_nk.xyz
#define cl_spec_here cl_nk.w
#else
varying vec3 cl_n;
#define cl_spec_here cl_spec_own
#endif
#include "res://look/water_light_read.gdshaderinc"
// In a place with its own light grid: the light from side n where this creature swims (the sand's from below is in it), and that over open water's at this depth, sand and all; 1 anywhere else
vec3 creature_place(vec3 n) { return place_light_of(n, cl_pl0.xyz, cl_pl3.xyz, cl_pl1.xyz, cl_pl2.xyz, cl_pl4.xyz, vec3(cl_pl0.w, cl_pl1.w, cl_pl2.w)); }
vec3 creature_share(vec3 n, float z) { return reef_light_k.w < 0.0 ? (reef_light_org.w > 0.5 || school_at.w > 0.5 ? creature_place(n) : vec3(1.0)) : creature_place(n) / creature_fill_open(z, 0.5 + 0.5 * n.y, 1.0); }
// How much light a share really is, before the eye opened for the dark (look/place_glow place_lift: s to its own power 1 - deep). Whoever asks "is this open water?" must ask this one: with deep .64 a
// hundredth of the open light is seen as a fifth, and white bellies in a dark cave took the help meant for open water and shone like lamps (28 Dec)
float creature_unlifted(float seen) { return reef_light_k.w > 0.0 ? pow(clamp(seen, 0.0, 1.0), 1.0 / max(1.0 - reef_light_k.w, 0.1)) : seen; }
// the water's light on a creature from the side up = 0.5 + 0.5 n.y; veil: how much of the open sand's light from below comes with it (never on top of a place's own grid: counted twice, a pale
// belly over sunny sand burnt white, 24 Dec)
vec3 creature_fill_veiled_by(float z, float up, float veil) {
	float y = 2.0 * up - 1.0, h = sqrt(max(1.0 - y * y, 0.0) * 0.5); return reef_light_k.w < 0.0 ? creature_fill_open(z, up, veil) * (reef_light_org.w < 0.5 && school_at.w < 0.5 ? vec3(1.0) : mix(0.25 * (cl_pl0.xyz + cl_pl3.xyz + cl_pl4.xyz + vec3(cl_pl0.w, cl_pl1.w, cl_pl2.w)), y > 0.0 ? cl_pl1.xyz : cl_pl2.xyz, y * y)) : max(creature_place(vec3(h, y, h)), vec3(1e-9));
}
vec3 creature_fill_veiled(float z, float up) { return creature_fill_veiled_by(z, up, cl_veil_bounce); }
vec3 creature_fill(vec3 wpos, vec3 wnormal) {
	if (cl_own_fill > 0.5 || water_fill_ao < 0.5 || wpos.y >= water_y) return vec3(1.0);      // (with its own fill the albedo carries none)
	float up = 0.5 + 0.5 * normalize(wnormal).y;
	float z = max(water_y - wpos.y, 0.0);
	vec3 here = w_fill_here(wpos, normalize(wnormal), z, up);   // the shade of what stands round it (reef light); open water without it
	if (cl_veil_bounce <= 0.0 || reef_light_k.w >= 0.0) return here;
	return max(creature_fill_open(z, up, cl_veil_bounce) / max(w_fill_at(z, up), vec3(1e-9)) * here, vec3(2e-4));
}
// what a mirror at wpos reflects along r: open water's light there; in a place with its own grid less by what stands round it, and from below the place's own sand and rock (the open sea's
// table knows one flat floor, not a canyon's 20 m deeper: a belly over it mirrored a floor that is not there and burnt white, 24 Dec)
vec3 creature_water_by(vec3 wpos, vec3 r, float env_tir, vec3 kw) {
	r = normalize(r); bool own = reef_light_k.w >= 0.0; float up = max(r.y, 0.0); vec3 open = creature_water_open(wpos, vec3(r.x, own ? up : r.y, r.z), own ? 0.0 : env_tir, kw);      // (asked once, or a near fish carries all of it twice)
	if (!own && reef_light_org.w <= 0.5) return open;
	vec3 here = creature_place(r);
	return own ? mix(here, open * here / creature_fill_open(max(water_y - wpos.y, 0.0), 0.5 + 0.5 * up, 1.0), smoothstep(-0.1, 0.15, r.y)) : open * here;
}
vec3 creature_water_env_by(vec3 wpos, vec3 r, float env_tir) { return creature_water_by(wpos, r, env_tir, vec3(1.0)); }
vec3 creature_water_env(vec3 wpos, vec3 r) { return creature_water_env_by(wpos, r, cl_env_tir); }
#ifdef CL_FADES
// the water behind this spot of the creature, as the picture draws it beside it (a low sun's gold as well). In a place with its own grid that is the open water's light x what the grid leaves of it on the way
// behind, as look/underwater_view has it. Until 2 Jan 2027 it was what the SPOT got from that side, opened for a wall's dark and not for the water's: under the coral trees fish at 10 m were flat bright cyan
vec3 creature_behind(vec3 eye, float blue) {      // (blue: CL_BEYOND_BLUE)
	vec3 d = normalize(cl_wpos - eye), c = creature_water_open(cl_wpos, d, 1.0, w_behind(distance(cl_wpos, eye)));
	return w_side_gold(c * (reef_light_k.w >= 0.0 ? vec3(cl_wpos_own.ww, blue) : reef_light_org.w > 0.5 ? creature_place(d) : vec3(1.0)), d);
}
vec3 creature_in_water(vec3 own, vec3 eye, float blue) { if (cl_small_thing <= 0.0) return own; float red; vec3 k = creature_kept(cl_wpos, eye, red); return k.g > 0.995 ? own : own * k * vec3(red, 1.0, 1.0) + (1.0 - k) * creature_behind(eye, blue); }
#endif
// checks (cl_debug 3 / 4, in fragment): the albedo shows (water_y / 8, the point's height / 8, 0) or the net factor / 2
vec3 creature_debug_albedo(vec3 alb, float time_s, mat4 inv_view, mat4 proj, vec2 vp) {
	if (cl_debug > 3.5) return vec3(sun_under(vec4(0.0), cl_wpos, sun_under_pixel_m(cl_wpos, inv_view, proj, vp), time_s, caustic_strength).g * 0.5);
	if (cl_debug > 2.5) return vec3(water_y / 8.0, cl_wpos.y / 8.0, 0.0);
	return alb;
}
#ifdef CL_AMBIENT_ONLY
void light() {}   // a surface inside the body (mouth lining, export extras alien_ocean.lighting direct false): ambient only
#else
void light() { float sun_att = SUN_ATT(cl_wpos);
	vec3 k = vec3(1.0);
	if (LIGHT_IS_DIRECTIONAL && cl_wpos.y < water_y) {
		vec4 seen = SUN_SCREEN(cl_wpos);
#ifdef CL_THICK      // a body a hand thick or more (a giant's wing): what comes out of its far side (cl_backlight) has lost the net's lines on the way
		if (dot(NORMAL, LIGHT) < 0.0) seen.r = 1.0;
#endif
		k = sun_under(seen, cl_wpos, sun_under_pixel_m(cl_wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	}
	else if (!LIGHT_IS_DIRECTIONAL) k = lamp_under(cl_wpos, sun_under_pixel_m(cl_wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	if (cl_debug > 0.5 && cl_debug < 2.5) { DIFFUSE_LIGHT += (cl_debug > 1.5 ? k * 0.04 : fract(cl_wpos * 2.0) * 0.08) * dot(LIGHT_COLOR, vec3(0.333)) / max(ALBEDO, vec3(0.05)); } else {
	vec3 cl_alb = ALBEDO / max(cl_fill, vec3(1e-6));
	vec3 cl_N = cl_flat > 0.0 ? normalize(cl_n) : NORMAL;
	float nl = clamp(dot(cl_N, LIGHT), 0.0, 1.0);
	// cl_shadow softens only the SUN's shadow. For a local light (omni / spot) Godot's ATTENUATION also holds the distance falloff and
	// the spot cone, so mixing it toward 1 let a lamp light fish at any distance and from behind its cone (aquarium, 18 Dec: room spots
	// aimed away from the tank turned the trevally blue; at night the dive light would reach fish outside its beam). Local lights
	// take ATTENUATION whole; the sun is unchanged.
	float att = LIGHT_IS_DIRECTIONAL ? mix(1.0, sun_att, cl_shadow) : sun_att;
	if (LIGHT_IS_DIRECTIONAL) k *= cl_pl4.w;
#ifndef CL_KEPT      // (defined: the includer has taken it out of its colour and its shine already, once in fragment(). Here it is asked for the sun and for each kind of lamp, 800 of a near fish's instructions)
	if (cl_small_thing > 0.0) { float red; k *= creature_kept(cl_wpos, INV_VIEW_MATRIX[3].xyz, red); k.r *= red; }
#endif
	vec3 li = att * LIGHT_COLOR * k;   // cl_shadow 1 = today's
	float nd = nl;
	if (cl_bands > 0.5) {
		// two bands: lit, or shade (turned away OR in shadow, the shadow itself one of the two values): the shade band never drops
		// to the shadow's own value, so the soft filter's penumbra and self-shadow noise in a dense school can't speckle flat paint
		// (sun only: a local light keeps its falloff / cone / shadow in li, as above)
		float lit = smoothstep(0.02, 0.22, dot(cl_N, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? mix(1.0, smoothstep(0.25, 0.75, dot(vec3(sun_att), vec3(0.3333))), cl_shadow) : 1.0);
		li = (LIGHT_IS_DIRECTIONAL ? 1.0 : sun_att) * LIGHT_COLOR * k; nd = mix(cl_shade, 1.0, lit);
	}
	if (cl_own_fill > 0.5) {
#ifdef CL_WRAP      // flesh that light wanders in: past the edge of its lit side it still glows, longest in the pigment's own colour (shells: fish/shell.gdshader)
		vec3 cl_w = CL_WRAP * cl_dalb / max(max(cl_dalb.r, max(cl_dalb.g, cl_dalb.b)), 1e-3); SPECULAR_LIGHT += cl_dalb * clamp((vec3(dot(cl_N, LIGHT)) + cl_w) / (1.0 + cl_w), 0.0, 1.0) * li / PI;
#else
		SPECULAR_LIGHT += cl_dalb * nd * li / PI;
#endif
		if (cl_backlight > 0.0) SPECULAR_LIGHT += cl_dalb * cl_bl * clamp(-dot(cl_N, LIGHT), 0.0, 1.0) * li / PI;
	} else {
	DIFFUSE_LIGHT += nd * li / PI / max(cl_fill, vec3(1e-6));
	if (cl_backlight > 0.0) DIFFUSE_LIGHT += cl_bl * clamp(-dot(cl_N, LIGHT), 0.0, 1.0) * li / PI / max(cl_fill, vec3(1e-6));
	}
	if (cl_rim > 0.0 && LIGHT_IS_DIRECTIONAL) {
		float rv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += cl_rim * rv * rv * rv * (0.35 + 0.65 * clamp(0.5 + 0.5 * dot(NORMAL, LIGHT), 0.0, 1.0)) * li * cl_rim_col;
	}
	if (cl_sheen > 0.0 && LIGHT_IS_DIRECTIONAL) {
		float sk = length(cl_n); vec3 sn = cl_n / sk; float sh = max(dot(sn, normalize(LIGHT + VIEW)), 0.05), sw = CL_SHEEN_WIDTH * CL_SHEEN_WIDTH;      // (cl_n's length: how much of the shine lies here)
		vec3 coat = cl_own_fill > 0.5 ? cl_dalb : cl_alb;      // (part of what the slime throws back has been through the pigment under it: white alone laid a grey band along a moon wrasse's green back)
		// (what the film throws back never reaches the skin: the shine takes the coat's light away by its own share, instead of lying on top of it. Added to it, a yellow shoulder in full
		// sun came to one and a half times white paper: a burnt patch, "glazed plastic", with the fish's stripes gone in it: garden judges, 24 Dec)
		SPECULAR_LIGHT += cl_sheen * sk * cl_spec_here * exp((1.0 - 1.0 / (sh * sh)) / sw) * smoothstep(0.0, 0.3, dot(sn, LIGHT)) * (1.0 - coat * nd) * mix(vec3(1.0), coat / max(max(coat.r, max(coat.g, coat.b)), 1e-3), CL_SHEEN_COAT) * li / PI;
	}
	if (nl > 0.0 && cl_bands < 0.5) {
		vec3 h = normalize(LIGHT + VIEW);
		float nv = clamp(dot(NORMAL, VIEW), 1e-4, 1.0);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
		float rg = max(ROUGHNESS, cl_spec_rough_min);
		float a = max(rg * rg, 2e-3);
		float a2 = a * a;
		float dd = nh * nh * (a2 - 1.0) + 1.0;
		float D = a2 / (PI * dd * dd);
		float V = 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 1e-5);
		vec3 f0 = mix(vec3(cl_f0), cl_own_fill > 0.5 ? cl_dalb : cl_alb, METALLIC);
		f0 = mix(f0, cl_mir.rgb, cl_mir.a);   // a silver mirror (styles; 0 = today's)
		vec3 F = f0 + (1.0 - f0) * pow(1.0 - lh, 5.0);
		SPECULAR_LIGHT += D * V * F * nl * li * (cl_own_fill > 0.5 ? cl_spec_here : SPECULAR_AMOUNT);
	}
}
}
#endif
