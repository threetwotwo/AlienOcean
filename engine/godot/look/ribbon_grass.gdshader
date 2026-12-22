// Ribbon seagrass 0.2.0 (thread "Rebuild the seagrass", 22 Dec 2026): sheaves of broad ribbons grown by tools/lagoon_dress/grow_meadow.py,
// one instance a leaf (adapters/godot/grass_field.gd, style "ribbon"). Lit by the lagoon water like the seabed.
// - shape: a leaf is a curve, not a card. It leaves the sand at its own lean (COLOR.xy), goes over to the lean of its tip (COLOR.zw), keeps
//   its length, turns a little about itself, and ends round. Its face is shaded as a soft shallow channel, so it reads as a ribbon.
// - motion: the water's own current (look/water_sway.gdshaderinc). The foot answers it at once, the tip late (a long, soft leaf comes
//   back slowly), so a swell runs up the leaf instead of rocking it.
// - light: what a leaf has above it decides how dark it is (canopy height, INSTANCE_CUSTOM.z): dark feet, light backs, one mass from afar.
//   That is all the shade it gets: no screen_ao on top, or the inside is shaded twice and goes black.
//   A leaf takes light on the side the light falls and lets some through to the other, so it glows against the sun.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"

#include "res://look/ribbon_leaf.gdshaderinc"

uniform float fold = 0.30;            // the leaf is folded a little along its middle: how far each half is turned (rad)
uniform vec3 col_root : source_color = vec3(0.25, 0.38, 0.265);     // deep in the bed: a deep, greyer green
uniform vec3 col_mid : source_color = vec3(0.285, 0.42, 0.255);     // the leaf's own green, most of its length
uniform vec3 col_tip : source_color = vec3(0.44, 0.58, 0.37);     // the palest, on the top third of what the sun reaches
uniform vec3 col_old : source_color = vec3(0.40, 0.44, 0.25);
uniform vec3 col_through : source_color = vec3(0.40, 0.60, 0.33);   // light that has passed through a leaf
uniform float through_k = 1.0;
uniform float canopy_k = 1.2;         // how fast light is lost going down into the meadow: leaf area over a point at the sand, x 0.7 because green leaves pass on half the green light they catch
uniform float sheen = 0.09;           // velvet: pale at grazing angles
uniform float up_mix = 0.28;          // the leaf's light normal bent toward up, near; 0.85 from 14 m on, where a leaf is a few pixels and the bed is one body
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos;
varying vec3 nrm;      // world: the leaf's upper face
varying vec3 acr;      // world: across the leaf
varying float h01;
varying float u11;     // -1 .. 1 across
varying float open_;   // light left at this point, 1 = nothing above
varying float age;
varying float tone;
varying float far_;     // 0 near, 1 from 14 m on
varying vec3 v_fr;      // the water's fill here (look/reef_light.gdshaderinc), carried by ALBEDO; light() takes it back out
varying float crown;   // the sunlit top of the bed: from afar it reads as one broad band, not as single tips

void vertex() {
	h01 = ribbon_h(MODEL_MATRIX, UV, UV2); u11 = UV.x * 2.0 - 1.0; age = INSTANCE_CUSTOM.y; tone = INSTANCE_CUSTOM.w;
	Leaf f = ribbon_leaf(MODEL_MATRIX, COLOR, INSTANCE_CUSTOM.x, h01, u11, UV2.x, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE.y, TIME);
	far_ = PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : smoothstep(5.0, 14.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	open_ = exp(-canopy_k * (1.0 - 0.5 * far_) * max(1.0 - f.y / max(INSTANCE_CUSTOM.z, 0.1), 0.0));     // a far leaf stands for eight, of which the eye meets the sunlit ones first
	crown = smoothstep(0.35, 0.95, f.y / max(INSTANCE_CUSTOM.z, 0.1));
	wpos = f.p; nrm = f.up; acr = f.across;
	VERTEX = wpos; NORMAL = nrm;
	PORT_VIEW(wpos);
}

void fragment() {
	MIRROR_CLIP(wpos)
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = normalize(nrm), a = normalize(acr);
	float fine = 1.0 - far_;
	float half_ = u11 / sqrt(u11 * u11 + 0.25);
	n = normalize(n - a * (half_ * fold * fine));                        // folded along its middle: the light changes across it
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), mix(up_mix, 0.85, far_)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);                // the upper face's, for both faces (the engine turns it over on back faces)
	vec3 c = mix(col_root, mix(col_mid, col_old, 0.6 * smoothstep(0.6, 1.0, age)), smoothstep(0.2, 0.85, open_));
	c = mix(c, mix(col_tip, col_old, 0.6 * smoothstep(0.6, 1.0, age)), 0.8 * mix(smoothstep(0.62, 1.0, h01) * smoothstep(0.6, 1.0, open_), crown, far_));
	c *= 1.0 + 0.13 * tone;
	c *= 1.0 - 0.10 * fine * exp(-9.0 * u11 * u11);     // the thick middle, a soft midrib along the fold
	ALBEDO = c;
	ROUGHNESS = 0.95; SPECULAR = 0.04;
	AO = mix(0.66, 1.0, open_); AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { v_fr = w_fill_here(wpos, vec3(0.447, 0.775, 0.447), z, 0.8); ALBEDO *= v_fr; }   // leaves look all round, mostly up (n.n = .2, .6, .2)
	else { EMISSION = ALBEDO * AO * w_fill(z, 0.8); AO = 0.0; }
	SPECULAR *= open_;
	BACKLIGHT = c * col_through * through_k * mix(0.5, 1.0, smoothstep(0.45, 1.0, h01));   // the thin end lets the light through, the thick foot half as much
}

void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = w_Td(z) / w_Td(water_zref);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun(wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;
	float nl = dot(NORMAL, LIGHT), nv = dot(NORMAL, VIEW);
	vec3 lit_ = ATTENUATION * LIGHT_COLOR / PI * corr * caus / fr * mix(open_, 1.0, 0.25);
	float same = smoothstep(-0.15, 0.15, nl * nv);                       // seen from the side the light falls on
	float w = clamp((abs(nl) + 0.36) / 1.36, 0.0, 1.0);
	DIFFUSE_LIGHT += lit_ * w * same;
	DIFFUSE_LIGHT += lit_ * w * (1.0 - same) * BACKLIGHT / max(ALBEDO, vec3(1e-3)) ;
	DIFFUSE_LIGHT += lit_ * sheen * pow(1.0 - abs(nv), 3.0) / max(ALBEDO, vec3(0.05)) * 0.5;
}
