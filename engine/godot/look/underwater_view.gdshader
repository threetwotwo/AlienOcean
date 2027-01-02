// Underwater view 0.5.1 (0.5.1: the sea's underside covers a ray only inside the far plane; 0.5.0, water surface thread: the waterline per pixel at the lens, Unreal M_PP_OO_Waterline; 0.4.0, look thread: the open ocean's abyss, Unreal M_OO_Abyss DEEP, where no floor lies under the ray; 0.3.0: the floor plane past the drawn floor; the glow's floor never above the ray) (engine thread): the water between the eye and every pixel, from the ported lagoon
// physics (under_model.py glow(), lagoonwater PHYS_CODE): scene x exp(-c L) + in-scattered glow, per band.
// Glow = b ( Es HG(cos) G(c - Kd dz, L) + (Ek G(c - Ku dz, L) Wk + Eu G(c + Ku dz, L) Wd) / pi ) x GlowK.
// Drawn as a full-screen quad after the opaque pass. Only when the eye is under the water (above: later step).
// 0.2.0: + the god rays (look/god_rays.gdshaderinc, lagoonwater v98's): the light net's map summed along the view
// ray, added to the haze as Unreal's look did (now = scene x T + glow + God, never under 0). god_k 0 = off.
shader_type spatial;
// Five programs of this one text (28 Dec 2026, 60 fps thread; which one: adapters/godot/haze_program.gd). As it stands it holds everything. HAZE_BELOW = the eye is well under the waves and
// no ship's glass is in the picture: no waterline at the lens, no bent picture (HAZE_BALL gives that back). HAZE_SHALLOW = and over the depth where the unified water begins; PLACE_OPEN = and the place has no light grid of its own (look/place_glow). Each draws what the whole one draws there.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
global uniform vec4 sea_god;   // (.., .., .., the sea is drawn 1/0) WorldRoot

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#if !defined(HAZE_BELOW) || defined(HAZE_BALL)
#include "res://look/ship_lens.gdshaderinc"
#endif
#include "res://look/god_rays.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
global uniform sampler2D water_floor_height : filter_linear;      // the ground as drawn round the eye (adapters/godot/sea_floor_map.gd): for rays past the last of it
global uniform vec4 water_floor_org;
uniform float max_path = 400.0;
uniform float god_k = 1.0;      // Unreal GodK: 1 = the god rays, 0 = off (WorldRoot.god_rays); 2 = show the sum, 0.5 + 0.25 x metres (checks)
uniform float eye_wave = 0.0;  // the wave's height over the still level at the eye (m, WorldRoot.set_eye_wave): under or not by the wave, not the still level
uniform float god_frame = 0.0;  // the frame count mod 8 when TAA averages the jitter, else 0 (WorldRoot)

// what hangs on the eye alone, worked out at the quad's corners and not in each pixel (24 Dec, 60 fps thread; the split: look/water_physics WEye)
varying flat vec3 v_cam;       // the eye, its height over the wave above or below it, as if the sea were still there
varying flat vec4 v_eye;       // x: under the wave (1) or over it, y: the sea floor's depth there (sea_bathy_depth), z: its share of the open ocean's water, w: of the unified water
varying flat vec3 v_sun;
varying flat vec3 v_sky;
varying flat vec3 v_lobe;
varying flat vec3 v_deep;
varying flat vec3 v_deep_u;
varying flat vec3 v_god;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
	v_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - vec3(0.0, eye_wave, 0.0);
	v_eye.x = v_cam.y < water_y ? 1.0 : 0.0;                    // the eye itself under the wave (not only a pixel's lens)
	if (v_cam.y >= water_y) v_cam.y = water_y - 0.01;           // a lens may be under here though the eye is over the wave
	float z0 = water_y - v_cam.y; v_eye.y = sea_bathy_depth(v_cam.xz);
	v_eye.z = sea_bathy_ss(20.0, 120.0, v_eye.y);               // past the reef: the open ocean's water (as sea_top)
	v_eye.w = w_unified_w(z0);
	WEye e = w_eye(z0, v_eye.z, sea_bathy_ss(20.0, 120.0, max(v_eye.y, z0)));
	v_sun = e.sun; v_sky = e.sky; v_lobe = e.lobe; v_deep = e.deep; v_deep_u = e.deep_u; v_god = god_sun(z0);
}

void fragment() {
	vec3 cam = v_cam;
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	// 0.5.0 (water surface thread; Gary 28 Nov: "under water to over water transitions ... not great/responsive", "cant
	// you check ue5 open water code?"): the waterline at the lens, per pixel, ported from the Unreal tank's M_PP_OO_Waterline
	// (WATERLINE_HLSL). Each pixel's own point on the near plane is under or over the wave there (the FFT sea's height with
	// its sideways push undone, three fixed-point steps), so when the lens is half in a wave the picture splits along the
	// real wave line instead of the whole screen flipping at once (the film along the line: look/waterline_post.glsl, after
	// the sea is drawn). Away from the surface (more than 2 Hs + 1 m
	// from the still level) every pixel is the eye's side, as before.
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
#ifndef HAZE_BELOW
	vec4 nv = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);     // reversed z: 1 = the near plane
	vec3 pn = (INV_VIEW_MATRIX * vec4(nv.xyz / nv.w, 1.0)).xyz;   // this pixel's point on the lens (Godot)
#endif
	vec3 cam0 = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
#ifdef HAZE_BELOW
	const bool under_px = true;
#else
	bool near_line = sea_on > 0.5 && abs(cam0.y - water_y) < 2.0 * sea_mom_r.w + 1.0;
	bool under_px = near_line ? sea_lens_over(sea_isl(pn), water_y) < SEA_LENS_HAIR : v_eye.x > 0.5;      // (far from the surface: the eye's side)
#endif
	if (!under_px) { discard; }      // (29 Dec: it painted the picture as it was before anything see-through back over the sky, and with an eye within a metre or two of the sea every star was gone)
	else {
		float depth = texture(depth_tex, SCREEN_UV).r;
		vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		vp.xyz /= vp.w;
		float L = min(length(vp.xyz), max_path);
		vec3 d = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz);
		// (water surface thread, 28 Nov: the sea's underside draws its own water path since look/sea_under 0.4.0) a ray going
		// up from an eye under the water ends on the underside, which is drawn over this pixel: skip the haze and god rays
		// here (they were computed twice). Unless something under the water ends it first (nearer than the surface)
		// 0.5.1 (water surface thread, look thread's report 28 Nov: a bright white line at the horizon from 18 m down): only where
		// the surface along the ray lies inside the camera's far plane (400 m), else the sea is clipped there and nothing draws
		// over this pixel (the white was the empty screen). From 18 m down that is every ray under 2.6 deg: those get the water.
		vec4 fv = INV_PROJECTION_MATRIX * vec4(ndc, 0.0, 1.0);     // reversed z: 0 = the far plane
		float far_d = length(fv.xyz / fv.w);
		float t_surf = d.y > 0.0 ? max(water_y - cam0.y, 0.0) / d.y : 1e5;     // the still level along the ray: level all the way for an eye under it (sea_waves)
		bool covered = sea_god.w > 0.5 && v_eye.x > 0.5 && d.y > 0.02 && t_surf < 0.97 * far_d && (depth <= 1e-7 || cam0.y + d.y * L > water_y + 2.0 * sea_mom_r.w + 0.2);
		if (covered) { ALBEDO = scene; } else {
#if !defined(HAZE_BELOW) || defined(HAZE_BALL)
		if (ship_lens.w > 0.0) {      // (ships thread, 28 Dec) through the ship's glass ball: what lies behind it, a little bent
			vec2 to = ship_lens_uv(SCREEN_UV, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
			if (to != SCREEN_UV) {
				vec4 four = textureGather(depth_tex, to); if (min(min(four.x, four.y), min(four.z, four.w)) <= 1e-7) to = (floor(to * VIEWPORT_SIZE) + 0.5) / VIEWPORT_SIZE;      // beside nothing at all (the sea from below comes later): one dot, not a blend with the white of the empty screen
				float there = texture(depth_tex, to).r; vec4 bp = INV_PROJECTION_MATRIX * vec4(to * 2.0 - 1.0, there, 1.0); bp.xyz /= bp.w; vec3 bd = normalize((INV_VIEW_MATRIX * vec4(bp.xyz, 0.0)).xyz);
				if (there > 1e-7 || bd.y < 0.015) { depth = there; vp = bp; d = bd; L = min(length(bp.xyz), max_path); scene = textureLod(screen_tex, to, 0.0).rgb; }      // (not on to the sea from below: that is drawn later, and unbent)
			}
		}
#endif
		vec3 c = w_c_eye();
		float z0 = water_y - cam.y;
		WEye eye; eye.z0 = z0; eye.sun = v_sun; eye.sky = v_sky; eye.lobe = v_lobe; eye.deep_u = v_deep_u * w_sky_side(d);
		vec3 ph = w_lobe_at(v_lobe, dot(d, water_sun_w));       // the sun's lobe toward the eye along this ray
		// (water thread, 5 Dec, the reef Wall shots: looking down the wall from its crest the deep read near black) the water a ray
		// looks into is the water where it goes, not only where the eye is: from the crest out over the drop-off it is the ocean's
		// (look thread 12 Dec, coherence 'two waters': probed at the ray's end, min(L, 300 m), a level ray out through the reef pass
		// took the ocean's water while the sand beside it fogged with the lagoon's: a bright band, hard-edged. The water that lights a
		// ray is the water its glow forms in, within w_glow_reach of the eye, as the floor probe below)
		float ocean = max(v_eye.z, sea_bathy_ss(20.0, 120.0, sea_bathy_depth(cam.xz + d.xz * min(L, w_glow_reach()))));
		eye.deep = (ocean > v_eye.z ? w_eye_deep(z0, ocean) : v_deep) * w_sky_side(d);
		// Is there a floor under this ray? Not when the eye is below the lagoon floor (down a reef wall), nor where the floor map
		// round the eye holds nothing (open water past the drawn floor); outside the map the lagoon's floor plane is assumed, as
		// the surface's mirror does (sea_under floor_top). Asked for every ray, so a level or upward ray over open water (one that
		// ends on the surface's underside) lights its water as the abyss beside it does: the horizon seam (Gary 28 Nov 13:56).
		float fell = w_fell(d), fd = w_floor_dist_at(d, z0, fell);      // (on ground as low as it has really fallen away on this side)
		// probed where the ray lands, or for a level or upward ray far off along it; past the map's edge the edge goes on, so
		// a ray just under the horizon and one just over it read the same water (the old 20 m probe drew a pale strip there)
		// (look thread, Gary 6 Dec: the line at the horizon) a level or upward ray: probed within the reach its glow forms over (w_glow_reach), as sea_under
		vec2 probe = cam.xz + d.xz * min(fd > 0.0 ? fd : (d.y > 0.0 ? t_surf : 1e5), w_glow_reach());   // a ray that lands near: where it lands
		bool has_floor = z0 < water_y - water_floor_y - 0.05;
		// (look thread, Mac bench 5 Dec: open ocean at 1.5 m read a flat pale field past a curved edge, the girl unfogged white): past
		// the floor map the lagoon's floor plane was assumed under every ray, also out over the open ocean, so rays met stand-in sand a
		// metre down. The world's own depth (sea_bathy, as sea_top) says where the floor really is: deeper than the lagoon's = no floor.
		// (24 Dec, calm garden: that was a yes or no, so where the ground falls gently past that depth the water changed colour along a hard edge, a box round the reef; and
		// all at once as she sank past the level's own depth) now a share: w_no_floor, the same in look/sea_under
		float none = w_no_floor(z0, sea_bathy_depth(probe));
		float fallen = max(w_open(d), none);      // how far the ground this way has really fallen away (24 Dec, SeaFloorMap: no sand assumed where the drawn ground lies far lower)
		// the ray's light: the lagoon's water over Lg metres, and by the share `sea` the open sea's over Ls metres instead
		float Lg = L, Ls = L, sea = fallen;
		float Lt = L;      // m of water between the eye and the thing seen (what is left of its light)
		if (depth <= 1e-7) {
			// no geometry on this ray (depth at the far plane: reversed z 0)
			if (has_floor && fd > 0.0) {
				// the lagoon floor goes on past the drawn floor: the ray ends on sand lit as the drawn sand is (the white void fix)
				// (28 Dec 2026, Gary: "a very dark band in the horizon") that sand lies as low as the ground this way has fallen, and is lit and veiled as drawn
				// ground there is. It was a flat sheet at the level's own floor, just under her, dimmed by the share the ground had fallen: its light was
				// lost, a dark band between the horizon and the last ground. Only where the world's own depth says there is none (none) does it go
				// (29 Dec 2026: a pale strip on the horizon with an eye a hand over the level's floor and a slope ahead) the ray came past all drawn ground, so it cannot end on sand this near:
				// where it would land over drawn ground that lies lower, it goes on down to that ground's height, and lands again
				float H = max(water_y - water_floor_y + fell, 0.05);
				if (water_floor_org.w > 0.5) for (int k = 0; k < 4; k++) {
					vec2 uv = (cam.xz + d.xz * fd - water_floor_org.xy) / water_floor_org.z + 0.5; if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) break;
					vec4 h = textureLod(water_floor_height, uv, 0.0); float real = h.a > 0.5 ? water_y - h.r / max(h.g, 1e-4) : 0.0; if (real < max(H, z0 + 0.05) + 0.2) break;
					H = real; fd = (H - z0) / -d.y;
				}
				Lt = min(fd, L); Lg = Lt; Ls = Lt / max(1.0 - none, Lt / 1e4); L = min(Ls, L);
				scene = w_floor_nits_at(H) * water_exposure * (1.0 - none); sea = w_sea_share(d, z0, Lt, none);
			} else if (!has_floor) {
				// the abyss: endless water, its own light field (Unreal M_OO_Abyss DEEP), nothing behind it
				scene = vec3(0.0); Ls = 1e4;
			} else if (none > 0.0) Ls = 1e4;
		} else {
			// a ray that ends below the lagoon floor (down a reef wall, a fore-reef slope 50-150 m down) sees mostly water column, not
			// the lagoon's sand bounce: blend to the deep light field over the first 10 m past the floor, so it matches the open-water
			// ray beside it (water surface thread's drop-off views, 28 Nov: these read near black on w_glow alone)
			// (24 Dec: it asked how deep the ray ENDS, so a ray just under eye level, landing far down a slope, took the deep's blue while the level one kept the reef's green: a band at eye height)
			sea = w_sea_share(d, z0, L, none);
		}
		vec3 glow = vec3(0.0);
		if (sea < 1.0) glow = w_glow_from(v_sun, v_sky * w_sky_side(d), d, z0, Lg, ph) * w_silt_glow(Lg);
		if (sea > 0.0) glow = mix(glow, w_deep_from(eye, d, Ls, ph) * w_silt_glow(Ls), sea);
		vec3 shade = vec3(1.0);
		if (depth > 1e-7 && dot(abs(water_shade_tint - vec3(1.0)), vec3(1.0)) > 1e-4) {
			// v8 lever (brief: "coloured blue-violet shadows, sand lilac in shade"): what the eye sees in shade, darker than the lit sand
			// at the floor, takes the shade tint before the water path is laid over it (r1 tinted the water's fill: under the water
			// path and the grade it did not move the shade's hue, a* -17.7 -> -17.6 at 3x)
			float ls = dot(scene, vec3(0.2126, 0.7152, 0.0722)) / max(dot(w_floor_nits() * water_exposure, vec3(0.2126, 0.7152, 0.0722)), 1e-6);
			shade = mix(vec3(1.0), water_shade_tint, 1.0 - smoothstep(0.25, 0.75, ls)); scene *= shade;
		}
		vec3 here = place_glow(cam, d, depth <= 1e-7 ? 80.0 : L, dot(w_c_obj(), vec3(0.2126, 0.7152, 0.0722)), fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588 * god_frame, vec2(0.06711056, 0.00583715)))));   // (1 where the level has no light of its own)
		glow *= here;
		vec3 crossed = scene * exp(-c * Lt);      // what is left of the scene's light at the eye
		if (water_red_to > 0.0) crossed.r *= exp(-0.5 * water_view_red * max(water_a.r - water_a.g, 0.0) * max(Lt - water_red_to, 0.0));   // the red given back to things (w_c_eye) only so far: past it half of it goes again, a step of blue haze behind the near reef
		vec3 god = god_k > 0.5 ? god_light_from(v_god, ph, z0, d, L, god_sum_view(cam, d, L, FRAGCOORD.xy, VIEWPORT_SIZE.y), here) : vec3(0.0);   // half size when GodRaysEffect runs
		god = max(god, -GOD_GAP_GLOW * glow);   // god_rays 0.4.0: a gap only dims the water's own light that is there
#ifndef HAZE_BELOW
		if (god_k > 1.5) { vec3 gs = god_sum_view(cam, d, L, FRAGCOORD.xy, VIEWPORT_SIZE.y); ALBEDO = vec3(0.5 + 0.25 * (gs.x + gs.y - gs.z)); }
		else
#endif
		ALBEDO = max(crossed * w_silt_gain(Lt) + w_side_gold(glow + god, d) * water_exposure, vec3(0.0));
#ifdef HAZE_SHALLOW
		const float uw = 0.0;
#else
		float uw = v_eye.w;
		if (uw > 0.0 && god_k < 1.5) {
			// the unified water test: the scene behind (black where no geometry: the water covers it all) + one water function
			float Lu = depth <= 1e-7 ? 1e4 : L;
			vec3 su = depth <= 1e-7 ? vec3(0.0) : scene;
			vec3 gu = god_k > 0.5 ? max(god, -GOD_GAP_GLOW * w_unified_from(eye, d, Lu, ph) * here) : vec3(0.0);
			ALBEDO = mix(ALBEDO, max(su * w_unified_T(Lu) + w_side_gold(w_unified_from(eye, d, Lu, ph) * here + gu, d) * water_exposure, vec3(0.0)), uw);
		}
#endif
		if (water_fog_spectral > 0.0 && god_k < 1.5) {   // also rays past the drawn geometry (no hard line where it ends)
			// v8 lever (brief 13 Dec: "per-channel depth fog: reds gone by 8-10 m, far forms at half contrast, 3-4 readable fog layers"):
			// each channel of what the ray sees is pulled toward the far water along the path at its own rate (red 6 % left by 9 m;
			// green/blue half by 18 m, a quarter by 40 m), so distance reads as steps of colour and contrast. The far water is unchanged
			// toward the far water at the horizon for rays that look down (r2: their own endless glow, cut off at the floor, read darker
			// than the sand haze round them: a dark band along the horizon)
			vec3 dh = d.y < 0.0 ? normalize(vec3(d.x, 0.0, d.z)) : d, phh = w_lobe_at(v_lobe, dot(dh, water_sun_w));
			vec3 far_f = w_side_gold(mix(w_glow_from(v_sun, v_sky * w_sky_side(dh), dh, z0, 1e4, phh) * w_silt_glow(1e3), w_unified_from(eye, dh, 1e4, phh), uw), dh) * here * water_exposure;
			// r1 (exp 0.32/m) took the orange table's red already at 4 m and turned the near sand cyan: shaped by distance instead,
			// near forms (< 1.5 m red, < 3 m green/blue) keep their colour
			vec3 tx = vec3(1.0 - 0.94 * smoothstep(1.5, 9.0, L), vec2(1.0 - 0.5 * smoothstep(3.0, 18.0, L) - 0.25 * smoothstep(18.0, 40.0, L)));
			tx = mix(vec3(1.0), tx, clamp(water_fog_spectral, 0.0, 1.5));
			ALBEDO = max(far_f + (ALBEDO - far_f) * tx, vec3(0.0));
		}
		if (water_style > 0.5 && water_style < 1.5 && god_k < 1.5) ALBEDO = w_nemo(ALBEDO, depth <= 1e-7 ? 1e4 : L);   // style candidate nemo
		}
	}
}
