// Rock surface 0.2.0 (Audit lagoon slice gaps thread, 28 Nov 2026; 0.2.0 lagoon surfaces thread, 11 Dec): dress pieces (rocks, corals) with the key frame's own material
// baked into maps (tools/lagoon_dress/bake_surfaces.py), lit exactly like look/seabed_surface.gdshader (same water physics, light
// net, fill and CORTAO; light() is the same code).
// 0.2.0: ONE colour source. The albedo is the piece's COLOR_0 (tools/lagoon_dress/kf_paint.py: the family's zones with the Godot art
// direction from the Fable critiques), as in seabed_surface; bake_bc (the raw Blender family) only with use_bake_bc = 1 for comparisons.
// AO and roughness come packed in one map (bake_orm: R = AO, G = roughness).
// What it adds over seabed_surface (which reads only the vertex colour):
//   - bake_n: the family's 10-30 cm form (mounds, lips, crevices at the v7c KF_ROCK_FORM 0.3) as a tangent normal map.
//   - bake_ao: Cycles AO within 0.5 m (the family's Hollow distance), into the fill only (the sun keeps its own shadow).
//   - near grain: the family's _detail port. The same world texture tiles (T_Rock_Reef_Turf/Crust, T_CoralD_<kind>), box projected
//     on object coordinates, as a luminance ratio around the tile's own mean times (0.7 + 0.6 height), plus a bump from the
//     height, faded by the family's Near curve (1 inside 0.5 m, 0.45 at the middle, 0 past near_end): no grain far away (style
//     guide bands: far = one value, close = real detail). Rocks mix turf on lit tops and crust on walls, as the family does.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/fill_one.gdshaderinc"   // lever AO_FILL_ONE: the fill through the shapes that block it
varying vec3 v_fill_k;   // AO_FILL_ONE: the fill's visibility ratio riding in ALBEDO, for light() to take back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"

uniform sampler2D bake_bc : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_orm : hint_default_white, filter_linear_mipmap, repeat_disable;   // R = AO (0.5 m), G = roughness
uniform float ao_albedo_k = 0.0;    // 0 = AO only in the fill (today); style nemo 0.85
uniform float ao_albedo_pow = 1.6;
uniform float ao_blur_m = 0.0;     // > 0: the paint's AO low-passed to this world size (m)
uniform float use_bake_bc = 0.0;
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
uniform vec2 grain_px = vec2(150.0, 300.0);   // px per tile where the grain fades in (features ~3 -> ~6 px)
uniform float bump_m = 0.012;     // kf_family _finish near bump distance
uniform float bump_k = 0.9;       // and strength
uniform float normal_k = 1.0;     // baked form normal strength (1 = as baked)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.85;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

#include "res://look/sediment_skirt.gdshaderinc"
#include "res://look/style_light.gdshaderinc"
varying vec3 wpos;
varying vec3 wnorm;
varying vec3 opos;
varying vec3 onorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	opos = VERTEX; onorm = NORMAL;
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}

// box projection (kf_family: projection BOX, blend 0.3): three reads weighted by the object normal.
// 0.2.0: textureGrad with derivatives taken in uniform control flow (the caller computes them before any branch). Plain texture()
// inside the near/weight branches had undefined derivatives, so the GPU read mip 0 of a 0.25 m tile: a stipple/moire on the brain
// coral and the rock at 1-3 m (11 Dec close-ups).
vec3 box_read(sampler2D bc, sampler2D orm, vec3 p, vec3 n, float tile, vec3 dpx, vec3 dpy) {
	vec3 w = pow(abs(n), vec3(4.0)); w /= (w.x + w.y + w.z);
	vec3 q = p / tile; vec3 gx = dpx / tile, gy = dpy / tile;
	// z: the height for the screen-space bump, read 2 mips coarser (gradients x4): its dFdx/dFdy step per 2x2 pixel quad, so a height
	// that still varies inside 4 px turns into a blocky moire (11 Dec brain close-up); smooth over 4 px it bumps cleanly.
	vec3 gx4 = gx * 4.0, gy4 = gy * 4.0;
	float l = 0.0, h = 0.0, hb = 0.0;
	if (w.x > 0.01) { l += w.x * dot(textureGrad(bc, q.yz, gx.yz, gy.yz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.x * textureGrad(orm, q.yz, gx.yz, gy.yz).b; hb += w.x * textureGrad(orm, q.yz, gx4.yz, gy4.yz).b; }
	if (w.y > 0.01) { l += w.y * dot(textureGrad(bc, q.xz, gx.xz, gy.xz).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.y * textureGrad(orm, q.xz, gx.xz, gy.xz).b; hb += w.y * textureGrad(orm, q.xz, gx4.xz, gy4.xz).b; }
	if (w.z > 0.01) { l += w.z * dot(textureGrad(bc, q.xy, gx.xy, gy.xy).rgb, vec3(0.2126, 0.7152, 0.0722)); h += w.z * textureGrad(orm, q.xy, gx.xy, gy.xy).b; hb += w.z * textureGrad(orm, q.xy, gx4.xy, gy4.xy).b; }
	return vec3(l, h, hb);
}

float near_curve(float d) {   // kf_family _near4 with a 2-tuple: 1 to near0, near_mid_value at the middle, 0 at near1
	float a = near_start_end.x, b = near_start_end.y, m = 0.5 * (a + b);
	if (d <= a) return 1.0;
	if (d <= m) return mix(1.0, near_mid_value, smoothstep(a, m, d));
	return mix(near_mid_value, 0.0, smoothstep(m, b, d));
}

void fragment() {
	MIRROR_CLIP(wpos)   // the planar mirror's cameras: nothing above the still level
	vec3 alb = use_bake_bc > 0.5 ? texture(bake_bc, UV).rgb : COLOR.rgb;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float nk = near_curve(d) * amount;
	vec3 opx = dFdx(opos), opy = dFdy(opos);   // uniform control flow: valid derivatives for the tiles' mips
	vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
	// Grain only where its own features read (R10 "noise is not detail", critique 11 Dec): a tile holds ~50 features, so below
	// ~300 px per tile they are under ~6 px and turn into a fine stripe/stipple (brain coral at 1.2 m: ~150 px per tile, 3 px stripes).
	float px_m = max(length(opx), length(opy));
	float tile_px = min(tile_a, top_mix > 0.5 ? tile_b : tile_a) / max(px_m, 1e-6);
	nk *= smoothstep(grain_px.x, grain_px.y, tile_px);
	if (nk > 0.002) {
		vec3 n = normalize(onorm);
		vec3 la = box_read(det_a_bc, det_a_orm, opos, n, tile_a, opx, opy);
		vec3 lb = top_mix > 0.5 ? box_read(det_b_bc, det_b_orm, opos, n, tile_b, opx, opy) : la;
		float topm = smoothstep(0.35, 0.80, wnorm.y) * top_mix + (1.0 - top_mix);
		float ra = la.x / mean_a * (0.70 + 0.60 * la.y), rb = lb.x / mean_b * (0.70 + 0.60 * lb.y);
		float ratio = mix(rb, ra, topm);
		alb *= 1.0 + (ratio - 1.0) * nk;
		// near bump from the tiles' height (surface gradient, Mikkelsen 2020): kf_family _finish bump_near
		float h = (mix(lb.z, la.z, topm) - 0.5) * nk * bump_m * bump_k;
		vec3 r1 = cross(dpy, NORMAL), r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	// crevice colour (style A round 6: 'clay / airbrushed' at 8-20 m is crevice value, not normals): the baked 0.5 m AO darkens the
	// paint itself in the vertical slots and under overhangs (silt, shade-loving growth), strongly enough to survive the haze
	// ao_blur_m > 0 (lever AO_AO_BLUR, gaoalb lost on the bake's fine grain/pits on open faces): read the AO for the paint low-passed to
	// ~ao_blur_m in world metres (mip from the bake's own texel density, so 512 and 2048 bakes blur the same), keeping only concavities
	float ao_c = texture(bake_orm, UV).r;
	if (ao_blur_m > 0.0) {
		float tpm = length(dFdx(UV) * vec2(textureSize(bake_orm, 0))) / max(length(dFdx(wpos)), 1e-6);
		ao_c = textureLod(bake_orm, UV, clamp(log2(max(ao_blur_m * tpm, 1.0)), 0.0, 3.0)).r;
	}
	alb *= mix(1.0, pow(clamp(ao_c, 0.0, 1.0), ao_albedo_pow), ao_albedo_k);
	float jf = join_f(wpos);
	alb = mix(alb, skirt_c, jf);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, jf * 0.85));
	ALBEDO = sediment_skirt(alb, wpos, wnorm);
	NORMAL_MAP = mix(texture(bake_n, UV).rgb, vec3(0.5, 0.5, 1.0), jf);
	NORMAL_MAP_DEPTH = normal_k;
	vec2 orm = texture(bake_orm, UV).rg;
	ROUGHNESS = roughness_base * orm.g / 0.85;
	float aob = orm.r;
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * wnorm.y;
	v_fill_k = vec3(1.0);
	vec3 fill_v = water_fill_one > 0.5 ? fill_one_vis(wpos, wnorm) : vec3(1.0);   // AO_FILL_ONE: (sky, floor seen, floor's sunlit share)
	vec3 nemo_b = ALBEDO * w_nemo_bounce(z, 2.0 * up - 1.0);
	nemo_b *= fill_v.z;   // the explicit bounce only from sand the sun reaches (1 unless AO_FILL_ONE)   // style A shared sand bounce (0 otherwise)
	vec3 diag_alb = ALBEDO;
	if (water_fill_ao > 0.5) {
		AO = min(min(AO, screen_ao(SCREEN_UV)), aob);
		if (water_fill_one > 0.5) { vec3 r0 = w_fill_ratio(z, up); vec3 r1 = w_fill_ratio_vis(z, up, fill_v); v_fill_k = r1 / r0; ALBEDO *= r1; }
		else ALBEDO *= w_fill_ratio(z, up);
	} else {
		EMISSION = ALBEDO * w_fill(z, up) * aob;
		AO = 0.0;
	}
	EMISSION += nemo_b * aob * screen_ao(SCREEN_UV);
	if (water_diag_albedo > 0.5) { EMISSION = diag_alb * 0.5 / max(water_exposure, 1e-12); ALBEDO = vec3(0.0); SPECULAR = 0.0; AO = 1.0; }
	if (water_diag_albedo > 1.5) { EMISSION = vec3(0.0); ALBEDO = vec3(1.0); AO = 0.0; }   // AO_DIAG_ALBEDO=2: light() draws the sun's n.l alone   // AO_DIAG_ALBEDO=1 (engine-gap step 2): the paint alone, linear x 0.5, no light
}

void light() {
	if (water_diag_albedo > 1.5) { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += vec3(0.5 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) / max(water_exposure, 1e-12); return; }   // AO_DIAG_ALBEDO=2: n.l, no shadow, linear x 0.5
	float z = max(water_y - wpos.y, 0.0);
	// style A (critic A11: rock tops "a flat grey-green lump", no net or warm light on them): up-facing faces of the dress pieces keep
	// most of their net at distance and take a warm top light (v7c's lit sage tops); the floor (ground_surface) is unchanged
	float ndl_r = dot(NORMAL, LIGHT);
	float top_r = (water_style > 0.5 && water_style < 1.5) ? clamp((ndl_r - 0.15) / 0.5, 0.0, 1.0) : 0.0;
	float far_r = caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz));
	vec3 sun_k = LIGHT_UNDER(wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength * mix(1.0, 1.0 / max(far_r, 0.15), 0.7 * top_r * water_top_warm));   // water_top_warm 0 (lever AO_TOP_WARM=0): no far boost of the net on tops
	sun_k *= mix(vec3(1.0), vec3(1.4, 1.05, 0.72), top_r * sun_tint_k * water_top_warm);   // sun_tint_k 0 (lever AO_SUN_WARM_SAND): no warm top light either
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.5 + 0.5 * normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	fr *= v_fill_k;
	DIFFUSE_LIGHT += style_nl(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI * sun_k / fr;
}
