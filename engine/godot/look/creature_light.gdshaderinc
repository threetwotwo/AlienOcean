// Creature light 0.1.0 (look thread, 28 Nov 2026; blind critique r1 row 6/7: "fish not in the light field", no caustics on fish):
// creatures lit by the same water physics as the seabed. The sun's beam is corrected to the creature's own depth and carries the
// light net (look/sun_under.gdshaderinc), so a fish swimming over sunlit sand wears the same moving net the sand does; the water's
// fill rides in the albedo as the seabed's does (w_fill_ratio: Godot's ambient / SDFGI is the field at z_ref, this adds the depth's
// own change) and the direct light divides it back out.
// Godot's built-in light is replaced (a light() function), so this also draws the PBR specular: GGX with Smith visibility and
// Schlick Fresnel, f0 = mix(0.04, albedo, metallic), x the light's specular amount, as Godot's own light does.
// Use: include after your uniforms; at the end of vertex() (after any swim displacement): cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
//   in fragment(), after ALBEDO / METALLIC / ROUGHNESS are set:
//   cl_fill = creature_fill(cl_wpos, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); ALBEDO *= cl_fill;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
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
uniform vec3 cl_rim_col : source_color = vec3(0.75, 0.92, 1.0);
// cl_shadow: (bands) the share of the received sun shadow in the lit band. abzu 0: in a dense school the soft filter's penumbra
//   (fish under fish) is per-pixel noise in a still, a speckle over flat paint whatever the threshold; the fish's shade is its band.
uniform float cl_shadow = 1.0;
uniform float cl_shade = 0.22;      // abzu shade band: share of the sun on the side turned away (lit - ~20 L* with the water's fill)
varying vec3 cl_wpos;
varying vec3 cl_fill;
varying float cl_bl;
varying vec3 cl_n;
vec3 creature_fill(vec3 wpos, vec3 wnormal) {
	if (water_fill_ao < 0.5 || wpos.y >= water_y) return vec3(1.0);
	return w_fill_ratio(max(water_y - wpos.y, 0.0), 0.5 + 0.5 * normalize(wnormal).y);
}
// checks (cl_debug 3 / 4, in fragment): the albedo shows (water_y / 8, the point's height / 8, 0) or the net factor / 2
vec3 creature_debug_albedo(vec3 alb, float time_s, mat4 inv_view, mat4 proj, vec2 vp) {
	if (cl_debug > 3.5) return vec3(sun_under(cl_wpos, sun_under_pixel_m(cl_wpos, inv_view, proj, vp), time_s, caustic_strength).g * 0.5);
	if (cl_debug > 2.5) return vec3(water_y / 8.0, cl_wpos.y / 8.0, 0.0);
	return alb;
}
#ifdef CL_AMBIENT_ONLY
void light() {}   // a surface inside the body (mouth lining, export extras alien_ocean.lighting direct false): ambient only
#else
void light() {
	vec3 k = vec3(1.0);
	if (LIGHT_IS_DIRECTIONAL && cl_wpos.y < water_y)
		k = sun_under(cl_wpos, sun_under_pixel_m(cl_wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	else if (!LIGHT_IS_DIRECTIONAL) k = w_lamp_k(cl_wpos);
	if (cl_debug > 0.5 && cl_debug < 2.5) { DIFFUSE_LIGHT += (cl_debug > 1.5 ? k * 0.04 : fract(cl_wpos * 2.0) * 0.08) * dot(LIGHT_COLOR, vec3(0.333)) / max(ALBEDO, vec3(0.05)); } else {
	vec3 cl_alb = ALBEDO / max(cl_fill, vec3(1e-6));
	vec3 cl_N = cl_flat > 0.0 ? normalize(cl_n) : NORMAL;
	float nl = clamp(dot(cl_N, LIGHT), 0.0, 1.0);
	vec3 li = ATTENUATION * LIGHT_COLOR * k;
	float nd = nl;
	if (cl_bands > 0.5) {
		// two bands: lit, or shade (turned away OR in shadow, the shadow itself one of the two values): the shade band never drops
		// to the shadow's own value, so the soft filter's penumbra and self-shadow noise in a dense school can't speckle flat paint
		float lit = smoothstep(0.02, 0.22, dot(cl_N, LIGHT)) * mix(1.0, smoothstep(0.25, 0.75, dot(vec3(ATTENUATION), vec3(0.3333))), cl_shadow);
		li = LIGHT_COLOR * k; nd = mix(cl_shade, 1.0, lit);
	}
	DIFFUSE_LIGHT += nd * li / PI / max(cl_fill, vec3(1e-6));
	if (cl_backlight > 0.0) DIFFUSE_LIGHT += cl_bl * clamp(-dot(cl_N, LIGHT), 0.0, 1.0) * li / PI / max(cl_fill, vec3(1e-6));
	if (cl_rim > 0.0 && LIGHT_IS_DIRECTIONAL) {
		float rv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += cl_rim * rv * rv * rv * (0.35 + 0.65 * clamp(0.5 + 0.5 * dot(NORMAL, LIGHT), 0.0, 1.0)) * li * cl_rim_col;
	}
	if (nl > 0.0 && cl_bands < 0.5) {
		vec3 h = normalize(LIGHT + VIEW);
		float nv = clamp(dot(NORMAL, VIEW), 1e-4, 1.0);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
		float a = max(ROUGHNESS * ROUGHNESS, 2e-3);
		float a2 = a * a;
		float dd = nh * nh * (a2 - 1.0) + 1.0;
		float D = a2 / (PI * dd * dd);
		float V = 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 1e-5);
		vec3 f0 = mix(vec3(0.04), cl_alb, METALLIC);
		vec3 F = f0 + (1.0 - f0) * pow(1.0 - lh, 5.0);
		SPECULAR_LIGHT += D * V * F * nl * li * SPECULAR_AMOUNT;
	}
}
}
#endif
