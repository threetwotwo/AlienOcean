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
#include "res://look/reef_light.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
// creatures are drawn into the mover shade map (adapters/godot/mover_shade.gd): they must not bind it (Vulkan drops the frame's
// material sets: the water vanished), so they take no movers' shade (they keep the rocks' shadows from Godot's map)
#define MS_NO_SHADE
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
// cl_env_tir (round A12): creature_water_env adds the surface's total-internal-reflection mirror of the water below outside Snell's
// window (0 = today's: only the glow up to the surface).
uniform float cl_env_tir = 0.0;
varying vec3 cl_dalb;
varying vec3 cl_wpos;
varying vec3 cl_fill;
varying float cl_bl;
varying vec4 cl_mir;
#ifdef CL_FLESH      // a surface of two kinds (a fin: web, and skin on its foot): its share of the sun's highlight pixel by pixel, written by the includer in fragment(), in the normal's slot
varying vec4 cl_nk;
#define cl_n cl_nk.xyz
#define cl_spec_here cl_nk.w
#else
varying vec3 cl_n;
#define cl_spec_here cl_spec_own
#endif
// the sand's radiance as seen from depth z looking along d (d.y < 0) and the water between: the view quad's own model
// under a roof of rock (WorldRoot.roof_light, 1 = open water) no noon sun lies on the sand below: its bounce goes down with the sky's light.
// Without this a fish in a dark cave was lit from below as over the lagoon's sand, a pale belly at white (23 Dec, flashlight fish)
global uniform float water_roof;
vec3 creature_seen_floor(vec3 d, float z) {
	float L = w_floor_dist(d, z);
	if (L < 0.0) return w_glow(d, z, 1e4);
	return w_floor_nits_by(water_bounce_tint) * exp(-w_c_obj() * L) + w_glow(d, z, L);
}
// the water's light on a surface at depth z with up = 0.5 + 0.5 n.y as w_fill, the bounce from below veiled (cl_veil_bounce)
// (veil: its own share where one surface is of two kinds, a fin's web and the skin on its foot)
vec3 creature_fill_open(float z, float up, float veil) {
	vec3 f = w_fill(z, up);
	float H = max(water_eye_floor > 0.0 ? max(water_eye_floor, water_y - water_floor_y) : water_y - water_floor_y, 0.05);   // as w_fill
	vec3 eu_raw = (water_es0 * water_bounce_tint * w_Td(H) + water_ek0 * water_sky_hue * w_Tu(H)) * water_sand.rgb * w_Tu_ratio(max(H, z), z);
	vec3 eu_v = PI * creature_seen_floor(normalize(vec3(0.35, -1.0, 0.0)), z);   // the lower hemisphere's mean ray (~70 deg down)
	// only the sand's part of the fill changes; the deep water's upwelling past the floor (w_fill's eu_deep) stays
	float k = veil * (1.0 - smoothstep(H, H + 10.0, z));
	vec3 sky = water_ek0 * water_sky_hue * w_Tu(z) * up / PI;      // (dimmed by the roof already)
	return max(sky + (f + (eu_v - eu_raw) * k * (1.0 - up) / PI - sky) * water_roof, vec3(1e-9));
}
// the same at the fish: in a place with its own light grid what comes from that side to where it swims (look/reef_light place_share), open water's anywhere else
vec3 creature_fill_veiled_by(float z, float up, float veil) {
	float y = 2.0 * up - 1.0, h = sqrt(max(1.0 - y * y, 0.0) * 0.5); return creature_fill_open(z, up, veil) * place_share(cl_wpos, vec3(h, y, h));
}
vec3 creature_fill_veiled(float z, float up) { return creature_fill_veiled_by(z, up, cl_veil_bounce); }
vec3 creature_fill(vec3 wpos, vec3 wnormal) {
	if (water_fill_ao < 0.5 || wpos.y >= water_y) return vec3(1.0);
	float up = 0.5 + 0.5 * normalize(wnormal).y;
	float z = max(water_y - wpos.y, 0.0);
	vec3 here = w_fill_here(wpos, normalize(wnormal), z, up);   // the shade of what stands round it (reef light); open water without it
	if (cl_veil_bounce <= 0.0) return here;
	vec3 ref = w_fill_ref(up);
	return max(creature_fill_open(z, up, cl_veil_bounce) / max(ref, vec3(1e-9)) * (here / w_fill_ratio(z, up)), vec3(2e-4));
}
// The water's light arriving along direction r (world, y up) at a point at depth z (nits): what a mirror there reflects. Down and
// level: the floor and the water's glow as the view quad draws them (so a silver flank mirrors the set's own veil, Denton's
// camouflage); up: the glow to the surface plus the sky through Snell's window (48.6 deg half-angle: irradiance Ek over the cone,
// radiance Ek / (pi sin^2 48.6)); outside the window the surface mirrors the water below, as the level glow.
vec3 creature_water_env_by(vec3 wpos, vec3 r, float env_tir) {
	// inside an enclosed water (an aquarium tank, above the world's water) the mirror sees that tank's light, not the lagoon's:
	// this returned 0 there, so silver flanks in a tank reflected nothing and read black (19 Dec, aquarium vs Blender pair)
	vec3 bx = w_box_radiance(wpos, normalize(r));
	if (bx.x >= 0.0) return bx;
	if (wpos.y >= water_y) return vec3(0.0);
	float z = max(water_y - wpos.y, 0.0);
	r = normalize(r); vec3 here = place_share(wpos, r);      // in a dark hall there is little to mirror
	if (r.y < -0.02) return creature_seen_floor(r, z) * water_roof * here;
	vec3 lvl = w_glow(normalize(vec3(r.x, max(r.y, 0.0), r.z) + vec3(0.0, 1e-3, 0.0)), z, 1e4);
	vec3 sky = water_ek0 * water_sky_hue * w_Tu(z) / (PI * 0.5625);
	float win = smoothstep(0.62, 0.70, r.y);
	if (env_tir > 0.0 && r.y > 1e-3) {
		// round A12 (fish thread, 18 Dec): outside Snell's window the surface is a total-internal-reflection mirror of the water
		// below (the comment above always said so; the code returned only the glow up to the surface, so rays 10-38 deg up were
		// darker than the level ray: a hole in the field). Add what the surface mirrors: the floor and glow seen from the surface
		// along the mirrored ray, carried back down the path (exp(-(a + b) L), L = z / r.y).
		vec3 rm = vec3(r.x, -r.y, r.z);
		vec3 tir = creature_seen_floor(rm, 0.0) * exp(-w_c_obj() * z / r.y);
		lvl += env_tir * (1.0 - win) * tir;
	}
	return (lvl + sky * win) * here;
}
vec3 creature_water_env(vec3 wpos, vec3 r) { return creature_water_env_by(wpos, r, cl_env_tir); }
// checks (cl_debug 3 / 4, in fragment): the albedo shows (water_y / 8, the point's height / 8, 0) or the net factor / 2
vec3 creature_debug_albedo(vec3 alb, float time_s, mat4 inv_view, mat4 proj, vec2 vp) {
	if (cl_debug > 3.5) return vec3(sun_under(vec4(0.0), cl_wpos, sun_under_pixel_m(cl_wpos, inv_view, proj, vp), time_s, caustic_strength).g * 0.5);
	if (cl_debug > 2.5) return vec3(water_y / 8.0, cl_wpos.y / 8.0, 0.0);
	return alb;
}
#ifdef CL_AMBIENT_ONLY
void light() {}   // a surface inside the body (mouth lining, export extras alien_ocean.lighting direct false): ambient only
#else
void light() {
	vec3 k = vec3(1.0);
	if (LIGHT_IS_DIRECTIONAL && cl_wpos.y < water_y)
		k = sun_under(SUN_SCREEN(cl_wpos), cl_wpos, sun_under_pixel_m(cl_wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	else if (!LIGHT_IS_DIRECTIONAL) k = lamp_under(cl_wpos, sun_under_pixel_m(cl_wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength);
	if (cl_debug > 0.5 && cl_debug < 2.5) { DIFFUSE_LIGHT += (cl_debug > 1.5 ? k * 0.04 : fract(cl_wpos * 2.0) * 0.08) * dot(LIGHT_COLOR, vec3(0.333)) / max(ALBEDO, vec3(0.05)); } else {
	vec3 cl_alb = ALBEDO / max(cl_fill, vec3(1e-6));
	vec3 cl_N = cl_flat > 0.0 ? normalize(cl_n) : NORMAL;
	float nl = clamp(dot(cl_N, LIGHT), 0.0, 1.0);
	// cl_shadow softens only the SUN's shadow. For a local light (omni / spot) Godot's ATTENUATION also holds the distance falloff and
	// the spot cone, so mixing it toward 1 let a lamp light fish at any distance and from behind its cone (aquarium, 18 Dec: room spots
	// aimed away from the tank turned the trevally blue; at night the dive light would reach fish outside its beam). Local lights
	// take ATTENUATION whole; the sun is unchanged.
	float att = LIGHT_IS_DIRECTIONAL ? mix(1.0, ATTENUATION, cl_shadow) : ATTENUATION;
	vec3 li = att * LIGHT_COLOR * k;   // cl_shadow 1 = today's
	float nd = nl;
	if (cl_bands > 0.5) {
		// two bands: lit, or shade (turned away OR in shadow, the shadow itself one of the two values): the shade band never drops
		// to the shadow's own value, so the soft filter's penumbra and self-shadow noise in a dense school can't speckle flat paint
		// (sun only: a local light keeps its falloff / cone / shadow in li, as above)
		float lit = smoothstep(0.02, 0.22, dot(cl_N, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? mix(1.0, smoothstep(0.25, 0.75, dot(vec3(ATTENUATION), vec3(0.3333))), cl_shadow) : 1.0);
		li = (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION) * LIGHT_COLOR * k; nd = mix(cl_shade, 1.0, lit);
	}
	if (cl_own_fill > 0.5) {
		SPECULAR_LIGHT += cl_dalb * nd * li / PI;
		if (cl_backlight > 0.0) SPECULAR_LIGHT += cl_dalb * cl_bl * clamp(-dot(cl_N, LIGHT), 0.0, 1.0) * li / PI;
	} else {
	DIFFUSE_LIGHT += nd * li / PI / max(cl_fill, vec3(1e-6));
	if (cl_backlight > 0.0) DIFFUSE_LIGHT += cl_bl * clamp(-dot(cl_N, LIGHT), 0.0, 1.0) * li / PI / max(cl_fill, vec3(1e-6));
	}
	if (cl_rim > 0.0 && LIGHT_IS_DIRECTIONAL) {
		float rv = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += cl_rim * rv * rv * rv * (0.35 + 0.65 * clamp(0.5 + 0.5 * dot(NORMAL, LIGHT), 0.0, 1.0)) * li * cl_rim_col;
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
