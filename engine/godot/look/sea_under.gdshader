// Sea seen from below 0.4.2 (0.4.2: the mirror over open water sees the open water's light; water surface thread; 0.2.0 engine thread's stand-in): the ported lagoon underside,
// lagoonwater v98 WINDOW_HLSL with its saved settings (UnderPhys 1, SunPhys 1, SkyFree 1, Fringe 0, SunTrue 0,
// Mirror 1, FloorNet 8 = the net as its mean in the mirror), on the FFT sea (look/sea_waves.gdshaderinc).
//  Snell's window: the share of the pixel's wave facets inside the critical angle (their slope spread + the pixel),
//    Fresnel through their mean, the sky along the refracted ray x n^2 (radiance entering the water).
//  The sun through the facets: its disc in water widened by the facets' spread (energy kept).
//  Outside the window (total internal reflection) the mirror: the water's own glow along the reflected ray + the
//    floor where that ray lands (lit by sun and sky through the water, then the path back): ported PHYS_CODE / v67.
// Opaque (cull_front: the mesh's back faces are what the eye sees from below), so look/underwater_view.gdshader adds
// the eye's own water path to the surface as to everything else. Values in nits x exposure.
// The mirror's floor comes from adapters/godot/sea_floor_map.gd (colour and top height under the eye, from above).
// 0.3.1 (27 Nov, storm stress test): past the critical angle the refracted ray is held at the grazing ray instead of
// snapping to straight up (v98 did the same snap; on calm water it never showed, on storm waves it drew hard blobs).
// 0.4.0 (28 Nov, Gary's playtest 3: "from underwater, body turns invisible when breached"): the underside drew only the
// sky in Snell's window, so whatever stood above the water (her body breaching, a post, a rock) vanished behind it.
// It now reads the scene behind it: inside the window the refracted ray meets what stands above the water there
// (bent, x n^2 like the sky, its sun hidden behind it); outside the window (the mirror) such a thing shows faintly
// (sea_under_ghost, an art lever: 0 = physical, the mirror only). Reading the screen puts the underside in the
// transparent pass after the underwater view's quad, so it adds the eye's own water path itself (as the quad does
// for a ray that ends on geometry; keep the two in step) and writes depth for what draws after it.
shader_type spatial;
// SEA_FROM (24 Dec, 60 fps thread): where the mirror's picture comes from. 1 = the mirror camera's, 2 = the floor map alone, 3 = neither (a storm), not defined = whichever is there. The game keeps
// one program for each (SeaSurface.under_program): what is never needed together is not carried together, and the one that swims along is a quarter lighter
render_mode unshaded, cull_front, world_vertex_coords, fog_disabled, shadows_disabled, depth_draw_always;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/shader_numbers_under.gdshaderinc"   // its own settings, which change with the hour and the mood
#include "res://look/caustics.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
#ifdef WHITE_HOLE
#include "res://look/white_water.gdshaderinc"
#ifdef WHITE_VEIL
global uniform float sea_crest_glow;
#endif
#endif
#include "res://look/still_lens.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
global uniform vec3 water_sun_air;      // toward the key body in air (Godot y-up)
global uniform float water_sun_lux;     // its beam, lux on a surface facing it
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKES)
global uniform float water_sky_nits;   // (near foam asks how closed the sky is)
#endif
#include "res://look/sea_foam_shade.gdshaderinc"   // the whitecaps' look (after the lines above: it uses them)
#ifdef SEA_TOUCH
#include "res://look/sea_touch_white.gdshaderinc"
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKE)
#define WAKE_HERE
#endif
#endif
#if defined(WAKE_HERE) || defined(SEA_BOIL)
#include "res://look/boil_foam.gdshaderinc"
#endif
#include "res://look/sea_march.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform float sea_eye_wave;      // the wave over the still level at the eye (WorldRoot.set_eye_wave; underwater_view's eye_wave)
global uniform vec4 sea_god;            // god rays on (1/0), frame mod 8, frames averaged 1/0 (WorldRoot, as underwater_view's god_k / god_frame)
uniform float sea_under_ghost = 0.0;    // art lever: what stands above the water shows this much through the mirror (0 = physical, the default)
uniform float max_path = 400.0;
uniform float nq = 32.0;                // quads per ring (the mesh's)
uniform float fine3 = 1.0;              // v89: the finest cascade, underside only
uniform float sun_size = 1.0;           // x the real sun's disc (0.533 deg)
uniform float mirror_k = 1.0;
#include "res://look/sea_floor_map.gdshaderinc"
#include "res://look/god_rays.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
// the planar mirror (adapters/godot/sea_mirror.gd, lever AO_MIRROR_PLANAR): radiance and water path seen from the eye mirrored in the level
global uniform sampler2D water_mirror_tex : filter_linear;
global uniform sampler2D water_mirror_soft : filter_linear_mipmap;  // its blurred copies (look/sea_mirror_mip.glsl), the first half its size: rgb = the light, a = how much of the texel saw anything
global uniform sampler2D water_mirror_way : filter_linear_mipmap;   // the water path of its blurred copies: r = the code weighed by g, how much was seen; b = the code weighed by a, the light itself
#include "res://look/shader_numbers.gdshaderinc"
global uniform vec3 water_mirror_eye;
global uniform mat4 water_mirror_vp;
// How much of the waves' slope the underside keeps (water and light thread, 22 Dec): x far off, near, and the window edge's softening.
// Style A flattened a too busy sea here (0.35 / 0.45 / 1); 1 / 1 / 0 = the waves as they are, for a sea calm by its own spectrum
global uniform float water_under_near;
global uniform float water_under_edge;
// 1 = a mirrored ray turned up by a steep facet folds back down (it meets the surface again), and the waves too small for the pixel tilt the
// mean ray by their own slope; 0 = held just under level, as before: such facets read the far horizon and drew dark streaks
// The ceiling (22 Dec; two blind critics: "fine combed stripes near the horizon that will flicker: fewer, longer waves that calm with distance").
// calm: the shortest reach of water read grows by this many m per m of distance past 5 m, so far water keeps only its long waves (what is left out goes to
// the facets' spread); facets 1: the mirror is what ALL the facets of the pixel send, as real water: each tilt of their spread along the view
// mirrors its own piece of floor and water (steep ones near sand, flat ones far blue), weighed by how much of it the eye sees. Read at the mean
// facet alone, one stripe was sand and the next deep blue. 0 / 0 = as before
global uniform float water_under_net;      // the light net in the mirrored sand (AO_UNDER_NET): 1 = as strong as on the sand itself, 0 = its mean
global uniform float water_mirror_k;    // the contrast of the reef's image in the surface (AO_MIRROR_K): 1 = its true light; under 1 it is laid over the open mirror and never goes darker than the water
float mirror_way(float q) { return -8.0 * log(max((q - 0.1) / 0.9, 1e-3)); }   // m of water, from the picture's code (look/sea_mirror_post.glsl)
vec2 mirror_uv(vec3 g) { vec4 c = water_mirror_vp * vec4(g, 1.0); vec2 n = c.xy / max(c.w, 1e-5); return vec2(n.x * 0.5 + 0.5, 0.5 - n.y * 0.5); }
#include "res://look/hot_probe.gdshaderinc"
#include "res://look/rain_sea.gdshaderinc"
varying vec2 still;
varying vec3 wi;                        // island world point
// what hangs on the eye alone, not worked out in each pixel (as look/underwater_view; the split: look/water_physics WEye)
varying flat vec4 v_eye;                // x: the eye's depth, z: its share of the open ocean's water, w: of the unified water
varying flat vec3 v_sun;
varying flat vec3 v_sky;
varying flat vec3 v_lobe;
varying flat vec3 v_deep;
varying flat vec3 v_deep_u;
varying flat vec3 v_god;
varying flat vec3 v_sun0;               // the same just under the surface: the light a mirrored ray goes through
varying flat vec3 v_sky0;

void vertex() {
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec2 lp = vec2(VERTEX.x, -VERTEX.z);
	vec2 st;
#ifdef WHITE_VEIL
	vec3 lie; if (sea_unseen(lp, cam, water_y, nq, VIEW_MATRIX, PROJECTION_MATRIX, lie)) { wi = lie; st = lie.xy; } else
#endif
	wi = sea_vertex_world(lp, cam, water_y, nq, st);
	still = st;
	VERTEX = sea_gdt(wi);
	NORMAL = vec3(0.0, 1.0, 0.0);
	POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
#ifdef WHITE_VEIL
	if (CAMERA_POSITION_WORLD.y - sea_eye_wave - water_y > 0.5) POSITION = vec4(0.0, 0.0, -2.0, 1.0);      // (an eye over the water sees the sea's underside nowhere but in the last few folds of its sheet, as grey slits in the foam: there the sheet's next layer shows instead)
#endif
	vec3 eye = CAMERA_POSITION_WORLD - vec3(0.0, sea_eye_wave, 0.0); float bath = sea_bathy_depth(eye.xz);
	v_eye = vec4(water_y - eye.y, 0.0, sea_bathy_ss(20.0, 120.0, bath), 0.0); v_eye.w = w_unified_w(v_eye.x);
	WEye e = w_eye(v_eye.x, v_eye.z, sea_bathy_ss(20.0, 120.0, max(bath, v_eye.x)));
	v_sun = e.sun; v_sky = e.sky; v_lobe = e.lobe; v_deep = e.deep; v_deep_u = e.deep_u; v_god = god_sun(v_eye.x);
	v_sun0 = w_eye_sun(0.0); v_sky0 = w_eye_sky(0.0);
}

vec3 glow0(vec3 esun, vec3 esky, vec3 d, float L) { return w_glow_from(esun, esky * w_sky_side(d), d, 0.0, L, w_lobe_at(vec3(water_glow_de > 0.5 ? DE_G : W_G), dot(d, water_sun_w))); }      // w_glow from the surface down

global uniform vec4 water_glint0;        // x, z, radius m: where the surface has firm glints ("glints", adapters/godot/sun_map.gd); radius 0 = none named
global uniform vec4 water_glint1;
const float DISC_OVER = 3.0;
vec3 w_window_top(vec3 c, float over) {      // light seen through the surface, in nits, no brighter on the picture than "top" x over (0 = as it falls)
	if (water_window_top <= 0.0) return c;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)) * water_exposure, 1e-9), top = water_window_top * over; return c * top * (1.0 - exp(-l / top)) / l;
}
float glint_near(vec2 p, vec4 g) { return g.z > 0.0 ? 1.0 - smoothstep(0.4, 1.0, length(p - g.xy) / g.z) : 0.0; }

void fragment() {
	if (ship_lens.w > 0.0) { vec3 ship_ = sea_gdt(wi) - ship_lens.xyz; if (dot(ship_, ship_) < ship_lens.w * ship_lens.w * 0.985) discard; }      // in the ship's glass ball is air, when she lies half out of the sea too (Gary, 2 Jan 2027: the water ran through the cabin)
#if defined(WHITE_HOLE) && (!defined(WHITE_VEIL) || defined(WHITE_EVENTS))      // (a storm holds no recorded events; asked for all twelve at every pixel, for nothing)
	if (CAMERA_POSITION_WORLD.y - sea_eye_wave > water_y && ww_taken(still)) discard;      // seen from the air, a recorded event stands here (through the hole one looked at this side from behind: a black slit). TODO: the event seen from below
#endif
	if ((sea_prof & 1) != 0) { ALBEDO = vec3(0.02, 0.08, 0.12) * water_exposure; } else {   // profiling: flat (the whole shading below is the else branch)
	// 0.4.0: the eye's own water path to here (underwater_view's ray-on-geometry branch, which this pixel draws over)
	// (24 Dec: worked out first, while the pixel holds nothing else: what is left of the surface's light at the eye, way_t, and what the water adds, way_l)
	vec3 way_t = vec3(1.0), way_l = vec3(0.0); float L = 0.0;
	vec3 eye = CAMERA_POSITION_WORLD - vec3(0.0, sea_eye_wave, 0.0);
	if (eye.y < water_y) {
		vec3 pw = sea_gdt(wi);
		L = min(length(pw - CAMERA_POSITION_WORLD), max_path);
		vec3 d = normalize(pw - CAMERA_POSITION_WORLD);
		float z0 = v_eye.x;
		WEye e; e.z0 = z0; e.sun = v_sun; e.sky = v_sky; e.lobe = v_lobe; e.deep_u = v_deep_u * w_sky_side(d);
		vec3 ph = w_lobe_at(v_lobe, dot(d, water_sun_w));
		// (water thread, 5 Dec, the reef Wall shots: looking down the wall from its crest the deep read near black) the water a ray
		// looks into is the water where it goes, not only where the eye is: from the crest out over the drop-off it is the ocean's
		// (look thread 12 Dec, coherence 'two waters': probed at the ray's end, min(L, 300 m), a level ray out through the reef pass
		// took the ocean's water while the sand beside it fogged with the lagoon's: a bright band, hard-edged. The water that lights a
		// ray is the water its glow forms in, within w_glow_reach of the eye, as the floor probe below)
		float reach = min(L, w_glow_reach()), there = sea_bathy_depth(eye.xz + d.xz * reach);      // the sea floor under the water that lights this ray
		float ocean = max(v_eye.z, sea_bathy_ss(20.0, 120.0, there));
		e.deep = (ocean > v_eye.z ? w_eye_deep(z0, ocean) : v_deep) * w_sky_side(d);
		// (look thread, Gary 6 Dec: a faint bright line at the keyframe's horizon) which water lights a level or upward ray is the
		// water its glow forms in: nearly all of it within w_glow_reach of the eye. The probe went to the ray's far end (1e5 m),
		// out past the reef, so the underside's farthest strip took the open ocean's brighter blue while the water just under
		// the horizon took the lagoon's. Same rule in look/underwater_view, so the two sides of the horizon agree everywhere.
		// (24 Dec: a ray to the surface ends there and on no floor, so this is the very spot asked above, and asked once)
		// (look thread, Mac bench 5 Dec: open ocean at 1.5 m read a flat pale field past a curved edge, the girl unfogged white): past
		// the floor map the lagoon's floor plane was assumed under every ray, also out over the open ocean, so rays met stand-in sand a
		// metre down. The world's own depth (sea_bathy, as sea_top) says where the floor really is: deeper than the lagoon's = no floor.
		float none = w_no_floor(z0, there);      // a share, so no hard edge (as look/underwater_view)
		float zend = z0 + max(-d.y, 0.0) * reach;   // how deep the water lies that lights this ray (24 Dec: it asked how deep the ray ENDS, so a ray just under eye level, landing far down a slope, took the deep's blue while the level one kept the reef's green: a band at eye height)
		float kd = mix(clamp((zend - (water_y - water_floor_y)) / 10.0, 0.0, 1.0), 1.0, none);
		kd = max(kd, w_open(d) * min(L / w_glow_reach(), 1.0));      // the ground this way has fallen away (as look/underwater_view)
		vec3 glow = w_glow_from(v_sun, v_sky * w_sky_side(d), d, z0, L, ph);
		if (kd > 0.0) glow = mix(glow, w_deep_from(e, d, L, ph), kd);
		vec3 here = place_glow(eye, d, L, dot(w_c_obj(), vec3(0.2126, 0.7152, 0.0722)), fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588 * sea_god.y, vec2(0.06711056, 0.00583715)))));   // (1 where the level has no light of its own)
		glow *= w_silt_glow(L) * here;   // the silt is the lagoon's: far from it its share is 0
		vec3 god = sea_god.x > 0.5 && (sea_prof & 2048) == 0 ? god_light_from(v_god, ph, z0, d, L, god_sum_view(eye, d, L, FRAGCOORD.xy, VIEWPORT_SIZE.y), here) : vec3(0.0);   // from the half size picture, as the water beside it. Profiling 2048: no shafts, 16384: summed here, per pixel
		god = max(god, -GOD_GAP_GLOW * glow);   // god_rays 0.4.0: a gap only dims the water's own light that is there
		// (look thread, Gary 5 Dec "the hard halo when looking up at 250 m"): the window's sharp image (the sun, the window's rim)
		// is the unscattered share of the light; through tens of metres of water many small forward scatterings smear it into
		// the glow round the sun (w_glow / w_deep_o carry that lobe), so the sharp image fades out over a 25-80 m path
		// instead of showing as hard rings. The lagoon's paths (under 30 m) are unchanged.
		float sharp = 1.0 - smoothstep(25.0, 80.0, L);
		float uw = v_eye.w;
		way_t = exp(-w_c_obj() * L) * w_silt_gain(L) * sharp; way_l = (glow + god) * water_exposure;
#ifndef HAZE_SHALLOW      // (a program of its own for an eye over the deep: SeaSurface.under_program, HazeProgram)
		if (uw > 0.0) {
			vec3 wu = w_unified_from(e, d, L, ph) * here;
			vec3 gu = max(god, -GOD_GAP_GLOW * wu);
			way_t = mix(way_t, w_unified_T(L) * sharp, uw); way_l = mix(way_l, (wu + gu) * water_exposure, uw);
		}
#endif
	}
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec3 sj0, sj1; vec2 sjl;
	vec3 S = sea_slope_j(wi.xy, still, wi, cam, fine3, max(max(water_under_lp, water_under_long), water_under_calm * max(length(wi - cam) - 5.0, 0.0)), sj0, sj1, sjl);   // + cascades 0-1's squeeze for the foam (sea speed thread)
#ifdef SEA_TOUCH
	float tfp = length(wi - cam) * 0.0012 / sqrt(clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0)); vec4 tal = touch_all(touch_xy(wi.xy, still), tfp); S.xy += tal.yz;
#ifdef WAKE_HERE
	S.xy += wake_slope(still, tfp);
#endif
      // what breaks the surface leaves: dents, rings, wakes
#endif
	if (rain_k.x > 0.0) { vec3 rn_ = rain_rings(still, length(wi - cam) * 0.0016 / clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0)); S.xy += 0.55 * rn_.xy * rain_roof(vec3(wi.x, water_y, -wi.y)); S.z += rn_.z * 0.5 + 0.0035 * rain_k.x * min(1.0, 12.0 * dot(rn_.xy, rn_.xy)); }      // rain seen from below: the same rings (look/rain_sea.gdshaderinc)
	vec3 I = normalize(wi - cam);                          // eye -> surface, upward (island)
	if (water_style > 0.5 && water_style < 1.5) S.xy *= mix(1.0, water_under_far, smoothstep(12.0, 50.0, length(wi - cam) * 1.4 / max(wi.z - cam.z, 1.4)));   // style A: far ripples calm (no pixel-size detail at grazing)
	vec3 Ls = sea_isl(normalize(water_sun_air));
	vec3 Nm = normalize(vec3(S.x, S.y, -1.0));            // the mean wave normal, down at the diver
	float cim = clamp(dot(I, -Nm), 0.0, 1.0);
	float fm = fwidth(1.0 - 1.7689 * (1.0 - cim * cim)) + 1e-5;
	vec3 acc = vec3(0.0);
	// v24: the sun's size in water
	float cz_s = max(Ls.z, 0.05);
	float sz_s = sqrt(clamp(1.0 - cz_s * cz_s, 0.0, 1.0)) / 1.33;
	float Rw_s = 0.0046514 * sun_size * 1.33 * sqrt(clamp(1.0 - sz_s * sz_s, 0.0, 1.0)) / cz_s;
	// v71: one evaluation at the mean normal for the facets (0.496 a^2 of slope spread per axis); m = distance to the
	// critical angle (m > 0 inside the window)
	float lenN = sqrt(S.x * S.x + S.y * S.y + 1.0);
	float m0 = 1.0 - 1.7689 * (1.0 - cim * cim);
	vec2 gm = 3.5378 * cim * (-I.xy - cim * S.xy / lenN) / lenN;
	float sg = sqrt(0.496 * max(S.z, 0.0) * dot(gm, gm) + 0.0833 * fm * fm) + 1e-6;
	if (water_style > 0.5 && water_style < 1.5) sg = sg * (1.0 + 1.5 * water_under_edge) + 0.02 * water_under_edge;   // style A: a soft Snell's window edge, no hard bright blobs at its rim
	float cov = 1.0 / (1.0 + exp(-clamp(1.702 * m0 / sg, -30.0, 30.0)));
	float mp = clamp(0.5 * (m0 + sqrt(m0 * m0 + 0.6366 * sg * sg)) / max(cov, 1e-4), 0.0, 1.0);
	float cie = sqrt(clamp(1.0 - (1.0 - mp) / 1.7689, 0.0, 1.0));
	float ctp = sqrt(mp);
	float rs = (1.33 * cie - ctp) / (1.33 * cie + ctp + 1e-6);
	float rp = (1.33 * ctp - cie) / (1.33 * ctp + cie + 1e-6);
	float tr = clamp(1.0 - 0.5 * (rs * rs + rp * rp), 0.0, 1.0) * cov;
	// the refracted ray; past the critical angle at the mean normal it stays at the grazing ray (refract with k held at
	// 0) instead of jumping to straight up: on storm waves the jump drew hard posterised blobs at the window's edge
	// (critique 27 Nov). Inside the window this is refract() exactly; the window's own edge is still cov's.
	float cni = dot(Nm, I);
	vec3 Tn = normalize(1.33 * I - (1.33 * cni + sqrt(max(1.0 - 1.7689 * (1.0 - cni * cni), 0.0))) * Nm);
	float tok = 1.0;
	// 0.4.0: what stands above the water along the refracted ray: the ray marched up out of the water through the screen's
	// depth (look/sea_march.gdshaderinc, the same march the top side uses), inside Snell's window only (outside it Tn is
	// the held grazing ray). A miss is the sky, which is right there: an occluded miss too (what hides the ray is under the
	// water, the wrong medium). The screen copy predates the underwater view, so what it shows is unfogged; the eye's path
	// is added once, below
	float obj = 0.0;
	vec3 obj_c = vec3(0.0);
	if (cov > 0.02 && (sea_prof & 8) == 0) {
		vec2 ou; vec3 oocc;
		// 0.5.0: deterministic steps; hits only on what stands above the water (sea_march 0.3.0)
		float to = sea_march(wi, Tn, min(4.0 / max(Tn.z, 0.1), 30.0), 8, 0.5, PROJECTION_MATRIX * VIEW_MATRIX, INV_PROJECTION_MATRIX, depth_tex, cam, -1.0, 0.05, ou, oocc);
		if (to > 0.0) { obj = 1.0; obj_c = textureLod(screen_tex, ou, 0.0).rgb / max(water_exposure, 1e-6); }
	}
	// art lever (sea_under_ghost, 0 = physical): outside the window what stands just above the water shows faintly
	float ghost = 0.0;
	vec3 ghost_c = vec3(0.0);
	if (sea_under_ghost > 0.0) {
		float d0 = textureLod(depth_tex, SCREEN_UV, 0.0).r;
		if (d0 > 1e-7) {
			vec4 v0 = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d0, 1.0);
			float h0 = sea_isl((INV_VIEW_MATRIX * vec4(v0.xyz / v0.w, 1.0)).xyz).z - wi.z;
			ghost = sea_under_ghost * smoothstep(0.0, 0.08, h0) * (1.0 - smoothstep(2.0, 4.0, h0));
			ghost_c = textureLod(screen_tex, clamp(SCREEN_UV + S.xy * 0.03, vec2(0.0), vec2(1.0)), 0.0).rgb / max(water_exposure, 1e-6);
		}
	}
	tok = 1.0 - obj;
	// the sky along the refracted ray, x n^2 (v92 SkyFree 1: the sky's own brightness); 0.4.0: or what stands there
	// (with "under_pale" the sky in the window is one sky, as pale as it is low over the sea away from the sun: the bright horizon squeezed into the window's rim drew a thin light outline round each patch, like a hole; 2.2 times as bright, as that rim was: the glints live by it)
	vec3 Ts = water_under_pale > 0.0 ? normalize(mix(Tn, normalize(vec3(-Ls.xy, 0.25)), clamp(water_under_pale, 0.0, 1.0)) + vec3(0.0, 0.0, 1e-4)) : Tn;
	acc += tr * mix(sky_dome_nits(sea_gdt(Ts)) * (1.0 + 1.2 * clamp(water_under_pale, 0.0, 1.0)) * water_snell.x, obj_c, obj) * 1.776889;   // v8 lever: the window's sky x water_snell.x
	// The eye set for the dark sand below cannot take in the bright low sky as well: the horizon squeezed into the window's rim burnt to a thin line round every patch, and the middle to one white
	// sheet (28 Dec: golden hour, storm, moonlit night). It runs softly toward one top and keeps its own colour, so a gold sky stays gold; the sun or moon toward a top DISC_OVER times as high.
	acc = w_window_top(acc, 1.0);
	{   // v24: the sun through the facets, its disc widened by the facets' spread
		float ang_i = sqrt(max(2.0 * (1.0 - dot(Tn, Ls)), 0.0));
		float bl_i = max(max(sqrt(0.014 * max(S.z, 0.004)), 1.5 * fwidth(ang_i)), 2e-3);
		float sp_i = 0.33 / max(Tn.z, 0.15);
		float s2_o = 0.25 * Rw_s * Rw_s + 0.496 * max(S.z, 0.0) * sp_i * sp_i, s2_i = s2_o + bl_i * bl_i; s2_o += max(0.014 * max(S.z, 0.004), 4e-6);
		// what a pixel crosses faster than the disc is wide is only partly lit: the "top" is taken of the disc as it is, then its share of the pixel. Taken of the widened disc, every edge the
		// ray swings over in a pixel or two came out as bright as the disc itself: a dotted white line round each patch of sky
		float up = step(0.0, water_sun_air.y);
		// v8 lever (water_snell.y > 1): the disc also gets a soft halo 3x wider, so the sun reads as a bright disc, not a pin
		float halo = max(water_snell.y - 1.0, 0.0);
		acc += w_window_top(up * tok * tr * vec3(1.0, 0.97, 0.9) * water_sun_in * (1.7689 * water_sun_lux / (6.2831853 * s2_o)) * (exp(-0.5 * ang_i * ang_i / s2_i) * min(water_snell.y, 1.0)
			+ halo * 0.111 * exp(-0.5 * ang_i * ang_i / (9.0 * s2_i))), DISC_OVER) * s2_o / s2_i;
	}
	// the whitecaps from below (tank v374): foam lets dull daylight through in place of the window's sky and sun
#if defined(WAKE_HERE) || defined(SEA_BOIL)
	vec4 far_ = vec4(0.0);
#endif
#ifdef SEA_BOIL
	SeaFoam fo = sea_boil_read(still, wi, cam, sj0, sj1, sjl, far_);
#else
	SeaFoam fo = sea_foam_read_j(still, wi, cam, nq, sj0, sj1, sjl);
#endif
#if defined(WAKE_HERE) || defined(SEA_BOIL)
	boil_foam(fo, still, length(wi - cam) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * sqrt(clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0))), 0.9, far_);
#endif
	fo.foam *= water_under_foam; fo.plume *= water_under_foam;   // a sheltered place breaks no waves: the open sea's foam drew ragged cyan strands there
#ifdef SEA_TOUCH
	float wsh_ = wash_in(wi.xy), dry_ = 0.0; if (wsh_ > 0.0) { vec4 q = wash_read(wi.xy); dry_ = wsh_ * smoothstep(0.03, 0.0, q.y); wsh_ *= q.z * wash_own(wi.xy, q.y) * smoothstep(0.0, 0.30, q.y); tal.w = max(tal.w, 0.9 * wsh_); }      // (as look/sea_top: the sheet's white opens into lace toward its edge)
#ifdef SEA_WAKES
	tal.w = max(tal.w, grain_air(wi.xy));
#endif
	touch_foam(fo, touch_xy(wi.xy, still), wi.xy, tfp, tal.w, wsh_); fo.foam *= 1.0 - dry_;      // (a body's own splash: there wherever it is)
#endif
	acc = sea_foam_under_window(fo, acc);
	// the mirror (v67 UnderPhys): the water's glow along the reflected ray + the floor where it lands. v73 (S-B): where the
	// ray really lands, marched over the floor map (6 steps, then the crossing interpolated), within 30 m and where the
	// mirror counts (R > 0.06); its colour from the map. Outside the map: the still floor (v67's site depth).
	// (look thread 12 Dec, coherence round 1 "black dashes on the underside"): on a steep facet the mirrored ray points back UP
	// into the surface; w_glow ends a rising ray at the surface (length 0 from depth 0) and the floor term was gone, so those
	// facets drew black flecks. Such a ray meets the surface again and goes on near grazing (a second reflection): it sees the
	// water's level glow and the far floor, so the mirror is read along the ray held just below level
	vec3 Rr = reflect(I, (water_style > 0.5 && water_style < 1.5) ? normalize(vec3(S.xy * water_under_near, -1.0)) : Nm);   // style A: the mirror read through a calmer normal (soft painted patches, no rings)
	Rr = normalize(vec3(Rr.xy, water_under_fold > 0.5 ? -sqrt(Rr.z * Rr.z + 2.0 * max(S.z, 0.0) * water_under_near * water_under_near + 0.0004) : min(Rr.z, -0.05)));
	float H = max(sea_bathy_depth(vec2(wi.x, -wi.y)) + wi.z - water_y, 0.05);   // the floor beyond under this point
	float down = max(-Rr.z, 0.02);
	float uL = min(H / down, 400.0);
	float uL0 = uL;                                       // the open mirror's path (no object in it)
	vec3 f_lit = sea_bathy_sand(H);                       // the still sand's radiance (v67; FloorNet 8: the net as its mean)
	vec3 f_lit0 = f_lit;
	float R = 1.0 - tr;
	vec3 rg = sea_gdt(normalize(Rr));
	float kdm = clamp((H - (water_y - water_floor_y)) / 10.0, 0.0, 1.0); vec3 u_deep = vec3(0.0);      // over the open sea: its own light instead (below)
	if (kdm > 0.0) { WEye e0; e0.z0 = 0.0; e0.sun = v_sun0; e0.deep = w_eye_deep(0.0, sea_bathy_ss(20.0, 120.0, H)); u_deep = w_deep_from(e0, rg, 1e4, w_lobe_at(vec3(water_glow_de > 0.5 ? DE_G : W_G), dot(rg, water_sun_w))); }
	float f_on = 0.0;                                     // 0.4.2: the share of the mirror that met the floor map's floor
#ifndef SEA_FROM
#define SEA_FROM 0
#endif
#if SEA_FROM != 2 && SEA_FROM != 3      // 3 = no picture in the mirror at all: a storm's sea, whose floor lies 60 m down or deeper (WorldRoot.OPEN_M) and whose waves break every image
	if (water_mirror_on > 0.5 && R > 0.06 && (sea_prof & 4096) == 0) {   // profiling 4096: no reef image in the mirror
		// THE TRUE MIRROR (look thread 14 Dec; water and light thread 22 Dec, Gary: "do they reflect what's underneath"): a camera at the eye mirrored in the
		// level looks down into the water, with the fish and the girl (adapters/godot/sea_mirror.gd). A facet's ray from here, pg + Rr t, is found in that
		// picture by projecting it: the picture's own path says where the thing seen there stands, and the point of the ray nearest to it is the next guess
		vec3 pg = sea_gdt(vec3(wi.xy, water_y)), rd = sea_gdt(Rr);
		vec3 cm = water_mirror_eye;
		float t = min(uL, 12.0); vec2 uvm = vec2(0.5);
		for (int k = 0; k < 4; k++) {
			vec3 x = pg + rd * t; uvm = mirror_uv(x);
			float q = textureLod(water_mirror_tex, clamp(uvm, vec2(0.002), vec2(0.998)), 0.0).a;      // .1 + .9 exp(-path / 8 m), 0 = nothing there
			if (q < 0.09) break;
			vec3 dm = normalize(x - cm); vec3 h = cm + dm * ((water_y - cm.y) / min(dm.y, -1e-3) + mirror_way(q));
			t = clamp(dot(h - pg, rd), 0.0, 60.0);
		}
		uvm = mirror_uv(pg + rd * t);
		// the facets smaller than the pixel spread it (S.z), as a rough mirror does
		vec2 msz = vec2(textureSize(water_mirror_tex, 0));
		float rad = clamp(sqrt(0.5 * max(S.z, 0.0)) * 2.0 * t / max(length(pg + rd * t - cm), 0.1) * abs(PROJECTION_MATRIX[1][1]) * 0.5 * msz.y, 0.5, 3.0);
		vec3 m_sum = vec3(0.0); float m_cov = 0.0;
		if (water_ripple >= 0.0) {
			// Each fine ripple sends the ray its own way. A tilt along the view turns it up or down by twice that; a tilt across the view turns it aside by only
			// sin(grazing) of it: the image of a thing is drawn out up and down, as every reflection on a lake. Seven tilts along the view, each read from the
			// blurred copy (look/sea_mirror_mip.glsl) that holds the spread across it; the place of the thing comes from the copy too, or its outline stays sharp
			float sl = sqrt(0.5 * max(S.z, 0.0) + water_ripple * water_ripple), lod = 0.0, mb = mip_bias();
			vec3 al = vec3(normalize(I.xy + vec2(1e-5, 0.0)), 0.0), R0 = reflect(I, Nm);
			for (int k = 0; k < 4; k++) {
				vec3 x = pg + rd * t; vec3 dm = normalize(x - cm);
				float px = 2.0 * sl * t / max(length(x - cm), 0.1) * abs(PROJECTION_MATRIX[1][1]) * 0.5 * msz.y;   // the spread along the view, texels
				lod = max(log2(max(px * max(1.5 * abs(I.z), 0.7), 1.0)) - 1.0, 0.0) - mb;      // (their first is half the mirror's size)
				vec2 w = textureLod(water_mirror_way, clamp(mirror_uv(x), vec2(0.004), vec2(0.996)), lod).rg; if (w.g < 0.05) break;
				t = clamp(dot(cm + dm * ((water_y - cm.y) / min(dm.y, -1e-3) + mirror_way(w.r / w.g)) - pg, rd), 0.0, 60.0);
			}
			uvm = mirror_uv(pg + rd * t);
			float ws = 0.0; vec4 wy = vec4(0.0);
			for (int k = -3; k <= 3; k++) {
				float a = 0.65 * float(k), g = exp(-0.5 * a * a); vec3 rk = Rr + reflect(I, normalize(Nm + al * (a * sl))) - R0;
				vec2 uk = clamp(mirror_uv(pg + sea_gdt(normalize(vec3(rk.xy, -max(abs(rk.z), 0.02)))) * t), vec2(0.004), vec2(0.996));
				vec4 q = textureLod(water_mirror_soft, uk, lod); m_sum += g * q.rgb; m_cov += g * q.a; ws += g;
				wy += g * textureLod(water_mirror_way, uk, lod);
			}
			m_cov *= 5.0 / ws; m_sum *= 5.0 / ws; if (wy.g > 1e-3) { t = mirror_way(wy.r / wy.g); m_sum *= exp(-w_c_obj() * (mirror_way(wy.b / wy.a) - t)); }   // each light dimmed by its own way
		} else for (int k = 0; k < 5; k++) {
			vec2 o = k == 0 ? vec2(0.0) : vec2(cos(float(k) * 1.5708 + 0.785), sin(float(k) * 1.5708 + 0.785)) * rad;
			vec2 uk = clamp(uvm + o / msz, vec2(0.001), vec2(0.999));
			vec4 q = textureLod(water_mirror_tex, uk, 0.0); float ok = step(0.09, q.a);
			m_sum += q.rgb * ok; m_cov += ok;
		}
		vec2 me = smoothstep(vec2(0.0), vec2(0.04), min(uvm, 1.0 - uvm));      // past its edge: the open mirror below
		float cov = m_cov / 5.0 * me.x * me.y * clamp((R - 0.06) / 0.06, 0.0, 1.0) * clamp(water_mirror_on * 2.0 - 1.0, 0.0, 1.0);
		if (m_cov > 0.5) { f_lit = mix(f_lit, m_sum / m_cov, cov); uL = mix(uL, t, cov); }
		f_on = cov;
	}
#endif
#if SEA_FROM != 1 && SEA_FROM != 3
	if (water_mirror_on <= 0.5 && water_floor_org.w > 0.5 && uL < 30.0 && R > 0.06) {
		float f_fd = clamp((30.0 - uL) / 12.0, 0.0, 1.0) * clamp((R - 0.06) / 0.06, 0.0, 1.0);
		if (water_style > 0.5 && water_style < 1.5) f_fd *= 1.0 - smoothstep(30.0, 70.0, length(wi - cam));   // style A: the reef's reflection fades into the bare mirror far off
		float f_tm = min((H + 1.0) / down, 30.0);
		float f_tp = 0.0;
		float f_gp = wi.z - floor_top(wi.xy);
		float f_th = f_tm;
		float f_hit = 0.0;
		vec3 f_soft = vec3(0.0);
		if (water_mirror_fe > 2.5) {
			// AO_MIRROR_FLOOR_E=3: the image as all the facets of the pixel send it, soft and in big shapes: a cone round the mirrored ray that opens
			// with their spread, through the reef's own soft shapes (water_floor_soft: no cliffs, so no stack of ledges). How much of the cone the
			// reef fills = how far it stands over the ray in cone widths, the most along the way; its light is read where it fills most
			float f_sp = clamp(1.4 * sqrt(0.5 * max(S.z, 0.0)), 0.06, 0.3), f_best = 0.0;
			for (int fi = 1; fi <= 12; fi++) {
				float f_x = float(fi) / 12.0, f_t = f_tm * mix(f_x, f_x * f_x, 0.6);
				vec3 f_q = wi + Rr * f_t; vec2 f_u = floor_uv(f_q.xy);
				if (any(lessThan(f_u, vec2(0.01))) || any(greaterThan(f_u, vec2(0.99)))) break;
				vec4 f_s = textureLod(water_floor_soft, f_u, 0.0); float f_up = f_s.a - (wi.z - H);
				float f_c = clamp(0.5 + (f_s.a - f_q.z) / (2.0 * (0.12 + f_sp * f_t)), 0.0, 1.0) * smoothstep(0.1, 0.5, f_up);
				if (f_c > f_best) { f_best = f_c; f_th = f_t; f_soft = f_s.rgb * water_floor_soft_now; }
			}
			f_hit = smoothstep(0.0, 1.0, f_best);
		} else {
		for (int fi = 1; fi <= (water_mirror_fe > 1.5 ? 24 : 6); fi++) {
			float f_t = f_tm * (water_mirror_fe > 1.5 ? float(fi * fi) / 576.0 : float(fi) / 6.0);
			vec3 f_q = wi + Rr * f_t;
			float f_g = f_q.z - floor_top(f_q.xy);
			if (f_hit < 0.5 && f_g <= 0.0) { f_th = mix(f_tp, f_t, clamp(f_gp / max(f_gp - f_g, 1e-3), 0.0, 1.0)); f_hit = 1.0; }
			if (f_hit < 0.5) { f_tp = f_t; f_gp = f_g; }
		}
		if (water_mirror_fe > 1.5 && f_hit > 0.5) {   // the crossing by halving: a wall is a cliff in the map, and a straight guess between two steps drew it as a stack of ledges
			float f_a = f_tp, f_b = f_tm;
			for (int fi = 1; fi <= 24; fi++) { float f_t = f_tm * float(fi * fi) / 576.0; if (f_t > f_tp + 1e-5) { f_b = f_t; break; } }
			for (int k = 0; k < 6; k++) { float f_c = 0.5 * (f_a + f_b); vec3 f_q = wi + Rr * f_c; if (f_q.z <= floor_top(f_q.xy)) f_b = f_c; else f_a = f_c; }
			f_th = f_b;
		}
		}
		vec3 f_h = wi + Rr * f_th;
		vec3 fl;
		if (water_mirror_fe > 2.5) fl = f_hit > 0.0 ? f_soft * mix(0.5, 1.0, smoothstep(0.15, 0.6, down)) : floor_light(f_h.xy);   // (a flat ray meets flanks, half as bright as the tops the map holds)
		else if (water_mirror_fe > 1.5 && f_hit > 0.5) {
			// the map holds the light of what faces UP. A ray that meets a flank (the arch's wall) took the sunlit top's light, so
			// the surface over a wall mirrored a bright top. The paint is read just inside the edge and lit again for the face the ray
			// met: its normal from the map's own heights, the sun by n.l, the fill by its share of up and down light at its depth
			vec2 f_in = f_h.xy + normalize(Rr.xy + vec2(1e-5, 0.0)) * 0.4;
			float e = 0.3;
			vec2 f_gr = vec2(floor_top(f_h.xy + vec2(e, 0.0)) - floor_top(f_h.xy - vec2(e, 0.0)), floor_top(f_h.xy + vec2(0.0, e)) - floor_top(f_h.xy - vec2(0.0, e))) / (2.0 * e);
			vec3 f_n = sea_gdt(normalize(vec3(-f_gr, 1.0)));
			float z_h = max(water_y - f_h.z, 0.0), z_t = max(water_y - floor_top(f_in), 0.0);
			float f_w = water_style > 0.5 && water_style < 1.5 ? 0.25 : 0.0;   // the rock's own light law (style_light wrap_k), so a wall and its image are lit alike
			vec3 e_h = water_es0 * water_sun_in * w_Td(z_h) * clamp((dot(f_n, water_sun_w) + f_w) / (1.0 + f_w), 0.0, 1.0) / max((water_sun_w.y + f_w) / (1.0 + f_w), 0.2)
				+ PI * (reef_light_org.w > 0.5 ? w_fill_here(sea_gdt(f_h), f_n, z_h, 0.5 + 0.5 * f_n.y) * water_amb_ref : w_fill_at(z_h, 0.5 + 0.5 * f_n.y));
			vec3 e_t = water_es0 * water_sun_in * w_Td(z_t) + PI * w_fill_at(z_t, 1.0);
			fl = floor_light(f_in);
			fl = fl.x >= 0.0 ? fl * min(e_h / max(e_t, vec3(1e-6)), vec3(1.0)) : floor_light(f_h.xy);
		} else fl = floor_light(f_h.xy);
		float f_edge = 1.0;
		if (water_style > 0.5 && water_style < 1.5) { vec2 fu = floor_uv(f_h.xy); f_edge = smoothstep(0.0, 0.15, min(min(fu.x, fu.y), min(1.0 - fu.x, 1.0 - fu.y))); }   // style A: no hard cutoff / rectangle where the floor map ends
		if (water_sun_org.w > 0.0 && fl.x >= 0.0) {   // the bright places show in the mirror too (0.8 = the sun's share of the light on an open floor)
			vec3 f_w3 = sea_gdt(f_h); fl *= mix(1.0, sun_places(f_w3.xz + water_sun_w.xz * (max(water_y - f_w3.y, 0.0) / max(water_sun_w.y, 0.2))), 0.8);
			// and so does the light net on the sand: seen through the ripples it is the fine drawing of a real lagoon's surface from below. The pixel's
			// own size where the mirrored ray lands blurs it, so far off it is its mean
			float f_px = (length(wi - cam) + f_th) * 4.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(down, 0.1);
			fl *= mix(1.0, caustic_lamp(f_w3, max(water_y - f_w3.y, 0.0), water_sun_w, f_px, TIME, water_under_net), 0.8);
		}
		if (fl.x >= 0.0) f_lit = mix(f_lit, fl, f_fd * f_edge);
		uL = mix(uL, f_th, f_fd);
		f_on = f_hit * f_fd;
	}
#endif
	vec3 c = w_c_obj();
	vec3 glow = glow0(v_sun0, v_sky0, rg, uL);
	if (water_style > 0.5 && water_style < 1.5)   // style A: the mirrored floor's hue pulled 60% toward the water's (no mustard / olive sheet), its light and dark kept
		f_lit = mix(f_lit, dot(f_lit, vec3(0.2126, 0.7152, 0.0722)) * glow / max(dot(glow, vec3(0.2126, 0.7152, 0.0722)), 1e-6), 0.6 * (1.0 - min(water_mirror_fe, 1.0)));
	f_lit *= water_under_sand; f_lit0 *= water_under_sand;
	vec3 u_mir = glow + f_lit * exp(-c * uL) * (water_style > 0.5 && water_style < 1.5 ? 0.4 : 1.0);   // style A (old): a soft blue mirror, not a sand-coloured sheet
	if (water_mirror_fe > 0.5 && water_style > 0.5 && water_style < 1.5) {
		// The floor mirror at its true energy (look thread 21 Dec; blind gfe399 won player and wide in both runs). Style A's x0.4 and
		// 60 % hue pull toward the glow dimmed the surface's total-reflection image of the lit floor (the Blender ceiling's turquoise
		// band at zero scatter) and multiplied a mirrored object's own light while its glow was already cut to the short path in
		// front of it: a dark slab where the reef met the mirror. Now the open mirror (glow over the open path + the far floor at its
		// true radiance) and, where the floor map's floor met the ray, that object's true reflection (glow to it + its light).
		vec3 u_bare = glow0(v_sun0, v_sky0, rg, uL0) + f_lit0 * exp(-c * uL0);
		if (water_under_facets > 0.0 && (sea_prof & 8192) == 0) {   // profiling 8192: the open mirror at one facet, not four
			float sd = sqrt(0.5 * max(S.z, 0.0)); vec2 ih = normalize(I.xy + vec2(1e-5, 0.0));
			vec2 s0 = (water_style > 0.5 && water_style < 1.5) ? S.xy * water_under_near : S.xy;
			vec3 fs = vec3(0.0); float fw = 0.0;
			for (int k = 0; k < 4; k++) {
				float u = k == 0 ? -1.65 : k == 1 ? -0.52 : k == 2 ? 0.52 : 1.65;   // four tilts of the spread
				vec3 nk = normalize(vec3(s0 + ih * u * sd, -1.0));
				float vis = max(-dot(nk, I), 0.0) * (k == 0 || k == 3 ? 0.17 : 0.33);
				vec3 rk = reflect(I, nk); rk = normalize(vec3(rk.xy, min(-abs(rk.z), -0.03)));   // one turned up meets the surface again and comes back down
				float dk = min(H / -rk.z, 400.0); vec3 gk = sea_gdt(rk);
				fs += vis * (glow0(v_sun0, v_sky0, gk, dk) + f_lit0 * exp(-c * dk)); fw += vis;
			}
			u_bare = mix(u_bare, fs / max(fw, 1e-4), water_under_facets);
		}
		vec3 u_obj = glow + f_lit * exp(-c * uL);
		u_mir = u_bare + f_on * (u_obj - u_bare);
		if (water_mirror_k < 1.0) {
			vec3 u_wat = glow0(v_sun0, v_sky0, normalize(vec3(rg.x, 0.0, rg.z) + vec3(1e-5, 0.0, 0.0)), 400.0);   // the water seen level: the image's darkest
			u_mir = max(u_bare + water_mirror_k * f_on * (u_obj - u_bare), min(u_bare, u_wat));
		}
	}
	if (water_under_hue > 0.0) {   // the mirror in the water's own blue, its light and dark kept: a 2.4 m floor's image is green (short path), the locked picture's surface is not
		vec3 u_lv = glow0(v_sun0, v_sky0, normalize(vec3(rg.x, 0.0, rg.z) + vec3(1e-5, 0.0, 0.0)), 400.0); const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
		u_mir = mix(u_mir, u_lv * dot(u_mir, LW) / max(dot(u_lv, LW), 1e-6), water_under_hue);
	}
	// 0.4.2 (water thread, 5 Dec, the reef Wall shots: near-black streaked fans on the underside seen from the crest): a mirrored
	// ray that meets no floor (out over the fore-reef and the open sea, the floor beyond far below the lagoon's) sees the open
	// water's own light field, as the eye's own ray does there (look/underwater_view: w_deep_o past the lagoon floor). The
	// lagoon's glow plus the deep floor's sand at 400 m read black, and the facets flipping between reef and void streaked it
	u_mir = mix(u_mir, u_deep, (1.0 - f_on) * kdm);
	acc += (1.0 - tr) * mirror_k * mix(u_mir, ghost_c, ghost);
#ifdef WHITE_VEIL
	// 0.13.0 (29 Dec; Gary: "Underwater crest glow"): from below, the crests are lamps: the low sun shines into their backs and lights the water in them, green where it is thin, while the troughs between stay dark (look/white_water ww_through)
	acc += 3.0 * sea_crest_glow * vec3(0.55, 1.0, 0.86) * ww_through(still, I, Ls, water_sun_lux * step(0.0, water_sun_air.y), sf_sky_lux()) * (1.0 - fo.foam);
#endif
	acc = sea_foam_under_haze(fo, acc);                     // the bubble cloud under breaking water: a bright haze
	vec3 col = acc * water_exposure;
	if (eye.y < water_y) {
		col = max(col * way_t + way_l, vec3(0.0));
		// ART (25 Dec, critics: "like cut paper", then "rough water"): a window of clear sky is many times brighter than the water round it and so strong a blue that the film clips it to
		// one flat colour with a cut edge. An eye down there sees pale daylight, softly. "under_soft": the share of the contrast against the level water that is taken out, more the
		// lower the look, with a shoulder so that nothing clips; "under_pale": how far the bright turns to pale turquoise, by its own brightness, so no edge of its own is drawn
		if (water_under_soft + water_under_pale > 0.0) {
			const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
			float b = max(dot(glow0(v_sun0, v_sky0, normalize(vec3(rg.x, 0.0, rg.z) + vec3(1e-5, 0.0, 0.0)), 400.0) * water_exposure * way_t + way_l, LW), 1e-6), l = max(dot(col, LW), 1e-6);
			float x = (l / b - 1.0) * (1.0 - water_under_soft) * mix(1.0, smoothstep(0.1, 0.8, I.z), min(2.0 * water_under_soft, 1.0));
			// "under_crisp": a wide rim ("under_edge") gives many ripples, but each one blurred, "smeared streaks" to three rounds of critics; here its slope is made steep again, about the middle of the rim, so the many stay and each has a form
			x = mix(x, x > 0.0 ? x * mix(2.4, smoothstep(0.35, 1.5, x) * 1.1, smoothstep(0.2, 0.45, I.z)) : x * 1.6, water_under_crisp);   // (low over the horizon there are no windows, only faint ripples: those are made plainer, not taken away)
			if (x > 5.0) x = 5.0 + (x - 5.0) / (1.0 + 0.28 * (x - 5.0));   // the shoulder: at most 8.6, under the film's white
			// a wide window straight above is no flat white sheet: the waves tilt it, lighter and darker. After the shoulder, or that presses it flat again (round 56: 207 to 209 of 255 all over)
			if (x > 0.0) x *= 1.0 + water_under_crisp * clamp(3.5 * dot(S.xy, vec2(0.7)), -0.8, 1.1);
			// "under_band": looking level, no wave tips far enough to open a window, so the surface far off is one flat teal (critics, twice). ART: those that tip toward the eye, and so
			// come nearest to a window, catch some of its pale light: a broken band that follows the drawn waves
			if (water_under_band > 0.0) x += water_under_band * pow(clamp(-dot(I.xy, S.xy) / 0.2, 0.0, 1.0), 1.5) * smoothstep(0.22, 0.36, I.z) * (1.0 - smoothstep(0.38, 0.52, I.z));
			// "under_patch": a sheltered sea ("slick") has no wave under half a metre, so each pale patch ran out in one long soft slope: "smears", "motion blur" (critics, round 60). In the
			// film stills a patch has a firm edge, uneven from the small waves riding on it. ART: the patch gets its edge here, about the middle of the slope; what makes it uneven is the drawn
			// sea's own second cascade read 2.7 times as fine. Between the patches the swells go quieter.
			// HOLD STILL (filmed at 30 pictures a second, 25 Dec): a harder edge (0.13) or a finer read (6.1 times) looks crisper in a still and flickers in motion, the small patches come and go.
			// The big patches overhead, most of all on the sunward side of a wave, melt out softer still: hard all round they read as torn paper
			// WHERE ("glints" of the level's sun, adapters/godot/sun_map.gd): only over the things named there, one spot in a view; everywhere else the surface stays one moving skin (round 61:
			// firm patches all over read as white scraps that pull the eye off the corals). No spot named = everywhere.
			// "under_inside": a patch many metres wide was one flat white with a soft rim; the same fine read tilts its light, lighter and darker
			if (water_under_patch + water_under_inside > 0.0) {
				float reach = sea_c_sel(sea_patch, 1), px = length(wi - cam) * 1.5 / VIEWPORT_SIZE.y / max(I.z, 0.1);
				float fine = dot(normalize(I.xy + vec2(1e-5, 0.0)), textureLod(sea_deriv, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * still * 2.7 / reach, 1.0), max(log2(px * 2.7 * 256.0 / reach), 0.0)).xy);
				vec2 here = sea_gdt(wi).xz;
				float firm = water_under_patch * (water_glint0.z + water_glint1.z > 0.0 ? max(glint_near(here, water_glint0), glint_near(here, water_glint1)) : 1.0);
				float q = x - 2.0 * fine * smoothstep(0.05, 0.5, x);
				float rim = 0.3 + 0.45 * smoothstep(0.42, 0.64, I.z) * (0.35 + 0.65 * smoothstep(-0.12, 0.12, dot(S.xy, vec2(0.8, -0.6))));
				rim = max(rim, 0.7 * fwidth(q));
				x = mix(x, mix(0.45 * min(x, 1.0), 1.0 + 0.6 * x, smoothstep(0.45 - rim, 0.45 + rim, q)), firm);
				x *= 1.0 + water_under_inside * clamp(4.0 * fine, -0.7, 0.7) * smoothstep(0.8, 2.5, x);
			}
			vec3 tone = vec3(0.45, 1.13, 1.30);   // pale turquoise, as the flashes in the film stills
			float pale = smoothstep(0.3, 2.5, x);
			// "under_top": a small glint may flash, a patch metres wide as bright as that is a sheet of torn paper (round 65). All light over the level water runs softly toward this top.
			// Its hue goes by the light that is left, water's own turquoise first, pale only in the brightest: the flash's pale tone at half its light is beige, and the sky's own blue is cobalt (both measured)
			if (water_under_top > 0.0 && x > 0.0) {
				x = water_under_top * (1.0 - exp(-x / water_under_top));
				tone = mix(vec3(0.16, 1.17, 1.79), tone, smoothstep(0.5, 3.5, x));
				pale = smoothstep(0.0, 1.5, x);
			}
			col = b * (1.0 + x) * mix(col / l, tone, water_under_pale * pale);
		}
		if (water_style > 0.5 && water_style < 1.5) col = w_nemo(col, L);   // style candidate nemo
	}
	if (water_side_gold.a > 0.0 && L > 0.0) col = w_side_gold(col, normalize(sea_gdt(wi) - CAMERA_POSITION_WORLD));      // a low sun's gold, over the surface as over the haze beside it (no line at the horizon)
	ALBEDO = hot_probe_paint(col, vec3(1.0, 0.0, 0.0));   // stress-shot switch (look/hot_probe), off in play
	if (hot_probe <= 0.0) ALBEDO = min(ALBEDO, vec3(30000.0));
	}   // profiling: flat
}
