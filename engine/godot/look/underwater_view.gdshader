// Underwater view 0.5.1 (0.5.1: the sea's underside covers a ray only inside the far plane; 0.5.0, water surface thread: the waterline per pixel at the lens, Unreal M_PP_OO_Waterline; 0.4.0, look thread: the open ocean's abyss, Unreal M_OO_Abyss DEEP, where no floor lies under the ray; 0.3.0: the floor plane past the drawn floor; the glow's floor never above the ray) (engine thread): the water between the eye and every pixel, from the ported lagoon
// physics (under_model.py glow(), lagoonwater PHYS_CODE): scene x exp(-c L) + in-scattered glow, per band.
// Glow = b ( Es HG(cos) G(c - Kd dz, L) + (Ek G(c - Ku dz, L) Wk + Eu G(c + Ku dz, L) Wd) / pi ) x GlowK.
// Drawn as a full-screen quad after the opaque pass. Only when the eye is under the water (above: later step).
// 0.2.0: + the god rays (look/god_rays.gdshaderinc, lagoonwater v98's): the light net's map summed along the view
// ray, added to the haze as Unreal's look did (now = scene x T + glow + God, never under 0). god_k 0 = off.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
global uniform vec4 sea_god;   // (.., .., .., the sea is drawn 1/0) WorldRoot

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
global uniform sampler2D water_floor_height : filter_linear;   // adapters/godot/sea_floor_map.gd: alpha 0 = nothing there
global uniform vec4 water_floor_org;                           // centre x, centre z, size m, 1 = valid
#include "res://look/water_shade.gdshaderinc"
#include "res://look/god_rays.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
uniform float max_path = 400.0;
uniform float god_k = 1.0;      // Unreal GodK: 1 = the god rays, 0 = off (WorldRoot.god_rays); 2 = show the sum, 0.5 + 0.25 x metres (checks)
uniform float eye_wave = 0.0;  // the wave's height over the still level at the eye (m, WorldRoot.set_eye_wave): under or not by the wave, not the still level
uniform float god_frame = 0.0;  // the frame count mod 8 when TAA averages the jitter, else 0 (WorldRoot)

// THE FILM CAMERA'S LENS (WorldRoot.LENS_MM, 0 in play): a point at z metres is a disc |1/focus - 1/z| x opening wide, as an angle.
// 24 looks into that disc, turned from pixel to pixel; a look counts only if what it finds is itself spread that far, so a sharp thing in front
// never bleeds into the soft reef behind it, and what is in focus keeps its outline.
uniform float lens_open = 0.0;     // m, how wide the opening is
uniform float lens_focus = 0.6;    // m
float lens_z(vec2 uv, mat4 inv_p) { vec4 v = inv_p * vec4(uv * 2.0 - 1.0, max(textureLod(depth_tex, uv, 0.0).r, 1e-7), 1.0); return -v.z / v.w; }
float lens_r(float z, float p11, float high) { return 0.25 * lens_open * abs(1.0 / lens_focus - 1.0 / z) * p11 * high; }   // pixels, half the disc
// Every look carries the light that has crossed its own stretch of water (T = exp(-c x its way)), so an outline against far water holds no
// bright rim: rgb of what comes back = that light, gone = the mean T, which says how much of the water's own glow the disc looks through.
vec3 lens_light(vec2 uv, vec2 px, mat4 inv_p, float p11, float high, float turn, vec3 c, float longest, out vec3 gone) {
	vec3 sum = vec3(0.0); gone = vec3(0.0); float n = 0.0; float z = lens_z(uv, inv_p); float r = lens_r(z, p11, high);
	for (int i = 0; i < 25; i++) {
		float d = i == 0 ? 0.0 : sqrt((float(i) - 0.5) / 24.0) * r; if (i > 0 && r < 0.4) break;
		float a = turn + float(i) * 2.39996; vec2 at = uv + vec2(cos(a), sin(a)) * d * px;
		if (at != clamp(at, vec2(0.0), vec2(1.0))) continue;   // past the picture's edge there is nothing to look at (23 Dec: it came round from the other side, a strip of her orange suit down the left edge)
		float raw = textureLod(depth_tex, at, 0.0).r; float zt = lens_z(at, inv_p); float rt = lens_r(zt, p11, high);
		float w = i == 0 ? 1.0 : smoothstep(d - 1.0, d, zt > z ? min(rt, r) : rt);
		vec4 v = inv_p * vec4(at * 2.0 - 1.0, max(raw, 1e-7), 1.0); vec3 T = raw <= 1e-7 ? vec3(0.0) : exp(-c * min(length(v.xyz / v.w), longest));
		sum += textureLod(screen_tex, at, 0.0).rgb * T * w; gone += T * w; n += w;
	}
	gone /= n; return sum / n;
}

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

void fragment() {
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - vec3(0.0, eye_wave, 0.0);   // the eye's height over the wave above or below it, as if the sea were still there
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	// 0.5.0 (water surface thread; Gary 28 Nov: "under water to over water transitions ... not great/responsive", "cant
	// you check ue5 open water code?"): the waterline at the lens, per pixel, ported from the Unreal tank's M_PP_OO_Waterline
	// (WATERLINE_HLSL). Each pixel's own point on the near plane is under or over the wave there (the FFT sea's height with
	// its sideways push undone, three fixed-point steps), so when the lens is half in a wave the picture splits along the
	// real wave line instead of the whole screen flipping at once (the film along the line: look/waterline_post.glsl, after
	// the sea is drawn). Away from the surface (more than 2 Hs + 1 m
	// from the still level) every pixel is the eye's side, as before.
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	vec4 nv = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);     // reversed z: 1 = the near plane
	vec3 pn = (INV_VIEW_MATRIX * vec4(nv.xyz / nv.w, 1.0)).xyz;   // this pixel's point on the lens (Godot)
	vec3 cam0 = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	bool near_line = sea_on > 0.5 && abs(cam0.y - water_y) < 2.0 * sea_mom_r.w + 1.0;
	float dl = cam.y - water_y;                                  // m above the water at the lens (far from it: the eye's)
	if (near_line) {
		dl = sea_lens_over(sea_isl(pn), water_y) - SEA_LENS_HAIR;
	}
	bool under_px = near_line ? dl < 0.0 : cam.y < water_y;
	if (!under_px) { ALBEDO = scene; }
	else {
		bool eye_in = cam.y < water_y;                          // the eye itself under the wave (not only this pixel's lens)
		if (cam.y >= water_y) cam.y = water_y - 0.01;          // the lens is under here though the eye is over the wave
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
		bool covered = sea_god.w > 0.5 && eye_in && d.y > 0.02 && t_surf < 0.97 * far_d && (depth <= 1e-7 || cam0.y + d.y * L > water_y + 2.0 * sea_mom_r.w + 0.2);
		if (covered) { ALBEDO = scene; } else {
		vec3 c = w_c_eye();
		float z0 = water_y - cam.y;
		float ocean = sea_bathy_ss(20.0, 120.0, sea_bathy_depth(cam.xz));   // past the reef: the open ocean's water (as sea_top)
		// (water thread, 5 Dec, the reef Wall shots: looking down the wall from its crest the deep read near black) the water a ray
		// looks into is the water where it goes, not only where the eye is: from the crest out over the drop-off it is the ocean's
		// (look thread 12 Dec, coherence 'two waters': probed at the ray's end, min(L, 300 m), a level ray out through the reef pass
		// took the ocean's water while the sand beside it fogged with the lagoon's: a bright band, hard-edged. The water that lights a
		// ray is the water its glow forms in, within w_glow_reach of the eye, as the floor probe below)
		ocean = max(ocean, sea_bathy_ss(20.0, 120.0, sea_bathy_depth(cam.xz + d.xz * min(L, w_glow_reach()))));
		vec3 glow;
		// Is there a floor under this ray? Not when the eye is below the lagoon floor (down a reef wall), nor where the floor map
		// round the eye holds nothing (open water past the drawn floor); outside the map the lagoon's floor plane is assumed, as
		// the surface's mirror does (sea_under floor_top). Asked for every ray, so a level or upward ray over open water (one that
		// ends on the surface's underside) lights its water as the abyss beside it does: the horizon seam (Gary 28 Nov 13:56).
		float fd = w_floor_dist(d, z0);
		// probed where the ray lands, or for a level or upward ray far off along it; past the map's edge the edge goes on, so
		// a ray just under the horizon and one just over it read the same water (the old 20 m probe drew a pale strip there)
		// (look thread, Gary 6 Dec: the line at the horizon) a level or upward ray: probed within the reach its glow forms over (w_glow_reach), as sea_under
		vec2 probe = cam.xz + d.xz * min(fd > 0.0 ? fd : (d.y > 0.0 ? t_surf : 1e5), w_glow_reach());   // a ray that lands near: where it lands
		bool has_floor = z0 < water_y - water_floor_y - 0.05;
		vec2 fuv = clamp((probe - water_floor_org.xy) / water_floor_org.z + 0.5, vec2(0.002), vec2(0.998));
		if (has_floor && water_floor_org.w > 0.5)
			has_floor = textureLod(water_floor_height, fuv, 0.0).a > 0.5;
		// (look thread, Mac bench 5 Dec: open ocean at 1.5 m read a flat pale field past a curved edge, the girl unfogged white): past
		// the floor map the lagoon's floor plane was assumed under every ray, also out over the open ocean, so rays met stand-in sand a
		// metre down. The world's own depth (sea_bathy, as sea_top) says where the floor really is: deeper than the lagoon's = no floor.
		if (has_floor && sea_bathy_depth(probe) > water_y - water_floor_y + 1.0) has_floor = false;
		if (depth <= 1e-7) {
			// no geometry on this ray (depth at the far plane: reversed z 0)
			if (has_floor && fd > 0.0) {
				// the lagoon floor goes on past the drawn floor: the ray ends on sand lit as the drawn sand is (the white void fix)
				L = min(fd, L); scene = w_floor_nits() * water_exposure; glow = w_glow(d, z0, L) * w_silt_glow(L);
			} else if (!has_floor) {
				// the abyss: endless water, its own light field (Unreal M_OO_Abyss DEEP), nothing behind it
				scene = vec3(0.0); glow = w_deep_o(d, z0, 1e4, ocean) * w_silt_glow(1e3);
			} else glow = w_glow(d, z0, L) * w_silt_glow(L);
		} else {
			// a ray that ends below the lagoon floor (down a reef wall, a fore-reef slope 50-150 m down) sees mostly water column, not
			// the lagoon's sand bounce: blend to the deep light field over the first 10 m past the floor, so it matches the open-water
			// ray beside it (water surface thread's drop-off views, 28 Nov: these read near black on w_glow alone)
			float zend = z0 + max(-d.y, 0.0) * L;
			float kd = has_floor ? clamp((zend - (water_y - water_floor_y)) / 10.0, 0.0, 1.0) : 1.0;
			glow = w_glow(d, z0, L);
			if (kd > 0.0) glow = mix(glow, w_deep_o(d, z0, L, ocean), kd);
			glow *= w_silt_glow(L);
		}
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
		vec3 crossed = scene * exp(-c * L);      // what is left of the scene's light at the eye
		if (lens_open > 0.0 && (depth > 1e-7 || !(has_floor && fd > 0.0))) {   // (a ray that ends on the assumed sand past the drawn floor stays as it is)
			vec3 own = depth > 1e-7 ? exp(-c * L) : vec3(0.0); vec3 gone;
			vec3 seen = lens_light(SCREEN_UV, 1.0 / VIEWPORT_SIZE, INV_PROJECTION_MATRIX, abs(PROJECTION_MATRIX[1][1]), VIEWPORT_SIZE.y,
					6.2832 * fract(52.9829 * fract(dot(FRAGCOORD.xy + 5.588 * god_frame, vec2(0.06711, 0.00584)))), c, max_path, gone);
			glow *= (1.0 - gone) / max(1.0 - own, vec3(1e-3));       // the water's own light grows as 1 - T along a way
			crossed = seen * shade;
		}
		vec3 god = god_k > 0.5 ? god_rays_auto(cam, d, L, FRAGCOORD.xy, god_frame) : vec3(0.0);   // half size when GodRaysEffect runs
		god = max(god, -GOD_GAP_GLOW * glow);   // god_rays 0.4.0: a gap only dims the water's own light that is there
		if (god_k > 1.5) ALBEDO = vec3(0.5 + 0.25 * (god_half > 0.5 ? god_acc_half(FRAGCOORD.xy, L) : god_acc(cam, d, L, god_jitter(FRAGCOORD.xy, god_frame))));
		else ALBEDO = max(crossed * w_silt_gain(L) + (glow + god) * water_exposure, vec3(0.0));
		float uw = w_unified_w(z0);
		if (uw > 0.0 && god_k < 1.5) {
			// the unified water test: the scene behind (black where no geometry: the water covers it all) + one water function
			float oce = sea_bathy_ss(20.0, 120.0, max(sea_bathy_depth(cam.xz), z0));
			float Lu = depth <= 1e-7 ? 1e4 : L;
			vec3 su = depth <= 1e-7 ? vec3(0.0) : scene;
			vec3 gu = god_k > 0.5 ? max(god, -GOD_GAP_GLOW * w_unified(d, z0, Lu, oce) * here) : vec3(0.0);
			ALBEDO = mix(ALBEDO, max(su * w_unified_T(Lu) + (w_unified(d, z0, Lu, oce) * here + gu) * water_exposure, vec3(0.0)), uw);
		}
		if (water_fog_spectral > 0.0 && god_k < 1.5) {   // also rays past the drawn geometry (no hard line where it ends)
			// v8 lever (brief 13 Dec: "per-channel depth fog: reds gone by 8-10 m, far forms at half contrast, 3-4 readable fog layers"):
			// each channel of what the ray sees is pulled toward the far water along the path at its own rate (red 6 % left by 9 m;
			// green/blue half by 18 m, a quarter by 40 m), so distance reads as steps of colour and contrast. The far water is unchanged
			float oce_f = sea_bathy_ss(20.0, 120.0, max(sea_bathy_depth(cam.xz), z0));
			// toward the far water at the horizon for rays that look down (r2: their own endless glow, cut off at the floor, read darker
			// than the sand haze round them: a dark band along the horizon)
			vec3 dh = d.y < 0.0 ? normalize(vec3(d.x, 0.0, d.z)) : d;
			vec3 far_f = mix(w_glow(dh, z0, 1e4) * w_silt_glow(1e3), w_unified(dh, z0, 1e4, oce_f), uw) * here * water_exposure;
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
