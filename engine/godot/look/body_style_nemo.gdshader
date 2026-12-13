// STAND-IN (R15) girl body, style candidate A "nemo" (plans/look/STYLE_AB.md; AO_STYLE=nemo, mannequin.gd _water_material).
// Refine A1 (12 Dec, Gary picked A; the blind critic's one odd-one-out was this suit "chrome-glossy against a matte world"):
// a MATTE neoprene suit (roughness 0.85, sheen 0.15 of before, no mirror reflection), a mid-dark slate value that sits under
// the near sand and darker than the water, one warm accent (a coral stripe down the sides), a soft rim.
// Material only, on the current stand-in body with warm skin on the face, hands and feet that scatters (a per-channel wrap-diffuse: red wraps
// furthest, so the skin's terminator glows warm under the water light). Big soft forms, no noise. The light is the scene's:
// the same water physics as look/body_surface.gdshader (the sun's beam to her own depth, the light net, the fill through the
// water) and the nemo light law (look/style_light.gdshaderinc, wrap_k 0.25 set by the owner, as DressCell does).
// Region masks come from the stand-in mesh (body_skin.gd _style_masks): UV.x skin, UV.y suit panel, UV2.x painted feature
// (eyes, lashes, mouth, brow, soles keep their vertex colour). (Route A lever 2, BODY_ROUTE 6.3) The real body
// (AO_GIRL_BODY=mpfb, body_model.gd) carries them in vertex colour instead (masks_in_color: R skin, G trim, B feature, the
// feature painted feature_col); its UV0 stays free for real maps. The stand-in leaves masks_in_color false: unchanged.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
#include "res://look/body_masks.gdshaderinc"

// linear albedo (the body's COLOR is linear too; the sand is ~0.5)
uniform vec3 suit_col = vec3(0.048, 0.225, 0.320);    // A4: blue-teal (A3 hue), value lifted ~3x so at 5 m she sits near the rock's shadow side (A3 read L* p50 42 vs rock 65 at her distance: a hole)
uniform vec3 panel_col = vec3(0.36, 0.17, 0.11);      // A2: a muted coral trim (sRGB ~ 0.64, 0.45, 0.37), not the frame's accent (the coral is)
uniform vec3 skin_col = vec3(0.62, 0.34, 0.22);       // warm skin (sRGB ~ 0.81, 0.62, 0.51)
uniform vec3 skin_scatter = vec3(0.55, 0.28, 0.16);   // wrap per channel: how far round the terminator each colour reaches
uniform float suit_roughness = 0.75;
uniform float skin_roughness = 0.65;
uniform float sheen_k = 0.35;                         // A5: the suit's soft sun sheen (A1 0.15 read plastic and flat up close; the wet gloss before was 1)
uniform float water_rim_k = 0.25;                     // A5 (A6 0.5 reverted 13 Dec: never won blind; the coherence chain judged 0.25): the water's own light caught on her silhouette (the fill from above at grazing view), so the matte suit has an edge in shade too
uniform float water_rim_pow = 3.0;                    // (a22 lever, AO_GIRL_SUIT) the water rim's falloff: lower = a softer, wider edge
uniform float rim_k = 0.4;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;
uniform float net_wrap = 0.35;
uniform vec3 feature_col = vec3(0.10, 0.085, 0.075);      // (lever 2) the real body's painted features (brows, lash line, soles): a warm dark
uniform float sand_bounce = 0.12;                    // A2: the sunlit sand's light back up onto her underside. 0.12 (not the physical ~0.5) until the bounce is part of the shared nemo light law (rock and coral undersides get none yet; C1 1.78x at 0.5): owner coherence/surfaces, then raise with them
varying vec3 wpos;
varying float v_skin;
varying vec3 v_mask;     // skin, trim, feature

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mask = masks_in_color ? COLOR.rgb : vec3(UV.x, UV.y, UV2.x);
	v_skin = v_mask.x;
}
void fragment() {
	SPECULAR = 0.1;
	vec3 base = mix(suit_col, panel_col, v_mask.y);
	base = mix(base, skin_col, v_mask.x);
	ALBEDO = mix(base, masks_in_color ? feature_col : COLOR.rgb, v_mask.z);
	ROUGHNESS = mix(suit_roughness, skin_roughness, v_mask.x);
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	// (A5) water rim: the fill from above seen at grazing angles on the suit's silhouette (soft, the water's cyan, no glow of its own)
	float nv_f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 w_rim = water_rim_k * pow(1.0 - nv_f, water_rim_pow) * (1.0 - v_mask.x) * (1.0 - v_mask.z) * w_fill(z, 1.0);
	if (water_fill_ao > 0.5) {
		AO = min(AO, screen_ao(SCREEN_UV));
		vec3 fr = w_fill_ratio(z, up);
		ALBEDO *= fr;
		SPECULAR = 0.1 * clamp(dot(fr, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
		EMISSION = w_rim;     // (A5) the same absolute water fill the non-AO path emits
	} else {
		EMISSION = ALBEDO * w_fill(z, up) + w_rim;
		AO = 0.0;
	}
}
void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = (w_Td(z) / w_Td(water_zref));
	float px = length(wpos - INV_VIEW_MATRIX[3].xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun(wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	float nl = dot(NORMAL, LIGHT);
	float ndl = clamp(nl, 0.0, 1.0);
	vec3 lk = ATTENUATION * LIGHT_COLOR / PI * corr / fr;
	// suit: the nemo law (soft wrap); skin: wrap-diffuse subsurface, red reaching furthest round, energy kept (/ (1 + w))
	vec3 d_suit = vec3(style_nl(nl));
	vec3 d_skin = clamp((vec3(nl) + skin_scatter) / (1.0 + skin_scatter), 0.0, 1.0);
	DIFFUSE_LIGHT += mix(d_suit, d_skin, v_skin) * lk * caus;
	// the light net on flanks near the terminator (as body_surface 0.8.2), never below zero
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT + max(net_wrap - ndl, 0.0) * lk * (caus - 1.0), vec3(0.0));
	// (A2) soft bounce from the sunlit sand below: downward-facing surfaces receive the sand's reflected sun, a half-hemisphere
	// term (1 - n.up)/2 times the sand's irradiance (sun's cosine on the level sand) times its albedo. Sun only: lamps skip it
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float down = 0.5 * (1.0 - dot(NORMAL, up_v));
		float sun_on_sand = clamp(dot(LIGHT, up_v), 0.0, 1.0);
		DIFFUSE_LIGHT += sand_bounce * down * sun_on_sand * lk * mix(vec3(1.0), vec3(1.0, 0.9, 0.8), v_skin);
	}
	// soft rim: the sun caught on the silhouette (grazing view), from the side and behind; lit only by the sun, no glow of its own
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - nv, 3.0) * smoothstep(-0.3, 0.4, nl + 0.3 * (1.0 - nv));
	DIFFUSE_LIGHT += rim_k * rim * lk * mix(vec3(1.0), vec3(1.0, 0.75, 0.6), v_skin);
	// the wet suit's sheen (normalised Blinn-Phong at the material's roughness), on the sun and its light net
	float r = mix(suit_roughness, skin_roughness, v_skin);
	float shin = 2.0 / max(r * r * r * r, 1e-3) - 2.0;
	vec3 h = normalize(LIGHT + VIEW);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(h, VIEW), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += sheen_k * pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (shin + 8.0) / (8.0 * PI) * ndl * f * ATTENUATION * LIGHT_COLOR * corr * caus;
}
