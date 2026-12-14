// Rock surface 0.1.0 (Audit lagoon slice gaps thread, 28 Nov 2026): dress pieces (rocks, corals) with the key frame's own material
// baked into maps (tools/lagoon_dress/bake_surfaces.py), lit exactly like look/seabed_surface.gdshader (same water physics, light
// net, fill and CORTAO; light() is the same code).
// What it adds over seabed_surface (which reads only the vertex colour):
//   - bake_bc: the key frame family's base colour (zones: lit olive-gold tops, wall gradient by height above the sand, hollows,
//     undersides, sand film at the foot), per texel instead of per vertex.
//   - bake_n: the family's 10-30 cm form (mounds, lips, crevices at the v7c KF_ROCK_FORM 0.3) as a tangent normal map.
//   - bake_ao: Cycles AO within 0.5 m (the family's Hollow distance), into the fill only (the sun keeps its own shadow).
//   - near grain: the family's _detail port. The same world texture tiles (T_Rock_Reef_Turf/Crust, T_CoralD_<kind>), box projected
//     on object coordinates, as a luminance ratio around the tile's own mean times (0.7 + 0.6 height), plus a bump from the
//     height, faded by the family's Near curve (1 inside 0.5 m, 0.45 at the middle, 0 past near_end): no grain far away (style
//     guide bands: far = one value, close = real detail). Rocks mix turf on lit tops and crust on walls, as the family does.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"

uniform sampler2D bake_bc : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_ao : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D bake_r : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D det_a_bc : filter_linear_mipmap_anisotropic, repeat_enable;    // tops (rock: turf) / the coral's own tile
uniform sampler2D det_a_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D det_b_bc : filter_linear_mipmap_anisotropic, repeat_enable;    // walls (rock: crust); coral: same as a
uniform sampler2D det_b_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_a = 0.30;      // m per tile (kf_family TILE_M)
uniform float tile_b = 0.30;
uniform float mean_a = 0.432;     // the tile BC's own mean luminance (kf_family TEX_MEAN: turf 0.432, crust 0.462, coral 0.500)
uniform float mean_b = 0.462;
uniform float amount = 0.9;       // kf_family _detail amount (rock 0.9, coral 0.6)
uniform float top_mix = 1.0;      // 1 = rock (tile a on lit tops, b on walls), 0 = one tile everywhere
uniform vec2 near_start_end = vec2(0.5, 6.0);   // v7c near0, near1
uniform float near_mid_value = 0.45;
uniform float bump_m = 0.012;     // kf_family _finish near bump distance
uniform float bump_k = 0.9;       // and strength
uniform float normal_k = 1.0;     // baked form normal strength (1 = as baked)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.85;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 opos;
varying vec3 onorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	opos = VERTEX; onorm = NORMAL;
}

// box projection (kf_family: projection BOX, blend 0.3): three reads weighted by the object normal
vec2 box_read(sampler2D bc, sampler2D orm, vec3 p, vec3 n, float tile) {
	vec3 w = pow(abs(n), vec3(4.0)); w /= (w.x + w.y + w.z);
	vec3 q = p / tile;
	float l = 0.0, h = 0.0;
	if (w.x > 0.01) { l += w.x * dot(texture(bc, q.yz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.x * texture(orm, q.yz).b; }
	if (w.y > 0.01) { l += w.y * dot(texture(bc, q.xz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.y * texture(orm, q.xz).b; }
	if (w.z > 0.01) { l += w.z * dot(texture(bc, q.xy).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.z * texture(orm, q.xy).b; }
	return vec2(l, h);
}

float near_curve(float d) {   // kf_family _near4 with a 2-tuple: 1 to near0, near_mid_value at the middle, 0 at near1
	float a = near_start_end.x, b = near_start_end.y, m = 0.5 * (a + b);
	if (d <= a) return 1.0;
	if (d <= m) return mix(1.0, near_mid_value, smoothstep(a, m, d));
	return mix(near_mid_value, 0.0, smoothstep(m, b, d));
}

void fragment() {
	MIRROR_CLIP(wpos)   // the planar mirror's cameras: nothing above the still level
	vec3 alb = texture(bake_bc, UV).rgb;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float nk = near_curve(d) * amount;
	if (nk > 0.002) {
		vec3 n = normalize(onorm);
		vec2 la = box_read(det_a_bc, det_a_orm, opos, n, tile_a);
		vec2 lb = top_mix > 0.5 ? box_read(det_b_bc, det_b_orm, opos, n, tile_b) : la;
		float topm = smoothstep(0.35, 0.80, wnorm.y) * top_mix + (1.0 - top_mix);
		float ra = la.x / mean_a * (0.70 + 0.60 * la.y), rb = lb.x / mean_b * (0.70 + 0.60 * lb.y);
		float ratio = mix(rb, ra, topm);
		alb *= 1.0 + (ratio - 1.0) * nk;
		// near bump from the tiles' height (surface gradient, Mikkelsen 2020): kf_family _finish bump_near
		float h = (mix(lb.y, la.y, topm) - 0.5) * nk * bump_m * bump_k;
		vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL), r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	ALBEDO = alb;
	NORMAL_MAP = texture(bake_n, UV).rgb;
	NORMAL_MAP_DEPTH = normal_k;
	ROUGHNESS = roughness_base * texture(bake_r, UV).r / 0.85;
	float aob = texture(bake_ao, UV).r;
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * wnorm.y;
	vec3 nemo_b = ALBEDO * w_nemo_bounce(z, 2.0 * up - 1.0);   // style A shared sand bounce (0 otherwise)
	if (water_fill_ao > 0.5) {
		AO = min(min(AO, screen_ao(SCREEN_UV)), aob);
		ALBEDO *= w_fill_ratio(z, up);
	} else {
		EMISSION = ALBEDO * w_fill(z, up) * aob;
		AO = 0.0;
	}
	EMISSION += nemo_b * aob * screen_ao(SCREEN_UV);
}

void light() {
	float z = max(water_y - wpos.y, 0.0);
	// style A (critic A11: rock tops "a flat grey-green lump", no net or warm light on them): up-facing faces of the dress pieces keep
	// most of their net at distance and take a warm top light (v7c's lit sage tops); the floor (ground_surface) is unchanged
	float ndl_r = dot(NORMAL, LIGHT);
	float top_r = (water_style > 0.5 && water_style < 1.5) ? clamp((ndl_r - 0.15) / 0.5, 0.0, 1.0) : 0.0;
	float far_r = caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz));
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength * mix(1.0, 1.0 / max(far_r, 0.15), 0.7 * top_r));
	sun_k *= mix(vec3(1.0), vec3(1.4, 1.05, 0.72), top_r);
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * sun_k / fr;
}
