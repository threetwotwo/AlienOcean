// Ribbon seagrass 0.4.0 (thread "Rebuild the seagrass", 22 Dec 2026): sheaves of broad ribbons grown by tools/lagoon_dress/grow_meadow.py,
// one instance a leaf (adapters/godot/grass_field.gd, style "ribbon"). Lit by the lagoon water like the seabed.
// - shape: a leaf is a curve, not a card. It leaves the sand at its own lean (COLOR.xy), goes over to the lean of its tip (COLOR.zw), keeps
//   its length, turns a little about itself, and ends round. Its face is shaded as a soft shallow channel, so it reads as a ribbon.
// - motion: the water's own current (look/water_sway.gdshaderinc). The foot answers it at once, the tip late (a long, soft leaf comes
//   back slowly), so a swell runs up the leaf instead of rocking it.
// - light: what a leaf has above it decides how dark it is (canopy height, INSTANCE_CUSTOM.z): dark feet, light backs, one mass from afar.
//   That is all the shade it gets: no screen_ao on top, or the inside is shaded twice and goes black (own_shade says so to tests/test_screen_ao_gate.gd).
//   A leaf takes light on the side the light falls and lets some through to the other, so it glows against the sun.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"

#include "res://look/ribbon_leaf.gdshaderinc"

uniform float rib = 0.16;             // the vein along the middle is paler than the leaf, by this much (0: a little darker instead)
uniform float fold = 0.55;            // the leaf is folded a little along its middle: how far each half is turned (rad)
uniform vec3 col_root : source_color = vec3(0.16, 0.30, 0.22);     // deep in the bed: a deep, greyer green
uniform vec3 col_mid : source_color = vec3(0.20, 0.355, 0.23);     // the leaf's own green, most of its length
uniform vec3 col_tip : source_color = vec3(0.30, 0.475, 0.30);     // the palest, on the top third of what the sun reaches
uniform vec3 col_old : source_color = vec3(0.36, 0.39, 0.22);
uniform vec3 col_through : source_color = vec3(0.34, 0.57, 0.37);   // light that has passed through a leaf
uniform float through_k = 1.4;
uniform float canopy_k = 2.3;         // how fast light is lost going down into the meadow: leaf area over a point at the sand, x 0.7 because green leaves pass on half the green light they catch
uniform float sheen = 0.09;           // velvet: pale at grazing angles
uniform float hollow = 0.5;          // how far the bed's top comes down where it is laid flat
uniform float nap = 0.7;              // how much of a leaf's own turn the bed's top goes along with
uniform float body_mix = 0.28;        // the bed is lit as one body: how far a leaf's light normal is bent toward the slope of the bed's own top, near; 0.88 from 11 m on, where a leaf is a few pixels
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos;
varying vec3 nrm;      // world: the leaf's upper face
varying vec3 acr;      // world: across the leaf
varying float h01;
varying float u11;     // -1 .. 1 across
varying float open_;   // light left at this point, 1 = nothing above
varying float age;
varying float tone;
varying float far_;     // 0 near, 1 from 11 m on
varying float crown;   // the sunlit top fifth of the bed
varying vec3 top_n;    // world: which way the top of the bed faces here (grass_field.gd puts its slope in basis z)
varying vec3 v_fr;      // the water's fill here (look/reef_light.gdshaderinc), carried by ALBEDO; light() takes it back out

void vertex() {
	h01 = ribbon_h(MODEL_MATRIX, UV, UV2); u11 = UV.x * 2.0 - 1.0; age = INSTANCE_CUSTOM.y; tone = INSTANCE_CUSTOM.w;
	float own = hash11(INSTANCE_CUSTOM.x * 4.37); tone += vary * (own - 0.5) * 1.6;
	age = max(age, vary * 0.8 * smoothstep(0.62, 0.95, hash11(INSTANCE_CUSTOM.x * 6.31)) * smoothstep(0.35, 0.95, h01));      // older ends, worn and grown over
	Leaf f = ribbon_leaf(MODEL_MATRIX, COLOR, INSTANCE_CUSTOM.x, h01, u11, UV2.x, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE.y, TIME, (CAMERA_VISIBLE_LAYERS & (1u << 19u)) != 0u);
	far_ = PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : smoothstep(3.5, 11.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	float up = f.y / max(INSTANCE_CUSTOM.z * (1.0 - hollow * f.laid), 0.1);      // where the bed is laid down its top is lower: less stands over a leaf there, and the sun reaches in
	open_ = exp(-canopy_k * (1.0 - 0.35 * far_) * max(1.0 - up, 0.0));     // a far leaf stands for eight, of which the eye meets the sunlit ones first
	crown = smoothstep(mix(0.75, 0.6, far_), 1.05, up);
	vec2 roll = f.turned * (nap / (1.0 + length(f.turned)));
	top_n = normalize(vec3(-MODEL_MATRIX[2].x + roll.x, 1.0, -MODEL_MATRIX[2].z + roll.y));      // the way the nap of velvet lies: where the bed is laid over, by a wave or by her, its top takes the light another way
	wpos = f.p; nrm = f.up; acr = f.across;
	VERTEX = wpos; NORMAL = nrm;
	PORT_VIEW(wpos);
}

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = normalize(nrm), a = normalize(acr);
	float fine = 1.0 - far_;
	float half_ = u11 / sqrt(u11 * u11 + 0.25);
	n = normalize(n - a * (half_ * fold * fine));                        // folded along its middle: the light changes across it
	n = normalize(mix(n, top_n, mix(body_mix, 0.88, far_)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);                // the upper face's, for both faces (the engine turns it over on back faces)
	vec3 c = mix(col_root, mix(col_mid, col_old, 0.6 * smoothstep(0.6, 1.0, age)), smoothstep(0.2, 0.85, open_));
	c = mix(c, mix(col_tip, col_old, 0.6 * smoothstep(0.6, 1.0, age)), 0.8 * crown * mix(smoothstep(0.4, 0.9, h01), 1.0, far_));
	c *= 1.0 + tone * vec3(0.16, 0.11, 0.05);           // the lighter ones yellower, the deeper ones bluer
	c = mix(c, c * 1.5 + vec3(0.08, 0.09, 0.05), rib * fine * exp(-70.0 * u11 * u11));
	c *= 1.0 - 0.10 * (1.0 - step(0.01, rib)) * fine * exp(-9.0 * u11 * u11);     // the thick middle, a soft midrib along the fold
	ALBEDO = c;
	ROUGHNESS = 0.95; SPECULAR = 0.04;
	AO = own_shade(mix(0.66, 1.0, open_)); AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, vec3(0.447, 0.775, 0.447), z, 0.8); ALBEDO *= v_fr; }   // leaves look all round, mostly up (n.n = .2, .6, .2)
	else { EMISSION = ALBEDO * AO * w_fill_at(z, 0.8); AO = 0.0; }
	SPECULAR *= open_;
	vec3 back = w_fill_at(z, 0.5); if (water_fill_ao > 0.5) back *= v_fr / max(w_ratio_at(z, 0.8), vec3(1e-5));   // what falls on the far face, the same share of open water's light as reaches the leaf here (in the shade of a rock less)
	EMISSION += c * col_through * through_k * back * open_;      // the water's own light falls on both faces, and what falls on the far one comes through too: without it a leaf in the shade of a rock is near black
	BACKLIGHT = c * col_through * through_k * mix(0.7, 1.0, smoothstep(0.45, 1.0, h01));   // the thin end lets the light through, the thick foot less
}

void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = w_sun_at(z);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun_seen(SUN_SCREEN(wpos), wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;
	float nl = dot(NORMAL, LIGHT), nv = dot(NORMAL, VIEW);
	vec3 lit_ = sun_att * LIGHT_COLOR / PI * corr * caus / fr * mix(open_, 1.0, 0.25);
	float same = smoothstep(-0.15, 0.15, nl * nv);                       // seen from the side the light falls on
	float w = clamp((abs(nl) + 0.36) / 1.36, 0.0, 1.0);
	DIFFUSE_LIGHT += lit_ * w * same;
	DIFFUSE_LIGHT += lit_ * fr * w * (1.0 - same) * BACKLIGHT / max(ALBEDO, vec3(1e-3));   // (x fr: ALBEDO, which holds it, is divided out here)
	DIFFUSE_LIGHT += lit_ * fr * sheen * pow(1.0 - abs(nv), 3.0) / max(ALBEDO, vec3(0.05)) * 0.5;
}
