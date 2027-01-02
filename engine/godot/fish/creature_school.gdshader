// Creature school 0.3.0 (0.3.0, look thread: lit by look/creature_light.gdshaderinc, caustics on the fish): a creature maker export drawn in a MultiMesh school (fish/creature_school_mesh.gd). The maker's
// PBR material, and its swim wave from the glTF extras (alien_ocean.swim.wave.amplitude_envelope_BL: per station s, half
// sideways swing in BL with recoil included, phase lag in turns behind the snout), played back as the extras' rule says:
// lateral z(s) = A(s) x amp_scale x sin(phase - 2 pi lag(s)), phase advancing at f(U) (beat_law), amp_scale = A_U / A.
// r2: three tables (wave.envelopes_by_speed at env_u) blended at the fish's drawn speed U.
// INSTANCE_CUSTOM: r = swim phase (rad), g = drawn speed U (BL/s, picks the table), b = body bend (turning, as the
// stand-in), a = amplitude factor (A_U / A for a one-table export, x startle boost, x burst-and-coast glide fade). Mesh frame: one body length, head toward +x, x = 0.5 - s, y up.
// No fog here: the underwater view quad fogs every pixel along the view ray.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// The switches: what a fish has of all that follows. Its material is given a program with only these parts (look/program_fit.gd), so name a new switch here
//! fit: use_albedo_tex use_normal_tex use_mr_tex use_ao_tex swim_on countershade flank_silver alpha_mode membrane fin_fill fin_hue irid cl_sao cl_amb
//! fit: silver fin_flesh fin_see fin_through px_aa mirror_aa px_small belly_lift belly_fin cs_back_dark far_only cs_flash mir_spread flank_mint glint_cap
//! fit: tone_spread fin_flank fin_over mirror_neutral scale_mirror mirror_lobe mir_spread_open mirror_lobe_small head_on eye_gaze eye_dome eye_foil organ_glow
//! fit: seat_eye cheek_swell hy_share fan_on fold_on who_on who_coat who_laid who_half who_blush relief_fill mucus pigment_full skin_deep under_shade enclosed cl_backlight cl_bands cl_flat cl_rim cl_sheen pale_fill
//! fit: fan_wing ray_waves box_at fin_clear fin_shows under_seen cl_debug cl_veil_bounce cl_own_fill cl_env_tir
uniform vec4 albedo : source_color = vec4(1.0);
// (never repeated: a fin's foot lies at the lower edge of its map, and seen at a slant its pixels took in the map's other edge, the coloured tips of other fins: two blue slivers along the
// foot of a moon wrasse's green back fin, 24 Dec)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float use_albedo_tex = 0.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float use_normal_tex = 0.0;
uniform float normal_scale = 1.0;
uniform float metallic = 0.0;
uniform float roughness = 0.6;
uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float use_mr_tex = 0.0;
uniform float swim_on = 1.0;
// Countershading (28 Nov, Gary: school fish "take on the look of the water ... almost invisible/camouflaged"). The maker's
// trevally coat is one pale sand colour all round (body_base ~ (198-238, 186-227, 134-177)), so seen from above, with the
// same caustics on fish and sand, the school matched the sand under it. Real pelagic fish are dark-backed and silver-
// sided: the back darkens from where the body faces up. Object-space normal (before the swim wave), so it rides with the
// fish. 0 = the coat as exported (the hero path keeps it until the maker's coat has its own back).
uniform float countershade = 0.0;
uniform vec3 back_colour : source_color = vec3(0.16, 0.27, 0.32);   // bluefin trevally: dark blue-grey back
uniform float back_lo = -0.15;     // object normal.y where the back starts (the body is narrow, so the upper flank
uniform float back_hi = 0.45;      // faces only ~0.3 up); fully the back colour from here
uniform vec3 flank_colour : source_color = vec3(0.70, 0.75, 0.78);  // silver flank, cool so it parts from warm sand
uniform float flank_silver = 0.0;  // how far the rest of the coat leans to the silver flank
// Fin membrane backlight (export thread, 28 Nov, PR #229): Godot ignores KHR transmission, so a one-sheet fin went black on
// its shaded side and a mirrored pelvic pair read one dark, one pale. The export's "fins" material extras carry
// alien_ocean.backlight.rgb (0.45 x the fin's mean base colour): light through the membrane = rgb x the light from behind.
// Both faces are drawn already (cull_disabled). 0 = off (the coat as before).
uniform vec3 backlight_rgb : source_color = vec3(0.0);
// Inside surfaces (export thread PR #235, alien_ocean.lighting {direct: false, specular: 0} on "interior", the mouth lining):
// FishSchool draws these with this same shader plus an empty light() (ambient only), so the sun can't light the throat through
// the head; their colour and occlusion map carry the light that comes in by the mouth.
uniform float specular_amt = 0.5;
// Fin web alpha (export thread, Fins #271): `fins` is glTF BLEND (membrane ~0.66, rays opaque, outline cut at 0), the far
// `fins_far` MASK at 0.5. A MultiMesh can't sort fish by depth. Blend was drawn as alpha hash, but its stable dither
// doesn't average out under TAA and the game's half-res upscale doubles it into grain (lagoon film 11 Dec), so the loader
// now sends fin blend as a cut-out (mode 1 at BLEND_CUT); other blend (cornea) stays hashed. 0 = opaque (body, older exports).
uniform int alpha_mode = 0;          // 0 opaque, 1 mask, 2 blend (hashed)
uniform float alpha_cut = 0.5;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
// Style candidates (AO_STYLE nemo/abzu, fish/creature_school_mesh.gd): the fin membrane's see-through share (1 - its atlas alpha)
// adds to the light through it (look/creature_light.gdshaderinc cl_backlight). 0 = today's.
uniform float membrane = 0.0;
// A fin is thin skin between solid rays (exports that say how thin: alien_ocean.backlight.web, 24 Dec). fin_solid: the light that comes through what is as thick as a ray
// (1 = as much as through the skin: a white root on the belly burnt out against the sun). fin_fill: the water's soft light on the far side comes through the thin skin too, not
// only the sun, so a fin seen against the light glows (up close only). fin_hue: the water seen through the skin takes the pigment's colour, as through stained glass. 1, 0, 0 = before.
uniform float fin_solid = 1.0;
uniform float fin_fill = 0.0;
uniform float fin_hue = 0.0;
// nemo: thin-film iridescence (guanine platelets): the coat's colour turns through blue-green-violet with the view angle, this
// share on the back (cl_up) and irid_flank of it on the flank; nemo eyes: a wet cornea's catch light. 0 = today's.
uniform float irid = 0.0;
uniform float irid_flank = 0.33;   // the flank's share of irid (the back takes all of it)
// the screen AO's share on the fill (abzu 0: flat painted fields, its shade is the band; the still's AO noise read as grain). 1 = today's.
uniform float cl_sao = 1.0;
// the ambient's (water fill's) share: rides in cl_fill, which the direct light divides back out, so only the fill changes. 1 = today's.
uniform float cl_amb = 1.0;
varying vec4 cl_masks;                    // (four in one, slots)
#define cl_up cl_masks.x
#define cl_small cl_masks.y
#define cl_belly cl_masks.z
#define cl_flank cl_masks.w
// nemo silver (style A refine, 12 Dec; 0 = today's): the coat's metal map marks the guanine mirror (flank, belly), drawn as a
// DIELECTRIC body (Godot's metal took f0 = ALBEDO, and ALBEDO carries the fill ratio, so near shallow fish clipped white, and its GI
// reflection mirrored the sunlit cream sand) plus the mirror's own reflection of the WATER: emission = share x Fresnel(mirror) x
// creature_water_env along the reflected ray, i.e. the set's floor and veil as the view draws them (look/creature_light).
// Fish silver platelets stand near vertical in the skin whatever the body's curve (Denton & Nicol 1965), so the belly reflects
// like a vertical mirror: the level water's light, the camouflage, not the sand straight under it. platelet = the share of the
// mirror normal's vertical part laid flat (object space, rides with the fish). silver_diffuse = the diffuse a full mirror keeps;
// silver_sun = the mirror's share in the sun's specular f0 (a restrained highlight); silver_gain = the mirror's reflectance scale.
uniform float silver = 0.0;
uniform float silver_diffuse = 0.3;
uniform float silver_sun = 0.5;
uniform float silver_gain = 1.0;
uniform float platelet = 0.92;
// silver_shine: the light from above on the plates. A living side shows the level water only between its flashes: each scale is a small mirror that leans its own way, scales on one block of muscle
// lean together, and where the lean turns one to the light overhead it stands bright (bluefin and giant trevallies, sergeant majors; Gary's "10/10 silver fish", 1 Jan). The mirror's fan
// (mirror_lobe) is too wide and looks too level to hold that: with any share of it a side read as cream or grey paint. 0 = none.
//   shine_shape: how wide one plate throws the light (rad); how far the plates lean, x the skin's own lean in the near map; the share of the form's up and down they do not follow
//   (below 0 they lean further than it: a living trevally is rounder between its line and its back than ours, and its bright stripe lies just over the line, photo 047 of silver_fish_jan2); the share that comes through pigment (a back's colour lies over the same plates, and tints what they throw back).
//   shine_wide: the share of the clear band of light on the form itself, where the whole side turns up to the window: the one bright stripe along every trevally on the photos (2 Jan). shine_spread (rad): the lean of scales too fine for this fish's map: the same light, spread as wide as they lean.
// silver_grey: how far the mirror greys what it takes (0 = as the water is). Over pale sand a true mirror is cream, and cream is paint to the eye.
uniform float silver_shine = 0.0;
uniform vec4 shine_shape = vec4(0.26, 2.2, 0.75, 0.3);
uniform float shine_wide = 0.15;
uniform float shine_spread = 0.3;
uniform float silver_grey = 0.0;
const float CALM_BELLY = 0.7;      // (under the middle of a side the plates lie smooth, the muscle blocks show over it: every living trevally, 2 Jan. With the blocks down to the keel a near fish's belly was crumpled grey paper)
const float COVER_CLEAR = 0.75;      // (a coat whose strongest colour is as light as this hides nothing of the plates under it: black hides them, blue is the plates themselves)
const float BLUE_PLATES = 0.5;      // (a blue grey cheek, a bluefin's blue scales: how much of their blue the plates' mirror keeps)
const float BELLY_LEAN = 0.21;      // (rad: the plates in a belly lean up a little, all alike, however far its skin turns under: lighter than the steel over it, as in Gary's school photo (L 59 belly, 46 side, 53 back), and no white line along the keel)
const vec3 PLATE_CAST = vec3(0.93, 1.02, 0.97);      // (what the plates throw back of a plain grey light: the garden's finish turns a plain grey to lavender, and no silver fish on any photo has a above 0, 2 Jan)
const float GREY_LEVEL = 0.25;      // (... and how much of that where it looks level or up: a flank keeps some of the blue around it, a belly is the palest and least coloured part of every silver fish, Gary's school photo)
uniform float shine_head = 2.0;      // (a silver cheek is crumpled foil, not scales: the lean of its plates, x this, read where the map is too coarse to hold the skin's pores. With the pores in it was orange peel)
const float FOIL_BIAS = 4.5;

// fin_see (nemo fins; 0 = today's): a membrane's see-through share (fin_see x (1 - its atlas alpha), the export's thin film) shows the
// water behind it along the view ray (creature_water_env, the set's own veil and floor) in place of that share of its lit colour.
// A MultiMesh can't sort its fish for real blending (fin alpha is a cut-out, see alpha_mode), so the see-through draws the water.
// fin_flesh: this fin's exports say where it is flesh (COLOR.r, maker export_glb colour0: 1 = as thick as the body, 0.9 and under = rays and web). A fin stands on a foot of
// muscle with the body's own skin over it (maker cage/fin_foot.py), and that takes the light the way the skin beside it does: no sun comes through it, it wears the wet film and
// its scales turn the water's light. Lit as web it was a pale pad with a drawn edge (23 Dec). 0 = an export that does not say: web all over, as before.
uniform float fin_flesh = 0.0;
// flesh_body, flesh_spec: how this fish's body takes the light where its fins take it another way (cl_veil_bounce, cs_back_dark, far_only, cl_env_tir | cl_spec_own): the skin on
// a foot takes it as the body does. A trevally's fins are pigment and its side is silver: on the foot the sand's bounce came up warm, as on the fins, and turned it mauve
// beside a blue flank painted the very same (24 Dec).
uniform vec4 flesh_body = vec4(0.0);
uniform float flesh_spec = 0.5;
const float FLESH_ROUGH = 0.3;      // (the near skin's own cl_spec_rough_min)
uniform float fin_see = 0.0;
// fin_see_alpha_min (round A2; 0 = today's): the see-through reads the membrane's alpha no lower than this. The fin atlas alpha is
// both the membrane's thinness (~0.63-0.75) and the outline's coverage (falling to 0, cut at BLEND_CUT); in the small style atlas
// (32 px at 256 px/m) and its mips the outline texels mix with the empty ones (alpha 0.25-0.4), so the see-through ran to its 0.9 cap
// there: a dark rim of far water round every fin, and far fins (deeper mips) went dark whole: the school's high-contrast fin edges
// (fish C5px: fin_see off 1.70 -> 1.27 x target, quick render). Coverage is the cut's job, not the film's.
uniform float fin_see_alpha_min = 0.0;
// Round A3 (school camera at 7.3 m, fish 30-60 px long: fish C5px 2.75 x target, "small fish are mostly outline"): detail under a
// pixel is prefiltered by the pixel's own footprint (screen-space derivatives), as a painter draws a far fish as a few soft values.
// All 0 = today's.
// px_aa: specular AA. The sun's lobe takes the normal's spread inside the pixel as extra roughness (Kaplanyan-Hoffman / Tokuyoshi
//   kernel: a^2 += min(2 x px_aa x sigma^2 |dN|^2, 0.18), the same filter as Godot's screen-space roughness limiter, which this
//   light() bypasses), and the dielectric water reflection's grazing Fresnel is capped by that roughness (Lagarde's rough Schlick):
//   the 1 px bright rim on every silhouette and the sub-pixel glints on the curving back were aliasing (fish C5px x target: sun lobe +
//   dielectric reflection 0.19 of 2.75).
uniform float px_aa = 0.0;
// mirror_aa: the silver mirror's normal loses its vertical part as its turn per pixel (fwidth of the platelet normal) grows from
//   mirror_aa_px.x to .y rad/px: on a small fish the flank and the belly keel (whose platelet normal turns 90 deg inside a pixel row)
//   reflect the level water as one sheet instead of a white sunlit-sand line along each keel and a hard-edged bright belly patch
//   (the mirror was 0.49 of the school's 2.75 x). A near fish (<= ~0.03 rad/px) keeps its full mirror.
uniform float mirror_aa = 0.0;
uniform vec2 mirror_aa_px = vec2(0.04, 0.2);
// tex_bias: mip bias of the coat's maps (colour, metal, roughness): a speck, the eye ring and the countershade line under two pixels
//   are drawn as their average, not a pin dot that falls between pixels (body albedo detail was 0.23 of the 2.75 x). A texture shown
//   magnified (near fish) is unchanged: the bias only acts once the map is minified.
uniform float tex_bias = 0.0;
// px_small: the fish's own size on screen as a detail LOD (0 = off). small = 0 for a fish longer than px_small_len.x rendered px, 1
//   at px_small_len.y and shorter (the instance's length / its distance x the projection: per fish, smooth, no derivative blocks).
//   A small fish draws only what it can hold: the mirror reflects the level water as one sheet (its normal's vertical part gone, no
//   grazing Fresnel rise), the dielectric reflection without its grazing rim, the sun's highlight broad and soft (roughness at least
//   px_small_rough: the critic's "soft broad highlights"), the coat's maps px_small_bias mips softer. A near fish is unchanged.
uniform float px_small = 0.0;
uniform vec2 px_small_len = vec2(240.0, 80.0);
uniform float px_small_bias = 1.0;
uniform float fin_edge = 0.0;      // (fins) ... and a fin turned to the eye by less than this (a sine) is not drawn on a small fish
// THE EYE OF A FISH SOME METRES OFF (2 Jan 2027, silver schools; Gary's trevally school: every fish, however small, has its dark pupil in a pale ring). The levels past the first wear one small map of 300 to
// 700 points for the whole fish, its eye some 10 of them, and read it a step softer still (mark_bias): pupil, iris and the brown round it ran together into an orange square. far_eye: its middle (x, y at
// rest, body lengths), 0, its radius (0 = as the map has it); far_iris: the iris' mean colour and the pupil's share of the radius; far_rim: the bright ring round the pupil (creature_school_mesh.gd far_eye)
uniform vec4 far_eye = vec4(0.0); uniform vec4 far_iris = vec4(0.4, 0.3, 0.1, 0.55); uniform vec3 far_rim = vec3(0.8, 0.7, 0.4); const vec3 FAR_PUPIL = vec3(0.004, 0.005, 0.007);
uniform float mark_bias = -1.0;      // the colour map's own bias on a small fish (its marks), in place of tex_bias and px_small_bias; -1 = theirs
uniform float fin_grain = 8.0;       // how much finer than its finest way asks a cut-out fin's map may be read (its rays run up the map); 1 = as every other map
uniform float px_small_rough = 0.6;
uniform float px_small_see = 0.0;   // (fins) the see-through's gain at small size: fin_see x (1 + this x small)
varying vec4 cl_pn;                      // (w of this, of cl_wn and of cl_side: the point on the fish at rest, body lengths)
// Round A4 (blind A19: A3 won but reads "flatter, darker, monochrome, weak silver and belly lift, the right group merges with the
// rock"). Where the lift went: A2's mirror reflected along the platelet normal's kept vertical part (the belly keel's 45 deg-down bias):
// the sunlit sand seen through a little water, a bright but hard keel line and belly patch; A3 lays that normal flat (mirror_aa,
// px_small), so a small fish's belly mirrors only the level water, the darkest band of the frame (the horizon's water column), and
// keeps 0.15 of its diffuse (silver_diffuse) under the mirror. A real silver belly is not a perfect mirror: its guanine stacks are
// tilted a few degrees and scatter, so it also returns a soft share of all the water's light around its own facing.
// belly_lift: that soft share, on the mirror (sv), rising toward the belly as the skin turns down/out (cl_belly: smooth, from the
//   vertex's object normal, belly_ny = the normal.y where it starts / is full, so no pixel-rate term), lit by the water model's own
//   diffuse field at the fish's depth for that facing (creature_fill_veiled: the downwelling from above x up, the sand's veiled bounce
//   from below x (1 - up), the same light the body's fill takes), tinted by the mirror's colour. It fades with the water between the
//   fish and the eye (belly_fog: x exp(-(a + b) d)^belly_fog, the view quad's own loss; the quad then veils it once more), so a far
//   fish's belly sinks back into the water's value and the far school stays calm. 0 = today's.
uniform float belly_lift = 0.0;
uniform vec2 belly_ny = vec2(0.25, -0.8);
uniform float belly_bias = 4.0;   // the coat's mips for the lift's mask and colour (body scale)
uniform vec2 belly_face = vec2(0.15, 0.6);   // |n.v| of the smooth body where the lift starts / is full (off the outline)
uniform float belly_fog = 1.0;
// (fins) the lower fins lie over the lifted flank (the trevally's sickle pectoral, the pelvics, the anal fin): without a share of the
//   lift they read as dark cut-outs over it (t3: most of the lift's added pixel energy sat round the pectorals). belly_fin = their
//   share (no silver on a fin), tinted belly_tint (the coat's mirror colour); placed by height (belly_y: the object y in body
//   lengths where it starts / is full, below the midline), not by facing (a fin faces sideways, up or down alike).
uniform float belly_fin = 0.0;
uniform vec2 belly_y = vec2(0.08, -0.03);
uniform vec3 belly_tint : source_color = vec3(0.77, 0.83, 0.89);
varying vec4 cl_wn;
// Round A5 (blind A22: "still a near-monochrome teal silhouette"; ask: a real countershade, darker back, a few fish catching the light).
// Measured on screen (school view; per fish: each screen column's run of one fish, back = its upper 30 %, belly = its lower 30 %):
// belly - back 4.1 L* (A2 8.0; key frame v7c's small school ~0: one pale value, ~18 L* over the rock behind it). Why so flat: the
// coat's back (L* 34) and mirror (L* 84) are far apart, but on screen the mirror shows the level water, which is the water behind the
// fish (Denton's camouflage), and the back's dark coat is lit by the downwelling (brightest on what faces up), so the two meet a few
// L* apart; A3's small-fish sheet lays every fish's mirror level in the WORLD, so no fish's roll reached it: one value for 160 fish.
// Trials (fish C5px x target / belly - back): platelets tilted down toward the belly (the mirror sees the veiled floor, ~ the same value
// as the level water) +0, the per-fish sheet (each fish's own roll) 2.70 x / 5.8 (a different value on every fish = a step at every
// fish-over-fish edge), the mirror's mask at body scale (the melanophore mask averaged away: a mirror over the dark back) 2.55 x,
// belly_lift 1.0 1.79 x / 5.2; the pectoral drawn as the flank it covers 2.08 x vs 1.81 (dropped); darkening the back's diffuse 0.8
// 1.81 x / 8.2: the countershade is the back, not the mirror. Every added value step also lands on the fish-over-fish edges of this
// dense school at 7.3 m, so a doubled countershade costs pixel energy (A2: 8.0 L* at 2.88 x).
// cs_back_dark: the back's diffuse coat darkened by this share where the skin faces up (cl_up; the dorsal melanophores: the dark blue-
//   grey back). 0 = A4's.
// cs_flash: a few fish catch the sun: the fish's OWN side (its object z, swum, so its bank, lean, pitch and heading spread: per fish,
//   smooth) taken as a mirror sheet, its reflection of the eye ray against the sun's beam in the water (water_sun_w); where they meet
//   (cs_flash_cos: the cosine where the flash starts / is full) the mirror shows the sun's in-water irradiance spread over the
//   forward-scattered disc (x cs_flash / pi). Driven by orientation only, never random: as a fish rolls into the light its flank
//   flashes, as real silver schools do (the school's own lean / bank: school_node.gd). 0 = off.
uniform float cs_back_dark = 0.0;
// far_only (22 Dec, first look at 0.5 m): the share of the dark back and of the belly's lift that is there for the school's distance and goes as
//   the fish fills the view (cl_small: rendered length 240 -> 80 px). They set value steps a fish of 40 px needs; up close the back they darken
//   drew brown (little of its own blue left under the warm sun highlight) and the lift laid one flat white over the face. 0 = the same at any size.
uniform float far_only = 0.0;
uniform float cs_flash = 0.0;
uniform vec2 cs_flash_cos = vec2(0.38, 0.56);
varying vec4 cl_side;
// Round A6 (blind A29, A5 won the school view; critics: "a broad soft pale flank on every fish: dark back, light silver side, pale
// belly; the coat a step lighter toward silver-mint; glints a small extra: soft-edged, capped below white, fading with distance").
// Measured (school view, TAA, per fish: back / flank / belly = upper 30 % / middle / lower 30 % of each screen column's run): A26
// flank - back 6.2 L*, fish L* max 79, fish C5px 1.74 x.
// glint_cap: the flash (cs_flash) never outshines glint_cap x the downwelling on an up-facing white at the fish's depth, and fades with
//   the water between fish and eye (x exp(-(a + b) d), as belly_fog) and with the fish's footprint (glint_small x cl_small); its
//   onset is wider (cs_flash_cos 0.3 -> 0.62): soft, below white, a far fish's flash sinks into the school's value. 0 = no cap (A5).
//   Alone: fish L* max 79 -> 59, C5px 1.74 -> 1.60 x (the hard flashes were pixel energy too).
// mir_spread: the silver flank is not a perfect mirror either (see belly_lift): its platelets scatter a few degrees about the vertical,
//   so the side also returns the water's light averaged over the side's own half-space (creature_fill_veiled at up 0.5), not only the
//   one level ray of A3's small-fish sheet (the horizon's dark water column = the value of the water behind the fish). It rides on
//   the flank band (cl_flank: smooth, from the object normal, from the belly's turn up to where the back starts), on the mirror at
//   body scale, faded off the outline (belly_face) so no bright rim is drawn on the fish behind. 0 = A5's.
//   Trials: following the smooth facing lit only the lower flank (a dark mid stripe, C5 2.68 x); 0.5-0.6 at body scale: flank - back
//   8.0 L*, C5 2.2 x (the added energy sits round each fish's dark flank mark and on fish-over-fish edges: the value separation the
//   critics asked for); unmasked by the mirror map (an even band, brighter) 3.1 x (dropped).
// flank_mint: the flank's share leans this far toward flank_tint (silver-mint, lighter than the coat's cool silver).
uniform float mir_spread = 0.0;
uniform vec2 flank_lo = vec2(-0.85, -0.4);   // object normal.y where the flank band starts / is full (from the belly)
uniform vec2 flank_hi = vec2(0.15, 0.5);      // where it fades into the back
uniform float flank_mint = 0.0;
uniform vec3 flank_tint : source_color = vec3(0.84, 0.93, 0.89);
uniform float glint_cap = 0.0;
uniform float glint_small = 0.7;
// Round A7 (blind A36, A6b won; both critics: "every fish is the same value: stamped"; "the pectoral is an identical dark tick on
// every fish"). tone_spread: each fish's coat value x (1 +- tone_spread), from a hash of its drawn scale (per fish and constant:
// the sim's size x the drawn size factor; the same in every LOD, so no flicker when a fish changes LOD). 0 = off.
// fin_flank: the fins lying over the flank (the sickle pectoral; below fin_flank_y, so not the dorsal) take this share of the
// flank's light (mir_spread's, in the flank tint): a bluefin trevally's pectoral is a pale translucent sickle, not a dark tick
// (A6b lifted the flank under it, so the unlit fin drew the stamp). 0 = off.
uniform float tone_spread = 0.0;
uniform float fin_flank = 0.0;
// fin_over: through the web of a fin lying over the flank (same place as fin_flank's) the eye sees the fish, not the water: the see-through
// loses this share. Fades out on a small fish, whose fins were judged as they are. Without it the trevally's blue side fin glowed white over
// its dark flank up close (22 Dec): fin_see laid the bright water of the far side over it.
uniform float fin_over = 0.0;
uniform vec2 fin_flank_y = vec2(0.12, 0.06);   // object y (body lengths) where the fin share starts / is full, going down
uniform vec2 fin_flank_x = vec2(-0.02, 0.08);  // object x (head +0.5): fins ahead of this only (pectoral + pelvic, not the anal fin's spines)
// Round A12 (Fable blind in-game critique 18 Dec, gap 2: "style A fish come out the same blue as the water, no silver"). Measured on the
// m38 school view: flank - water +1.4 L*, flank C* 23 vs water 26: the fish IS the water. Root: every silver term took the COAT's
// colour as the mirror's reflectance (mir = ALBEDO; belly_lift / mir_spread at body scale; the fins' belly_tint) and the coat's mirror
// zone is painted cool silver (0.78, 0.83, 0.88), so the water's own blue came back filtered through blue again, and A6b's flank_mint
// leaned it to mint. A fish's silver is a guanine multilayer of mixed spacings: a broadband, spectrally flat mirror (Denton & Land
// 1971; Jordan et al. 2012, "non-polarizing broadband multilayer reflectors in fish"); colour on a silver fish comes from the
// chromatophores over it (the back) and from what it reflects, never from the mirror. mirror_neutral: the share by which every
// silver term's reflectance is its coat colour's luminance (flat) instead of the colour itself. 0 = today's.
uniform float mirror_neutral = 0.0;
// scale_mirror (26 Dec): the mirror lies IN the scales. Up close it leans with each one (the near normal map: maker coat/skin.lean and the scales' own relief), so a
// silver side breaks the water it reflects into a flash here and a dark plate there; on the body's smooth form alone it was one even grey sheet, the blind judges'
// first fault on every silver fish. 1 = as the scales lie; it goes as the fish grows small (cl_small), where a scale is under a pixel. 0 = the smooth form.
uniform float scale_mirror = 0.0;
// mirror_lobe (round A12b, Fable advisor 18 Dec): the silver is a ROUGH mirror. Carangid platelets scatter a few degrees about the
// vertical and a curved flank turns inside a pixel, so a pixel's mirror holds the MEAN of the water's light over a vertical fan of
// reflected rays, not the light along the one level ray (mirror_aa / px_small lay the normal level: the level ray is nearly the
// darkest direction in the field, the water behind the fish by construction). The fan: 5 taps (1 2 3 2 1) in elevation about the
// reflected ray, half-width mirror_lobe rad + mirror_lobe_px x the platelet normal's turn in the pixel (fwidth) + mirror_lobe_small x
// cl_small. It is the wide limit that mir_spread (and belly_lift's mirror share) drew with masks. 0 = today's single ray.
uniform float mirror_lobe = 0.0;
// mir_spread_open (A12c): the share by which mir_spread's flank band and outline fade are lifted, leaving only the mirror map (svb) to place it.
// Diagnostic 18 Dec: with both masks and svb at 1 the flank rose +8 L* (the masks ate ~4x of the term). 0 = today's.
uniform float mir_spread_open = 0.0;
uniform float mirror_lobe_px = 1.0;
uniform float mirror_lobe_small = 0.0;
// fin_shows (24 Dec, garden judges three rounds running: the snapper's side fin "a pale, opaque card"): the web of a side fin is a clear skin, and what shows through it is the
// flank it lies over, stripes and all. The body's coat lies in its map as seen from the side (creature_school_mesh.gd flank_uniforms measures how), so the eye's line through the
// fin is carried on to the flank and the coat is read there. Where the line misses the fish (a fin spread out, a fish from ahead) the web shows water, as before.
// fin_clear (24 Dec): a part of a fin that its map calls clear (alpha under 0.62 down to 0.3: the comb of ray tips outside a clownfish's black rims, the web of a snapper's side fin) is as good as
// not there: nine tenths of what lies behind it shows. Read as a film like the rest of the fin (fin_see) those rims were a solid white ribbon round every fin. Near level only: there the map has
// the texels to tell a clear web from the fin's own mipped edge.
uniform float fin_clear = 0.0;
uniform float fin_shows = 0.0;           // x the web's thinness (1 - its alpha): how much of the flank shows
uniform sampler2D under_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 under_map = vec4(0.0);      // map u = x * X + y, v = z * Y + w on the side at z < 0, half a map further on the other
uniform vec3 under_at = vec3(0.0);       // the flank's own plane there (|z|), and from where to where along the fish its outline is given
uniform vec2 under_rim[9];               // that outline: its lower and upper edge (body lengths)
uniform float under_seen = 0.0;          // 1 = a posed fish in a still: UV2 is the place on the body's map behind each of the fin's points as this one camera sees it (creature_school_mesh.gd flank_seen), x < 0 = none
const float UNDER_SHADE = 0.5;          // DEFAULT: the light passes the web twice, and the fin stands in its own shade on the flank
varying vec4 cl_pack;                    // (several in one: a shader has 32 slots in all and this one fills them)
#define cl_tone cl_pack.x
#define cl_over cl_pack.z
#define cl_under cl_pack.yw
#define cl_finfl (fin_flank * cl_over)
uniform float use_ao_tex = 0.0;
#define cs_back cl_pl3.w       // (a free number of the creature's light, slots)
// the swim of the living fish (the maker's wave.envelopes_by_speed: half swing and lag at stations along it, at three speeds), held as the points of one smooth curve each
// (creature_school_mesh.gd wave_points): 15 even steps from snout to tail and one point past each end. x goes with sin(phase), y with -cos(phase). A smooth curve and not a
// table's straight pieces, because the bend itself is read off it: the muscles swell by it, and a corner in it would show as a crease.
uniform vec2 wave_p0[18];
uniform vec2 wave_p1[18];
uniform vec2 wave_p2[18];
uniform vec3 env_u = vec3(1.0, 2.0, 3.0);   // the speeds (BL/s) of the three
// lit by the water physics like the seabed: the sun's beam at the fish's depth with the light net, the fill's depth change, GGX specular
#define CL_FLESH
#define CL_KEPT
#include "res://look/creature_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)

// fin_through (28 Dec, Gary: "Fish fins. They should be somewhat see through yes, for some species"): a fin close by lies over the finished picture, so what stands behind it shows through its web: the sand, a
// coral, another fish. Drawn with the solid things it could only show the water's own colour (fin_see), and a sergeant major's clear back fin stood teal over pale sand. The near fins' material has a second
// one after it (creature_school_mesh.gd through_material, this shader with FIN_THROUGH), and of the two one draws: that one where the picture behind is whole, this one where it is not (an eye out of the
// water, a fish seen through the ship's glass ball, which bends the picture) and into the sun's shadow map. Toward both borders and toward the size at which the near level ends (fin_through_px, the
// length of the fish on screen) what shows goes over into the water's colour, so nothing jumps
uniform float fin_through = 0.0;
uniform float fin_through_px = 450.0;
uniform float fin_through_bl = 0.2;      // the species' length (m)
global uniform float sea_eye_wave;
global uniform float water_alive;      // glowing plankton: how bright the eye sees the light a swimmer wakes round itself (adapters/godot/plankton.gd; 0 = none, by day)
#define cl_wakes COLOR.a      // (how much of it this fish wakes: with its speed. In the free fourth of the mesh's colour, whose slot is Godot's own: a varying more did not fit the Mac, tests/test_shader_slots.gd)
global uniform vec4 ship_lens;      // the ship's glass ball: its middle, its radius (look/ship_lens.gdshaderinc)
// In two passes: the first takes from the picture what the web keeps back, colour by colour (FIN_DIM, blend_mul), so a yellow fin lets yellow through; the second adds the fin's own light. The first writes
// depth, so where a pair of fins overlaps only the nearer one's light is added. What both keep back was taken twice, if the farther one came first: a dark leaf with a hard edge inside every belly fin (1 Jan).
// So the fish's far fin of a pair, as this eye sees it, is left out of the first pass, and dims the picture in the second: every colour as its most kept one, and what it lets through of the others comes from the water behind it (PAIR_OFF: a fin this far off the fish's middle is one of a pair, body lengths)
const float PAIR_OFF = 0.004;
const vec3 THROUGH_WEB = vec3(0.80, 0.25, 0.8);
const vec2 THROUGH_DEEP = vec2(0.3, 0.8);      // DEFAULT: how far under the wave the eye must be: from | whole (m)
bool fin_laid_over(vec3 eye, vec3 at, float size) {
	if (fin_through < 0.5 || water_y + sea_eye_wave - eye.y < THROUGH_DEEP.x || at.y > water_y - 0.05) return false;
	vec3 to = at - eye, o = ship_lens.xyz - eye; float far = length(to), b = dot(o, to / max(far, 1e-4)), r = ship_lens.w + 0.6 * size;
	return ship_lens.w <= 0.0 || length(o) < ship_lens.w || b < 0.0 || far < b || length(o - to / max(far, 1e-4) * b) > r;
}

// Where the wave holds station s at this phase: how far aside, how steeply (d/ds) and how sharply bent (d2/ds2). Blended at U between the two nearest speeds, the end ones held outside.
vec3 lateral(float s, float ph, float U) {
	bool hi = U > env_u.y; float u = hi ? clamp((U - env_u.y) / max(env_u.z - env_u.y, 1e-5), 0.0, 1.0) : clamp((U - env_u.x) / max(env_u.y - env_u.x, 1e-5), 0.0, 1.0);
	float t = clamp(s, 0.0, 1.0) * 15.0; int i = min(int(t), 14); float f = t - float(i), g = 1.0 - f; vec2 beat = vec2(sin(ph), -cos(ph));
	vec4 c; for (int j = 0; j < 4; j++) c[j] = dot(beat, hi ? mix(wave_p1[i + j], wave_p2[i + j], u) : mix(wave_p0[i + j], wave_p1[i + j], u));
	vec3 o = vec3(dot(c, vec4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, 3.0 * g * g * g - 6.0 * g * g + 4.0, f * f * f)) / 6.0,
		dot(c, vec4(-g * g, 3.0 * f * f - 4.0 * f, -3.0 * g * g + 4.0 * g, f * f)) * 7.5, dot(c, vec4(g, 1.0 - 3.0 * g, 1.0 - 3.0 * f, f)) * 225.0);
	o.x += o.y * (s - clamp(s, 0.0, 1.0)); return o;
}

// The spine of a turning fish (25 Dec, Gary: "motion to be 10/10 too so the rigging and skeleton / muscle deformation etc need to accommodate for that"). Until now a turn slid
// every slice of the body sideways along a parabola: the fish grew a fifth longer, its stalk lost half its thickness and its skull bent with it. Now the line of the spine
// is truly curved: it keeps its length, every slice stands square to it, the head stays one stiff piece, and the bend runs back along the body, the front ahead of the rear.
uniform vec4 spine_at = vec4(0.42, 0.32, 0.62, 0.92);      // stations (0 snout .. 1 tail): where the fish hangs on its path, the head's end, where the front bend hands over to the rear one, the tail's stalk
vec3 spine_arc(float to, float k, float run) {      // a piece of the line `run` long, starting in the direction `to` (rad) and curved by k: how far it goes back, how far aside, its last direction
	float h = 0.5 * k * run; float c = abs(h) < 1e-3 ? 1.0 : sin(h) / h; return vec3(cos(to + h) * c * run, sin(to + h) * c * run, to + k * run);
}
vec3 spine_line(float s, vec2 k) {      // the place and direction of the line at station s, seen from where it hangs: (back, aside, rad)
	if (s < spine_at.x) { vec3 a = spine_arc(0.0, k.x, max(s, spine_at.y) - spine_at.x); float d = min(s - spine_at.y, 0.0); return a + vec3(cos(a.z) * d, sin(a.z) * d, 0.0); }
	vec3 a = spine_arc(0.0, k.x, min(s, spine_at.z) - spine_at.x); if (s <= spine_at.z) return a;
	vec3 b = spine_arc(a.z, k.y, min(s, spine_at.w) - spine_at.z); float d = max(s - spine_at.w, 0.0); return vec3(a.xy + b.xy + vec2(cos(b.z), sin(b.z)) * d, b.z);
}

// The flesh of a bent body (the same day): muscle keeps its volume, so where the skin is pressed together, on the inside of a bend, it stands out and up, and on the outside it is drawn flat.
// By beam theory a slice bent by k swells across by k z / 2 of its size (z = how far a point lies to the inner side).
uniform float flesh = 1.0;              // 1 = as measured flesh, 0 = a stiff hull
uniform vec2 flesh_at = vec2(0.3, 0.44);      // the stations over which the stiff head gives way to it
// The muscle that lifts the skull (the epaxials, from its back edge along the first two thirds of the trunk, Camp and Brainerd 2014): it shortens as the head comes up, so it stands higher
// behind the nape, and what stands on it, the back fin's foot, rides up with it. The share is that of the skull's own reach, whatever its degrees.
uniform float nape_swell = 0.09;        // DEFAULT, ESTIMATE: how much thicker the muscle over the spine is with the skull lifted all the way (it shortens by about a tenth and keeps its volume)
uniform vec4 nape_at = vec4(0.24, 0.34, 0.42, 0.68);      // the stations where it begins, is full, is still full, and has run out

// A fish in a hard box (28 Dec, the boxfish and the cowfish: their plates are grown into one shell from the lips to the tail's stalk). Nothing of the shell bends, whatever wave or turn the fish
// is given: only the stalk that comes out of its rear and the tail on it swing, as on a hinge, and the fins stand on the shell. The horns of a cowfish reach back past the stalk, so it is not the
// station alone that says what is shell: it is what lies further off the stalk's own line than the stalk is thick.
uniform vec3 box_at = vec3(0.0);      // the station where the shell ends, how high the stalk's line lies, how far off it the stalk reaches (body lengths; school_node.gd _box_uniforms); 0 = a fish that bends
float boxed(float s, vec3 at, float drive) { return mix(s, min(s, box_at.x), drive > 0.02 ? 1.0 - step(2.5, drive) : smoothstep(box_at.z, 1.35 * box_at.z, length(at.yz - vec2(box_at.y, 0.0)))); }

// the back and belly fins' soft rays lean on top of the body wave: a share (COLOR.g = 1 - share, the maker's rig.median_sway) of the
// sway their own root (COLOR.b = 1 - how far ahead it is, body lengths) had this many beats ago (extras swim.rig.median_sway); an export without the channel draws 1 = none
uniform float fin_sway_delay = 0.125;
uniform float fin_back_reach = 1.0;      // body lengths that COLOR.b counts to (extras swim.rig.median_sway.reach)
// A thread that streams from a fin (a moorish idol's banner) hangs in the water behind its OWN root, not over the body it passes: from a third of a body length behind it on (THREAD) it takes the
// swing its root has, and that runs down it as a slow wave that grows. Read as body, all of it past the tail swung stiffly with the tail's tip. Ordinary rays end before that (22 fish: 0.22 at most).
const vec2 THREAD = vec2(0.30, 0.62);
const vec2 THREAD_WAVE = vec2(1.15, 1.6);      // ESTIMATE from films of living idols: beats of delay a body length; its swing's growth a body length (share of the root's)
float thread_sway(float root, float far, float ph, float U) { return (1.0 + THREAD_WAVE.y * far) * lateral(root, ph - 6.2831853 * THREAD_WAVE.x * far, U).x; }

// The head's bones without a skeleton (fish/head_motion.gd 0.1.0): the export's own weights ride in CUSTOM0 (jaw, throat bar, maxilla, premaxilla)
// and CUSTOM1 (lip membrane at the corner, gill cover, the cover's lower fan), each turned as the maker's rig turns it (rig.py, pose_head.py,
// head_clip.py), so an open mouth in a school is the mouth the maker's stress test passed. Which fish does what comes a texel a fish.
uniform float enclosed = 0.0;
const vec2 GILL_LIT = vec2(0.10, 2.00);              // DEFAULT: what of their colour the gills show behind a cover lifted a crack, and one lifted all the way
const vec3 TOOTH_SHUT = vec3(0.11, 0.075, 0.07);      // DEFAULT: ... the teeth in a mouth hardly open: in the lips' shade, in the light the lining throws back
const vec2 MOUTH_FORM = vec2(0.42, 1.30);             // DEFAULT: what light a face in the mouth has that is turned away from the opening, and one turned to it
uniform vec4 lip_rose = vec4(0.0);                    // the mouth's own tissue, which the skin inside the lips goes over into (COLOR.r: maker cage/near_mouth.py lip_in); a 0 = an export that does not say
const vec3 LIP_ROSE_SUN = vec3(0.67, 1.59, 1.11);    // DEFAULT: ... and that tissue's own colour in the sun: 1 / what the maker paints it redder by for the water's green-blue light (blender/interior.py MOUTH_ROSE); without it a rim glowed red in the corner of a wide open mouth
const float LIP_SUN = 0.12;                          // DEFAULT: what of the sun is left where the lip's inner side has gone over into the mouth's own tissue (COLOR.r)
const float LIP_SHADE = 0.8;                         // DEFAULT: how much of the light two shut lips take from each other where they touch (COLOR.g: maker cage/near.py LIP_SHUT)
const float LIP_SEES = 0.35;                         // DEFAULT, ESTIMATE: how bright a mouth's inside is beside the water outside, as a wet rim mirrors it
const vec2 LIP_PARTED = vec2(0.02, 0.22);            // DEFAULT (share of the full gape): from here to here they come apart
const vec2 MOUTH_SEES = vec2(0.24, 0.60);              // DEFAULT: from what baked shade on (red, linear) a place in the mouth mirrors that water, and where it does in full: a wall deep in the throat sees the palate, not the water's roof (it stood there as a flat grey plate, 29 Dec)
const vec4 MOUTH_WET = vec4(60.0, 0.5, 12.0, 0.04);  // DEFAULT: the bright water mirrored in wet teeth and gums: how narrow, how strong, and the soft sheen round it: how narrow, how strong
uniform float head_on = 0.0;
uniform sampler2D head_tex : filter_nearest, repeat_disable, hint_default_black;   // x = INSTANCE_ID, y = head_row: jaw, throat, cover, skull, 0 .. 1
instance uniform int head_row = 0;
uniform float eye_gaze = 0.0;           // the eye's own material: its pupil slides at most this far on the iris disc (share of the disc; 0 = no eye)
// The eye as a clear dome (23 Dec, Gary: "Eyes might have regressed too"; maker cage/eye.py dome_mesh, extras eye.dome). The map is the iris alone. On this
// material NORMAL is the eye's own axis and TANGENT the way to the snout (creature_school_mesh.gd), the same over the whole eye; the dome's curve is drawn
// here, a pixel at a time, so its highlight has no facets. What the dome does: the iris lies under it and shifts as the view turns; the bright water
// overhead is mirrored in it as ONE soft-edged light that keeps to its place in the world, not on the eye; its foot sits in the socket's own shade.
uniform vec3 eye_dome = vec3(0.0);      // x how far it stands over the rim (eye radii), y how far its facing leans out at the rim (sine), z the eye's radius on the map (UV); y 0 = no dome
uniform vec2 eye_catch = vec2(0.15, 0.05);   // the mirrored light's radius and the width of its edge (eye radii)
uniform float eye_catch_light = 1.0;    // x a white sheet's brightness in the water's full light at this depth
const float EYE_CATCH_REACH = 0.58;     // DEFAULT: that light never leaves the dome (eye radii): a flat lamp would slide off a flank eye seen from in front and leave it dead (art direction)
// What the dome mirrors is the bright round of the surface overhead, not a lamp: near the middle of the eye it is round, toward the rim the dome narrows it across and draws it out along
// the rim, and the waves gnaw its edge. (One hard white dot, the same on every fish at every angle, read as a button: four blind judges, 25 Dec)
uniform vec3 eye_window = vec3(0.45, 0.70, 0.24);      // DEFAULT, ESTIMATE from photos of living fish: how much narrower and how much longer it is at its furthest out; how deep the waves cut its edge
// The iris as a living one is built: a sheet of silver under a thin dark stain, not paint (living bluestripe snappers, iNaturalist 25906811 and 14126203: bright where the sheet leans to the
// surface, under and behind the pupil, dark over it, broken into soft streaks that change as the eye turns). rgb its tint, a how much of the iris is that sheet (0 = paint alone).
uniform vec4 eye_foil = vec4(0.0);
uniform float eye_foil_in = 0.6;        // where the sheet begins: the pupil's edge (share of the iris)
uniform vec4 eye_hole = vec4(1.0, 0.0, 0.0, 2.0);      // the pupil's own outline: how much longer than tall, how its long way rises toward the snout (radians), how much narrower its front end is, and 2 = an oval, higher = a bar with blunt ends; maker eye_look/outline.py. 1, 0, 0, 2 = a circle
uniform vec4 eye_flat = vec4(0.0, 1.0, 0.0, 0.0);      // an upper edge of its own on that outline (a boxfish's, a cowfish's: the iris hangs into the pupil from above): 1 / its height over the middle, what brings the area back, how it rises toward the snout, how it hangs in at its middle; 0, 1, 0, 0 = none
uniform vec2 eye_lip_to = vec2(-0.75, 0.66);      // ... where it is strongest (x toward the snout, y up): behind and above as a rule; a cowfish's clear skin shows as a pale rim under its eye (record paint.eye.look.lip_to)
uniform float eye_lip = 0.0;            // where clear skin runs over the eye's edge it shows as a soft pale line, strongest behind and above (record paint.eye.look.lip; Gary's moray close-ups, 28 Dec)
uniform vec2 eye_point = vec2(0.0);     // the pupil's small point toward the snout: how much further out it lies there (share), where (radians over the snout); maker eye_look/maps.py pointed
const float FOIL_CUP = 0.42;            // DEFAULT: how far the sheet leans toward the pupil at the iris's edge (slope): the light overhead is met under the pupil, as on the photos
const float FOIL_WAVE = 0.08;           // DEFAULT: the slope of its unevenness: at 0 one clean crescent, over 0.4 tinsel
uniform vec2 eye_slime = vec2(0.008, 0.05);      // the clear layer's own pale tint where it is seen through its length; the bright line where it meets the skin
uniform vec4 eye_socket = vec4(0.0, 0.0, 0.0, 1.0);    // the skin behind the clear layer past the iris (linear), and how far out the iris goes (share of the rim); 1 = it fills the eye
uniform vec3 eye_ring[24];      // that skin's colour at 24 turns round the eye (linear; 0 = toward the snout, on over the brow): a bar through the eye runs on to the iris
uniform float eye_ring_on = 0.0;
uniform float eye_full = 0.0;      // that ring's pigment as the skin beside it wears it (pigment_full, below; the iris keeps its paint)
const float EYE_INDEX = 0.86;           // DEFAULT: 1 / the clear layer's index as seen. In water a real cornea hardly bends light, so at the bulge's edge one looks out through its other side into the water
const float EYE_WINDOW_ON = 0.5;        // DEFAULT: ... and how small it is on an eye seen end on, from in front of the fish: at its full size it filled half the narrow pupil, and living ones are deep black there (blind judge, 26 Dec)
const float EYE_BROW = 0.5;             // DEFAULT: how dark the iris lies in the brow's shade at its upper edge. Living snappers, sergeant majors and clownfish are all darkest over the pupil; one even tone read as a flat disc (blind judge, 25 Dec)
const float EYE_FULL = 0.2;             // DEFAULT: the iris swells out with the eye, by this share of the dome's height. Measured on a living clownfish head-on (iNaturalist 149269077): from the pupil to the eye's own outline
                                        // 0.10 to 0.13 of the eye's width in the picture; here 0.11. (Flat under a dome of 0.52 it was 0.19 to 0.34 = goggles; swollen by 0.62 the pupil touched the outline = 0.04.)
const float EYE_LOW = 0.6;              // DEFAULT: where the iris leaves a ring of soft clear skin round it, it sits this share of that ring lower: living ones' ring is wider over the iris (eight close photos, 27 Dec)
const vec3 EYE_OWN = vec3(0.22, 0.022, 0.14);      // DEFAULT: how far each fish's iris is its own: turned (radians), borders bent (eye radii), lighter or darker (share)
const float EYE_ROLL = 0.8;            // DEFAULT: ... and as the eye turns the whole iris goes along in that ring, by this share of its width: a ball that rolls, not a pupil that slides on a fixed disc (28 Dec: on a snapper's wide pupil that alone could not be seen)
const vec2 EYE_GEL = vec2(0.85, 0.62);  // DEFAULT: that ring in the skin's own colour: this share of it in the brow's shade over the iris, and this under it
const float EYE_CHAMBER = 0.06;         // DEFAULT: the iris lies this far under the rim's plane in its middle (eye radii)
varying flat vec4 cl_gaze;               // (on the skin and the fins: this fish's own coat, individual.gd coat; the light organ's surface has no gaze: x carries how far its light is on)
// A light organ (maker light_organ.py, surface 'glow'): it shines by itself, each fish blinking its own (head_motion.gd, third set of rows).
// Far off the lamp is far under a pixel: it is drawn at least organ_px wide with its light thinned by as much, so a school in the dark stays
// a cloud of steady points and does not twinkle by the pixel grid.
// Never in the sun's own view (a parallel one): there its metres told it to be a thousand times as large, and the whole fish stood in its own lamp's shadow, black by day (28 Dec).
uniform vec3 organ_glow = vec3(0.0);     // its light (linear, exposed units: 0.18 = middle grey, the same on the screen by day and night); 0 = no organ
uniform vec3 organ_at = vec3(0.0);       // its middle on the fish's +z side (body lengths, the mesh's frame)
uniform float organ_r = 0.03;            // its mean radius (body lengths)
uniform float organ_px = 2.2;
uniform vec4 head_far = vec4(0.0);      // each drive's reach (rad)
uniform float hy_share = 0.0;           // the throat bar's turn a turn of the jaw
uniform vec2 jaw_pv; uniform vec2 hy_pv; uniform vec2 mx_pv;
uniform vec4 uj_table[17];              // the upper jaw over the gape, 0 .. full: maxilla turn, premaxilla turn (rad), its slide x, y
uniform vec4 rc_table[17];              // the lip membrane at the corner: it turns with the jaw about mx_pv, then moves by x, y; and the maxilla's glide after its turn, z w
uniform float mouth_mood = 0.0;         // how far a mood moves the mouth's corners (body lengths; each point's share is baked in CUSTOM1.w); how strongly rides in the fraction of the lamp row's fish number (head_motion.gd put_light)
uniform vec3 cov_pv; uniform vec3 cov_ax; uniform vec3 fan_ax;   // the left cover (z < 0 here); the right one is its mirror
uniform vec2 neck_p0; uniform vec2 neck_p1; uniform vec2 neck_share = vec2(1.0, 0.5); uniform vec3 neck_x;

// The jaw muscle under the cheek (maker head_clip CHEEK_SWELL, extras.head_motion.cheek): it swells as the mouth shuts and is drawn thin while it stands open;
// how hard it works is the lamp row's third number (head_motion.gd pull). On the skin alone.
uniform vec4 cheek_at = vec4(0.0);      // its middle (x, y, the mesh's frame) and its two radii; radii 0 = none
uniform float cheek_swell = 0.0;        // how far it stands out at a hard bite (body lengths)

void cheek_pose(inout vec3 v, inout vec3 n, float pull) {
	vec2 d = v.xy - cheek_at.xy; vec2 q = d / cheek_at.zw; float h = cheek_swell * pull * exp(-1.3 * dot(q, q)) * smoothstep(0.1, 0.6, abs(n.z));
	vec3 g = vec3(-2.6 * h * d / (cheek_at.zw * cheek_at.zw), 0.0); v += n * h; n = normalize(n - (g - n * dot(g, n)));
}

// The eye and the skin it sits in move as one (28 Dec 2026, Gary: "Maybe we should not have eyelids at all. Let the tissue and eye move around for emoting, more like in real life"; from 24 Dec
// a skin fold slid over the eye here as a lid). A fish's eye rolls in a soft ring of skin: where it turns to, that ring is drawn along and pressed into a low fold, on the other side it is drawn
// out; and the whole of it can stand out of the head or sink in. One field moves the clear dome and the skin round it, so no gap can open between them. Told in the eye's own frame
// (x toward the snout, y up, z out along its axis, eye radii). How far: the eye's own gaze (head_row + 5) and the lamp row's fourth number (head_motion.gd seat): 2 + how far it stands out, -1 .. 1; 0 = as built.
uniform vec4 seat_eye = vec4(0.0);      // the eye on the z side: its middle (the mesh's frame) and its rim's radius; radius 0 = it does not move
uniform vec3 seat_axis = vec3(0.0, 0.0, 1.0);
uniform vec2 seat_oval = vec2(0.0);     // no eye's rim is a true circle: its radius is 1 + x cos 2a + y sin 2a (a from the snout, up); the field is told on the circle and laid on the oval
uniform float seat_soft = 0.0;          // 1 = the skin round this eye lies in over the ball (packed since 27 Dec: maker cage/near.py orbit_skin)
uniform float seat_free = 1.0;          // how freely this species' eyes roll in the skin (eye_ways.gd): more on those whose eyes stand out like turrets
const float SEAT_REACH = 1.8;           // DEFAULT (eye radii): skin further out stays where it is
const float SEAT_SLIDE = 0.15;          // DEFAULT, ESTIMATE (eye radii): the eye and its ring go this far with a full turn of the gaze ...
const float SEAT_TILT = 0.20;           // DEFAULT, ESTIMATE: ... and lean this much: they sink on the side it turns to and rise on the other
const float SEAT_LIT = 0.25;            // DEFAULT: the light on the ball follows that lean by this share: by all of it, an eye that glanced up flashed pale and its pupil grey
const float SEAT_FOLD = 0.05;           // DEFAULT (eye radii): ... and this high the skin before it folds up
const float SEAT_STAND = 0.18;          // DEFAULT, ESTIMATE (eye radii): the eye stands this much further out, or in, at a mood's most
const vec2 SEAT_REST = vec2(0.4, -0.2); // the gaze at which it lies as built (head_motion.gd GAZE_REST)
const float SOFT_REACH = 1.35;          // DEFAULT (eye radii): the skin out to here is soft ...
const float SOFT_MATT = 0.7;            // DEFAULT: ... and does without this much of the coat's gloss
const vec3 EYE_FOOT = vec3(0.60, 0.50, 0.46);      // DEFAULT: the skin where it meets the eyeball lies in its shade, warm with the light skin throws on skin; gone within EYE_FOOT_TO
const float EYE_FOOT_TO = 0.07;         // DEFAULT (eye radii)
// how much of that shade lies at a height over the eye's middle (eye radii): the skin hangs over the ball above and runs flat on to it below. The same all round it drew one ring more (blind judge, 28 Dec: "a lens in steps")
float eye_fold(float y, float least) { return mix(least, 1.0, smoothstep(-0.55, 0.65, y)); }

// The eye's clear dome is a piece of a ball standing `rise` over a rim of radius 1 (maker cage/eye.py cap): its height at e rim radii from the middle.
float eye_cap(float e, float rise) { float h = max(rise, 1e-3), rs = (1.0 + h * h) / (2.0 * h); return sqrt(max(rs * rs - e * e, 0.0)) - (rs - h); }

// How far out a pupil's edge lies at the angle a (0 = the snout, a quarter turn = up), x its mean radius; and the farthest of all.
float eye_edge(float a) {
	float k = sqrt(eye_hole.x), c = cos(a - eye_hole.y) / k, q = sin(a - eye_hole.y) * k, b = pow(pow(abs(c), eye_hole.w) + pow(abs(q), eye_hole.w), 2.0 / eye_hole.w), m = eye_hole.z * c * q * q, r = inversesqrt(b);
	for (int i = 0; i < 2; i++) r -= (b * r * r + m * r * r * r - 1.0) / (2.0 * b * r + 3.0 * m * r * r);
	if (eye_flat.x > 0.0) { float h = max(sin(a - eye_hole.y) - eye_flat.z * cos(a - eye_hole.y), 0.0), u = eye_flat.x * h * (1.0 + eye_flat.w * h * h * h); u *= u; r *= r; r = eye_flat.y * inversesqrt(sqrt(1.0 / (r * r) + u * u)); }      // (the fourth power = the maker's CORNER)
	return r;
}
float eye_edge_far() { return eye_flat.y * sqrt(max(eye_hole.x, 1.0 / eye_hole.x)); }

// The iris of an eye that turns: its pupil (radius rp) goes along whole and round, the iris is narrow on the side it turns to and wide on the other, and its rim stays in the socket. ip: a point of the iris,
// rim at 1; back comes the point of the iris as painted that is seen there. (Until 28 Dec the pupil's own outer part was held back too: turned far, it bent.)
vec2 eye_turned(vec2 ip, vec2 g, float rp, float rim) {
	if (dot(ip, ip) >= rim * rim) return ip / rim;
	rp = min(rp * 1.02, 0.95); float m = 0.9 * max(mix(rim, 1.0, 0.15) - rp, 0.09); g *= m / sqrt(m * m + dot(g, g)); vec2 d = ip - g; float r = length(d); if (r <= rp) return d;      // (a wide pupil goes a little way in under the skin's edge, as a living one does)
	vec2 way = d / r; float b = dot(g, way), far = sqrt(max(b * b + rim * rim - dot(g, g), 0.0)) - b, u = clamp((r - rp) / max(far - rp, 1e-3), 0.0, 1.0);      // (how far on the way from the pupil's edge to the rim)
	return normalize(mix(way, g + way * far, u)) * mix(rp, 1.0, u);
}

// What head_motion.gd put_gaze lays into one number: where the eye looks, and where the skin has come, which is softer and follows it. 0 = nothing was written.
vec4 gaze_of(vec4 q) { return step(0.5, q) * (floor(q) / 1000.0 - 2.0); }
vec4 gaze_skin(vec4 q) { return step(0.5, q) * (fract(q) - 0.5) / 0.24; }

vec3 seat_at(vec3 p, vec2 g, float stand) {
	float e = length(p.xy), w = (1.0 - smoothstep(0.95, SEAT_REACH, e)) * smoothstep(-1.1, -0.6, p.z), d = dot(p.xy, g), f = (e - 1.35) / 0.16;
	return vec3(p.xy + w * SEAT_SLIDE * g, p.z + w * (SEAT_STAND * stand - SEAT_TILT * d) + SEAT_FOLD * max(d, 0.0) / max(e, 0.1) * exp(-f * f) * step(-0.6, p.z));
}

void seat_pose(inout vec3 v, inout vec3 n, inout vec3 t, vec2 g, float stand, bool ball) {
	vec3 m = vec3(1.0, 1.0, v.z < 0.0 ? -1.0 : 1.0), c = seat_eye.xyz * m, ax = seat_axis * m, d = (v - c) / seat_eye.w;
	if (dot(d, d) > SEAT_REACH * SEAT_REACH + 1.3) return;
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) - ax * ax.y), fw = cross(up, ax); fw *= fw.x < 0.0 ? -1.0 : 1.0;
	vec3 p = vec3(dot(d, fw), dot(d, up), dot(d, ax)); if (p.z < -1.1 || p.z > 1.0) return;
	mat3 f = mat3(fw, up, ax), wide = mat3(fw * (1.0 + seat_oval.x) + up * seat_oval.y, up * (1.0 - seat_oval.x) + fw * seat_oval.y, ax);
	p.xy = mat2(vec2(1.0 - seat_oval.x, -seat_oval.y), vec2(-seat_oval.y, 1.0 + seat_oval.x)) * p.xy / (1.0 - dot(seat_oval, seat_oval)); vec3 q = wide * seat_at(p, g, stand);
	v = c + seat_eye.w * q;
	if (ball) { n = normalize(n + SEAT_LIT * SEAT_TILT * (g.x * fw + g.y * up)); t = normalize(t - n * dot(n, t)); return; }      // (the dome has one facing all over: it leans as a whole)
	vec3 s = normalize(t - n * dot(n, t)), w = cross(n, s), qs = wide * seat_at(p + 0.02 * (s * f), g, stand) - q, qw = wide * seat_at(p + 0.02 * (w * f), g, stand) - q;      // (its slopes, from two steps beside it)
	vec3 nn = cross(qs, qw); if (dot(nn, nn) > 1e-12) n = normalize(nn); t = normalize(qs - n * dot(n, qs));
}

void turn2(inout vec3 v, inout vec3 n, inout vec3 t, vec2 p, float a) {
	float c = cos(a), s = sin(a); mat2 m = mat2(vec2(c, s), vec2(-s, c));
	v.xy = p + m * (v.xy - p); n.xy = m * n.xy; t.xy = m * t.xy;
}

vec3 turn3(vec3 d, vec3 u, float a) { return d * cos(a) + cross(u, d) * sin(a) + u * dot(d, u) * (1.0 - cos(a)); }

// A breath parts the lips in front and leaves their sides together: the lips are soft and longer than the bone under them, and only a wider gape draws them off each other (living bluestripe snappers,
// iNaturalist 25906811 and 356663727). Turned with the bone alone, every breath opened the mouth along its whole width: "a wide flat sulky slot" from the front (blind judge, 25 Dec).
uniform vec4 lip_line = vec4(0.0);           // the shut mouth from the side: its corner, its front (x y, body lengths; z 0 = not known: off)
const vec2 LIP_PART = vec2(0.55, 1.0);       // DEFAULT: on a breath the lips lie together from the corner to the first share of the line, and part wholly from the second on
// ... and by how far to the side a point lies, not only by how far back: a clownfish's snout is broad and flat, all of its front lies equally far forward, and it parted from side to side as one straight slit
// (three blind judges, 26 Dec). Living ones open a short soft lens in the middle third and a little beyond (iNaturalist, five head-on).
uniform float lip_wide = 0.0;                // how far to the side the shut mouth's corners lie (body lengths; 0 = not known: off)
const vec2 LIP_SIDE = vec2(0.0, 0.85);       // DEFAULT (share of the way out to the corner): wholly parted at the middle, together from here on
const vec2 LIP_OPEN = vec2(0.15, 0.45);      // DEFAULT (share of the full gape): from here on their sides open too; here they have gone all the way
const vec2 LIP_DEEP = vec2(0.030, 0.012);    // DEFAULT (body lengths under the line): bone, lip
float lip_turn(vec3 v, float jaw) {      // how much of the jaw's turn a point of the lower lip takes
	if (lip_line.z == 0.0) return 1.0;
	float f = (v.x - lip_line.x) / (lip_line.z - lip_line.x), under = mix(lip_line.y, lip_line.w, clamp(f, 0.0, 1.0)) - v.y;
	float mid = lip_wide > 0.0 ? 1.0 - smoothstep(LIP_SIDE.x, LIP_SIDE.y, abs(v.z) / lip_wide) : 1.0;
	return mix(1.0, smoothstep(LIP_PART.x, LIP_PART.y, f) * mid, smoothstep(LIP_DEEP.x, LIP_DEEP.y, under) * smoothstep(-0.4, 0.0, f) * (1.0 - smoothstep(LIP_OPEN.x, LIP_OPEN.y, jaw)));
}

// The linked mouth (29 Dec 2026; maker mouth_system.py, fish/head_motion.gd): jaw, jaw bone, lips, throat, cheeks and gill covers as eight baked shapes; the bones above then rest, but for the neck's.
uniform float mouth_on = 0.0;
uniform sampler2D mouth_tex : filter_nearest, repeat_disable, hint_default_black;      // 64 points a row, 16 texels each: where each shape takes the point, then how it turns its normal
void mouth_pose(inout vec3 V, inout vec3 N, inout vec3 T, vec4 id, vec4 a, vec4 b) {
	ivec3 q = ivec3(id.xyz * 255.0 + 0.5); int k = q.x + 256 * q.y + 65536 * q.z - 1; if (k < 0) return;
	ivec2 at = ivec2((k & 63) * 16, k >> 6); vec3 v = vec3(0.0), n = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		v += a[i] * texelFetch(mouth_tex, at + ivec2(i, 0), 0).xyz + b[i] * texelFetch(mouth_tex, at + ivec2(i + 4, 0), 0).xyz;
		n += a[i] * texelFetch(mouth_tex, at + ivec2(i + 8, 0), 0).xyz + b[i] * texelFetch(mouth_tex, at + ivec2(i + 12, 0), 0).xyz;
	}
	V += v; n += N; N = dot(n, n) > 1e-8 ? normalize(n) : N; vec3 t = T - N * dot(N, T); T = dot(t, t) > 1e-8 ? normalize(t) : T;
}

void head_pose(inout vec3 V, inout vec3 N, inout vec3 T, vec4 w0, vec4 w1, vec4 d) {
	float g = d.x * head_far.x; float wt = w0.x + w0.y + w0.z + w0.w + w1.x + w1.y + w1.z;
	float x0 = V.x;
	if (wt > 0.002 && mouth_on < 0.5) {
		// (what is left of the skin stays, less than nothing too: the weights are bytes, and a row of them can add up to 256. Held at 0 there, the whole place was drawn 1/255 too large,
		// 0.002 of the length from its neighbours: a saw edge along every fish's chin, lips and gill cover seen close, 26 Dec)
		float left_ = 1.0 - wt; vec3 v = V * left_, n = N * left_, t = T * left_; vec3 a, b, c;
		float q = clamp(d.x, 0.0, 1.0) * 16.0; int k = min(int(q), 15); vec4 uj = mix(uj_table[k], uj_table[k + 1], q - float(k)), rc = mix(rc_table[k], rc_table[k + 1], q - float(k));
		if (w0.x > 0.0) { a = V; b = N; c = T; turn2(a, b, c, jaw_pv, g * lip_turn(V, d.x)); v += w0.x * a; n += w0.x * b; t += w0.x * c; }
		if (w0.y > 0.0) { a = V; b = N; c = T; turn2(a, b, c, hy_pv, hy_share * g + head_far.y * d.y); v += w0.y * a; n += w0.y * b; t += w0.y * c; }
		if (w0.z > 0.0) { a = V; b = N; c = T; turn2(a, b, c, mx_pv, uj.x); a.xy += rc.zw; v += w0.z * a; n += w0.z * b; t += w0.z * c; }
		if (w0.w > 0.0) { a = V; b = N; c = T; turn2(a, b, c, mx_pv, uj.y); a.xy += uj.zw; v += w0.w * a; n += w0.w * b; t += w0.w * c; }
		if (w1.x > 0.0) { a = V; b = N; c = T; float lt = lip_turn(V, d.x); turn2(a, b, c, mx_pv, g * lt); a.xy += lt * rc.xy; v += w1.x * a; n += w1.x * b; t += w1.x * c; }
		if (w1.y + w1.z > 0.0) {
			vec3 m = vec3(1.0, 1.0, V.z * cov_pv.z < 0.0 ? -1.0 : 1.0); float e = d.z * head_far.z * m.z;      // mirrored about the middle: the axis' z and the turn change sign
			vec3 p = cov_pv * m; vec3 u = cov_ax * m, f = fan_ax * m;
			v += w1.y * (p + turn3(V - p, u, e)) + w1.z * (p + turn3(V - p, f, e));
			n += w1.y * turn3(N, u, e) + w1.z * turn3(N, f, e); t += w1.y * turn3(T, u, e) + w1.z * turn3(T, f, e);
		}
		V = v; N = normalize(n); T = normalize(t);
	}
	if (d.w > 0.0) {      // the head lifts on the neck, all that rides on it with it
		float up = d.w * head_far.w;
		float k0 = clamp((x0 - neck_x.y) / (neck_x.x - neck_x.y), 0.0, 1.0), k1 = min(clamp((x0 - neck_x.z) / (neck_x.y - neck_x.z), 0.0, 1.0), 1.0 - k0);
		vec3 a = V, b = N, c = T, e = V, f = N, i = T;
		turn2(a, b, c, neck_p1, neck_share.y * up);
		turn2(e, f, i, neck_p0, (neck_share.x - neck_share.y) * up); turn2(e, f, i, neck_p1, neck_share.y * up);
		float r = 1.0 - k0 - k1; V = r * V + k1 * a + k0 * e; N = normalize(r * N + k1 * b + k0 * f); T = normalize(r * T + k1 * c + k0 * i);
	}
}

// The side fins without a skeleton: CUSTOM2 = how far a point goes with the first and the last ray of its pectoral (r g) or pelvic (b a), each turned about its
// own head on the bone (maker rig.ray_hold, swim_clip.fan_strokes); how far, fish/head_motion.gd says (a fourth set of rows).
uniform float fan_on = 0.0;
uniform vec3 fan_pv[4];        // the heads of the first and the last ray: pectoral, pelvic; the left fin's (z < 0 here), the right is its mirror
uniform vec3 fan_axes[4];      // the row of heads (positive lifts the fin off the body) and the fin's own normal: pectoral, pelvic
uniform float side_clear = 0.0;  // 1 = its side fins are clear as glass (a sergeant major's): on a small fish they draw in to their root, for what shows through them is the fish's own side. Drawn whole they lay as a white slash over its stripes (creature_school_mesh.gd side_fins_clear)
uniform vec3 fan_far[2];       // pectoral, a whole stroke: lift, how far the first and the last ray turn apart (rad); pelvic: how far it turns back to lie on the belly (rad), its length
uniform float fan_wing = 0.0;  // 1 = this species' side fins beat up and down as wings (28 Dec, fish/gait.gd: wrasses, surgeonfish, the moorish idol); they stood off and swung to and fro like oars on every fish
const float WING_MOST = 1.05;   // DEFAULT (rad)
uniform float fan_sweep = 0.0; // the pectoral swings down as it leaves the body and up as it comes back: so far (rad) where its tip hangs a whole stroke behind

const float BELLY_ROOT = 4.0;  // (the skin's weights give a belly fin's root a tenth of its own way, for the sway of a soft fin: here only its foot in the skin stays behind)
const float BELLY_IN = 0.7;    // ... and the two come together under the middle of the belly (creature_school_mesh.gd BELLY_IN)
const float THIN_SMALL = 0.7;  // DEFAULT, by eye: how much of the sun a small fish's outline and the light through its fins' edges lose
const float FIN_SHADE = 0.92;  // DEFAULT, ESTIMATE: the share of the sun that the body takes from its own side and belly fins when it stands before it
const float BELLY_SHUT = 0.7;  // DEFAULT, ESTIMATE: a belly fin laid back is this much narrower than spread
const float FAN_LONG = 4.5;    // DEFAULT (1/BL): a side fin's tip lies about 0.22 body lengths off its root

void fan_pose(inout vec3 V, inout vec3 N, inout vec3 T, vec4 w, vec4 d, float larger) {
	int f = w.x + w.y > w.z + w.w ? 0 : 1; vec2 a = f == 0 ? w.xy : w.zw;
	if (a.x + a.y < 0.002) return;
	vec3 m = vec3(1.0, 1.0, V.z * fan_pv[2 * f].z < 0.0 ? -1.0 : 1.0);
	float high = floor(d.z / 16.0); d.z -= 16.0 * high; high = high > 0.5 ? 0.01 * high - 1.28 : 0.0;      // (.. and how high the two stand as wings, rad)
	float up = f == 0 ? (V.z > 0.0 ? d.x : d.y) : d.z, wide = d.w * m.z, by = floor(up / 16.0);      // (head_motion.gd bent: the lift, and how far the tip hangs behind)
	up = (up - 16.0 * by) * fan_far[f].x * m.z; by = by > 0.5 ? (0.01 * by - 1.28) * m.z : 0.0; float down = by * fan_sweep * sign(fan_far[f].y); by *= FAN_LONG * fan_far[f].x;
	V += (a.x + a.y) * larger * (V - (a.x * fan_pv[2 * f] + a.y * fan_pv[2 * f + 1]) / (a.x + a.y) * m);      // (this fish's own fins: longer or shorter from the bone out)
	if (f == 1) {      // the pair under the belly: 0 = laid back along it, its rays drawn together, 1 = as it stands when the fish hangs, more = held out ahead (creature_school_mesh.gd belly_fins)
		float W = min(BELLY_ROOT * (a.x + a.y), 1.0), open = d.z - 16.0 * floor(d.z / 16.0), turn = W * (open - 1.0) * fan_far[1].x; const vec3 Z = vec3(0.0, 0.0, 1.0); vec3 p = fan_pv[2] * m, c = fan_axes[3] * m, q = V - p;
		float back = W * clamp(1.0 - open, 0.0, 1.0); q -= c * dot(q, c) * BELLY_SHUT * back; q.z *= 1.0 - BELLY_IN * back; V = p + turn3(q, Z, turn); V.y += back * fan_far[1].z; N = normalize(turn3(N, Z, turn)); T = normalize(turn3(T, Z, turn)); return;
	}
	vec3 u = fan_axes[2 * f] * m, o = fan_axes[2 * f + 1] * m, v = V, n = N, t = T; float r = 1.0 - a.x - a.y; V *= r; N *= r; T *= r;      // (r below 0 is right: head_pose)
	if (f == 0 && fan_wing > 0.5) {
		// a wing: the fin comes off the body, turns about its own length until its first ray leads and its face lies level, and beats about the fish's long axis, the tip behind the root, the
		// leading edge down on the way down and up on the way up (bird wrasse, Walker and Westneat 1997: both fins together, 125 to 173 degrees in all, about 20 degrees off the vertical)
		float to_side = v.z > 0.0 ? 1.0 : -1.0, off = abs(up), g = smoothstep(0.1, 0.8, off), out_ = max(off, 1.45 * g), beat = (by == 0.0 ? 0.0 : by / (FAN_LONG * fan_far[f].x)) * m.z;
		// (one turn for each point, as much of it as the point is fin: near the root it bends round. Mixed from where it lay and where it went, a fin turned so far was torn at its foot)
		float W = a.x + a.y, h = a.y / W; vec3 p = mix(fan_pv[0], fan_pv[1], h) * m; W = min(W, 1.0); const vec3 X = vec3(1.0, 0.0, 0.0), Y = vec3(0.0, 1.0, 0.0), Z = vec3(0.0, 0.0, 1.0);
		float rise = high + 0.55 * beat * FAN_LONG * length(v - p); rise = WING_MOST * tanh(rise / WING_MOST);      // (the flank is in the way: it never comes nearer to it than this)
		float a_x = -to_side * W * rise, a_y = -to_side * W * ((out_ - off) * 0.9 + 0.22 * g), a_z = -g * W * (1.15 + 0.5 * beat), a_o = W * wide * mix(fan_far[0].y, fan_far[0].z, h), a_u = W * out_ * m.z;
		V = p + turn3(turn3(turn3(turn3(turn3(v - p, o, a_o), u, a_u), Z, a_z), Y, a_y), X, a_x); N = turn3(turn3(turn3(turn3(n, u, a_u), Z, a_z), Y, a_y), X, a_x); T = turn3(turn3(turn3(turn3(t, u, a_u), Z, a_z), Y, a_y), X, a_x);
		N = normalize(N); T = normalize(T); return;
	}
	for (int k = 0; k < 2; k++) {
		vec3 p = fan_pv[2 * f + k] * m; float e = wide * (k == 0 ? fan_far[f].y : fan_far[f].z) + down, q = k == 0 ? a.x : a.y;
		float w_up = up + by * length(v - p);
		V += q * (p + turn3(turn3(v - p, o, e), u, w_up)); N += q * turn3(turn3(n, o, e), u, w_up); T += q * turn3(turn3(t, o, e), u, w_up);
	}
	N = normalize(N); T = normalize(T);
}

// The back fins, the belly's and the tail rise and fold (23 Dec, Gary: "Fins need their bases too"; maker cage/fin_fold.py): CUSTOM3 = each point's own ray's hinge (x, y), its turn
// when the fin lies down (rad), and its drive: 0 spiny back fin .. 1 soft back fin, 2 belly, 3 tail. How far, head_motion.gd says (a fifth set of rows: 0 as it stands, 1 folded, below 0 raised).
uniform float fold_on = 0.0;

// A triggerfish swims with the soft rays of its back fin and of the fin under its belly (28 Dec, Gary: "each should carry its own motion fingerprint"; Korsmeyer 2002: both at one rate, the tail only
// helps in a hurry): each ray leans to one side and the other about its own hinge, a little after the ray ahead of it, so a wave runs back along the fin and drives the fish on. d.z = how far a
// ray leans, d.w = where the wave stands (rad; head_motion.gd put_spine). A squirrelfish that hangs still shivers with the same rays. Where the two fins do not lean alike (a boxfish hovers on its
// belly fin alone, its back fin joins as it goes faster: Hove 2001), d.w also carries the belly fin's own lean, in thousandths of a rad, over the turns of the wave.
uniform float ray_waves = 0.0;           // waves in a body length of fin; 0 = none
void ray_wave(inout vec3 V, inout vec3 N, inout vec3 T, vec4 w, vec4 d) {
	float own = floor(d.w / 8.0); d.w -= 8.0 * own; if (own > 0.0 && w.w > 1.5) d.z = 0.001 * own;
	vec2 r = V.xy - w.xy; float len = length(r), k = 6.2831853 * ray_waves, g = smoothstep(0.25, 0.7, w.w) * (0.55 + 0.45 * smoothstep(0.0, 0.12, len));
	float at = d.w - k * (0.5 - w.x) - 5.0 * len, th = d.z * g * sin(at), c = cos(th), s = sin(th), slope = len * d.z * g * cos(at) * k, up = r.y < 0.0 ? -1.0 : 1.0;      // (a soft ray's tip comes after its root)
	V = vec3(w.xy + r * c, V.z * c + len * s); N = normalize(vec3(N.x - N.z * slope, N.y * c - up * s * N.z, N.z * c)); T = normalize(T + vec3(0.0, 0.0, T.x * slope));
}

void fold_pose(inout vec3 V, inout vec3 N, inout vec3 T, vec4 w, vec4 d) {
	turn2(V, N, T, w.xy, w.z * (w.w < 1.5 ? mix(d.x, d.y, clamp(w.w, 0.0, 1.0)) : w.w < 2.5 ? d.z : d.w));
}

// The tail is a fan of springy rays, not a plate (27 Dec, Gary: "Tails need to be better too"). The swim wave gave every point of a slice the same way aside, so the whole fan swung as one stiff
// board from its root to its tips. A living one is led by its two stout edges: the thin middle trails behind them and the fan cups the water, the upper lobe goes farther aside than the lower
// one and ahead of it, the tips trail their own rays, and the fan stands tallest at mid stroke and draws in where it turns back. Measured on swimming fish: the upper lobe farther by 15 % (chub
// mackerel) to 50 % (bluegill), the lower one 6 to 7 % of a beat behind it (Lauder 2000), the tail a fifth taller at mid stroke than at its turning points (Flammang and Lauder 2008).
uniform vec4 tail_flex = vec4(0.0);      // creature_school_mesh.gd tail_give: the longest ray's reach from its hinge, where on it the give begins (body lengths), the outermost rays' angle from straight back (rad), how far the fan gives (0 = a plate, 1 = a soft fan)
const vec3 TAIL_LAG = vec3(0.01, 0.085, 0.22);      // beats behind the wave: at the upper lobe's tip, at the lower one's, and what the thin middle has at the same reach (ESTIMATE: it closes the fan into a shallow cup)
const float TAIL_TIP_LAG = 0.06;         // ESTIMATE: ... and what every tip trails its own ray by
const float TAIL_LEAD = 0.16;            // MEASURED (above): the upper lobe swings this much farther than the wave, the lower one this much less
const float TAIL_BREATH = 0.28;          // MEASURED (above), as a share of the way it folds: from mid stroke, where it stands widest, to where it turns back
const vec2 TAIL_BOW = vec2(0.35, 1.45);  // ESTIMATE from photos of swimming snappers (27 Dec): a ray bends as the fan draws in: near its root it turns this much of the way, at its tip this much, so the lobes end in a curve. Turned whole, the leading edges stayed two straight sticks
const float TAIL_LATE = 0.16;           // ESTIMATE: ... and nothing of it trails by more than this share of a beat: the thin middle of a square tail is as long as its edges, and at 0.28 it swung against them, bent like an S
const float TAIL_BEND = 0.45;            // ESTIMATE: ... and however hard the tail beats, a ray gives way by no more than this much of its own length (its slope against the stiff ray it would be). The lags above are shares of a beat, so what they
//   bend a ray by grew with the swing and had no end: in a hard start the lobes of a triggerfish's broad tail rolled right over and showed their backs (fish maker thread, 27 Dec)
vec3 tail_wave(vec2 p, vec2 hinge, float ph, float U, float amp) {      // how far aside this point of the fan stands; how much of the give it has; its place across the fan, -1 lower edge .. 1 upper edge
	vec2 e = p - hinge; float q = clamp((length(e) - tail_flex.y) / max(tail_flex.x - tail_flex.y, 1e-4), 0.0, 1.0), u = clamp(atan(e.y, max(-e.x, 1e-4)) / tail_flex.z, -1.0, 1.0); q *= sqrt(q);
	float edge = u * u, lag = tail_flex.w * (mix(TAIL_LAG.z, u > 0.0 ? TAIL_LAG.x : TAIL_LAG.y, edge) * q + TAIL_TIP_LAG * q * q), stiff = amp * lateral(0.5 - p.x, ph, U).x; lag /= sqrt(1.0 + lag * lag / (TAIL_LATE * TAIL_LATE));
	float give = amp * (1.0 + TAIL_LEAD * u * q) * lateral(0.5 - p.x, ph - 6.2831853 * lag, U).x - stiff, most = TAIL_BEND * max(length(e) - tail_flex.y, 1e-4);
	return vec3(stiff + give / sqrt(1.0 + give * give / (most * most)), q, u);
}

// Every fish its own (core/m36_individual, creature_school_mesh.gd who_table): one number a fish, two rows of four. Its build is laid on last, over whatever the head
// and the fins are doing; its coat in fragment(), all of it worked out from the species' one map.
uniform float who_on = 0.0;
uniform float who_coat = 0.0;            // this surface wears the coat (skin and fins)
uniform sampler2D who_tex : filter_nearest, repeat_disable, hint_default_black;      // x = the fish, y 0 = depth, belly, fins, tail; 1 = warm, marks, blush, place
uniform vec3 who_ground = vec3(0.0);     // the coat's ground and its main mark (linear; maker skin.own_range): how much of a mark a pixel is, its own colour says
uniform vec3 who_mark = vec3(0.0);
const vec2 WHO_FREE = vec2(0.012, 0.05);  // DEFAULT (body lengths from the fish's middle plane): its marks lie as painted from the first in, and move freely from the second out
uniform vec2 who_uv = vec2(0.0);         // the map's run over a body length, along the fish and up (0 = laid out another way: the coat is not bent)
uniform vec2 who_bend = vec2(0.022, 0.009);      // DEFAULT: the coat's marks lie up to about this far from the species' own place (body lengths: along, up)
uniform float who_laid = 0.0;            // 1 = this map runs its own way from place to place (a fin's: along and across its rays): its run is read off the surface, pixel by pixel
uniform float who_half = 0.0;            // half the main mark's own width (body lengths; own_range mark_half_BL; 0 = its edges stay where they are)
uniform float who_thin = 0.07;           // MEASURED 25 Dec: how much a mark thins and widens along its run (x that half width, about). On three living bluestripe snappers a stripe's breadth varies by 3 to 9 % along its middle two thirds; at 0.24 it was 15 to 24 %, a wavy ribbon
uniform float who_blush = 1.0;
const vec3 WHO_WARM = vec3(1.05, 0.92, 0.83);      // DEFAULT (art direction): one step warmer (green gives way most: a yellow coat has no blue to lose, it goes from lemon to orange)
const vec3 WHO_ROSE = vec3(1.02, 0.80, 0.80), WHO_BRUISE = vec3(0.80, 0.80, 0.93);      // DEFAULT: a full blush and a full bruise, x the skin

// skin paler than both the ground and the mark lies half way between them by its colour alone: a white chin between yellow and blue was read as half a stripe,
// and a blue smear grew on it (23 Dec). How far a colour lies on the bright side of the line from ground to mark, squared
const float WHO_PALE = 14.0;
// How fast the field that bends the marks (WHO_RUN) and the one that widens them (WHO_RUN_W) change along the fish, up it and through it. Through it: a fish's two sides are not each other's mirror
// image, so its flanks must lie well apart in the field (0.2 of a body: 0.9 of its strength); but the marks cross its back in one piece. Until 25 Dec each side had a field of its own from the middle
// line on, and a clownfish's black lines met there with a step; parted faster than this, they cross the back in waves
const vec3 WHO_RUN = vec3(3.1, 3.1, 7.0), WHO_RUN_W = vec3(11.0, 17.0, 12.0);
const float WHO_DRAW = 2.5;      // DEFAULT: how far a whole step of w draws the map along, where the mark's edge is sharpest (x half the mark's half width). Nothing is drawn out more than about 1.7 x; at 6 the map folds over itself
float who_pale(vec3 off) { float l = max(dot(off, vec3(0.57735)), 0.0); return l * l; }
vec3 who_wave(vec3 p) {      // a slow endless field, -1 .. 1 an axis, no two places alike
	return vec3(sin(p.x * 2.1 + 1.7 * sin(p.y * 1.3 + p.z)), sin(p.y * 2.3 + 1.6 * sin(p.z * 1.1 + p.x * 1.4)), sin(p.z * 1.9 + 1.8 * sin(p.x * 1.2 + p.y * 0.9)));
}

void who_build(inout vec3 v, vec3 rest, vec4 b, float tail_own) {      // (tail_own: 1 on the body and the tail, 0 on a back or belly fin that sweeps out over it: a moorish idol's banner took the tail's own height and stood up at the tail's root)
	float s = 0.5 - rest.x; float trunk = smoothstep(0.12, 0.38, s) * (1.0 - 0.75 * smoothstep(0.55, 0.9, s));      // (the face keeps its shape: an eye must stay round)
	float g = b.x + b.y * smoothstep(0.03, -0.10, rest.y);
	v.y *= 1.0 + trunk * g + tail_own * b.w * smoothstep(0.86, 0.98, s); v.z *= 1.0 + 0.7 * trunk * g;
}

// (25 Dec) a fish throws its shadow from a little inside its own skin, by this share of its length. Its shadow comes from the simple copy, whose flat faces stand a few millimetres
// out of the drawn skin, and one dot of the sun's map is 4 mm wide: a lit brow got dark blocks, and a flank went from light to dark along a ruled line where the copy's faces turned
// away. From inside, only what truly stands between the skin and the sun shades it; where the body turns from the sun its own roundness darkens it (test S52).
const float SHADE_IN = 0.02;
const float FIN_DOWN = 0.15;      // (a fin that the sun runs along: this far down the light, about the length of a belly fin)
// Only ever away from the sun or across it, never toward it: a face that looks away from the sun, drawn in along its normal, rises toward the sun instead, 2 % of the length, and where the fish is thinner than
// that it comes out on top. The mouth's roof laid a lattice of dots over a trevally's nose (26 Dec), a squirrelfish's chin a dark blot above its upper lip (28 Dec): so such a face goes as far down the light instead (only left where it was, it still blotted what lies within a dot of the sun's map over it).
vec3 shade_in(vec3 n, vec3 to_sun) { return (n - 2.0 * to_sun * min(dot(n, to_sun), 0.0)) * SHADE_IN; }

void vertex() {
	// px_small: this fish's length in rendered px (the mesh is one body length, scaled by the instance)
	float fish_px = length(MODEL_MATRIX[0].xyz) * abs(PROJECTION_MATRIX[1][1]) * 0.5 * VIEWPORT_SIZE.y / max(length((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz), 1e-3), small = px_small * (1.0 - smoothstep(px_small_len.y, px_small_len.x, fish_px));
	float laid = 0.0;      // (1 = the belly fins lie folded)
	float s = 0.5 - VERTEX.x;      // (the place along the body at rest: a moving jaw keeps its place in the swim wave)
	cl_gaze = vec4(0.0); vec3 rest = VERTEX;
	if (organ_glow.b > 0.0) {
		cl_gaze.x = head_on > 0.5 ? texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).x : 1.0;
		vec3 c = organ_at * vec3(1.0, 1.0, VERTEX.z < 0.0 ? -1.0 : 1.0);
		float px = organ_r * length(MODEL_MATRIX[0].xyz) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / max(length((MODELVIEW_MATRIX * vec4(c, 1.0)).xyz), 1e-3);
		float k = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(1.0, organ_px / px); VERTEX = c + (VERTEX - c) * k; cl_gaze.x /= k;
	}
	if (head_on > 0.5) {
		if (eye_gaze > 0.0) { vec4 gz = gaze_of(texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 5), 0)); cl_gaze.xy = eye_gaze * (VERTEX.z > 0.0 ? gz.xy : gz.zw);
			if (who_on > 0.5) { float me = texelFetch(who_tex, ivec2(int(texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).y + 0.5), 1), 0).w; if (me != 0.0) cl_gaze.zw = vec2(fract(me * 5.13 + (VERTEX.z > 0.0 ? 0.0 : 0.37)), fract(me * 2.71) + 0.001); } }      // (this eye's own number, this fish's own number)
		if (cheek_at.z > 0.0) { float pull = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).z; if (abs(pull) > 0.01) { vec3 kv = VERTEX, kn = normalize(NORMAL); cheek_pose(kv, kn, pull); VERTEX = kv; NORMAL = kn; } }
		if (seat_eye.w > 0.0) {
			float seat = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).w;
			if (seat > 0.0) { vec4 gz = gaze_skin(texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 5), 0)); vec3 ev = VERTEX, en = normalize(NORMAL), et = TANGENT; seat_pose(ev, en, et, ((VERTEX.z > 0.0 ? gz.xy : gz.zw) - SEAT_REST) * seat_free, seat - 2.0, eye_gaze > 0.0); VERTEX = ev; NORMAL = en; TANGENT = et; }
		}
		if (CUSTOM1.w * mouth_mood > 0.0) { float mc = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).y; mc = (mc - floor(mc + 0.5)) / 0.45; VERTEX.xy += CUSTOM1.w * mouth_mood * vec2(-0.3 * abs(mc), mc); }      // (up or down, and a little back)
		vec4 hd = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row), 0);
		if (mouth_on > 0.5) { vec3 mv = VERTEX, mn = normalize(NORMAL), mt = TANGENT; mouth_pose(mv, mn, mt, CUSTOM0, texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 30), 0), texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 35), 0)); VERTEX = mv; NORMAL = mn; TANGENT = mt; }
		if (hd.x + hd.y + hd.z + hd.w > 0.0) { vec3 hv = VERTEX, hn = NORMAL, ht = TANGENT; head_pose(hv, hn, ht, CUSTOM0, CUSTOM1, hd); VERTEX = hv; NORMAL = hn; TANGENT = ht; }
		vec4 build = vec4(0.0);
		if (who_on > 0.5) {
			int who = int(texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 10), 0).y + 0.5); build = texelFetch(who_tex, ivec2(who, 0), 0);
			if (who_coat > 0.5) cl_gaze = texelFetch(who_tex, ivec2(who, 1), 0);
		}
		if (fan_on > 0.5) {
			vec4 fd = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 15), 0); laid = 1.0 - clamp(fd.z - 16.0 * floor(fd.z / 16.0), 0.0, 1.0);
			if (fd.x + fd.y + fd.z > 0.0 || build.z != 0.0 || fan_far[1].x != 0.0) { vec3 fv = VERTEX, fn = NORMAL, ft = TANGENT; fan_pose(fv, fn, ft, CUSTOM2, fd, build.z); VERTEX = fv; NORMAL = fn; TANGENT = ft; }
			if (side_clear * small > 0.0) { float fs = CUSTOM2.x + CUSTOM2.y; if (fs > CUSTOM2.z + CUSTOM2.w) VERTEX = mix(VERTEX, fan_pv[0] * vec3(1.0, 1.0, fan_pv[0].z * VERTEX.z < 0.0 ? -1.0 : 1.0), side_clear * small * min(4.0 * fs, 1.0)); }
		}
		if (fold_on > 0.5) {
			vec3 fv = VERTEX, fn = NORMAL, ft = TANGENT; vec4 fd = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 20), 0); vec4 own = CUSTOM3;
			if (tail_flex.w > 0.0 && CUSTOM3.w > 2.5) { float a = lateral(0.97, INSTANCE_CUSTOM.r, INSTANCE_CUSTOM.g).x, b = lateral(0.97, INSTANCE_CUSTOM.r + 1.5707963, INSTANCE_CUSTOM.g).x; fd.w += TAIL_BREATH * min(INSTANCE_CUSTOM.a * swim_on, 1.0) * (a * a / max(a * a + b * b, 1e-9) - 0.5); float bow = mix(TAIL_BOW.x, TAIL_BOW.y, clamp(length(fv.xy - CUSTOM3.xy) / tail_flex.x, 0.0, 1.0));
				own.z = bow * (CUSTOM3.z * fd.w + (head_on > 0.5 ? tail_flex.w * texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 25), 0).y : 0.0)); fd.w = 1.0; }      // (.. and the whole fan leans a little, each fish its own way: head_motion.gd fan_lean)
			fold_pose(fv, fn, ft, own, fd);
			if (ray_waves > 0.0 && CUSTOM3.w > 0.25 && CUSTOM3.w < 2.5) { vec4 rd = texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 25), 0); if (rd.z > 0.002 || rd.w > 8.0) ray_wave(fv, fn, ft, CUSTOM3, rd); }
			VERTEX = fv; NORMAL = fn; TANGENT = ft;
		}
		if (who_on > 0.5) { vec3 wv = VERTEX; who_build(wv, rest, build, smoothstep(0.9, 1.0, COLOR.b)); VERTEX = wv; }
	}
	cs_back = smoothstep(back_lo, back_hi, normalize(NORMAL).y) * countershade;
	cl_up = smoothstep(-0.1, 0.6, normalize(NORMAL).y);
	cl_flank = smoothstep(flank_lo.x, flank_lo.y, normalize(NORMAL).y) * (1.0 - smoothstep(flank_hi.x, flank_hi.y, normalize(NORMAL).y));
	float sc_hash = fract(sin(length(MODEL_MATRIX[0].xyz) * 9173.31) * 43758.5453);
	cl_tone = 1.0 + tone_spread * (2.0 * sc_hash - 1.0);
	cl_over = smoothstep(fin_flank_y.x, fin_flank_y.y, VERTEX.y) * smoothstep(fin_flank_x.x, fin_flank_x.y, VERTEX.x);
	if (fin_shows > 0.0 && under_seen > 0.5) { cl_over = step(0.0, UV2.x); cl_under = UV2; }
	else if (fin_shows > 0.0) {
		float on = rest.z > 0.0 ? 1.0 : -1.0; vec3 d = VERTEX - (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		float face = -on * d.z / length(d); vec2 q = VERTEX.xy + d.xy * clamp((VERTEX.z * on - under_at.x) / max(-on * d.z, 0.15 * length(d)), 0.0, 1.0);
		// (is there a fish behind it at all: the eye's line half way into the body, against the outline there. Asked on the flank's plane, drawn on for ever, a fin spread wide of the fish and seen from ahead showed white belly where water lay behind it)
		vec2 h = VERTEX.xy + d.xy * clamp((VERTEX.z * on - 0.5 * under_at.x) / max(-on * d.z, 0.05 * length(d)), 0.0, 1.0);
		float k = clamp((h.x - under_at.y) / (under_at.z - under_at.y), 0.0, 1.0) * 8.0; vec2 rim = mix(under_rim[int(min(k, 7.0))], under_rim[int(min(k, 7.0)) + 1], k - floor(min(k, 7.0)));
		cl_over = CUSTOM2.r + CUSTOM2.g <= 0.0 ? 0.0 : smoothstep(0.1, 0.4, face) * smoothstep(-0.004, 0.02, min(min(h.y - rim.x, rim.y - h.y), min(h.x - under_at.y + 0.12, under_at.z + 0.14 - h.x)));      // (a pectoral, over its whole length: the window above ends half way along a long one)
		cl_under = CUSTOM2.r + CUSTOM2.g <= 0.0 ? vec2(-1.0) : q * under_map.xz + under_map.yw + vec2(0.0, on > 0.0 ? 0.5 : 0.0);      // (a pelvic hangs under the belly, a back or belly fin stands on its edge: nothing of the flank behind them. Taken for a side fin's, a trevally's clear belly fin was painted with pale lace, its own belly's coat, 29 Dec)
		// (glass lies in the light of what stands behind it: lit as the raised fin, a snapper's clear web glowed like white cloth before its shaded belly)
		if (fin_clear > 0.0 && CUSTOM2.r + CUSTOM2.g > 0.0) NORMAL = normalize(mix(normalize(NORMAL), vec3(0.0, -0.3, on), 0.6 * cl_over * smoothstep(0.62, 0.3, textureLod(albedo_tex, UV, 2.0).a)));
	}
	if (enclosed > 0.0 || lip_rose.a > 0.0) { vec4 hd = head_on > 0.5 ? texelFetch(head_tex, ivec2(INSTANCE_ID, head_row), 0) : vec4(0.0); cl_under = hd.xy; if (enclosed > 0.0) cl_over = hd.z; }      // (neither the lining nor the skin has a fin's words to carry: how far the cover and the jaw stand open, for its light)
	cl_belly = belly_fin > 0.0 ? smoothstep(belly_y.x, belly_y.y, VERTEX.y) : smoothstep(belly_ny.x, belly_ny.y, normalize(NORMAL).y);
	float ph = INSTANCE_CUSTOM.r;
	float U = INSTANCE_CUSTOM.g; cl_wakes = smoothstep(1.5, 5.0, U);
	float bend = INSTANCE_CUSTOM.b;
	float amp = INSTANCE_CUSTOM.a * swim_on;
	// a side fin or a belly fin stands on the slice it grows from and is carried by it whole: led by the slices behind it, it would bend along a flank it does not touch
	float on_fin = clamp(CUSTOM2.r + CUSTOM2.g + CUSTOM2.b + CUSTOM2.a, 0.0, 1.0); int of_fin = CUSTOM2.r + CUSTOM2.g > CUSTOM2.b + CUSTOM2.a ? 0 : 2; vec3 foot = 0.5 * (fan_pv[of_fin] + fan_pv[of_fin + 1]);
	float sl = fan_on > 0.5 ? mix(s, 0.5 - foot.x, on_fin) : s; if (box_at.x > 0.0) sl = boxed(sl, rest, fold_on > 0.5 ? CUSTOM3.w : 0.0); vec3 wave = amp * lateral(sl, ph, U);
	float back_of = (1.0 - COLOR.b) * fin_back_reach, thr = smoothstep(THREAD.x, THREAD.y, back_of);
	if (thr > 0.0) wave = mix(wave, amp * vec3(thread_sway(s - back_of, back_of, ph, U), (thread_sway(s - back_of, back_of + 0.02, ph, U) - thread_sway(s - back_of, back_of - 0.02, ph, U)) / 0.04, 0.0), thr);
	float rise = 0.0, run = 0.0; vec4 ray = vec4(0.0);      // how steeply the fan leans aside from its lower edge to its upper one; how far along its ray a point of the tail stands; that ray's root: how far aside, its direction, and the ray's own way from there to this point and at it (rad)
	if (tail_flex.w > 0.0 && fold_on > 0.5 && CUSTOM3.w > 2.5) {
		const float H = 0.004; vec2 at = rest.xy; vec3 here = tail_wave(at, CUSTOM3.xy, ph, U, amp);
		if (here.y > 0.0) {
			wave.x = here.x; wave.y = (tail_wave(at - vec2(H, 0.0), CUSTOM3.xy, ph, U, amp).x - here.x) / H; rise = (tail_wave(at + vec2(0.0, H), CUSTOM3.xy, ph, U, amp).x - here.x) / H;
		}
		run = max(CUSTOM3.x - at.x, 0.0); vec3 root = amp * lateral(0.5 - CUSTOM3.x, ph, U); root.y = clamp(root.y, -0.9, 0.9);
		ray = vec4(root.x, asin(root.y), atan(wave.x - root.x - root.y * run, max(run, 1e-4)), atan(wave.y - root.y));
	}
	float w = wave.x, dw = clamp(wave.y, -0.9, 0.9), lean = asin(dw);
	vec2 turn = vec2(bend); if (head_on > 0.5) turn.y += texelFetch(head_tex, ivec2(INSTANCE_ID, head_row + 25), 0).x;
	if (box_at.x > 0.0) turn = vec2(0.0, turn.y);
	vec3 line = spine_line(sl, turn);
	float curve = wave.z + (sl < spine_at.z ? turn.x : turn.y);      // how sharply it bends here (1 / body length), plus = the +z side is the inner one
	float inner = curve * flesh * smoothstep(flesh_at.x, flesh_at.y, sl) * (1.0 - smoothstep(0.9, 1.0, sl)) * (fan_on > 0.5 ? mix(VERTEX.z, sign(VERTEX.z) * abs(foot.z), on_fin) : VERTEX.z);
	if (head_on > 0.5) VERTEX.y += nape_swell * texelFetch(head_tex, ivec2(INSTANCE_ID, head_row), 0).w * smoothstep(nape_at.x, nape_at.y, s) * (1.0 - smoothstep(nape_at.z, nape_at.w, s)) * clamp(VERTEX.y, 0.0, 0.2) * (1.0 - on_fin);
	VERTEX.yz += 0.5 * inner * mix(vec2(VERTEX.y, 0.5 * VERTEX.z), vec2(foot.y, 0.5 * abs(foot.z) * sign(VERTEX.z)), fan_on > 0.5 ? on_fin : 0.0);
	// the slice, square to the line: x back along it, z across it
	if (run > 0.0) lean = ray.y + ray.w;
	float ang = line.z + lean; float c = cos(ang), sn = sin(ang); vec2 ahead = vec2(c, -sn), aside = vec2(sn, c);
	float fsw = 1.0 - COLOR.g; if (fsw > 0.003 && box_at.x == 0.0) w += fsw * amp * lateral(s - back_of, ph - 6.2831853 * fin_sway_delay, U).x;
	float back = line.x - dw * dw * max(sl - 0.5, 0.0) / 6.0;      // (the wave takes its length out of the body too)
	// a ray of the tail keeps its length however it bends: it goes on from the stalk's end in the stalk's direction and turns away from it by the angle of its give. Laid out like the body, by how far
	// aside each point goes and by its last slope, a broad tail's edge was drawn in past the middle of its own rays in a hard start, and the fan folded over
	if (run > 0.0) { float to = ray.y + ray.z, less = run * (1.0 - cos(to)), at_root = sin(ray.y); w = ray.x + run * sin(to); back = line.x - at_root * at_root * max(sl - run - 0.5, 0.0) / 6.0 - less * cos(line.z); line.y -= less * sin(line.z); }
	VERTEX.xz = vec2(0.5 - spine_at.x - back, line.y) + w * vec2(sin(line.z), cos(line.z)) + (VERTEX.x - 0.5 + sl) * ahead + VERTEX.z * aside;
	NORMAL = normalize(vec3(NORMAL.x * ahead + NORMAL.z * aside, NORMAL.y - rise * NORMAL.z).xzy);
	TANGENT = normalize(vec3(TANGENT.x * ahead + TANGENT.z * aside, TANGENT.y).xzy);
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE   // the swum position (look/creature_light.gdshaderinc)
	// A fish's own shade on its paired fins (2 Jan 2027): of the received shadow a fish keeps a quarter (cl_shadow), so a side fin on the dark side and the two under the belly stood in full sun, a white slash on every
	// small fish turned from the light. The body stands before the sun for a side fin when the sun is on the other side of the fish or right over its back (the fin sits under the widest part of the body), for a belly fin when it is over it; less toward the tips, but whole for a belly fin that
	// lies folded (its edge was a white thread under a silver belly in full sun)
	if (fan_on > 0.5) {
		float fs = CUSTOM2.x + CUSTOM2.y, fb = CUSTOM2.z + CUSTOM2.w;
		if (fs + fb > 0.0) cl_pl4.w *= 1.0 - mix(FIN_SHADE * (1.0 - 0.25 * (fs + fb)), 0.97, fs > fb ? 0.0 : laid) * (fs > fb ? min(4.0 * fs, 1.0) * smoothstep(0.1, -0.2, dot(normalize(MODEL_MATRIX[2].xyz), water_sun_w) * sign(VERTEX.z) - 0.25 * dot(normalize(MODEL_MATRIX[1].xyz), water_sun_w)) : min(BELLY_ROOT * fb, 1.0) * smoothstep(0.0, 0.5, dot(normalize(MODEL_MATRIX[1].xyz), water_sun_w)));
		// (and the fin under its hind body, which hangs in the same shade: in full sun a trevally's was the brightest thing on it. The tail stands clear of the body)
		else cl_pl4.w *= 1.0 - 0.8 * FIN_SHADE * smoothstep(0.0, -0.06, rest.y) * smoothstep(-0.40, -0.26, rest.x) * smoothstep(0.0, 0.5, dot(normalize(MODEL_MATRIX[1].xyz), water_sun_w));
	}
	cl_small = small;
	// the platelets' mirror normal: the vertical part laid flat by `platelet`; on the belly's keel and the back's ridge (no side
	// left in the normal) the mirror faces the fish's own side (object z), as the platelets there do
	// (on the midline itself the normal has no side either: each half of the skin is a map of its own there, and the way that map turns tells which. Read off the normal alone, the right half's
	// midline had the left half's mirror, and a belly as flat as a boxfish's wore a pale stripe one row of faces wide down its middle, 29 Dec)
	float own_side = abs(NORMAL.z) > 0.01 ? sign(NORMAL.z) : dot(cross(NORMAL, TANGENT), BINORMAL) > 0.0 ? -1.0 : 1.0;
	vec3 pn_o = vec3(NORMAL.x, NORMAL.y * (1.0 - platelet), NORMAL.z + 0.08 * own_side);
	cl_pn = vec4((MODEL_MATRIX * vec4(normalize(pn_o), 0.0)).xyz, rest.x);
	cl_wn = vec4((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz, rest.y);   // the swum normal before any normal map (belly_lift's smooth facing)
	cl_side = vec4((MODEL_MATRIX * vec4(aside.x, 0.0, aside.y, 0.0)).xyz, rest.z);   // round A5: the fish's own side (object z turned by the midline slope)
	// (a fin is a thin sheet with a face on either side: drawn in along its normals, each face stood out in front of the other one and the fin lay in its own shade. It goes to the side
	// away from the sun instead. Where the sun runs along the sheet no step sideways is enough, and its light copy speckled it: there it slides down the light by its own length, which
	// leaves its shadow on everything beyond where it was)
	if (IN_SHADOW_PASS) {
		vec3 in_n = normalize(NORMAL), to_sun = normalize(INV_VIEW_MATRIX[2].xyz * mat3(MODEL_MATRIX)); float face_on = dot(in_n, to_sun);
		VERTEX -= fan_on > 0.5 ? in_n * clamp(8.0 * face_on, -1.0, 1.0) * SHADE_IN + to_sun * FIN_DOWN * smoothstep(0.6, 0.25, abs(face_on)) : shade_in(in_n, to_sun);
	}
	PORT_VIEW_THIN(cl_wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
#ifdef FIN_THROUGH
	if (!fin_laid_over(INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz, length(MODEL_MATRIX[0].xyz))) POSITION = vec4(2.0, 2.0, 0.0, 1.0);      // (off the picture)
#else
	if (!IN_SHADOW_PASS && fin_laid_over(INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz, length(MODEL_MATRIX[0].xyz))) POSITION = vec4(2.0, 2.0, 0.0, 1.0);
#endif
}

// a fish within an arm's length (23 Dec, Gary: "real fish skin has layers ... mucus"): the scales' relief turns the water's light too, not the lamps' alone
// (it comes from all round, so with the relief left to NORMAL_MAP the scales lay flat in the game), and over them lies the slime, a clear wet film
// that fills the pockets: its own smooth face mirrors the bright water overhead in broad, soft streaks and turns milky where it is seen edge on.
uniform float relief_fill = 0.0;
const float GLEAM_LEAST = 0.006;      // a wet gleam on bare skin is never narrower than this (body lengths): on the crest of a brow the lamp's picture shrank to a hair, a pale line ruled from the nape to the nostrils (sergeant major met head on, 27 Dec); spread wider it is fainter by as much
const float FILM_TURN = 80.0;      // how tightly a form turns (radians in a body length) for the film on it to mirror a clean line: a flank turns 3 to 8, a forehead 15 to 40 (ESTIMATE), a lip or a gill cover's edge 50 and more (20 until 26 Dec: every rounded forehead was drawn with a lip's bright line; and by its 4th power, not its square: a tenth of a lip's line was left on a forehead, one hard bright line down the middle of every fish that swam straight at you, 26 Dec evening)
uniform float film_tight = 0.0;        // 1 = UV2.x says how tightly the form turns there (0 a flank .. 1 an edge; maker cage/near.py film_tight), read evenly over the skin; 0 = an export that does not say: read off each triangle, which tears where they are small
const float FILM_LEAN = 0.22;      // how far the scales lean apart, radians
uniform float mucus = 0.0;
// (24 Dec) what a wet skin mirrors edge on takes the skin's own hue, by this share: a tenth of the pale sand's light laid over a clownfish's orange turned its cheeks and lips grey seen from the front,
// where a living one is orange right up to its white ring. White skin mirrors as it did. Near level only (mucus).
const float EDGE_OWN = 0.85;
const float HEAD_GLEAM = 0.03;     // how much of the overhead light's picture a bare head's wet skin keeps. At 0.6, then 0.42, all five close fish carried one long white streak down the forehead: glazed plastic
//   (blind judges, 25 and 26 Dec). Not one of 14 photographed living clownfish and trevallies has it: skin in water is all but index matched (n 1.33 -> ~1.36), its light comes from under the film
const float HEAD_ROUGH = 0.65;     // ... and the sun's own spot on it is no sharper than this (0.45, with HEAD_DULL 0.8, laid a broad white patch on a clownfish's brow: painted black it still stood at 0.15 of white, 26 Dec)
const float GLOW_LIT = 1.8;        // how brightly lit a shade side is on the picture (light x exposure) from where on it gets nothing of PIGMENT_GLOW. The calm garden lights a flank with 0.3 to 0.8 and needs it; over open white sand it is 1 to 4 already, and with the same extra light an orange head lost its roundness (26 Dec, close studio, both lights)
const float FILM_WIDE = 0.004;     // the wet film's broad veil round that light. At 0.012 it lay over the whole forehead and washed an orange head out to peach in the calm garden: chroma 49 there, 75 on the back beside it (26 Dec)
const float PIGMENT_GLOW = 0.6;    // a pigment's shade side: so much more of the water's light. What little light an orange or a yellow lower half gave back drowned in the water's blue veil: muddy brown (three judges),
//   where a living one glows orange down to its chin
const float HEAD_DULL = 0.93;      // how much less of the sun's broad shine (cl_sheen) lies there
const float GLEAM_OWN = 0.9;      // the same for the soft gleam on the bare head
uniform float skin_deep = 0.0;     // the coloured layers lie over pale flesh, so where the skin turns away from the eye the look goes through more of them: the colour deepens toward the outline (x (1 / n.v - 1))
// pigment_full: a fish's red, yellow and brown cells draw together or spread out, and spread they cover the pale skin and the white scales under them. A record's coat is painted from photographs taken
//   by flash; a squirrelfish that rests under its ledge by day wears its red spread. The paint is looked through this many times more (0 = as painted): white stays white, rose turns to deep red. ESTIMATE
uniform float pigment_full = 0.0;
const float PIGMENT_KEEP = 0.3;      // how much of the paint's own lightness stays: spread cells deepen a colour more than they darken it (with none of it a back went black in the shade)
const float SKIN_DEEP_HUE = 0.25;      // how much of that is the pigment's own turn of hue (all of it: an orange clownfish went red, with a violet edge where the water lies on it)
// under_shade: (nemo, 24 Dec) the light on the underside of a fish seen close. The fill's light from below is the open, sunlit sand's whole; a body has its own shade and its own
//   round of water under it. With all of it the belly (the palest skin there is, 0.85 of the light) stood as bright as the sunlit flank, and a round fish read as a flat card ("cut
//   out, because it is lit evenly", garden judges, three rounds). So a share of the sand's light stays, and the sea's own blue from the side fills in. Pale skin shows that whole;
//   a pigment swallows the blue and would only turn muddy (an orange clownfish's chin went brown), so it takes UNDER_PIGMENT of it.
uniform float under_shade = 0.0;
// pale_fill: (nemo, 25 Dec) white skin read as white in the shade. Under and beside a fish the light is the water's, and a snapper's cheek painted as light as paint can be stood in it as blue
//   grey plaster (every blind judge of 25 Dec), where a diver's eye and a film's lamp give pearl. So pale skin takes that light by its strength, in the warm white of the sunlit sand under it
//   (PALE_HUE, which the garden's grade turns to a neutral white) and PALE_LIFT as strong: ESTIMATES set by eye on the snapper and the sergeant major (the snapper's belly: CIE Lab 62 -3 -5
//   before, 68 0 -1 after). pale is how near the paint stands to white.
uniform float pale_fill = 0.0;
const vec3 PALE_HUE = vec3(1.12, 1.03, 0.66); const vec2 PALE_LIFT = vec2(2.5, 1.9);      // on the side | right under it (one strength all round: an all white sergeant major read as a flat card)
const float EYE_ROOFED = 0.25;              // DEFAULT, ESTIMATE: what is left of the glint on an eye with stone overhead (IN_OPEN): the glint is the bright round of the surface, and there is none there. On a black fish in a cave it hung beside the lamp as a pale smudge (28 Dec). Not 0: the light from the cave's mouth keeps the eye alive
const vec2 IN_OPEN = vec2(0.15, 0.6);       // from what share of the open water's light on white skin and pigments get this help (from | whole). Both make up for a dim blue water with nothing over it; under a roof they were a lamp the fish carried (26 Dec)
const vec2 PALE_FROM = vec2(0.5, 3.3);      // from which paint on, by how near its three colours lie to each other | 1 / how much further until it is wholly pale
const vec2 PALE_WHITE = vec2(0.25, 2.5);      // ... and by how light it is: grey is as colourless as white, and a snapper's grey mauve snout stood pink as a person's skin, a trevally's dark back washed out (blind judge, 25 Dec)
const float PALE_PIGMENT = 0.75;      // a pigment's share, on the underside only (at 0.4 a clownfish's lower half stood muddy brown under a line, and a yellow scale in a fin's shade teal beside the white)
const float PALE_GREY = 0.55;      // a dark grey's, there: two pigments that meet pass through grey (a moon wrasse's red lines on its green), and with none of this light every line on its belly had a black outline (26 Dec)
// enclosed: (24 Dec) the mouth's lining. Its light comes in by the mouth and goes from wall to wall, so a wall gets what falls on the one across from it as well: the mean of the two
//   sides. Lit as open skin the floor of an open mouth faced the water's roof and stood in clear blue under a sand-coloured palate (sergeant major, snapper).
uniform float cl_sheen_end = -1.0;      // where the near body ends at the tail's root, along the fish at rest (0.5 = snout; creature_school_mesh.gd)
const vec2 UNDER_LIGHT = vec2(0.78, 0.24);      // of the light from below | of the level water's (0.36 | 0.64 from 24 Dec turned a snapper's pale lower side grey-green over bright sand, garden judges 25 Dec: its shade is less light, not blue light)
const float UNDER_PIGMENT = 0.19;      // (a pigment's own share stays 0.12 of the water's)
const vec2 UNDER_FACING = vec2(0.3, -0.6);    // from where to where the skin turns under (its normal's height)
const float MUCUS_FACE = 0.8;      // how much of the scales' relief is left on the film's own face

// how far a point of the eye lies from the middle of the mirrored window, measured so that the window's edge is eye_catch.x everywhere
float eye_window_at(vec2 p, vec2 at, float who) {
	float r = length(at), far = clamp(r / EYE_CATCH_REACH, 0.0, 1.0); vec2 out_ = at / max(r, 1e-3), along = vec2(-out_.y, out_.x), d = p - at;
	vec2 q = vec2(dot(d, out_), dot(d, along)); float pr = length(p); vec2 bent = vec2(pr - r, atan(dot(p, along), dot(p, out_)) * max(r, 0.2));
	q = mix(q, bent, smoothstep(0.15, 0.45, r)) / vec2(1.0 - eye_window.x * far * far, 1.0 + eye_window.y * far * far);
	float a = atan(q.y, q.x), t = 0.9 * TIME + 2.4 * who + 90.0 * eye_catch.x;      // (each fish and each species its own piece of the surface)
	return length(q) * (1.0 + eye_window.z * (0.5 * sin(2.0 * a + t) + 0.35 * sin(3.0 * a - 1.4 * t + 1.0) + 0.25 * sin(5.0 * a + 2.1 * t)));
}

void fragment() {
	vec4 col = albedo;
	// a turned eyeball: the pupil slides on its disc, the iris narrows on the side it looks to, the rim stays in its socket
	bool own = who_on > 0.5 && who_coat > 0.5; vec3 rest = vec3(cl_pn.w, cl_wn.w, cl_side.w);
	float skin = fin_flesh > 0.0 ? smoothstep(0.90, 1.0, COLOR.r) : 1.0, web = fin_flesh > 0.0 ? 1.0 - skin : 1.0, foot = fin_flesh > 0.0 ? skin : 0.0;
	cl_spec_here = mix(cl_spec_own, flesh_spec, foot);
	// (the skin round an eye is soft and matt)
	float soft_skin = seat_eye.w > 0.0 ? smoothstep(SOFT_REACH + 0.05, SOFT_REACH - 0.25, distance(vec3(cl_pn.w, cl_wn.w, abs(cl_side.w)), seat_eye.xyz) / seat_eye.w) : 0.0; cl_spec_here *= 1.0 - SOFT_MATT * soft_skin;
	vec3 iris_own = vec3(1.0);
	// (all this dies away toward the middle of the back and of the belly, where the back fin and the belly's stand: they are thin sheets on the fish's middle and wear the marks where they were painted, so the skin
	// under them must. A clownfish's white band stood a few pixels further back on its skin than on its back fin, and the band's black edge was swept along the fin's low foot between the two: dots of black and
	// orange in the white, both blind judges, 29 Dec)
	float who_free = smoothstep(WHO_FREE.x, WHO_FREE.y, abs(rest.z));
	vec2 uv = UV; if (own && who_uv.x != 0.0 && cl_small < 1.0) uv += (1.0 - cl_small) * who_free * who_uv * who_bend * who_wave(rest * WHO_RUN + cl_gaze.w).xy * smoothstep(0.30, 0.44, 0.5 - rest.x) * smoothstep(0.93, 0.84, 0.5 - rest.x);
	// a fin's map has no one run along the fish and up it: which way it runs under this pixel, the surface says (its steps from pixel to pixel, on the fish at rest and on the map)
	vec3 lx = vec3(0.0), ly = vec3(0.0); vec2 ux = vec2(0.0), uy = vec2(0.0); mat2 lay = mat2(0.0);
	// (where it is flesh: a ray is a rod, one line of the map all round it, and a surface that turns away from under its own map tore the rays; over the foot the marks ease back to their own place)
	if (own && who_laid > 0.5) {
		lx = dFdx(rest); ly = dFdy(rest); ux = dFdx(UV); uy = dFdy(UV); float xx = dot(lx, lx), xy = dot(lx, ly), yy = dot(ly, ly), det = xx * yy - xy * xy;
		if (det > 1e-4 * xx * yy) lay = mat2(vec2(yy, -xy), vec2(-xy, xx)) / det;      // (seen edge on it says nothing: the marks stay)
		vec2 b = who_free * who_bend * who_wave(rest * WHO_RUN + cl_gaze.w).xy * smoothstep(0.30, 0.44, 0.5 - rest.x) * smoothstep(0.93, 0.84, 0.5 - rest.x);
		vec2 at = lay * vec2(dot(lx.xy, b), dot(ly.xy, b)); uv += (1.0 - cl_small) * skin * (at.x * ux + at.y * uy);
	}
	// ... and its marks wider here, thinner there. The map read about a mark wide says how far a pixel is from the mark's edge and which way the mark lies; the map is
	// drawn out or in along that way, so the edge moves with all that belongs to it: its dark outline, its scales, its gloss. (Before, the pixels in the strip between the old
	// edge and the new one were recoloured: a dark outline there turned teal beside a clownfish's white band, blue beside a snapper's stripe, 23 Dec)
	vec3 own_way = who_mark - who_ground; float own_ww = own ? dot(own_way, own_way) : 0.0, own_kb = 0.0, own_sure = 1.0;
	if (own_ww > 1e-5 && who_half > 0.0 && (who_uv.x != 0.0 || lay[0].x > 0.0) && cl_small < 1.0) {
		vec2 sz = vec2(textureSize(albedo_tex, 0)); float lod = log2(max(2.0 * who_half * abs(who_uv.x) * sz.x, 1.0)); vec2 h = 0.5 * exp2(lod) / sz;
		if (lay[0].x > 0.0) { vec2 u = vec2(ux.x, uy.x), v = vec2(ux.y, uy.y); h = max(who_half * sqrt(vec2(dot(u, lay * u), dot(v, lay * v))), 0.5 / sz); lod = log2(max(2.0 * min(h.x * sz.x, h.y * sz.y), 1.0)); }
		vec3 a = textureLod(albedo_tex, uv + h, lod).rgb, b = textureLod(albedo_tex, uv - h, lod).rgb, c = textureLod(albedo_tex, uv + h * vec2(1.0, -1.0), lod).rgb, e = textureLod(albedo_tex, uv + h * vec2(-1.0, 1.0), lod).rgb;
		vec3 m = 0.25 * (a + b + c + e) - who_ground; own_kb = dot(m, own_way) / own_ww; vec3 offm = m - own_kb * own_way; own_sure = exp(-5.0 * dot(offm, offm) / own_ww - WHO_PALE * who_pale(offm) / own_ww);
		vec2 to_mark = 0.5 * vec2(dot(a + c - b - e, own_way), dot(a + e - b - c, own_way)) / own_ww;      // how much more of a mark one step h further along the map
		float w = clamp(cl_gaze.y * 0.4 + who_thin * who_wave(rest * WHO_RUN_W + cl_gaze.w * 2.3).x, -0.30, 0.22) * (1.0 - cl_small) * who_free;
		if (lay[0].x > 0.0) { vec2 g = to_mark / h, at = lay * vec2(dot(ux, g), dot(uy, g)); uv += (at.x * ux + at.y * uy) * w * skin * WHO_DRAW * who_half * who_half; }
		else uv += to_mark * w * WHO_DRAW * who_half * abs(who_uv.x);      // (the slope itself, not its direction alone: it dies away at the mark's middle and outside, so nothing folds)
	}
	vec2 skin_uv = uv; if (eye_gaze > 0.0) uv -= cl_gaze.xy * vec2(1.0, -1.0) * (1.0 - smoothstep(0.21, 0.49, length(UV - 0.5)));
	vec2 ep = vec2(0.0); vec3 en, et, eb; vec3 dome_n = vec3(0.0, 0.0, 1.0), eye_out = vec3(0.0); float eye_clear = 0.0, eye_past = 0.0, eye_r = 0.0, foil = 0.0; vec3 foil_n = vec3(0.0, 0.0, 1.0), foil_c = vec3(0.0); bool dome = eye_dome.y > 0.0;
	if (dome) {
		en = normalize(NORMAL); et = normalize(TANGENT); eb = normalize(BINORMAL);
		ep = vec2(UV.x - 0.5, 0.5 - UV.y) / eye_dome.z; float e2 = min(dot(ep, ep), 1.0);
		vec2 dt = ep * eye_dome.y; dome_n = normalize(vec3(dt, sqrt(max(1.0 - dot(dt, dt), 0.01)))); vec3 ev = vec3(dot(VIEW, et), dot(VIEW, eb), dot(VIEW, en));
		vec3 ed = refract(-ev, dome_n, EYE_INDEX); float top = max(eye_cap(sqrt(e2), eye_dome.x), 0.0) + EYE_CHAMBER, down = top / max(-ed.z, 0.12);
		vec2 low = vec2(0.0, EYE_LOW) - EYE_ROLL * (cl_gaze.xy / max(eye_gaze, 1e-3) - SEAT_REST), at_iris = ep + eye_ring_on * (1.0 - eye_socket.a) * low * min(1.0, 0.95 / max(length(low), 1e-3));      // (its edge never goes under the rim)
		if (eye_socket.a < 1.0) {      // the swollen iris is a ball's cap too: where the ray enters that ball, over the rim's plane (exact; stepping towards it went behind the ray at the near rim)
			float hi = EYE_FULL * eye_dome.x, ball = (eye_socket.a * eye_socket.a + hi * hi) / (2.0 * hi); vec3 o = vec3(at_iris, top - hi + ball); float b = dot(o, ed), q = b * b - dot(o, o) + ball * ball, hit = -b - sqrt(max(q, 0.0));
			if (q > 0.0 && top + ed.z * hit > 0.0) down = hit; }
		vec2 ip = at_iris + ed.xy * down;
		// (does the ray leave through the ball's other side before it comes down to the iris? Then the water stands behind the clear layer there)
		if (eye_socket.a < 1.0) { eye_clear = smoothstep(1.12, 0.88, -2.0 / eye_dome.y * dot(dome_n, ed) / down); eye_past = smoothstep(eye_socket.a * 0.92, eye_socket.a * 1.01, length(ip)); }
		float hole_out = min(eye_foil_in * eye_edge_far(), 0.92);
		eye_out = ed.x * et + ed.y * eb + ed.z * en; eye_r = length(ip); ip *= mix(1.0 / eye_socket.a, 1.0, eye_ring_on);      // (only the iris is narrower: its pupil keeps the size read off the living fish)
		ip = eye_turned(ip, cl_gaze.xy / eye_dome.z, hole_out, mix(1.0, eye_socket.a, eye_ring_on));      // (the iris is narrower, its pupil is not: both in one step. Squeezed first and turned after, a pupil that looked ahead was bent at its front end, 28 Dec)
		vec2 ix = ip;
		if (cl_gaze.w > 0.0) {      // no two irises of a species are alike, nor a fish's own two: the marks lie a little further round and their borders run another way; the pupil stays (28 Dec, Gary: "As long as they don't look copy pasted")
			float r = length(ip), k = smoothstep(0.02, 0.22, r - eye_foil_in * eye_edge(atan(ip.y, ip.x))) * smoothstep(1.0, 0.9, r), a = EYE_OWN.x * (2.0 * cl_gaze.z - 1.0) * k; vec2 z = 6.2832 * vec2(cl_gaze.z, cl_gaze.w);
			ix = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * ip + EYE_OWN.y * k * vec2(sin(5.0 * ip.y + z.x) + 0.6 * sin(11.0 * ip.x + z.y), sin(6.0 * ip.x + z.y) + 0.6 * sin(10.0 * ip.y + z.x));
			iris_own = mix(vec3(1.0), vec3(1.0 + EYE_OWN.z * (2.0 * cl_gaze.w - 1.0)) * mix(vec3(0.95, 1.0, 1.05), vec3(1.05, 1.0, 0.92), fract(3.0 * cl_gaze.w)), k);
		}
		uv = vec2(0.5 + ix.x * eye_dome.z, 0.5 - ix.y * eye_dome.z);
		if (eye_foil.a > 0.0) {
			float r = length(ip), at = atan(ip.y, ip.x), aw = fwidth(r); vec2 q = ip + 0.10 * vec2(sin(6.0 * ip.y + 0.8), sin(5.0 * ip.x + 2.3));
			float ang = at + 0.25 * sin(5.0 * r + 2.0 * ip.x), run = sin(7.0 * ang + 3.0 * r + 1.1) + 0.5 * sin(16.0 * ang - 5.0 * r + 0.4) + 0.2 * sin(37.0 * ang + 4.0 * r + 2.6), lap = sin(14.0 * r + 2.0 * sin(3.0 * ang)) + 0.5 * sin(23.0 * q.x - 19.0 * q.y);
			vec2 wave = (vec2(-ip.y, ip.x) * run + 0.8 * ip * lap) / max(r, 0.3);      // (streaks from the pupil outward, folds round it: how the sheet lies on a living eye)
			float off = atan(sin(at - eye_point.y), cos(at - eye_point.y)) / 0.5, hole = eye_foil_in * (1.0 + eye_point.x * exp(-off * off)) * eye_edge(at);
			foil_n = normalize(vec3(-FOIL_CUP * ip + FOIL_WAVE * wave, 1.0));
			foil = eye_foil.a * smoothstep(hole - aw, hole + 0.03 + aw, r) * (1.0 - smoothstep(0.70, 0.95, r)) * (1.0 - 0.85 * smoothstep(0.1, 0.75, ip.y + 0.12 * sin(3.0 * at + 1.0))) * (1.0 - eye_past);
			foil_c = mix(vec3(dot(eye_foil.rgb, vec3(0.2126, 0.7152, 0.0722))) * 0.8, eye_foil.rgb * eye_foil.rgb, clamp(0.35 + 0.9 * (r - eye_foil_in) / max(1.0 - eye_foil_in, 0.05) + 0.4 * run, 0.0, 1.0)) * (0.60 + 0.24 * run + 0.12 * lap);      // (its tint squared: the light goes through the stain on its way in and out again) a breath of silver at the pupil, its own tint further out, laid in brighter and darker streaks (one even cream in the garden's light: blind judge, 25 Dec)
		}
	}
	float soft_by = mark_bias < 0.0 ? tex_bias + px_small_bias * cl_small : mark_bias * cl_small;
	if (use_albedo_tex > 0.5 && alpha_mode == 1 && fin_grain > 1.0) {
		// a fin's map is far finer up its rays than across them (a short spiny fin: 16 lines a pixel up, 1 across). Read as soft as its finest way asks, the gaps between free spines closed and
		// the next fin's paint came in at the margin (butterflyfish, 26 Dec). It is read as soft as the way across asks, at most fin_grain finer than the other way (the same one read of the map)
		vec2 sz = vec2(textureSize(albedo_tex, 0)), gx = dFdx(uv) * sz, gy = dFdy(uv) * sz; float across = length(vec2(gx.x, gy.x)), up_ = length(vec2(gx.y, gy.y)), most = max(across, up_);
		col *= textureLod(albedo_tex, uv, max(log2(max(max(min(across, up_), most / mix(fin_grain, 1.0, cl_small)), 1e-4)), 0.0) + soft_by);
	} else if (use_albedo_tex > 0.5) col *= texture(albedo_tex, uv, soft_by);
	col.rgb *= iris_own;
	if (far_eye.w > 0.0) {      // the eye of a fish some metres off: drawn here, each edge as soft as a pixel, in place of the small map's few points
		float fe = distance(rest.xy, far_eye.xy) / far_eye.w, fp = max(fwidth(fe), 1e-4), fw = 0.6 * fp; float pup = min(max(1.1 * far_iris.a, 0.8 * fp), 0.7);      // (the pupil is never under 0.8 of a pixel, so that it still reads; the clear dome shows it a tenth wider)
		vec3 fi = mix(far_rim, far_iris.rgb, smoothstep(pup + 0.1, pup + 0.3 + fw, fe));
		col.rgb = mix(col.rgb, mix(FAR_PUPIL, fi, smoothstep(pup - fw, pup + fw, fe)), 1.0 - smoothstep(1.0 - fw, 1.0 + fw, fe)); }
	if (own) {
		// its marks stronger or weaker: a pixel is as much of a mark as its colour lies on the way from the ground's to the mark's (what lies off that way, a pale belly, is neither)
		if (own_ww > 1e-5) { vec3 d = col.rgb - who_ground; float k = clamp(dot(d, own_way) / own_ww, 0.0, 1.2); vec3 offw = d - k * own_way; float is_it = exp(-5.0 * dot(offw, offw) / own_ww - WHO_PALE * who_pale(offw) / own_ww);
			// (a pixel is of a mark where a mark lies round it: the shade along the gill cover's edge has a mark's colour half way and turned orange, the snapper's cheek, 23 Dec)
			col.rgb = max(col.rgb + own_way * is_it * mix(own_sure * smoothstep(0.04, 0.18, own_kb), 1.0, cl_small) * k * cl_gaze.y, 0.0); }
		col.rgb *= mix(vec3(1.0), WHO_WARM, cl_gaze.x) * (1.0 + 0.12 * (2.0 * fract(cl_gaze.w * 7.31) - 1.0));
		if (cl_small < 0.99 && who_blush > 0.0) {
			vec3 q = who_wave(rest * vec3(6.0, 7.0, 5.0) + cl_gaze.w * 1.7); float near_ = cl_gaze.z * who_blush * (1.0 - cl_small);
			col.rgb *= mix(vec3(1.0), WHO_ROSE, near_ * smoothstep(0.25, 0.95, q.x * 0.6 + q.y * 0.6)) * mix(vec3(1.0), WHO_BRUISE, near_ * smoothstep(0.55, 0.95, 0.5 * q.z - 0.6 * q.x));
		}
	}
#ifdef FIN_THROUGH
	float cover = clamp((col.a - alpha_cut) / max(fwidth(col.a), 1e-4) + 0.5, 0.0, 1.0), over_ = 0.0; bool far_fin; vec3 through_ = vec3(0.0);      // (a soft edge, where the cut one has steps)
	if (cover <= 0.0) discard;
	{ vec3 eye = INV_VIEW_MATRIX[3].xyz; float px = fin_through_bl * abs(PROJECTION_MATRIX[1][1]) * 0.5 * VIEWPORT_SIZE.y / max(distance(eye, cl_wpos), 1e-3);
		over_ = smoothstep(1.1, 1.5, px / max(fin_through_px, 1.0)) * smoothstep(THROUGH_DEEP.x, THROUGH_DEEP.y, water_y + sea_eye_wave - eye.y);
		far_fin = abs(cl_side.w) > PAIR_OFF && (dot(normalize(cl_side.xyz), eye - cl_wpos) + cl_side.w * fin_through_bl) * cl_side.w < 0.0; }
#ifdef FIN_DIM
	if (far_fin) discard;
#endif
#else
	// a fin has no thickness: seen along its edge on a small fish it is less than a pixel wide and came out as a torn thread of full colour hanging from the fish (a whole school of them, 2 Jan 2027)
	if (fin_edge > 0.0 && cl_small > 0.0 && web > 0.5 && abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)) < fin_edge * cl_small) discard;
	ALPHA = alpha_mode == 0 ? 1.0 : (alpha_mode == 1 ? step(alpha_cut, col.a) : col.a);
	ALPHA_HASH_SCALE = 1.0;
#endif
	BACKLIGHT = backlight_rgb;
	// the membrane's thinness, not the outline's coverage (round A3: as fin_see_alpha_min for the see-through; the mipped cut edge,
	// alpha 0.25-0.4, took the light through at up to 2.5 x: a pale dotted rim round every small fish's fins)
	cl_bl = cl_backlight * web * (fin_solid + membrane * (1.0 - max(col.a, fin_see_alpha_min))) * (1.0 - THIN_SMALL * cl_small);
	ALBEDO = mix(mix(col.rgb, flank_colour * dot(col.rgb, vec3(0.333)) / 0.743, flank_silver), back_colour, cs_back);
	vec3 lip_sees = vec3(enclosed > 0.0 ? LIP_SEES : 1.0);      // what an open mouth's rim mirrors, seen edge on: the gum and the dark behind it, not the open water (a turquoise thread along the sergeant major's lip, 28 Dec)
	if (lip_rose.a > 0.0) {
		lip_sees = mix(vec3(1.0), LIP_SEES * lip_rose.rgb, max(smoothstep(0.03, 0.35, 1.0 - COLOR.g), smoothstep(0.0, 0.1, 1.0 - COLOR.r)) * smoothstep(LIP_PARTED.x, LIP_PARTED.y, cl_under.x));
		ALBEDO = mix(ALBEDO, lip_rose.rgb, smoothstep(0.0, 1.0, 1.0 - COLOR.r));
		float open = 1.0 - LIP_SHADE * (1.0 - COLOR.g) * (1.0 - smoothstep(LIP_PARTED.x, LIP_PARTED.y, cl_under.x));      // two lips that lie on each other shade each other; parted they do not
		ALBEDO *= open / (1.0 - ALBEDO * (1.0 - open));      // (what is left goes to and fro between them, so a fold in pink skin is a deeper pink)
	}
	if (foil > 0.0) ALBEDO *= 1.0 - 0.8 * foil;      // (what the sheet shows is added below)
	if (seat_eye.w > 0.0 && !dome) { float e = distance(rest * vec3(1.0, 1.0, rest.z < 0.0 ? -1.0 : 1.0), seat_eye.xyz) / seat_eye.w; ALBEDO *= mix(vec3(1.0), EYE_FOOT, mix(1.0, eye_fold((rest.y - seat_eye.y) / seat_eye.w, 0.7), seat_soft) * exp(-max(e - 1.0, 0.0) / EYE_FOOT_TO) * (1.0 - cl_small)); }      // (without it the eye lay on the skin like a button: blind judge, 25 Dec)
	float wet_in = 0.0;
	if (enclosed > 0.0) {
		// Light comes into a head only as far as it stands open. The lining's shade is baked with mouth and cover wide (maker interior.py), so on a breath the gills lay bright red behind a cover
		// lifted a crack, "a cut", and the teeth white before a dark throat, "false teeth" (film, 25 Dec). Gill tissue is told by its hue (blood: green and blue both low and alike; the mouth's own red leans to blue: taken for blood it lay in a tenth of its light behind a shut cover, a brown bag round a tongue like a grey card, 29 Dec), on the close level by its half of the map (maker interior.py near_gills), teeth by their strip at the map's edge (the lining begins at 0.0195, maker interior.py near_tooth).
		float tooth = step(uv.x, 0.0185), blood = smoothstep(0.45, 0.2, col.g / max(col.r, 1e-3)) * smoothstep(0.3, 0.6, col.b / max(col.g, 1e-3)) * smoothstep(1.3, 1.1, col.b / max(col.g, 1e-3)); ivec2 lining = textureSize(albedo_tex, 0); if (lining.x > lining.y) blood = step(uv.x, 0.5) * (1.0 - tooth);
		ALBEDO *= mix(1.0, mix(GILL_LIT.x, GILL_LIT.y, smoothstep(0.3, 1.0, cl_over)), blood) * mix(vec3(1.0), mix(TOOTH_SHUT, vec3(1.0), smoothstep(0.04, 0.4, cl_under.x)), tooth);
		// ... and it comes from where the mouth is open: from the side the eye looks in from, and from above. In the even light of the water teeth and gums had no form: paper cut-outs in a flat brown bag (28 Dec)
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, from = normalize(VIEW + 0.75 * up); float gape = smoothstep(0.04, 0.4, cl_under.x);
		ALBEDO *= mix(MOUTH_FORM.x, MOUTH_FORM.y, smoothstep(-0.35, 0.95, dot(NORMAL, from)));
		float hn = max(dot(NORMAL, normalize(VIEW + from)), 0.0); wet_in = (pow(hn, MOUTH_WET.x) * MOUTH_WET.y + pow(hn, MOUTH_WET.z) * MOUTH_WET.w) * gape * mix(smoothstep(MOUTH_SEES.x, MOUTH_SEES.y, col.r) * 0.35, 1.0, tooth);
	}
	ALBEDO *= cl_tone;   // round A7: each fish its own value (tone_spread)
	float eye_mirror = 0.0, eye_small = 1.0; vec2 eye_at = vec2(0.0);
	if (dome) {
		// where the dome mirrors the light overhead: halfway between the viewer and a light above, on the viewer's and the sun's side
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; vec3 sn = (VIEW_MATRIX * vec4(normalize(water_sun_w), 0.0)).xyz;
		vec3 from = normalize(up + 0.8 * (VIEW - up * dot(VIEW, up)) + 0.5 * (sn - up * dot(sn, up)));
		vec3 hv = normalize(VIEW + from); eye_at = vec2(dot(hv, et), dot(hv, eb)) / eye_dome.y;
		eye_at /= sqrt(1.0 + dot(eye_at, eye_at) / (EYE_CATCH_REACH * EYE_CATCH_REACH));
		eye_small = mix(EYE_WINDOW_ON, 1.0, smoothstep(0.15, 0.75, dot(VIEW, en))); float ed = eye_window_at(ep, eye_at, cl_wpos.x + 1.7 * cl_wpos.z) / eye_small, aw = fwidth(ed); eye_mirror = 0.97 * (1.0 - smoothstep(eye_catch.x - eye_catch.y - aw, eye_catch.x + eye_catch.y + aw, ed));
		// the same light, gathered by the dome, lies on the iris's far side; the socket's shade lies round the foot, deeper above
		vec2 lean = normalize(eye_at + vec2(0.0, 1e-4)); float far = dot(ep, -lean); foil *= 1.0 - eye_mirror;
		if (eye_socket.a < 1.0) {
			// past the iris the clear layer stands alone: the socket's skin through it, a dark line where the iris ends, and at the bulge's edge the water behind (its light is added below)
			float line = (eye_r - eye_socket.a) / 0.03; vec3 skin_c = eye_socket.rgb;
			vec3 gel = (skin_c * (0.55 + 0.75 * smoothstep(-0.3, 0.9, far)) + 0.02) * (1.0 - 0.25 * exp(-line * line)) * (eye_foil.a > 0.0 ? 0.35 : 0.6);      // (packed before 27 Dec: a thin dark edge past a wide iris)
			if (eye_ring_on > 0.0) { float t = fract(atan(ep.y, ep.x) / TAU) * 24.0; int k = int(t); skin_c = mix(eye_ring[k % 24], eye_ring[(k + 1) % 24], smoothstep(0.0, 1.0, fract(t)));
				gel = (skin_c * (0.7 + 0.4 * smoothstep(-0.3, 0.9, far)) + 0.01) * (1.0 - 0.22 * exp(-0.2 * line * line)) * mix(EYE_GEL.y, EYE_GEL.x, smoothstep(-0.75, 0.65, ep.y));      // (an eye sits in a thin dark edge, not in a pale washer: blind judges and photos, 25 Dec)
				if (eye_full > 0.0) { vec3 full = pow(gel, vec3(1.0 + eye_full)), lw = vec3(0.2126, 0.7152, 0.0722); gel = min(full * pow(dot(gel, lw) / max(dot(full, lw), 1e-5), PIGMENT_KEEP), vec3(1.0)); }
				gel *= mix(EYE_FOOT / EYE_FOOT.r, EYE_FOOT, eye_fold(ep.y, 0.35) * exp(-max(1.0 - length(ep), 0.0) / EYE_FOOT_TO));      // (the same warm shade the skin has beside it, deepest where the two meet)
			}
			ALBEDO = mix(ALBEDO, gel, eye_past) * (1.0 - 0.8 * eye_clear); }
		ALBEDO *= 1.0 - EYE_BROW * smoothstep(-0.15, 0.85, ep.y + 0.15 * ep.x * ep.x);
		ALBEDO *= (1.0 + 0.5 * smoothstep(0.1, 0.8, far)) * (1.0 - 0.5 * mix(1.0, 0.5 * eye_fold(ep.y, 0.35), eye_ring_on) * smoothstep(eye_socket.a < 1.0 ? 0.90 : 0.74, 1.06, length(ep + vec2(0.0, 0.07)))) * (1.0 - eye_mirror);
		if (eye_lip > 0.0) { float l = length(ep), way = dot(ep / max(l, 1e-3), eye_lip_to); vec3 pale = mix(vec3(dot(eye_socket.rgb, vec3(0.2126, 0.7152, 0.0722))), eye_socket.rgb, 0.85) * 1.35 + vec3(0.03, 0.05, 0.065);
			ALBEDO = mix(ALBEDO, pale, eye_lip * (0.15 + 0.85 * smoothstep(-0.7, 0.9, way)) * smoothstep(0.84, 0.95, l) * (1.0 - smoothstep(0.96, 1.0, l)) * (1.0 - eye_mirror)); }
		float ring_skin = eye_socket.a < 1.0 ? eye_ring_on * smoothstep(0.80, 0.97, eye_r / eye_socket.a) : 0.0;      // (the ring is skin that lies under the clear layer: it takes the light as the skin beside it does. Lit by the dome's own lean its lower half looked down into the green water: a teal crescent under a snapper's eye, 28 Dec)
		NORMAL = normalize(en + 0.5 * (1.0 - ring_skin) * (dome_n.x * et + mix(dome_n.y, max(dome_n.y, 0.0), eye_ring_on) * eb));      // (and the iris never leans down: the clear dome bends the light from above on to its lower half. Lit by the green water from below, a batfish's amber iris was green up to its middle, 28 Dec)
	}
	vec3 film_n = NORMAL, skin_n = NORMAL;
	if (relief_fill > 0.0 && use_normal_tex > 0.5 && !dome) {
		vec3 nt = texture(normal_tex, skin_uv).rgb * 2.0 - 1.0; nt.z = sqrt(max(1.0 - dot(nt.xy, nt.xy), 0.0));
		NORMAL = normalize(mix(NORMAL, normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z), relief_fill * skin * normal_scale)); film_n = normalize(mix(film_n, NORMAL, MUCUS_FACE));
	}
	float m = metallic; float r = roughness;
	if (use_mr_tex > 0.5) { m *= texture(metallic_tex, uv, tex_bias + px_small_bias * cl_small).b; r *= texture(roughness_tex, uv, tex_bias + px_small_bias * cl_small).g; }
	if (lip_rose.a > 0.0) m *= COLOR.r;      // (no silver in the skin inside a lip: a teal thread between lip and gum)
	METALLIC = m;
	if (pigment_full > 0.0) { vec3 full = pow(ALBEDO, vec3(1.0 + pigment_full)), lw = vec3(0.2126, 0.7152, 0.0722); ALBEDO = min(full * pow(dot(ALBEDO, lw) / max(dot(full, lw), 1e-5), PIGMENT_KEEP), vec3(1.0)); }
	if (skin_deep > 0.0 && !dome) {
		vec3 thick = pow(ALBEDO, vec3(1.0 + skin_deep * skin * (1.0 - cl_small) * (1.0 / max(abs(dot(skin_n, VIEW)), 0.25) - 1.0))), lw = vec3(0.2126, 0.7152, 0.0722);
		ALBEDO = mix(ALBEDO * dot(thick, lw) / max(dot(ALBEDO, lw), 1e-4), thick, SKIN_DEEP_HUE);
	}
	if (mucus > 0.0 && !dome) ALBEDO = pow(ALBEDO, vec3(1.0 + 0.16 * mucus * skin));      // wet skin is deeper in colour than dry (light bounces back into it from the film's face)
	if (fin_flesh > 0.0) r = max(r, FLESH_ROUGH * skin);
	float bare_head = seat_eye.w > 0.0 ? smoothstep(-4.0, -1.5, (rest.x - seat_eye.x) / seat_eye.w) : 0.0;
	r = max(r, HEAD_ROUGH * bare_head * (1.0 - cl_small));
	ROUGHNESS = r;
	float aa_a2 = 0.0;   // px_aa: the normal's spread in this pixel as GGX alpha^2 (0 = off)
	if (px_aa > 0.0) {
		vec3 dnx = dFdx(NORMAL); vec3 dny = dFdy(NORMAL);
		aa_a2 = min(px_aa * 2.0 * 0.15915 * (dot(dnx, dnx) + dot(dny, dny)), 0.18);
		float r0 = max(r, cl_spec_rough_min);
		ROUGHNESS = sqrt(sqrt(r0 * r0 * r0 * r0 + aa_a2));
	}
	if (cl_small > 0.0) ROUGHNESS = max(ROUGHNESS, px_small_rough * cl_small);
	float sv = 0.0, dye = 0.0, open_ = 0.0; vec3 mir = vec3(0.0);
	if (silver > 0.0) {
		// melanophores lie over the reflectors (the dark specks and the dark back block the mirror): the share falls with the
		// coat's luminance (round 3 close-up: dark specks mirrored the water through the film tint and read brown)
		// (more than 1: more mirror where there is mirror. The breath of silver in a red squirrelfish's scales stays as faint as it was)
		// dye: how much of a pigment lies over the plates. Light goes through it on the way in and on the way out and comes back in its colour, and less of it: thrown back white, a sergeant major's yellow back was
		// gone a few metres off (2 Jan). A fish's pigments are yellow, orange and red: they take the blue. Its blue is no pigment, it is the plates themselves, and they stay a mirror (a blue grey cheek)
		dye = smoothstep(0.4, 0.8, 1.0 - ALBEDO.b / max(max(ALBEDO.r, ALBEDO.g), 1e-3));
		sv = clamp(m * mix(min(silver, 1.0), silver, smoothstep(0.08, 0.3, m) * (1.0 - dye)), 0.0, 1.0) * smoothstep(0.02, 0.2, dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722)));
		METALLIC = m * (1.0 - clamp(silver, 0.0, 1.0));
		mir = ALBEDO;
		open_ = max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)); float tint_ = smoothstep(0.35, 0.55, 1.0 - min(ALBEDO.r, min(ALBEDO.g, ALBEDO.b)) / max(open_, 1e-3));
		mir = mix(mir, vec3(dot(mir, vec3(0.2126, 0.7152, 0.0722))), mirror_neutral * (1.0 - dye) * (1.0 - BLUE_PLATES * tint_));   // round A12: a broadband mirror
		// (what light the plates scatter is as plain as what they mirror: a pale coat's faint lavender goes out of it. Green, blue and yellow coats keep their colour)
		float l_ = dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722));
		ALBEDO = mix(ALBEDO, l_ * PLATE_CAST, smoothstep(0.0, 0.4, sv) * (1.0 - tint_));
		ALBEDO *= 1.0 - sv * (1.0 - silver_diffuse) * (1.0 - 0.5 * dye);
	}
	ALBEDO *= 1.0 - cs_back_dark * mix(1.0 - far_only, 1.0, cl_small) * cl_up;   // round A5: the dark blue-grey back
	if (foot > 0.0) ALBEDO *= 1.0 - foot * flesh_body.y * mix(1.0 - flesh_body.z, 1.0, cl_small) * cl_up;
	SPECULAR = specular_amt;
	if (use_ao_tex > 0.5) AO = mix(1.0, texture(ao_tex, UV).r, skin);
	if (use_normal_tex > 0.5 && !dome && (relief_fill <= 0.0 || fin_flesh > 0.0)) { NORMAL_MAP = texture(normal_tex, skin_uv).rgb; NORMAL_MAP_DEPTH = normal_scale * (relief_fill > 0.0 ? web : 1.0); }
	if (irid > 0.0) {
		float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		// facing: blue silver, half-turned: violet-rose, grazing: teal (the film's hue at the coat's own luminance)
		vec3 film = nv > 0.5 ? mix(vec3(0.62, 0.42, 0.95), vec3(0.3, 0.52, 1.0), nv * 2.0 - 1.0) : mix(vec3(0.12, 0.78, 0.72), vec3(0.62, 0.42, 0.95), nv * 2.0);
		float y = dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722));
		film = min(film * y / dot(film, vec3(0.2126, 0.7152, 0.0722)), vec3(1.0));
		float ik = clamp(irid * (irid_flank + (1.0 - irid_flank) * cl_up), 0.0, 1.0);
		if (silver > 0.0) {
			// silver: the film tints what the mirror reflects (a sheen), the coat's own colour stays
			float my = dot(mir, vec3(0.2126, 0.7152, 0.0722));
			vec3 mf = film * my / max(dot(film, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
			mir = mix(mir, min(mf, vec3(1.0)), ik);
		} else ALBEDO = mix(ALBEDO, film, ik);
	}
	cl_mir = vec4(mir, sv * silver_sun);
	if (sv > 0.0) {
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 pn = normalize(cl_pn.xyz);
		if (mirror_aa > 0.0) {
			// a mirror normal turning faster than the pixel can hold: its vertical part goes, the level water is what it reflects
			float k = max(mirror_aa * smoothstep(mirror_aa_px.x, mirror_aa_px.y, length(fwidth(pn))), cl_small);
			pn = normalize(vec3(pn.x, pn.y * (1.0 - k), pn.z) + vec3(0.0, 1e-4, 0.0));
		}
		float calm_ = 1.0 - CALM_BELLY * smoothstep(0.1, -0.3, (INV_VIEW_MATRIX * vec4(skin_n, 0.0)).y);
		if (scale_mirror > 0.0) pn = normalize(pn + scale_mirror * calm_ * (1.0 - cl_small) * (INV_VIEW_MATRIX * vec4(NORMAL - skin_n, 0.0)).xyz);      // (each scale's own lean)
		if (dot(pn, vw) < 0.0) pn = -pn;   // the inner face (cull disabled)
		float nv = clamp(dot(pn, vw), 0.0, 1.0);
		vec3 f = mir * silver_gain;
		f += (1.0 - f) * pow(1.0 - nv, 5.0) * (1.0 - cl_small);
		vec3 rr = reflect(-vw, pn);
		vec3 env; float tir = mix(cl_env_tir, flesh_body.w, foot);
		if (mirror_lobe + mirror_lobe_small * cl_small > 0.0) {      // (either share: with the near one at 0 the far one was never read, and a school lost its pale flanks, 22 Dec)
			// round A12b: the rough mirror's vertical fan (see mirror_lobe)
			float w = min(mirror_lobe + mirror_lobe_px * length(fwidth(normalize(cl_pn.xyz))) + mirror_lobe_small * cl_small, 1.2);
			vec2 hz = normalize(rr.xz + vec2(1e-5, 0.0)); float el = asin(clamp(rr.y, -1.0, 1.0));
			env = vec3(0.0);
			// The six looks stand still in the water, three above the level line and three below it at the most even spacing, and the fish's lean only weighs them (their weights add up to 9 at
			// every lean). Until 2 Jan they leaned with the skin: where one of them crossed from open water to sand a third of the mirror changed at once, a crusty line along every silver side
			float d = 0.5 * w, k0 = floor(el / d - 2.5) + 0.5;
			for (int i = 0; i < 6; i++) {
				float e = (k0 + float(i)) * d, m = max(3.0 - abs(e - el) / d, 0.0);
				e = clamp(e, -1.55, 1.55);
				env += m * creature_water_env_by(cl_wpos, vec3(hz.x * cos(e), sin(e), hz.y * cos(e)), tir);
			}
			env /= 9.0;
		} else env = creature_water_env_by(cl_wpos, rr, tir);
		float zw = max(water_y - cl_wpos.y, 0.0);
		if (cs_flash > 0.0 && cl_wpos.y < water_y) {
			// round A5: the fish's own side mirroring the sun's beam toward the eye (cs_flash)
			vec3 sd = normalize(cl_side.xyz); sd = dot(sd, vw) < 0.0 ? -sd : sd;
			float fc = smoothstep(cs_flash_cos.x, cs_flash_cos.y, dot(reflect(-vw, sd), normalize(water_sun_w)));
			vec3 fl = cs_flash * fc * water_es0 * water_sun_in * wl_Td(zw) / PI * creature_share(vec3(0.0, 1.0, 0.0), zw);
			if (glint_cap > 0.0) {
				// round A6: soft, below white, fading with the water to the eye and with the fish's footprint (see glint_cap)
				fl *= exp(-w_c_eye() * length(cl_wpos - INV_VIEW_MATRIX[3].xyz)) * (1.0 - glint_small * cl_small);
				fl = min(fl, glint_cap * creature_fill_veiled(zw, 1.0));
			}
			env += fl;
		}
		env = mix(env, dot(env, vec3(0.2126, 0.7152, 0.0722)) * PLATE_CAST, silver_grey * mix(1.0, GREY_LEVEL, smoothstep(-0.3, 0.3, rr.y)));
		EMISSION = sv * f * env * lip_sees;
		if (silver_shine > 0.0) {
			float z = max(water_y - cl_wpos.y, 0.0); vec3 up = vec3(0.0, 1.0, 0.0), lw = vec3(0.2126, 0.7152, 0.0722), bx = w_box_radiance(cl_wpos, up);
			vec3 lit = bx.x >= 0.0 ? bx : cl_wpos.y < water_y ? water_es0 * water_sun_in * wl_Td(z) * water_roof / PI * creature_share(up, z) + creature_fill_veiled(z, 1.0) : water_amb_ref;
			lit = mix(lit, dot(lit, lw) * PLATE_CAST, 0.7);
			// The light from above comes in through a window over the fish, wide as far as the surface lets it through (41 degrees over the level line), and as bright from every side. How far a plate has to
			// lean further up to throw some of it to the eye is the same whichever way the fish heads; laid out from the eye's own side only, a fish that turned or came head-on was a matt grey (Gary, 2 Jan)
			// (and above it the band ends: toward the back the plates lie under ever more pigment, and the top of every trevally on the photos is dark over its bright band)
			const float WINDOW = 0.6, ZENITH = 0.9;
			vec3 sn = (INV_VIEW_MATRIX * vec4(skin_n, 0.0)).xyz; sn.y = sn.y < 0.0 ? BELLY_LEAN * smoothstep(0.0, 0.5, -sn.y) * length(sn.xz) : sn.y * (1.0 - shine_shape.z); sn = normalize(sn); if (dot(sn, vw) < 0.0) sn = -sn;
			vec3 lean = shine_shape.y * calm_ * (NORMAL - skin_n); float foil_ = seat_eye.w > 0.0 && relief_fill > 0.0 && skin > 0.0 ? smoothstep(-6.0, -3.6, (rest.x - seat_eye.x) / seat_eye.w) : 0.0;
			if (foil_ > 0.0) { vec2 c = texture(normal_tex, skin_uv, FOIL_BIAS).rg * 2.0 - 1.0; lean = mix(lean, shine_head * (TANGENT * c.x + BINORMAL * c.y) + 0.2 * (NORMAL - skin_n), foil_); }
			vec3 tn = normalize(sn + (INV_VIEW_MATRIX * vec4(lean, 0.0)).xyz);
			const float BAND = 0.09;
			float w2 = shine_shape.x * shine_shape.x, wide2 = w2 + shine_spread * shine_spread, e_ = asin(clamp(reflect(-vw, tn).y, -1.0, 1.0)), a = 0.5 * (max(WINDOW - e_, 0.0) + max(e_ - ZENITH, 0.0)), f_ = asin(clamp(reflect(-vw, sn).y, -1.0, 1.0)), b = 0.5 * (max(WINDOW - f_, 0.0) + max(f_ - ZENITH, 0.0)) / BAND;
			float through = shine_shape.w * smoothstep(0.08, 0.45, sv);      // (only over plates that are there: a red squirrelfish has next to none, and went pink)
			open_ = min(open_ / COVER_CLEAR, 1.0);
			vec3 own = mir / max(max(mir.r, max(mir.g, mir.b)), 1e-3);
			EMISSION += silver_shine * skin * max(sv, through) * (w2 / wide2 * exp(-a * a / wide2) * open_ + shine_wide * exp(-b * b) * sqrt(open_)) * (1.0 - 0.6 * foot) * lit * mix(own, vec3(1.0), mix(0.35, 0.8, sv) * (1.0 - dye)) * lip_sees;      // (a dark back's pigment lies over its plates and takes the light twice: without that a bluefin's blue green back went pale)
		}
	}
	float clear = fin_clear > 0.0 ? fin_clear * 0.9 * smoothstep(0.62, 0.3, col.a) : 0.0;
	if (fin_shows > 0.0) {
		// (through the web's own hue twice: mixed with its pale tone alone a snapper's blue stripe came out grey. The root is flesh and clears on the way out: clear from the skin on, the fin read as a
		// decal, garden judges round 22. up: 0 at a fin's foot, 1 at its tip; the fins stand in two rows on their map, feet down, maker fins.py)
		vec3 own_hue = mix(ALBEDO / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 1e-3), vec3(1.0), clear); float up = 1.0 - fract(UV.y * 2.0);
		ALBEDO = mix(ALBEDO, texture(under_tex, cl_under).rgb * own_hue * UNDER_SHADE, clamp(max(fin_shows * (1.0 - max(col.a, fin_see_alpha_min)), clear) * web, 0.0, 0.9) * smoothstep(0.3, 0.6, up) * cl_over * (1.0 - cl_small) * step(0.0, cl_under.x)
#ifdef FIN_THROUGH
			* (1.0 - over_)      // (the flank itself shows)
#endif
			);
	}
	// A rim thinner than a pixel counts as thin as it is: on a small fish with the sun behind it the last row of pixels along back, snout and fins took the sun of the far side whole, a white line drawn round every dark fish of a school (2 Jan 2027)
	if (cl_small > 0.0) cl_dalb *= 1.0 - THIN_SMALL * cl_small * (1.0 - smoothstep(0.05, 0.4, abs(dot(skin_n, VIEW))));
	// what the water takes of it and the water behind it: asked once for the web, the whole fish and the farther fin
	vec3 eye_ = INV_VIEW_MATRIX[3].xyz, behind_ = vec3(0.0); float red_; vec3 kept_ = creature_kept(cl_wpos, eye_, red_); vec3 own_ = kept_ * vec3(red_, 1.0, 1.0); bool wet_ = kept_.g <= 0.995;
	if (wet_ || fin_see > 0.0) behind_ = creature_behind(eye_);
	if (fin_see > 0.0) {
		// px_small_see: a small fish's membrane shows more of the water behind (a thin film under a pixel is mostly what is behind it)
		float see = clamp(max(fin_see * (1.0 + px_small_see * cl_small) * (1.0 - max(col.a, fin_see_alpha_min)), clear), 0.0, 0.9) * (1.0 - fin_over * cl_over * (1.0 - cl_small));
#ifdef FIN_THROUGH
		// (the painted water needs a steep way, glass from .3 on and solid from .62; over the true picture that was glass with wires in it and a sawn edge where the foot began. A living fin is misty and clears
		// slowly from its foot to its rim, and where the eye looks through it to the flank the flank itself shows: THROUGH_WEB, from | to which alpha of the web, how much shows at most. MEASURED 28 Dec on
		// living sergeant majors and snappers, what shows of the ground: a web of .40 lets .65 through, .49 .47, .62 .20)
		see = mix(see, THROUGH_WEB.z * smoothstep(THROUGH_WEB.x, THROUGH_WEB.y, col.a), over_); clear = mix(clear, 0.8 * see, over_);
#endif
		// (the web colours what shows by how thick it is there, as a layer of its pigment does, and gives back in its own colour what it keeps: left as good as uncoloured, a yellow snapper's back fin stood
		// like grey glass against the water and a clownfish's turned violet, where every living one is a clear yellow and a clear orange; tinted alone it was mint green, 29 Dec)
		vec3 shows = mix(vec3(1.0), pow(max(col.rgb / max(max(col.r, max(col.g, col.b)), 1e-3), 1e-3), vec3(col.a)), fin_hue);
		ALBEDO *= 1.0 - see * dot(shows, vec3(1.0 / 3.0));
#ifdef FIN_THROUGH
		through_ = see * shows * over_; see *= 1.0 - over_;
#endif
		EMISSION += see * shows * behind_;
	}
#ifdef FIN_DIM
	ALBEDO = 1.0 - cover * (1.0 - through_);      // (what is left of the picture behind; the fin's own light comes in the pass after this one)
#else
	// (the wet film's broad light lies on the smooth form, and runs out over the tail's stem: the tail fin's foot has none, and the shine ended on it in an upright line)
	// (the sun's broad shine lies on the scaled body; the bare head has the film's own soft gleam, and with both a clownfish's whole forehead stood pale where a living one is deep orange)
	cl_n = cl_sheen > 0.0 ? skin_n * max(smoothstep(cl_sheen_end + 0.02, cl_sheen_end + 0.16, cl_pn.w) * (1.0 - HEAD_DULL * bare_head), 1e-3) : NORMAL;
	if (cl_flat > 0.0) NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), cl_flat));
	cl_fill = creature_fill(cl_wpos, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * cl_amb;
	cl_dalb = ALBEDO;
	ALBEDO *= cl_fill;
	// The skin that turns in round a lip leaves the sun with the lining it goes over into, which takes none: lit to the last, an open mouth had a salmon patch in it that ended in a hard edge on the gum (blind judge, five fish, 28 Dec)
	if (lip_rose.a > 0.0) { float in_ = smoothstep(0.0, 1.0, 1.0 - COLOR.r); cl_dalb *= mix(vec3(1.0), LIP_ROSE_SUN * LIP_SUN, in_); cl_spec_here *= COLOR.r; }
	AO = min(AO, mix(1.0, screen_ao(SCREEN_UV), cl_sao * (1.0 - cl_small)));   // CORTAO when on (look/screen_ao.gdshaderinc); cl_sao its share (styles). None on a small fish: a body of a few points of that half-size picture shaded its own lower half, cut off at a line, and every fish seen from ahead was two-coloured (2 Jan 2027)
	EMISSION += w_box_reflection(cl_wpos, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, ALBEDO, METALLIC, AO);
	if (belly_lift > 0.0) {
		// round A4: the belly's soft share of the water's light around its facing, veiled by the water to the eye (see belly_lift).
		// Its mask and colour are the coat's at body scale (belly_bias mips): the specks, the mirror zone's edge and the countershade
		// line under it are not redrawn as a brighter pattern (t1: the lift on the per-texel mirror share drew hard bright patches)
		vec3 cb = belly_tint; float svb = belly_fin;
		if (silver > 0.0 && belly_fin <= 0.0) {
			cb = albedo.rgb * (use_albedo_tex > 0.5 ? texture(albedo_tex, UV, belly_bias).rgb : vec3(1.0));
			svb = clamp(silver * metallic * (use_mr_tex > 0.5 ? texture(metallic_tex, UV, belly_bias).b : 1.0), 0.0, 1.0);
		}
		cb = mix(cb, vec3(dot(cb, vec3(0.2126, 0.7152, 0.0722))), mirror_neutral);   // round A12
		if (cl_wpos.y < water_y) {
			float z = max(water_y - cl_wpos.y, 0.0);
			vec3 wn = normalize(cl_wn.xyz);
			vec3 eb = creature_fill_veiled(z, 0.5 + 0.5 * wn.y);
			// off the outline: the lift fades where the smooth body turns away from the eye, so the belly's edge against the fish
			// below keeps A3's value step (t2: 36 % of the lift's pixel energy was a new bright belly edge over the next fish)
			float face = smoothstep(belly_face.x, belly_face.y, abs(dot(wn, normalize(INV_VIEW_MATRIX[3].xyz - cl_wpos))));
			vec3 Tv = exp(-w_c_eye() * length(cl_wpos - INV_VIEW_MATRIX[3].xyz) * belly_fog);
			EMISSION += belly_lift * mix(1.0 - far_only, 1.0, cl_small) * face * svb * cl_belly * cb * eb * Tv;
		}
	}
	if (cl_finfl > 0.0 && cl_wpos.y < water_y) {
		// round A7: a fin over the flank takes the flank's light (fin_flank), in the flank tint, faded off the outline
		float face = smoothstep(belly_face.x, belly_face.y, abs(dot(normalize(cl_wn.xyz), normalize(INV_VIEW_MATRIX[3].xyz - cl_wpos))));
		vec3 ft = mix(belly_tint, flank_tint, flank_mint);
		EMISSION += cl_finfl * (1.0 - sv) * mix(1.0 - far_only, 1.0, cl_small) * face * mix(ft, vec3(dot(ft, vec3(0.2126, 0.7152, 0.0722))), mirror_neutral) * cl_tone * creature_fill_veiled(max(water_y - cl_wpos.y, 0.0), 0.5);
	}
	if (mir_spread > 0.0 && silver > 0.0 && (cl_wpos.y < water_y || w_box_radiance(cl_wpos, vec3(0.0, 1.0, 0.0)).x >= 0.0)) {
		// round A6: the flank's platelet scatter (see mir_spread): the side's own share of the water's light (a vertical platelet:
		// creature_fill_veiled at up 0.5, one value for the whole side; t1, following the smooth facing, lit only the lower flank and
		// left a dark mid stripe), on the mirror at body scale (belly_bias mips: the coat's countershade line and specks are not
		// redrawn as a brighter pattern), in the mirror's colour leaning to silver-mint
		vec3 cb = albedo.rgb * (use_albedo_tex > 0.5 ? texture(albedo_tex, UV, belly_bias).rgb : vec3(1.0));
		float svb = clamp(silver * metallic * (use_mr_tex > 0.5 ? texture(metallic_tex, UV, belly_bias).b : 1.0), 0.0, 1.0);
		cb = mix(cb, flank_tint, flank_mint);
		cb = mix(cb, vec3(dot(cb, vec3(0.2126, 0.7152, 0.0722))), mirror_neutral);   // round A12
		float face = smoothstep(belly_face.x, belly_face.y, abs(dot(normalize(cl_wn.xyz), normalize(INV_VIEW_MATRIX[3].xyz - cl_wpos))));
		vec3 es = creature_fill_veiled(max(water_y - cl_wpos.y, 0.0), 0.5);
		vec3 bxs = w_box_radiance(cl_wpos, normalize(vec3(cl_wn.x, 0.0, cl_wn.z) + vec3(1e-4, 0.0, 0.0)));   // a tank: its light, level
		if (bxs.x >= 0.0) es = bxs;
		EMISSION += mir_spread * mix(face * cl_flank, 1.0, mir_spread_open) * svb * cb * es;
	}
	if (cl_own_fill > 0.5) {
		// the fill from this model alone (look/creature_light cl_own_fill): nits, the sand's bounce veiled (cl_veil_bounce)
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float z = max(water_y - cl_wpos.y, 0.0);
		vec3 fl = cl_wpos.y < water_y ? creature_fill_veiled_by(z, 0.5 + 0.5 * wn.y, mix(cl_veil_bounce, flesh_body.x, foot)) * cl_amb : water_amb_ref;
		// inside an enclosed water (an aquarium tank, above the world's water) the fill is that tank's light along the normal, not
		// the lagoon's reference: Godot's ambient (the tank's probe) sees ALBEDO 0 here, so fish in a dark tank read black (19 Dec)
		vec3 bxf = w_box_radiance(cl_wpos, wn);
		if (bxf.x >= 0.0) fl = bxf * cl_amb;
		if (enclosed > 0.0 && cl_wpos.y < water_y && bxf.x < 0.0) fl = mix(fl, 0.5 * (fl + creature_fill_veiled(z, 0.5 - 0.5 * wn.y) * cl_amb), enclosed);
		if (under_shade > 0.0 && cl_wpos.y < water_y && bxf.x < 0.0) {
			vec3 level = normalize(vec3(-water_sun_w.z, 0.0, water_sun_w.x) + vec3(1e-3, 0.0, 0.0)), sea = wl_glow(level, z, wl_v(z), -1.0) / max(water_exposure, 1e-12) * creature_share(vec3(0.7, 0.0, 0.7), z);      // across the sun: one colour for the whole underside
			float in_open = smoothstep(IN_OPEN.x, IN_OPEN.y, creature_unlifted(dot(creature_share(vec3(0.0, 1.0, 0.0), z) + creature_share(level, z), vec3(0.1063, 0.3576, 0.0361))));
			float top = max(cl_dalb.r, max(cl_dalb.g, cl_dalb.b)), pale = min(cl_dalb.r, min(cl_dalb.g, cl_dalb.b)) / max(top, 1e-4), under = smoothstep(UNDER_FACING.x, UNDER_FACING.y, wn.y);
			fl = mix(fl, UNDER_LIGHT.x * fl + UNDER_LIGHT.y * cl_amb * sea, under_shade * mix(UNDER_PIGMENT, 1.0, pale) * max(skin, clear * cl_over) * (1.0 - cl_small) * under);
			fl = mix(fl, dot(fl, vec3(0.2126, 0.7152, 0.0722)) * mix(PALE_LIFT.x, PALE_LIFT.y, under) * PALE_HUE, in_open * pale_fill * mix(PALE_PIGMENT * under, max(PALE_GREY * under, clamp((top - PALE_WHITE.x) * PALE_WHITE.y, 0.0, 1.0)), clamp((pale - PALE_FROM.x) * PALE_FROM.y, 0.0, 1.0)) * (1.0 - cl_small));
			fl *= 1.0 + PIGMENT_GLOW * clamp(GLOW_LIT - dot(fl, vec3(0.2126, 0.7152, 0.0722)) * water_exposure, 0.0, 1.0) * in_open * pale_fill * smoothstep(0.55, -0.35, wn.y) * (1.0 - clamp((pale - PALE_FROM.x) * PALE_FROM.y, 0.0, 1.0)) * (1.0 - cl_small);
		}
		if (fin_fill > 0.0 && web > 0.0 && cl_small < 1.0) {      // the light on a fin's far side, by how thin it is here
			float thin = cl_backlight * web * fin_fill * (1.0 - max(col.a, fin_see_alpha_min)) * (1.0 - cl_small) * (fin_shows > 0.0 && cl_under.x > 0.0 ? 1.0 - cl_over : 1.0);      // (a flank lies behind the fin there, not lit water)
			vec3 bxb = w_box_radiance(cl_wpos, -wn);
			fl += thin * cl_amb * (bxb.x >= 0.0 ? bxb : cl_wpos.y < water_y ? creature_fill_veiled(z, 0.5 - 0.5 * wn.y) : water_amb_ref);
		}
		EMISSION += cl_dalb * fl * AO;
		ALBEDO = vec3(0.0);
		// the dielectric's own reflection of the water where the mirror isn't, in place of Godot's GI reflection (SPECULAR 0). Skin
		// in water: the index step is small (~1.33 -> ~1.4), so it is weak (f0 0.02, the grazing rise at 0.35; at air's full Schlick
		// the dorsal silhouette mirrored the bright water above and the dark back read pale, a blue stripe left on the flank)
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float nv = clamp(dot(wn, vw), 0.0, 1.0);
		// px_aa: the grazing rise capped by the pixel's roughness (rough Schlick: f0 + (max(1 - a, f0) - f0) (1 - n.v)^5)
		float fg = mix(px_aa > 0.0 ? max(1.0 - sqrt(aa_a2 + 1e-6) * 2.0, 0.02) : 1.0, 0.02, cl_small);
		float fd = (0.02 + (fg - 0.02) * pow(1.0 - nv, 5.0)) * 0.35 * cl_spec_here * 2.0;
		vec3 edge_own = mucus > 0.0 ? mix(vec3(1.0), cl_dalb / max(max(cl_dalb.r, max(cl_dalb.g, cl_dalb.b)), 1e-3), EDGE_OWN * skin) : vec3(1.0);
		if (!dome) EMISSION += (1.0 - sv) * fd * edge_own * lip_sees * creature_water_env(cl_wpos, reflect(-vw, dot(wn, vw) < 0.0 ? -wn : wn)) * AO;      // (the eye's clear dome mirrors the water by itself, below)
		SPECULAR = 0.0;
	}
	if (wet_in > 0.0) {
		float z = max(water_y - cl_wpos.y, 0.0); vec3 over = cl_wpos.y < water_y ? water_es0 * wl_Td(z) * water_roof / PI * creature_share(vec3(0.0, 1.0, 0.0), z) + creature_fill_veiled(z, 1.0) : water_amb_ref; vec3 bxl = w_box_radiance(cl_wpos, vec3(0.0, 1.0, 0.0));
		EMISSION += (bxl.x >= 0.0 ? bxl : over) * wet_in;
	}
	if (dome) {
		float z = max(water_y - cl_wpos.y, 0.0); vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 dn = normalize((INV_VIEW_MATRIX * vec4(dome_n.x * et + dome_n.y * eb + dome_n.z * en, 0.0)).xyz);
		vec3 lit = cl_wpos.y < water_y ? water_es0 * water_sun_in * wl_Td(z) * water_roof / PI * creature_share(vec3(0.0, 1.0, 0.0), z) + creature_fill_veiled(z, 1.0) : water_amb_ref; vec3 bxl = w_box_radiance(cl_wpos, vec3(0.0, 1.0, 0.0));
		if (bxl.x >= 0.0) lit = bxl;
		lit = mix(lit, vec3(dot(lit, vec3(0.2126, 0.7152, 0.0722))), 0.6);
		if (foil > 0.0) {
			vec3 fnw = normalize((INV_VIEW_MATRIX * vec4(foil_n.x * et + foil_n.y * eb + foil_n.z * en, 0.0)).xyz), fr = reflect(-vw, fnw), seen = mix(creature_water_env(cl_wpos, normalize(fr * vec3(1.0, 0.25, 1.0))), 1.15 * lit, smoothstep(-0.05, 0.95, fr.y) * smoothstep(-0.1, 0.95, fr.y));      // (a rough sheet: the surface's light comes in over a wide lean, without the window's edge)
			EMISSION += mix(seen, vec3(dot(seen, vec3(0.2126, 0.7152, 0.0722))), 0.85) * foil_c * foil; }
		float d = eye_window_at(ep, eye_at, cl_wpos.x + 1.7 * cl_wpos.z) / (2.2 * eye_catch.x * eye_small);
		float above = smoothstep(IN_OPEN.x, IN_OPEN.y, creature_unlifted(dot(creature_share(vec3(0.0, 1.0, 0.0), z), vec3(0.2126, 0.7152, 0.0722))) * water_roof);      // how much of the open surface stands over it
		EMISSION += lit * eye_catch_light * mix(EYE_ROOFED, 1.0, above) * (eye_mirror + 0.04 * exp(-d * d));                // the light, and its bloom in the wet film
		EMISSION += (0.012 + 0.3 * pow(1.0 - clamp(dot(dn, vw), 0.0, 1.0), 5.0)) * (1.0 - 0.7 * eye_past * eye_ring_on) * creature_water_env(cl_wpos, reflect(-vw, dn)) * (1.0 - eye_mirror);     // the water all round, at the dome's edge
		if (eye_socket.a < 1.0) {
			vec3 out_w = normalize((INV_VIEW_MATRIX * vec4(eye_out, 0.0)).xyz); vec2 low = normalize(eye_at + vec2(0.0, 1e-4)); float e = length(ep), rim_ = (e - 0.94) / 0.03, g2 = length(ep + 0.62 * low) / 0.08;
			EMISSION += creature_water_env(cl_wpos, out_w) * 0.25 * eye_clear * (1.0 - eye_mirror);
			// the slime: a little milky through its length, a bright line where it meets the skin on the side away from the light, a small second glint there (quiet over the ring of skin: there it is a wet film on tissue, and a pale edge all round read as a watch glass, 27 Dec)
			EMISSION += lit * (1.0 - 0.75 * eye_past * eye_ring_on) * (eye_slime.x * smoothstep(0.55, 1.0, e) + eye_slime.y * exp(-rim_ * rim_) * smoothstep(0.25, 0.95, dot(ep / max(e, 1e-3), -low)) + 0.06 * exp(-g2 * g2)) * (1.0 - eye_mirror); }
	}
	if (mucus * skin > 0.0 && !dome) {
		float mu = mucus * skin * (1.0 - SOFT_MATT * soft_skin);      // (not on a fin's rays, thinner than a pixel a metre away: the film's glints ran along them as beads)
		if (lip_rose.a > 0.0) mu *= COLOR.r * COLOR.r;      // (inside a lip the mouth's own wet shine takes over: the film seen edge on there was a turquoise thread along the sergeant major's open upper lip)
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); vec3 fn = normalize((INV_VIEW_MATRIX * vec4(film_n, 0.0)).xyz); if (dot(fn, vw) < 0.0) fn = -fn;
		float nv = clamp(dot(fn, vw), 0.0, 1.0); float z = max(water_y - cl_wpos.y, 0.0);
		vec3 lit = cl_wpos.y < water_y ? water_es0 * water_sun_in * wl_Td(z) * water_roof / PI * creature_share(vec3(0.0, 1.0, 0.0), z) + creature_fill_veiled(z, 1.0) : water_amb_ref; vec3 bxl = w_box_radiance(cl_wpos, vec3(0.0, 1.0, 0.0));
		if (bxl.x >= 0.0) lit = bxl;
		lit = mix(lit, vec3(dot(lit, vec3(0.2126, 0.7152, 0.0722))), 0.5);
		// the light overhead (the eye's own: up, a little to the viewer's and the sun's side) in the film: a soft streak with a bright core, faintly rose and green at its rim
		vec3 up = vec3(0.0, 1.0, 0.0); vec3 from = normalize(up + 0.9 * (vw - up * vw.y) + 0.5 * vec3(water_sun_w.x, 0.0, water_sun_w.z));
		float a = acos(clamp(dot(fn, normalize(vw + from)), 0.0, 1.0)); float wide = exp(-pow(a / 0.3, 2.0));
		// (the film lies over scales that each lean a little their own way: where the form itself hardly turns, on the flank and the nape, that spreads the lamp's picture wide and faint, through the coat;
		// on a lip, a lid or the gill cover's edge it stays a fine bright line. Without it a moon wrasse's long flat side mirrored one hard white bar: plastic, 24 Dec. A fin's foot, cl_sheen 0, goes with the flank;
		// bare: the head's skin has few scales or none and lies smooth, so it keeps a soft wet gleam)
		float level = 1.0 - UV2.x, turn = FILM_TURN * pow(1.0 / max(level, 1e-3) - 1.0, 0.25); if (film_tight == 0.0) { turn = length(fwidth(skin_n)) / max(length(fwidth(rest)), 1e-6); level = 1.0 / (1.0 + pow(turn / FILM_TURN, 4.0)); } if (cl_sheen <= 0.0) level = 1.0;
		float bare = level * bare_head, cw = sqrt(0.055 * 0.055 + FILM_LEAN * FILM_LEAN * (level - 0.85 * bare) + bare * GLEAM_LEAST * GLEAM_LEAST * turn * turn), core = exp(-pow(a / cw, 2.0)) * 0.055 / cw;
		vec3 own_hue_ = cl_dalb / max(max(cl_dalb.r, max(cl_dalb.g, cl_dalb.b)), 1e-3), edge_ = mix(vec3(1.0), own_hue_, EDGE_OWN); vec3 through = (1.0 - level + HEAD_GLEAM * bare) * mix(vec3(1.0), own_hue_, GLEAM_OWN * bare) * (1.0 - 0.3 * (level - bare));
		vec3 tint = mix(vec3(1.0), 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + 16.0 * a), 0.25 * (1.0 - core));
		EMISSION += mu * AO * lit * (FILM_WIDE * wide * tint + 1.1 * core * through);
		// the water all round, and the milk of the film seen edge on
		EMISSION += mu * AO * (0.01 + 0.2 * pow(1.0 - nv, 5.0)) * edge_ * lip_sees * creature_water_env(cl_wpos, reflect(-vw, fn));
		EMISSION += mu * AO * 0.03 * pow(1.0 - nv, 3.0) * edge_ * lip_sees * lit * vec3(0.85, 0.97, 1.0);
	}
	ALBEDO = creature_debug_albedo(ALBEDO, TIME, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (water_alive > 0.0 && cl_wpos.y < water_y) {	// lit by the plankton it wakes: most on what turns away from the eye, so its shape stays dark (as look/plankton_lit.gdshader)
		vec3 to_eye = normalize(INV_VIEW_MATRIX[3].xyz - cl_wpos), sn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float turned = 1.0 - abs(dot(sn, to_eye));
		EMISSION += vec3(0.0, 0.11, 1.0) * water_alive * cl_wakes * mix(0.12, 1.0, turned * sqrt(turned)) / max(water_exposure, 1e-12); }
	if (organ_glow.b > 0.0) EMISSION += organ_glow / max(water_exposure, 1e-12) * cl_gaze.x * mix(0.55, 1.0, smoothstep(0.5, 0.2, length(UV - 0.5)));      // (brightest in its middle)
#ifndef FIN_THROUGH
	if (wet_) { EMISSION = EMISSION * own_ + (1.0 - kept_) * behind_; cl_dalb *= own_; cl_spec_here *= own_.g; cl_mir.rgb *= own_ / max(own_.g, 1e-3); }      // (creature_in_water; light() finds its share taken: CL_KEPT)
#else
	if (wet_) { EMISSION = mix(EMISSION, EMISSION * own_ + (1.0 - kept_) * behind_, 1.0 - through_); cl_dalb *= own_; cl_spec_here *= own_.g; cl_mir.rgb *= own_ / max(own_.g, 1e-3); }      // (what shows through the web has its water already)
	{	// the water between the eye and the fin, which the full-screen water pass has laid over everything else already (as fish and sand get it there: look/underwater_view, over a few metres)
		vec3 eye = INV_VIEW_MATRIX[3].xyz, d = cl_wpos - eye; float L = max(length(d), 1e-3); vec3 left = exp(-w_c_eye() * L);
		ALBEDO *= left; cl_dalb *= left; cl_mir.rgb *= left; EMISSION = EMISSION * left + (1.0 - through_) * w_glow(d / L, max(water_y - eye.y + sea_eye_wave, 0.0), L) * w_silt_glow(L) * place_speck(cl_wpos);
		ALPHA = 0.0; PREMUL_ALPHA_FACTOR = cover;      // (adds only)
		if (far_fin) { float least = min(through_.r, min(through_.g, through_.b)); ALPHA = cover * (1.0 - least); EMISSION += (through_ - least) * left * w_silt_gain(L) * behind_; }
	}
#endif
#endif
}
