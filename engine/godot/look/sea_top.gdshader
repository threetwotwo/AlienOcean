// Sea seen from above 0.15.1 (what changed since 0.12.2 is told at its place below; 0.12.2, 28 Dec: a wave shows the hull it has climbed; 0.12.1, 23 Dec: near the picture's edge a ripple no longer looks outside the picture; 0.12.0, water and light thread 22 Dec: things under the water are drawn bent, port_view sea_seen, no march; 0.11.9, sea speed thread 6 Dec: the same shading, reordered so less is held through the march, one march copy; 0.11.8: the straight-view stand-in only off the screen and looking down; 0.11.7: the march reaches past the floor, not just to it; 0.11.6: the stand-in takes the floor's cover, looks past bodies; 0.11.5: the body fallback only looking steeply down; 0.11.4: the off-screen fallback is the straight view, for bodies only; 0.11.3: a hidden ray's stand-in mirrored across the edge, not one point per edge; 0.11.2: a glint's width from the spread of the reflected ray, not its angle to the sun; 0.11.1: a ray off the screen asked again with less bend; 0.11.0: the sun lights the wave faces; water surface thread; 0.9.0: the bent ray marched through the screen, every object alike; 0.10.0: it ends only on things under the water, no jitter): the lagoon's top side on the FFT sea (look/sea_waves.gdshaderinc).
// 0.2.0 (28 Nov): the water's own colour, one model from the lagoon's sand to the open sea (Rrs x Ed where the floor
// fades; it read jet black: the lagoon's path only saw the floor).
// 0.5.0 (28 Nov): the sun's glitter sparkles (the tank's moon sparkle, run for the sun).
// 0.4.0 (28 Nov): the sun through the crests (tank v374's crest glow, its GLOW_LOBE 0.25).
// 0.3.0 (28 Nov): the unresolved waves average the Fresnel and lift the reflected ray (the far sea mirrored a grey band).
//  Normal: the drawn slope (TOP_NORMAL_HLSL, with open water v144's lean: a face seen nearly edge-on turns back up).
//  Reflection: the sky along the mirrored ray (look/sky_dome.gdshaderinc: the sky overhead) x Fresnel (n 1.333), and
//    the sun's glint: its disc widened by the facets' spread (reflection doubles a tilt: 2 S.z of angle variance),
//    energy kept (lagoonwater v12: a lobe widened to a pixel keeps its light, not its peak).
//  Through the surface: the scene under the water, shifted by the TRUE bend (HANDOVER 14 Nov item 2: Unreal moved
//    the picture by the surface tilt on the screen, blind to depth; the true shift is depth x the refracted ray's
//    lean, a few cm at 2 m), dimmed by the water along the refracted ray and plus the water's own glow along it
//    (water_physics w_glow, the underwater view's maths), x (1 - Fresnel).
// Transparent, cull_back (the eye above sees the mesh's front faces); next pass of look/sea_under.gdshader.
// Values in nits x exposure; the screen already holds exposed values.
shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords, fog_disabled, shadows_disabled, depth_draw_always;
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
stencil_mode write, compare_always, 7;      // the sea lies here: the storm's haze quad leaves it alone (look/spray_haze_air)
#endif
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#define SEA_READ 1.0
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
#define SEA_FINE_TOP
#endif
#include "res://look/sea_waves.gdshaderinc"
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
#include "res://look/white_water.gdshaderinc"
#include "res://look/spray_haze_air.gdshaderinc"
uniform vec4 spray_haze = vec4(0.0, 6.0, 8.0, 30.0);      // SeaSpray's, as look/sea_spray_haze has it; and the sea's clock
uniform float spray_clock = 0.0;
#endif
#include "res://look/still_lens.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
#include "res://look/sea_floor_map.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
global uniform float sea_refract_k;     // art lever: the ripples' share of the bend down through the surface (FftSea, AO_REFRACT_K)
global uniform vec4 sea_god;            // god rays on, frame mod 8, frames averaged (TAA / FSR 2 / MetalFX temporal) 1/0 (WorldRoot)
#include "res://look/hot_probe.gdshaderinc"
global uniform vec3 water_sun_air;
global uniform float water_sun_lux;
global uniform float water_sky_nits;   // the clear sky as a uniform dome, nits (sky lux / pi)
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
#define SF_SKY_CORNERS      // (the everyday sea's compiler does this by itself; with the events' code beside it, it no longer did)
#endif
#include "res://look/sea_foam_shade.gdshaderinc"   // the whitecaps' look (after the lines above: it uses them)
#ifdef SEA_TOUCH
#include "res://look/sea_touch_white.gdshaderinc"
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKE)      // a ship's wake: on the storm sea; the calm sea's program gets it with SEA_WAKE, once a ship sails there (without it a girl who comes up pays nothing for it)
#define WAKE_HERE
#endif
#endif
#if defined(WAKE_HERE) || defined(SEA_BOIL)
#include "res://look/boil_foam.gdshaderinc"
#endif
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// The water's own colour, seen through the surface (28 Nov, Gary: "unify them, for seamless transitions"): the
// shallow-water reflectance model (Maritorena et al. 1994, Lee et al. 1998): what comes up through the surface is the
// floor, dimmed by the water on the way, plus the deep water's own light, Rrs x Ed, in the share the floor no longer
// covers, 1 - exp(-(Kd + Ku) H) for H m of water under this point. Over the lagoon's sand H is a few metres and the
// floor leads; past the shelf H grows and the colour runs smoothly into the open sea's (the tank v374 SEA_SHADE's
// "light coming out of the water", Rrs x Ed (1 - F) / 0.98); with no floor at all it is the open sea's colour. The
// water's Rrs is WorldRoot's water_rrs (WaterOptics.optics: the lagoon's from its own optics, the ocean's the tank's).
// water_rrs: declared in water_physics.gdshaderinc
// water_rrs_deep (the open ocean's Rrs, WaterOptics.OCEAN): declared in water_physics.gdshaderinc (the abyss under water blends to it too)
// art levers on the deep water's colour (1, 0 = physical; FftSea sets 2, 0.5): x brightness, and a share pulled toward
// a turquoise of the same blue (Abzu's lighter sea; art direction over the physical ink-navy)
// sea_open_gain / sea_open_teal: declared in water_physics.gdshaderinc (the abyss under water uses them too)
global uniform float sea_crest_sd;      // the crests' height spread, m (cascades 1-2; the tank's SeaK.x; FftSea)
global uniform vec2 sea_melt_lift;      // x = what look/sky lifts a mood's night sky by (1 by day)
global uniform float sea_glint_soft;    // 0 = each drawn wave mirrors the sharp disc (by day); more = that share of its light lies as one calm path, and what is left spreads on the wave (by night: the moon tore the sea into hard white flakes)
const float GLINT_TOP = 0.3;      // of the film's scale: under it a flake keeps the moon's blue
global uniform float sea_sparkle;       // 1 = the sparkling glitter (0.5.0), 0 = one smooth lobe as before (FftSea, AO_SPARKLE)
global uniform float sea_crest_glow;    // art lever on the light through the crests (1 = the tank's; FftSea)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform vec3 sea_air_white;
global uniform float sea_air_true;     // 1 = seen from the air, the light that reached a thing lost its colours on the way down as the water takes them (WorldRoot.AIR_TRUE); 0 = the diver's neutral light
// The eye gets used to the air as it rises: at the water it still sees as the diver (one lens, one white: the sand jumped from cream to turquoise across the water's
// edge on the lens), half a metre up it sees the water's own colour whole
#ifdef WHITE_VEIL
global uniform float sea_eye_wave;      // the wave over the still level at the eye, m (WorldRoot.set_eye_wave)
#endif
const float SEA_AIR_USED = 0.5;
vec3 sea_true_down(float z, float air) {   // z m deep, air as below. Below the neutral depth the light has its true colour already (w_Td)
	return exp(-sea_air_true * air * (water_kd_true - water_kd) * clamp(z, 0.0, water_neutral_z));
}
uniform float nq = 32.0;
uniform float sun_size = 1.0;
uniform float sea_body_veil = 1.0;     // art lever (0.8.2; 0.9.0: 1 = the true path, Gary asked for physically correct): how much water a body under the surface is seen through, x the true path
uniform float sea_face_lit = 1.0;      // art lever (0.11.0): the sun on the wave faces (1 = physical, 0 = the level sea's light everywhere, as before)
uniform float sea_horizon_lift = 1.0;   // art lever: how far up the sky the rough sea's mean mirrored ray comes from (1 = as measured)
#include "res://look/rain_sea.gdshaderinc"
varying vec2 still;
varying vec3 wi;

void vertex() {
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
#ifdef WHITE_WATER
	ww_p = UV; ww_w = ww_window(UV, ww_run.z); vec2 st, wq; wi = ww_vertex(UV, cam, water_y, ww_w, nq, st, wq); ww_q = wq; still = st;
#else
	vec2 lp = vec2(VERTEX.x, -VERTEX.z);
	vec2 st;
#ifdef WHITE_VEIL
	vec3 lie; if (sea_unseen(lp, cam, water_y, nq, VIEW_MATRIX, PROJECTION_MATRIX, lie)) { wi = lie; still = lie.xy; } else {
#endif
	wi = sea_vertex_world(lp, cam, water_y, nq, st);
	still = st;
	vec2 gi, odd; float dl, m; sea_grid(lp, nq, gi, odd, dl, m); float heap = sea_foam_heap(st, length(st - cam.xy), dl * (1.0 + m));      // (it goes over from ring to ring as the waves do)
	if (m > 0.0 && odd.x + odd.y > 0.5) { float hc = 0.0; for (int k = 0; k < 4; k++) { vec2 q = st + (vec2(float(k & 1), float(k >> 1)) * 2.0 - 1.0) * odd * dl; hc += 0.25 * sea_foam_heap(q, length(q - cam.xy), dl * (1.0 + m)); } heap = mix(heap, hc, m); }
	wi.z += heap;
#ifdef WHITE_VEIL
	}
#endif
#endif
	VERTEX = sea_gdt(wi);
#ifdef SF_SKY_CORNERS
	sf_sky_v = sf_sky_sum();
#endif
	NORMAL = vec3(0.0, 1.0, 0.0);
	POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

float fresnel_air(float ci) {          // unpolarised, air -> water, n 1.333
	float st2 = (1.0 - ci * ci) / 1.776889;
	float ct = sqrt(max(1.0 - st2, 0.0));
	float rs = (ci - 1.333 * ct) / (ci + 1.333 * ct);
	float rp = (1.333 * ci - ct) / (1.333 * ci + ct);
	return 0.5 * (rs * rs + rp * rp);
}

// the share of a low light that the sea sends to the eye along its path (0.16.0, below): dz = the slope it takes less the drawn one, s2 = how far the undrawn ripples spread round it, hz = the facet's own height, vz the eye's
float path_law(vec2 dz, float s2, float hz, float vz, float sv) { return pow(1.0 + 0.5 * dot(dz, dz) / s2, -3.0) / (3.1415927 * s2 * 4.0 * max(max(vz, 0.0), 0.5 * sv + 0.02) * pow(max(hz, 0.2), 4.0)); }
void fragment() {
	// in the ship's glass ball is air, when she lies half out of the sea too (Gary, 2 Jan 2027: the water ran through the cabin). Where the eye looks on through the ball and out at its bottom, it sees the sea from there on: cab_ = m of water behind the glass (0 = no end), -1 = not in the ball
	float cab_ = -1.0; vec2 cab_at = vec2(0.0);
	if (ship_lens.w > 0.0) {
		vec3 ship_ = sea_gdt(wi) - ship_lens.xyz;
		if (dot(ship_, ship_) < ship_lens.w * ship_lens.w * 0.985) {
			vec3 e_ = CAMERA_POSITION_WORLD - ship_lens.xyz; float b_ = dot(e_, normalize(ship_ - e_)), out_ = sqrt(max(b_ * b_ - dot(e_, e_) + ship_lens.w * ship_lens.w, 0.0)) - b_, d_ = textureLod(depth_tex, SCREEN_UV, 0.0).r; cab_at = sea_isl(CAMERA_POSITION_WORLD + normalize(ship_ - e_) * out_).xy;
			if (d_ >= 1e-7) { vec4 v_ = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d_, 1.0); cab_ = length(v_.xyz / v_.w) - out_; if (cab_ < 0.01) discard; } else cab_ = 0.0;
		}
	}
#if defined(WHITE_HOLE) && (!defined(WHITE_VEIL) || defined(WHITE_EVENTS))      // (a storm holds no recorded events; asked for all twelve at every pixel, for nothing)
	if (ww_taken(still)) discard;      // a recorded event draws the sea here
#endif
#ifdef WHITE_WATER
	if (ww_run.z <= 0.0 || min(ww_p.x, ww_p.y) < 0.006 || max(ww_p.x, ww_p.y) > 0.994) discard;      // and here the sea itself does
#endif
	if ((sea_prof & 1) != 0) { ALBEDO = vec3(0.004, 0.02, 0.05) * water_sky_nits * water_exposure; } else {   // profiling: flat (the whole shading below is the else branch)
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec3 sj0, sj1; vec2 sjl;
#ifdef SEA_FINE_TOP
	vec3 S = sea_slope_j(wi.xy, still, wi, cam, clamp((sea_wind.z - 13.0) / 11.0, 0.0, 1.0), 0.0, sj0, sj1, sjl);      // 0.19.0 (29 Dec; Gary: "are the actual waves good enough", "Sea of thieves"): in a gale every hand's width of the water is rough. Seen from the air the waves under 67 cm were left out, always, for the calm lagoon's sake
#else
	vec3 S = sea_slope_j(wi.xy, still, wi, cam, 0.0, 0.0, sj0, sj1, sjl);   // + cascades 0-1's squeeze for the foam (sea speed thread)
#endif
#ifdef SEA_TOUCH
	float tfp = length(wi - cam) * 0.0012 / sqrt(clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0)); vec4 tal = touch_all(touch_xy(cab_ < 0.0 ? wi.xy : cab_at, cab_ < 0.0 ? still : still + cab_at - wi.xy), tfp); vec2 tsl = tal.yz;      // (through the ship's ball: where the eye leaves the glass)
#ifdef WAKE_HERE
	tsl += wake_slope(still, tfp);
#endif
	tsl += wash_slope(wi.xy, tfp);
	S.xy += tsl;      // what breaks the surface leaves: dents, rings, wakes
#endif
	vec3 V = normalize(cam - wi);                          // toward the eye (island)
	vec3 N = normalize(vec3(-S.x, -S.y, 1.0));
#ifdef WHITE_WATER
	float wf, wh; vec3 rn = ww_normal(wf, wh); float see = ww_open(ww_p); rn = normalize(mix(vec3(0.0, 0.0, 1.0), rn, ww_w));
	// the small waves ride on the event's own water, as the foam does, and lie on its skin whichever way that looks (they stayed with the still sea: a lip was as smooth as rubber)
	float turn_; vec4 go_ = ww_shift(ww_p, turn_) * ww_w; vec2 rs = vec2(0.0);
	for (int k = 0; k < 2; k++) for (int c = 2; c < 4; c++) { float L = sea_c_sel(sea_patch, c); vec2 u = (still + ww_turn(k == 0 ? go_.xy : go_.zw)) / L; rs += (k == 0 ? turn_ : 1.0 - turn_) * textureGrad(sea_deriv, vec3(u, float(c)), dFdx(u), dFdy(u)).xy; }
	vec2 S_ = mix(S.xy, 1.5 * rs, ww_w) * (1.0 - 0.6 * smoothstep(0.1, 0.5, wf) * ww_w); vec3 ta = vec3(1.0, 0.0, 0.0) - rn * rn.x; ta = normalize(ta + vec3(1e-5, 0.0, 0.0)); N = normalize(rn - S_.x * ta - S_.y * cross(rn, ta));
#endif
	vec3 rn_ = rain_rings(still, length(wi - cam) * 0.0012 / sqrt(clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0))); rn_.xy *= rain_roof(vec3(wi.x, water_y, -wi.y)); S.z += rn_.z;      // rain: each drop's ring (look/rain_sea.gdshaderinc)
	vec3 Nw = N;                                           // the drawn wave facet (before the foam's relief and the edge-on lean)
	// the whitecaps (tank v374 foam look): the foam map drawn as lace and streaks; its 2 cm relief tilts the normal
#if defined(WAKE_HERE) || defined(SEA_BOIL)
	vec4 far_ = vec4(0.0);
#endif
#ifdef SEA_BOIL
	SeaFoam fo = sea_boil_read(still, wi, cam, sj0, sj1, sjl, far_);
#else
	SeaFoam fo = sea_foam_read_j(still, wi, cam, nq, sj0, sj1, sjl);
#endif
#ifdef SEA_WAKES
	float caps_ = fo.foam;      // the sea's own whitecaps, before what bodies leave
#endif
#ifdef SEA_TOUCH
	float wsh_ = wash_in(wi.xy), dry_ = 0.0, beat_ = 1.0; if (wsh_ > 0.0) { vec4 q = wash_read(wi.xy); dry_ = wsh_ * smoothstep(0.03, 0.0, q.y); beat_ = mix(1.0, min(1.2 * q.z, 0.68), wsh_); wsh_ *= q.z * wash_own(wi.xy, q.y) * smoothstep(0.0, 0.30, q.y);      // (to its edge the sheet runs out, and its white opens into lace and lets the stone through: full white to the last hair it was a flat chip with a cut edge)
#ifdef SEA_BOIL
		wsh_ *= 1.0 - sea_water_at.w * smoothstep(0.10, 0.60, q.y);      // (in a storm the pool's white goes into the sea's own map, adapters/godot/sea_water.gd: one foam. Here only the thin sheet on the stone)
#endif
		tal.w = max(tal.w, 0.9 * wsh_); }
#ifdef SEA_WAKES
	tal.w = max(tal.w, grain_air(wi.xy));
#endif
	touch_foam(fo, touch_xy(wi.xy, still), wi.xy, tfp, tal.w, wsh_); fo.foam *= 1.0 - dry_;      // (where stone stands in the pool there is no foam to float: in a trough the net came out from under a round belly of stone there, as a white chip)
#endif
#if defined(WAKE_HERE) || defined(SEA_BOIL)
	boil_foam(fo, still, length(wi - cam) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * sqrt(clamp(abs(wi.z - cam.z) / max(length(wi - cam), 1e-3), 0.05, 1.0))), 5.5, far_);
#endif
	N = normalize(N - vec3(rn_.xy * (1.0 - 0.8 * clamp(fo.foam, 0.0, 1.0)) * N.z, 0.0));      // on foam a drop only makes a dimple
#ifndef WHITE_VEIL
#ifdef SEA_WAKES
	N = mix(sea_foam_bump(N, caps_, still), N, fo.body.w);      // 0.15.1: only the sea's own whitecaps; what a body leaves brings its own slope. Taken from that too, block by block, every rim of it was a row of white dashes against an evening sky
#else
	N = sea_foam_bump(N, fo.foam, still);
#endif
#endif      // (a storm's foam brings its own slope, fo.body. This one is taken from one block of four pixels to the next: on a steep wave seen along itself every rim of foam was a row of teeth)
#ifdef WHITE_WATER
	vec2 bs = ww_at.zw * fo.body.x + vec2(-ww_at.w, ww_at.z) * fo.body.y; vec3 Nf = normalize(rn - (0.75 * fo.body.w) * (bs.x * ta + bs.y * cross(rn, ta)));      // the puffs' own faces
#elif defined(WHITE_HOLE) || defined(SEA_WAKES)
	vec3 Nf = normalize(N - vec3((0.75 * fo.body.w) * (sea_wind.xy * fo.body.x + vec2(-sea_wind.y, sea_wind.x) * fo.body.y), 0.0));
#endif
	float windy = clamp((sea_wind.z - 4.0) / 4.0, 0.0, 1.0), off_ = max(0.05 - dot(N, V), 0.0);
#ifdef WHITE_VEIL
	off_ = 0.05 - dot(N, V); off_ = 0.5 * (off_ + sqrt(off_ * off_ + 0.02));      // (in a storm every third short wave turns away: they came to rest at one same angle, flat flecks with a hard edge. Now they come to it softly)
#endif
	// (off_: a facet that turns its back to the eye. Open water v144 stood it up level, and in wind that made a dark spot in a bright ring; there it is
	N = normalize(N + mix(vec3(0.0, 0.0, 2.0 * min(off_ / 0.05, 1.0)), off_ * V, windy));      // turned only until it is seen edge on, as its neighbours are)
#ifdef WHITE_VEIL
	float ci = dot(N, V); ci = clamp(0.5 * (ci + 0.14 + sqrt((ci - 0.14) * (ci - 0.14) + 0.012)), 0.0, 1.0);      // (a facet that turns its back to the eye was a full mirror with a hard edge: dark blots in the light of the crests. A rough sea has no such facet, only a mean of many)
#else
	float ci = clamp(dot(N, V), 1e-3, 1.0);
#endif
	// 0.3.0: the waves too small to draw still tilt the mirror (S.z, their slope variance, grows with distance): averaged
	// over them the Fresnel never reaches 1 at the horizon and the mean reflected ray comes from higher, bluer sky
	// (Bruneton, Neyret & Holzschuch 2010, meanFresnel; as a ratio to the smooth case so the near sea is unchanged)
	// 0.8.0: Bruneton's sigma is the slope spread along the view (one axis); S.z sums both axes, so half of it (the sea is
	// near isotropic). Was the sum: the horizon's mirror ran ~0.4 where it should be ~0.55 (waterline thread, 28 Nov)
	float sv = sqrt(0.5 * max(S.z, 0.0));
#ifdef WHITE_VEIL
	sv = max(sv, 0.12 * clamp((sea_wind.z - 13.0) / 11.0, 0.0, 1.0));      // (0.21.0: a gale covers every hand's width with ripples of its own, a fifth steep (Cox and Munk 1954), smaller than our finest wave. Without them each short wave by the lens turned from sky to dark at one hard line: black scribbles)
#endif
#ifdef WHITE_VEIL
	float R = fresnel_air(ci) * pow(max(1.0 - ci, 1e-3), 5.0 * exp(-2.69 * sv) - 5.0) / (1.0 + 22.7 * pow(sv, 1.5));      // (0.21.0: the same law. As written below it ends in nought over a millionth where a facet looks straight at the eye: no mirror at all there, black flecks with a hard edge)
#else
	float R = fresnel_air(ci) * (pow(1.0 - ci, 5.0 * exp(-2.69 * sv)) / (1.0 + 22.7 * pow(sv, 1.5))) / max(pow(1.0 - ci, 5.0), 1e-6);
#endif
	R = min(R, fresnel_air(ci));
	vec3 Ls = sea_isl(normalize(water_sun_air));
	// through the surface: the true bend
	// 0.11.2 art lever (Gary 28 Nov 23:39: "too noisy", fish shattered from above): the view down through the surface bends
	// by sea_refract_k of the drawn ripples' tilt (1 = the true bend). At the lagoon's 2.5 m/s the true bend breaks a
	// trevally into fragments; the waves, glints, caustics and the reflection keep the full slope
	float eye_over = cam.z - water_y;
#ifdef WHITE_VEIL
	eye_over -= sea_eye_wave;      // (0.21.0: over the water where the eye is. In the trough of a storm's wave an eye is metres under the still level and high in the air all the same: the sea turned grey there and blue again on the next crest)
#endif
	float nw = sea_view > 0.5 ? sea_n(cam.z - water_y - sea_bend.y) : 1.333;     // as look/port_view bends the things under it (less with the lens at the water)
	vec3 Nb = mix(vec3(0.0, 0.0, 1.0), N, sea_refract_k);
#ifdef SEA_TOUCH
	Nb.xy -= (1.0 - sea_refract_k) * tsl / (1.0 + dot(tsl, tsl));      // a body's own rings bend the floor in full: they are few, large, and that is how one sees them
#endif
	vec3 T = refract(-V, normalize(Nb), 1.0 / nw);   // down into the water
	// 0.12.0 (22 Dec): what lies under the water is already drawn where a level sea's bent light shows it (look/port_view.gdshaderinc, sea_seen), and the
	// depth holds that light's own way through the water. This pixel holds what its ray meets. What the drawn waves add is their ripples' share: where this
	// facet's ray ends, looked up where that very spot is drawn. No march (12 steps), no floor map standing in, nothing off the screen but the last ripple
	// at its edge. (0.7.0 to 0.11.9: the march through a screen drawn straight; it showed things near the lens twice, bent and straight.)
	float air = smoothstep(0.0, SEA_AIR_USED, eye_over);      // 0 = the lens at the water, one white with the picture under the line; 1 = up in the air
	vec3 c = mix(w_c_eye(), w_c_obj(), air);
	mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
	vec2 uvh = SCREEN_UV;
	float th = 0.0;                                         // m along the bent ray to what it meets, 0 = nothing drawn there
	float cz = max(-T.z, 0.05);
	float lv = sea_level_at();                              // where the bend begins: under every trough, the same for the whole sea (look/port_view 0.4.0)
	// The view goes straight on through the wave down to that level (ws) and bends there, by the ripples' tilt: what stands in the waves themselves keeps its own shape,
	// what lies deeper is shifted the more, the deeper it lies
	float over_ = max(wi.z - lv, 0.0), ta = V.z > 1e-4 ? over_ / V.z : 1e5, tb = 0.0;
	vec3 ws = wi - V * ta, ph = wi;
	float d_ = 0.0;
	for (int k = 0; k < 3; k++) {
		vec2 uv = SCREEN_UV;
		if (k > 0) {
			vec4 l = pv * vec4(sea_seen(sea_gdt(ws + T * tb), sea_gdt(cam)), 1.0);
			if (l.w < 1e-3) break;
			// near the picture's edge a ripple can bend the ray to a spot outside it, which no picture holds: over .3 of the room up to the edge the bend
			// eases off, to .6 of it at most, so the last strip shows its own water's floor (cut off at the edge, the last row was drawn out into stripes; V7)
			vec2 o = l.xy / l.w * 0.5 + 0.5 - SCREEN_UV, room = max(mix(SCREEN_UV, 1.0 - SCREEN_UV, step(0.0, o)), 1e-5), w = abs(o) / room;
			uv = SCREEN_UV + sign(o) * room * mix(w, 0.6 - 0.3 * exp(1.0 - w / 0.3), step(0.3, w));
		}
		float d = textureLod(depth_tex, uv, 0.0).r;
		if (d < 1e-7) break;                                // the sky or the far sea: nothing drawn under the water here
		// 0.15.1 (3 Jan 2027): the last step sets out from how far off the spot before it lay. Comes it down on something clearly nearer, or on the very edge of it, that is another thing, whose own bend puts it elsewhere: the spot before stays. (There the picture is read at one dot, or half the near thing's colour runs in.) Taken all the same,
		// every body in clear water had a thin dark dotted line beside it, its outline cast where nothing was
		if (k == 2) { vec4 e4 = textureGather(depth_tex, uv); if (max(max(e4.x, e4.y), max(e4.z, e4.w)) > 1.08 * d_) { vec2 n_ = vec2(textureSize(screen_tex, 0)); uvh = (floor(uvh * n_) + 0.5) / n_; break; } }
		d_ = d;
		vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0);
		vec3 ps = sea_isl((INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz) - cam;   // where it is drawn, from the eye
		ps.z += sea_seen_sink(length(ps.xy), cam.z - water_y - sea_bend.y);               // (sea_seen draws the far floor that much lower)
		float D = length(ps); float down = -ps.z / D;
		// What stands in the waves, a hull, a stone, her chest, is drawn straight. How much water lies before it: by its depth under this spot as for all that lies lower (the two meet at the
		// level, no seam), and for what stands as high as the spot itself, behind water that has climbed it, by how far it lies behind the water's own slope
		if (k == 0 && cam.z + ps.z > lv) {
			ph = ps + cam; vec3 to = wi - ph, Nw = normalize(Nb); float s_ = length(to), f_ = clamp(dot(to, Nw) / max(-dot(T, Nw), 0.3), 0.0, s_);
			th = max(mix(f_, min(max(to.z, 0.0) / cz, s_), clamp(to.z / max(over_, 1e-3), 0.0, 1.0)), 1e-3); uvh = uv; break;      // (never quite 0: that says nothing is drawn there, and along every water line ran a hair of empty blue sea)
		}
		if (cam.z + ps.z > lv || down < 1e-4) break;       // her head, a rock over the water in front of that spot: the last one stays
		float way = max(D - (cam.z - lv) / down, 0.0); // through the water
		float dz = way * sqrt(1.0 - (1.0 - down * down) / (nw * nw));   // how deep it lies
		tb = max((ws.z - lv + dz) / cz, 1e-3); ph = ws + T * tb; th = max((wi.z - ph.z) / cz, 1e-3); uvh = uv;      // (th = the light's own way through the water, by the depth)
	}
	if (cab_ >= 0.0) { th = cab_; uvh = SCREEN_UV; ph = wi + T * th; }
	float hsc = th * cz;                                    // the depth of what the ray meets
	// art lever (sea_body_veil, 1 = the true path): a thing standing clear above the floor map is seen through this much more water
	float body = th > 0.0 ? smoothstep(0.08, 0.30, ph.z - floor_top(ph.xy)) : 0.0;
	float wsc = th > 0.0 ? 1.0 : 0.0;
	R *= 1.0 - 0.6 * wsc * air * exp(-2.5 * th);      // (art lever, 0.6; 0 = the true mirror: a grey sky lies over what is right under the top, and her orange trousers looked like bare legs. The eye looks through that veil, a picture does not)
	vec3 under = vec3(0.0);
	float Hg = max(wi.z - floor_top(wi.xy), 0.0);
	if (wsc < 1.0) {
		// past everything drawn: the floor beyond's sand at that depth (sea_bathy)
		float Lg = min(min(Hg, 60.0) / cz, 400.0);
		under = (sea_bathy_sand(Hg) * mix(w_silt_gain(Lg), vec3(1.0), air) * exp(-c * Lg) * sea_true_down(Hg, air) + w_glow(sea_gdt(T), 0.0, Lg) * mix(w_silt_glow(Lg), vec3(1.0), air) * sea_true_down(0.5 * Hg, air)) * water_exposure;
	} else {
		float Lp = min(th, 400.0) * mix(1.0, sea_body_veil, body); vec3 own = mix(w_silt_gain(Lp), vec3(1.0), air), veil = mix(w_silt_glow(Lp), vec3(1.0), air);
		own *= mix(1.0, mix(0.5, 1.0, smoothstep(0.4, 1.8, th)), air);      // (what lies right under the top looks half as bright as in the air over it: light that leaves the water spreads out, by the square of 1.33, and a little is lost at each way through. Without it a hull and her trousers were pale below the line. Deeper the floor keeps the brightness it was judged with)
		under = textureLod(screen_tex, uvh, 0.0).rgb * own * exp(-c * Lp) * sea_true_down(hsc, air) + w_glow(sea_gdt(T), 0.0, Lp) * veil * sea_true_down(0.5 * hsc, air) * water_exposure;
	}
#ifdef SEA_WAKES
	fo.plume *= 1.0 - wsc * exp(-th * 2.2);      // (the air in the water hides what lies in it by how much of it lies over that: her legs, a hand under the top, turned the colour of skin in the milk behind her)
	if (sea_touch_at2.w > 1.01) { float in_ = (sea_touch_at2.w - 1.0) * smoothstep(0.02, 0.55, tal.w); under *= 1.0 - 0.85 * in_ * (wsc > 0.5 ? 1.0 - exp(-1.3 * th) : 1.0); fo.plume = max(fo.plume, in_ * (wsc > 0.5 ? 1.0 - exp(-1.3 * th) : 1.0)); }      // round a rock in the surf the water is a cloud of air: pale and turquoise, and what lies deeper in it is gone
	if (sea_touch_at2.w > 1.01 && wsc > 0.5 && tal.w > 0.03) {      // the last hand of water that runs over a rock a wave has broken on is white, in strings (2 Jan 2027, by a photo of a sea rock just after a wave; only while a thing that STANDS in the sea is washed: SeaTouch.stone. A swimmer's back stays clear. beat_: where a thing has its pool, the pool says where its water is beaten, and never so white that the strings close: water a hand deep in a cleft stood there as a flat white chip)
		float t_ = (sea_touch_at2.w - 1.0) * smoothstep(0.03, 0.40, tal.w) * beat_ * exp(-hsc * hsc * 22.0), s_ = 0.6 * sf_vn(still * 5.0, 41u) + 0.4 * sf_vn(still * 14.0, 42u), f_ = 0.95 * t_ * smoothstep(0.75 - 0.75 * t_, 1.05 - 0.75 * t_, s_);
		fo.young = mix(fo.young, 1.0, f_); fo.thick = max(fo.thick, 0.8 * f_); fo.foam = max(fo.foam, f_);
	} else if (sea_touch_at2.w < 1.01) fo.foam *= mix(1.0, smoothstep(0.0, 0.05, hsc), wsc);      // (off what floats the last water runs as it comes up, and its foam with it: on her back and on the ship's engine it lay like torn paper)
#endif
	// 0.13.0 (28 Dec, the storm): breaking seas beat air into their top metres, and a crest full of it is a wall, not a window: a hull behind one stood in it as in green glass
	float beaten = th > 0.0 ? 1.0 - exp(-1.0 * clamp((sea_wind.z - 15.5) / 10.9, 0.0, 1.0) * th) : 0.0; under *= 1.0 - beaten;
#ifdef WHITE_VEIL
	if (beaten > 0.0) { float Lo = min(min(Hg, 60.0) / cz, 400.0); under += beaten * w_glow(sea_gdt(T), 0.0, Lo) * mix(w_silt_glow(Lo), vec3(1.0), air) * sea_true_down(0.5 * Hg, air) * water_exposure; }      // (and what is seen there in the hull's place is the same water as beside it. Left out, the hull was a dark wedge in the sea, down to the picture's edge)
#endif
	float H = mix(Hg, mix(hsc, max(hsc, Hg), beaten), wsc);      // (beaten white it is as deep as the open sea beside it, else the hull is a ghost in the crest)
	// 0.11.0 lit faces (Gary's style pick 28 Nov 13:08Z, "Subtle": storm waves read as lit masses with a shaded side): the
	// sun's beam enters the water through the drawn facet, not through a level sea. A facet turned to the sun takes more of
	// it per square metre of sea (N.L / L.z) and lets more of it in (1 - Fresnel at its own angle); one turned away takes
	// less. The water's own light below scales with what entered. On a level sea the ratio is 1 (the calm lagoon is as
	// it was); it grows with the waves' slopes, so it rises with the sea state by itself. sea_face_lit: art lever, 1 = physical.
	if ((sea_prof & 1024) == 0) {   // profiling 1024: no water body light
	float lz = max(Ls.z, 0.05);
	float nl = max(dot(Nw, Ls), 0.0);
	float face = (nl / lz) * (1.0 - fresnel_air(max(nl, 1e-3))) / max(1.0 - fresnel_air(lz), 1e-3);
	face = mix(1.0, face, sea_face_lit);
	// the sky's light on the facet: it sees less of the bright dome as it tilts (uniform-sky view factor (1 + N.z) / 2); under a
	// storm's overcast, with the beam gone, this is what still shades the faces
	float skyf = mix(1.0, 0.5 * (1.0 + Nw.z), sea_face_lit);
	float Ed = water_sun_lux * max(water_sun_air.y, 0.0) * face + PI * water_sky_nits * skyf;   // lux into the water here
	// 0.7.0: past the reef the water is the open ocean's, not the lagoon's (an atoll's lagoon water is its own; out over
	// the drop-off the deep's royal blue takes over as the floor falls away: the deep read near-black navy from the air)
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), sea_ocean_share(H));
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
#ifdef WHITE_VEIL
	// (0.20.0; Gary: "Color") air beaten into the top metres makes a gale's water milky: it sends back five times the light of a calm deep sea, and by then it is blue-green
	rrs = mix(rrs, rrs0.z * vec3(0.05, 0.66, 0.80) * 0.95, clamp((sea_wind.z - 13.0) / 11.0, 0.0, 1.0));
#endif
	under += air * rrs * Ed / 0.98 * (vec3(1.0) - exp(-(water_kd + water_ku) * H)) * water_exposure;
	}
	if (water_style > 0.5 && water_style < 1.5) under = mix(w_nemo(under, th), under, air);
#ifdef WHITE_VEIL
	float clear_ = sf_clear();
	under *= mix(vec3(1.0), mix(vec3(0.62, 0.90, 0.88), vec3(0.43, 1.03, 0.50), clear_), clamp((sea_wind.z - 13.0) / 11.0, 0.0, 1.0));      // (a rough sea is full of life stirred up, that takes the blue: Sea of Thieves' teal, not a pool's blue. Under grey cloud it is steel, as in the storm Gary said yes to: that teal without its sun was black-green mud)
#endif
	under *= mix(vec3(1.0), sea_air_white, air * (1.0 - wsc * exp(-th * th)));      // (2 Jan 2027: what lies right under the line is still seen in the white of the air: with the whole step at once a rock turned pink at the water line)                                  // the water's light in the balance the diver sees it in (WorldRoot.AIR_WHITE)
	// 0.4.0: light through the crests (tank v374 SEA_SHADE, Gary's "subsurface scattering to catch the light from the
	// other side"): the sun shines into the back of a wave and comes out through its thin top toward you. hn: height
	// on the wind waves (cascades 1-2; 0 in the troughs, 1 on the highest crests); th: the light's path through the
	// top (m: thin at the top, longer on bigger waves). On faces turned toward you, most with the sun behind the wave;
	// inside, the light scatters toward you (water, particles, the bubbles of a breaking crest), and near the sun it
	// is also seen straight through the top (a soft lobe round the sun: the crest is a rough lens).
	float crest = 0.0;
	for (int k = 1; k <= 2; k++) crest += texture(sea_disp, vec3(still / sea_c_sel(sea_patch, k), float(k))).z;
#ifdef WHITE_WATER
	crest = mix(crest, 2.6 * max(sea_crest_sd, 0.005) * clamp(wh / (0.095 * ww_dim.x), -0.5, 1.0), ww_w);
#endif
	float hn = clamp(crest / (2.0 * max(sea_crest_sd, 0.005)), 0.0, 1.0);
	vec3 glow = vec3(0.0);
	if (hn > 0.0 && water_sun_air.y > 0.0 && (sea_prof & 512) == 0) {   // profiling 512: no crest glow
		float th = mix(2.0, 0.25, hn) * clamp(sea_crest_sd / 0.25, 0.3, 4.0);
		float vh = length(V.xy), lh = length(Ls.xy);
		float facing = vh > 1e-4 ? clamp(4.0 * dot(N.xy, V.xy) / vh, 0.0, 1.0) : 0.0;
		float behind = (vh > 1e-4 && lh > 1e-4) ? clamp(-dot(Ls.xy, V.xy) / (vh * lh), 0.0, 1.0) : 0.0;
		float gl = hn * hn * facing * (0.25 + 0.75 * behind) * (1.0 - 0.6 * clamp(Ls.z, 0.0, 1.0));
		float cw = cos(acos(clamp(dot(-Ls, V), -1.0, 1.0)) / 1.333);
		float phg = (1.0 - 0.8464) / (12.566 * pow(max(1.8464 - 1.84 * cw, 1e-4), 1.5));
		float pbu = (1.0 - 0.64) / (12.566 * pow(max(1.64 - 1.6 * cw, 1e-4), 1.5));
		vec3 bw = vec3(0.0005, 0.0019, 0.0049);               // pure water's scattering (Morel 1974), the rest is particles
		vec3 bp = max(water_b - bw, vec3(0.0));
		vec3 beta = bw * 0.0597 * (1.0 + cw * cw) + bp * phg + 2.0 * clamp(fo.fresh + 0.5 * fo.plume, 0.0, 1.0) * pbu;
		float s2 = 0.08 + 2.0 * max(S.z, 0.0);
		vec3 ds = -V - Ls;
		float lobe = 0.25 * exp(-dot(ds, ds) / (2.0 * s2)) / (6.2832 * s2);   // GLOW_LOBE
		glow = sea_crest_glow * water_sun_lux * 0.9 * exp(-c * th) * (beta * th + lobe) * gl * (1.0 - R) * (1.0 - fo.foam);
	}
	// 0.14.0 (28 Dec, the storm; NOAA's photograph of a ship in a gale): under a closed sky there is no beam, and still a high crest is paler and greener than the water below it: daylight comes in at its back and its
	// top, and the air beaten into it sends it on to the eye. As the sun's glow above, with the sky's light, over the waves of 5 to 50 m, and only where the wind is strong enough to beat air in
	float gale = clamp((sea_wind.z - 13.0) / 11.0, 0.0, 1.0);
	if (gale > 0.0) {
		float up_ = smoothstep(-0.35, 1.0, crest / (2.2 * max(sea_crest_sd, 0.005))), vh = max(length(V.xy), 1e-3), turned = clamp(0.35 + 2.2 * dot(N.xy, V.xy) / vh, 0.0, 1.0);
#ifdef WHITE_VEIL
		vec2 big = texture(sea_deriv, vec3(still / sea_patch.x, 0.0)).xy + texture(sea_deriv, vec3(still / sea_patch.y, 1.0)).xy; turned = smoothstep(-0.30, 0.40, -dot(big, V.xy) / vh) * (0.85 + 0.15 * turned);      // (whether the WAVE's face looks at the eye, not each ripple on it: every ripple that looked away was a dark blot with a hard edge)
#endif
#ifdef WHITE_WATER
		up_ = max(up_, ww_w * smoothstep(0.4, 4.2, wh));      // a wave that is about to fall is thin at its top: that is where the light comes through
#endif
		glow += gale * sea_crest_glow * sf_daylight() * (0.030 + 0.22 * up_ * up_ * turned) / PI * exp(-water_a * mix(9.0, 2.5, up_)) * vec3(0.95, 1.05, 0.88) * (1.0 - R) * (1.0 - fo.foam);
	}
#ifdef WHITE_VEIL
	// 0.20.0 (29 Dec; Gary: "Add layers. Color.", "Underwater crest glow", "Surpass sea of thieves"): the light inside a crest, as one thing in place of the two above. A wave is a lens of water that thins toward its top: sun and sky come in at its back and
	// leave at its face, and what is left of them is what the water in between lets through: at two metres green, at seven deep blue, below nothing (look/white_water ww_through: the sea seen from below asks the same)
	glow = mix(1.15, 1.45, sf_clear()) * sea_crest_glow * ww_through(still, -V, Ls, water_sun_lux * step(0.0, water_sun_air.y), sf_sky_lux()) * (1.0 - R) * (1.0 - fo.foam);
	if (gale > 0.0) { vec2 rip = texture(sea_deriv, vec3(still / sea_patch.x, 0.0)).xy + texture(sea_deriv, vec3(still / sea_patch.y, 1.0)).xy + N.xy / max(N.z, 0.2); glow *= clamp(1.0 + 2.2 * dot(rip, Ls.xy) / max(length(Ls.xy), 1e-3), 0.45, 1.9); }      // (0.22.0: it leaves through a rippled face, and each ripple turns it: without them lit water was a flat teal)
#endif
	// the foam lies opaque over the water (the mirror and the view through both give way to it); the bubble cloud
	// under and behind a whitecap adds its turquoise to the water
	// the mirror and the sun's glint (sea speed thread, 6 Dec: worked out here, after the march, the floor and the water's own
	// light, not before them: the same sums, but none of their values is held through the march, which keeps the shader smaller)
	vec3 Rd0 = reflect(-V, N);                            // the mirror ray of the drawn facet (the sun's glint)
	vec3 Rd = normalize(Rd0 + vec3(0.0, 0.0, sea_horizon_lift * 1.414 * sv));   // the mean mirrored ray from higher sky (1.414: as before the per-axis sigma; art lever)
	vec3 refl = (sea_prof & 256) == 0 ? sky_dome_rough(sea_gdt(Rd), sea_gdt(Rd0), sea_horizon_lift * sv) : vec3(water_sky_nits);   // profiling 256: no sky dome
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
	// 0.18.0 (29 Dec; Gary: "faint black thin hairlines"): the storm sky has dark bands of cloud, and each lay mirrored on the near water as a thin dark ring, clean as on a pond. A gale roughens every hand's width of the water: it mirrors no band, only
	// how the sky brightens upward (the closed sky's own law, CIE). In the everyday sea's program this line is not
#ifdef WHITE_VEIL
	// (0.20.0: that gave every sky the same grey mirror. A rough patch gathers the sky from a tall strip over its mirrored ray: thin bands are gone in it, the warm side under a low sun and the dark deck overhead stay)
	refl = mix(refl, 0.40 * sky_dome_nits(sea_gdt(normalize(vec3(Rd.xy, max(Rd.z, 0.0) + 0.05)))) + 0.35 * sky_dome_nits(sea_gdt(normalize(vec3(Rd.xy, max(Rd.z, 0.0) + 0.20)))) + 0.25 * sky_dome_nits(sea_gdt(normalize(vec3(Rd.xy, max(Rd.z, 0.0) + 0.50)))), 0.6 * gale);
#else
	refl = mix(refl, sf_sky_lux() / PI * 0.43 * (1.0 + 2.0 * max(Rd.z, 0.0)), 0.85 * gale);
#endif
#endif
#ifdef WHITE_VEIL
	refl *= mix(vec3(1.0), vec3(0.94, 1.00, 0.93), sf_clear());      // (2 Jan; Gary: "color. Sea of thieves.", then "Should the water be teal": not all of it. The open sea is deep blue; turquoise is what light does in a thin crest and in water full of air, and it only glows beside blue)
#endif
	refl *= mix(1.0, 1.0 + 0.8 * smoothstep(0.02, 0.30, Rd.z), gale);      // (0.14.0: a closed sky is brightest overhead, three times its horizon; ours is painted dark there for the mood. As the foam, SF_STORM_SKY: the backs of the waves have to stand out from their faces)
	// 0.15.0 (28 Dec; Gary: "the foam/crests seem to be wobbly/jiggly"): a steep back of a wave mirrors what lies below the horizon, and there is no sky there but the next wave: dark water with a little of the sky in it. It got the horizon's
	// own light, the brightest there is, so every such face was a pale spot or a ring with a hard edge that swam about on the dark sea like a drop of quicksilver. How much of the mirror looks down: the facets' own spread (sv) round the ray
	float all_ = sqrt(0.5 * (dot(sea_mom_x + sea_mom_y, vec4(1.0)) + sea_mom_r.x + sea_mom_r.y)), down = windy * (1.0 - smoothstep(-1.5 * sv, 1.5 * sv + 1.2 * max(all_ - sv, 0.0), Rd.z));      // (all_: how steep the whole sea is. A ray that leaves it flatter than that soon meets a crest)
	if (down > 0.0) refl = mix(refl, under / max(water_exposure, 1e-6) + 0.20 * sky_dome_nits(sea_gdt(normalize(vec3(Rd.xy, 0.5)))), down);
	// the sun's glint
	float ang = sqrt(max(2.0 * (1.0 - dot(Rd0, Ls)), 0.0));
	float sigs = 0.25 * pow(0.0046514 * sun_size, 2.0);
	float sig0sq = sigs + 2.0 * max(S.z, 1e-5);
	// 0.11.2 (found chasing Gary's dotted outlines, 28 Nov): the pixel's spread of reflected directions is the change of the
	// reflected VECTOR across it, not of its angle to the sun: that angle has its minimum at the glint's centre, so
	// fwidth(ang) went to 0 there, the sharp disc's width with it, and each glint drew as a bright ring with a dark middle
	float rw = max(length(dFdx(Rd0)), length(dFdy(Rd0)));
	float sig2 = max(sig0sq, pow(1.5 * rw, 2.0));
	float up = step(0.0, water_sun_air.y);
	vec3 sun_c = up * vec3(1.0, 0.97, 0.9) * water_sun_in * water_sun_lux;      // (water_sun_in: gold from a low sun, blue from the moon, as below the water; it was one warm white at every hour)
	vec3 g_mean = sun_c / (6.2831853 * sig2) * exp(-0.5 * ang * ang / sig2);   // the glitter's average over the facets
	// 0.16.0 (29 Dec): the moon's path. A round lobe about the mirrored ray lies on the sea as a round blob; seen flat, a facet tilted sideways hardly turns its ray, so the real thing is one tall narrow column under the moon. Its brightness
	// from the slope a facet needs to show the moon (half way between eye and moon) and the share of facets that have it (Cox and Munk; with more steep ones than a bell curve has, as on the real sea, so the path thins out into stray sparks and does not stop at an edge). By night only: the picked day keeps its sparkle
#ifdef WHITE_VEIL
	float gate_ = 0.0; const float path_ = 1.0;      // (0.20.0: a low sun over a rough sea lays the same path, broad and torn, from the horizon to the eye)
#else
	const float path_ = 0.0;
#endif
	float s2p = 1.6e-3;
	if (max(sea_glint_soft, path_) > 0.0) {
		vec3 hv = normalize(V + Ls); vec2 dz = hv.xy / max(hv.z, 0.05) - N.xy / max(N.z, 0.05); vec2 nw = fwidth(N.xy);
#ifdef WHITE_VEIL
		gate_ = exp(-0.5 * dot(dz, dz) / 0.028); vec2 calm_ = mix(N.xy / max(N.z, 0.05), -(texture(sea_deriv, vec3(still / sea_patch.x, 0.0)).xy + texture(sea_deriv, vec3(still / sea_patch.y, 1.0)).xy), 0.0); dz = hv.xy / max(hv.z, 0.05) - calm_; nw *= 0.25;      // (0.22.0; the sun lies on the WAVE as a soft shine; what its ripples do with it are the sparks below. Each ripple with a shine of its own was crumpled foil)
#endif
#ifdef WHITE_VEIL
		float s2 = 0.5 * max(S.z, 1e-5) + 0.5 * dot(nw, nw) + 0.0035;
#else
		float s2 = 0.5 * max(S.z, 1e-5) + sigs * 0.25 + 0.5 * dot(nw, nw) + 1.6e-3;
#endif
		g_mean = mix(g_mean, sun_c * path_law(dz, s2, hv.z, V.z, sv), max(smoothstep(0.0, 0.3, sea_glint_soft), path_));
		s2p = s2;
	}
	// 0.5.0: the glitter sparkles (the tank v98/v129/v157/v166 moon sparkle, run for the sun by day; there Unreal's own
	// per-pixel glint sparkled): near, the facets too small to draw that tilt just right flash the sun back as sharp
	// points (35 cm cells, each its own tilt, within 1.5 deg of the sun), with the drawn waves' own sharp reflection of
	// the disc; far off, where a pixel holds many cells, the average path broken into twinkling 1 px points, its mean
	// kept. Was one smooth lobe everywhere: a blurry white sheet under the sun.
	if ((sea_prof & 64) != 0) refl += g_mean; else {   // profiling 64: no sparkle
	vec2 ms_p = still / 0.35;
	vec2 ms_c = floor(ms_p);
	float ms_h1 = fract(sin(dot(ms_c, vec2(12.9898, 78.233))) * 43758.5453);
	float ms_h2 = fract(sin(dot(ms_c, vec2(39.3468, 11.135))) * 24634.6345);
	vec3 ms_n = normalize(N + vec3(ms_h1 - 0.5, ms_h2 - 0.5, 0.0) * 2.0 * max(sv, 0.02));
	float ms_hit = smoothstep(0.99965732, 0.99965732 + 0.00015, dot(reflect(-V, ms_n), Ls));   // cos 1.5 deg
	vec2 ms_fw = fwidth(ms_p);
	float ms_fr = max(ms_fw.x, ms_fw.y);                   // cells per pixel
	float ms_px = max(ms_fr, 1.0);
	float ms_far = smoothstep(0.5, 2.0, ms_fr);
	vec3 g_pts = sun_c / (PI * 6.854e-4) / (ms_px * ms_px) * ms_hit * fresnel_air(clamp(dot(ms_n, V), 1e-3, 1.0)) / max(R, 1e-3);
	float sig2s = max(max(sigs, pow(1.5 * rw, 2.0)), 0.0036 * sea_glint_soft * sea_glint_soft);
	vec3 g_disc = sun_c / (6.2831853 * sig2s) * exp(-0.5 * ang * ang / sig2s);   // the drawn facets' own sharp sun
	vec2 tw_jx = dFdx(ms_p), tw_jy = dFdy(ms_p);
#ifdef WHITE_VEIL
	vec2 tw_l2 = log2(max(max(abs(tw_jx), abs(tw_jy)) * 7.0, vec2(0.02)));      // (sparks as small near the eye as far off: a pixel or two, some seven apart at the least)
#else
	vec2 tw_l2 = log2(max(max(abs(tw_jx), abs(tw_jy)) * 3.0, vec2(1.0)));
#endif
	float tw_l = max(tw_l2.x, tw_l2.y);
	float tw_f = tw_l - floor(tw_l);
	float tw = 0.0;
	for (int tq = 0; tq < 2; tq++) {
		vec2 tw_lv = floor(tw_l2) + float(tq);
		vec2 tw_s = exp2(tw_lv);
		vec2 tw_cc = ms_p / tw_s;
		vec2 tw_i = floor(tw_cc);
		float tw_h1 = fract(sin(dot(tw_i + tw_lv * 17.0, vec2(41.3, 289.1))) * 43758.5453);
		float tw_h2 = fract(tw_h1 * 37.71 + 0.31);
		float tw_h3 = fract(tw_h1 * 91.37 + 0.77);
		vec2 tw_h4 = fract(tw_h1 * vec2(13.17, 7.73) + 0.43);
		float tw_fp = fract(TIME / (1.0 + 2.0 * tw_h2) + tw_h3 * 7.0);
		float tw_pu = smoothstep(0.0, 0.1, tw_fp) * (1.0 - smoothstep(0.1, 0.5, tw_fp));
		vec2 tw_d = tw_i + 0.25 + 0.5 * tw_h4 - tw_cc;     // to the point, in cells
		vec2 tw_ax = tw_jx / tw_s, tw_ay = tw_jy / tw_s;
		float tw_det = tw_ax.x * tw_ay.y - tw_ax.y * tw_ay.x;
		float tw_dt = abs(tw_det) > 1e-12 ? tw_det : 1e-12;
		vec2 tw_px = vec2(tw_ay.y * tw_d.x - tw_ay.x * tw_d.y, tw_ax.x * tw_d.y - tw_ax.y * tw_d.x) / tw_dt;
		float tw_dot = clamp(1.0 - length(tw_px), 0.0, 1.0);
		float tw_nm = min(1.0 / max(1.047 * abs(tw_dt), 1e-6), 12.0);
#ifdef WHITE_VEIL
		tw += (tq == 0 ? 1.0 - tw_f : tw_f) * step(tw_h1, 0.30) * tw_pu * smoothstep(0.0, 0.7, clamp(1.0 - (0.60 + 0.5 * tw_h2) * length(tw_px), 0.0, 1.0));
#else
		tw += (tq == 0 ? 1.0 - tw_f : tw_f) * step(tw_h1 * 2.0, 1.0) * tw_pu * tw_dot * tw_nm / (0.5 * 0.3);
#endif
	}
	float tw_m = mix(1.0, tw, 0.6);
	vec3 g_all = mix(mix(g_disc + g_pts, g_mean, sea_glint_soft), g_mean * tw_m, ms_far) * sea_sparkle + g_mean * (1.0 - sea_sparkle);
	// the night eye stands so wide open that every flake went far over the film's white and lost its colour: by night a flake nears GLINT_TOP and no more, its hue kept
#ifdef WHITE_VEIL
	g_all = 0.20 * vec3(1.0, 0.95, 0.86) * g_mean + 6.0 * g_mean * tw * gate_ * gate_ * sea_sparkle; refl *= mix(vec3(1.0), vec3(0.95, 1.02, 0.84), gale * clear_);      // (small sparks on a soft shine: every ripple was a white flake with a hard edge)
#endif
#ifdef SEA_WAKES
	{ float film_ = grain_film(wi.xy); g_all *= 1.0 - 0.9 * film_; refl *= 1.0 - 0.85 * film_; }      // (0.15.1: a skin of bubbles breaks the sky's mirror too: in the evening the bright sky glared through her foam)
#endif
	refl += g_all / (1.0 + sea_glint_soft * dot(g_all, vec3(0.2126, 0.7152, 0.0722)) * R * water_exposure / GLINT_TOP);
#ifndef WHITE_VEIL      // (a storm's sky is closed: no moon)
	// the other moon's own path, in the colour of its face (Gary, 30 Dec: "You mentioned the warm moon needs its own light too"). A bank of cloud before it takes its share: how much of the disc is free, at three heights
	if (sky_mood_on > 0.0 && sky_moon2.w > 0.0) {
		// puffs of wind roughen the water in patches some ten metres long: the path swells and thins as it crosses them. Without them its far end stood there like a beam
		vec2 pw = still + TIME * vec2(0.5, 0.35); float puff = sin(pw.x * 0.41 + 1.7 * sin(pw.y * 0.23)) * sin(pw.y * 0.67 + 1.3 * sin(pw.x * 0.19)) + 0.5 * sin(pw.x * 1.13 + 1.1 * sin(pw.y * 0.71)) * sin(pw.y * 1.57);
		// a moon is no point (Gary, 30 Dec: "Should the patch be that thin"): water mirrors it as wide as it stands in the sky, and the ripples fray that further. Each spot takes the part of the disc that its facet looks at, sideways;
		// a round disc has most of its light in the middle and none at its sides (aside: 0 in the middle, 1 at its edge)
		vec3 d2 = sky_moon2.xyz, l2 = sea_isl(d2); vec2 side = normalize(vec2(-l2.y, l2.x)); puff *= 1.0 - smoothstep(3.0, 16.0, ms_fr); float off = dot(side, Rd0.xy) / max(length(Rd0.xy), 1e-3) + 0.3 * sky_moon2_c.w * puff, aside = off / (1.15 * sky_moon2_c.w); l2.xy += side * clamp(off, -sky_moon2_c.w, sky_moon2_c.w);
		vec3 h2 = normalize(V + l2); float s22 = s2p * exp2(0.7 * puff);
		vec3 g2 = sky_moon2_c.rgb * sky_moon2.w * path_law(h2.xy / max(h2.z, 0.05) - N.xy / max(N.z, 0.05), s22, h2.z, V.z, sv) * mix(1.0, tw_m, ms_far) * (sky_clouds(d2 + vec3(0.0, 0.028, 0.0)).a + sky_clouds(d2).a + sky_clouds(d2 - vec3(0.0, 0.028, 0.0)).a) / 3.0 * mix(0.15, 1.0, smoothstep(0.0, 0.075, V.z));      // (last: it rises out of the damp air, no blunt end on the horizon)
		refl += (mix(0.03, 1.0, pow(max(1.0 - aside * aside, 0.0), 1.3)) + vec3(0.86, 0.50, 2.6) * 0.34 * exp(-0.30 * aside * aside)) * g2 / (1.0 + dot(g2, vec3(0.2126, 0.7152, 0.0722)) * R * water_exposure / (2.2 * GLINT_TOP));      // (more than the cool path may shine: dim, the night eye turns gold into grey; its skirt is rose and violet and lies over the cool path's side, so the two melt into each other: look/sky_map.glsl, melt())
	}
#endif
	}
	glow *= 1.0 - wsc * exp(-2.2 * th);      // (the light inside a crest comes out of water: where a leg or a hull lies right under the top there is little of it)
	vec3 plume_ = sea_foam_plume_nits(fo, R);
	if (cab_ >= 0.0) ALBEDO = under * (1.0 - 0.6 * fo.plume) + plume_ * water_exposure; else {      // (behind the glass no waves, no foam, no mirror; but the air that the hull has beaten into the water round it is seen from in here as well: without it the ball's wall stood as a flat dark blue disc in pale water)
	ALBEDO = (R * refl * water_exposure + (1.0 - R) * under) * (1.0 - fo.foam)
#ifdef WHITE_WATER
		* mix(1.0, 0.30 + 0.70 * see, ww_w) + (sea_foam_top_nits(fo, mix(N, Nf, fo.body.w)) * mix(1.0, (0.18 + 0.95 * mix(see, 1.0, 0.45 * fo.foam)) * (0.60 + 0.40 * max(Nf.z, -0.2)) * mix(1.0, 1.12 * fo.body.z / (1.0 - 0.45 * (1.0 - fo.body.z)), fo.body.w), ww_w) + plume_ * (1.0 + 1.6 * fo.milk) + sf_alive(fo) + glow) * water_exposure;      // (see: how much of the sky this spot sees. White water is a body with light on it, dark under the lip; in its creases its own white walls light each other, a crease was a thin black line)
#elif defined(WHITE_HOLE)
		+ (sea_foam_top_nits(fo, mix(N, Nf, fo.body.w)) * mix(1.0, 1.13 * (0.60 + 0.40 * max(Nf.z, -0.2)) * 1.12 * fo.body.z / (1.0 - 0.45 * (1.0 - fo.body.z)), fo.body.w) + plume_ * 0.7 + sf_alive(fo) + glow) * water_exposure;
#elif defined(SEA_WAKES)
		+ (sea_foam_top_nits(fo, mix(N, Nf, fo.body.w)) * mix(1.0, 1.13 * (0.60 + 0.40 * max(Nf.z, -0.2)) * 1.12 * fo.body.z / (1.0 - 0.45 * (1.0 - fo.body.z)), fo.body.w) + plume_ * 2.6 + sf_alive(fo) + glow) * water_exposure;
#else
		+ (sea_foam_top_nits(fo, N) + plume_ + sf_alive(fo) + glow) * water_exposure;
#endif
	ALBEDO += wsc * air * 0.30 * exp(-th * 38.0) * (1.0 - clamp(fo.foam, 0.0, 1.0)) * water_sky_nits * water_exposure;      // the water climbs a hand's breadth of skin and its lip shines: one thin bright line where it meets a hull, a rock, a leg
	ALBEDO += rain_k.x * 0.07 * water_sky_nits * water_exposure * (1.0 - clamp(fo.foam, 0.0, 1.0)) * (1.0 - wsc * exp(-3.0 * th));      // rain beats small bubbles into the top hand's width and throws up crowns too fine to see: the sea goes paler and matt
	}
	// 0.8.1: art direction: the last half degree of sea under the horizon melts into the sky's horizon (look/sky does the
	// same past the far plane). Physically the far sea sits a little darker than the haze above it, and beyond the reef
	// the deep's own blue made that a thin dark band a few pixels high, which read as a seam (Gary 28 Nov playtest)
	// 0.14.0: "far" is told by the level sea there, not by this wave: a crest that stands up against the sky is near, and it was painted over with the sky (a ship behind it hung in the air). On a level sea the same as before
	vec2 hv = wi.xy - cam.xy; float stands = wi.z - water_y + dot(hv, hv) / (2.0 * SEA_CURVE_M) * sea_bends(cam.z - water_y);
	// (29 Dec, seen from high up: the edge lies lower the higher the eye, with a wider rim of haze. An eye up to 2 m over the sea sees it as before)
	float low = max(sqrt(2.0 * max(cam.z - water_y, 0.0) / SEA_CURVE_M) - 0.0045, 0.0);
	float melt = sea_horizon_melt * (1.0 - smoothstep(0.0, 0.012 + 0.15 * low, max(V.z - low + max(stands, 0.0) / max(length(cam - wi), 1.0), 0.004 * sea_wind.z * sea_wind.z / max(length(cam - wi), 1.0))));      // (an eye in a trough is under the level: the waves round it are not far off for that. The last term: a third of the waves' height in this wind, .02 m on the lagoon, 3.7 in a storm)
	// 0.18.0 (29 Dec; Gary: "atmosphere might be the missing piece/glue"): damp air lies on the sea and takes the light over the horizon; without it sea and sky were two cards with a knife's edge between
#ifdef WHITE_VEIL
	float salt_ = sky_mist + gale / 4000.0;      // (a gale fills the air over the sea with salt: the far waves go over into the light)
#else
	float salt_ = sky_mist;
#endif
	if (sky_mood_on > 0.0) melt = 1.0 - (1.0 - melt) * mix(1.0, exp(-length(cam - wi) * salt_), 0.9);
	if (melt > 0.0) {
		// by night the drawn sky is lifted and the finish takes the lift off again, off this strip too as far as it is sky (look/agx_post, the same sums; 29 Dec: a guess at what the finish does stood here, and left a pale row)
		vec3 hz = sky_dome_nits(sea_gdt(normalize(vec3(-V.xy, 0.0015))));
		ALBEDO = mix(ALBEDO, hz * water_exposure, melt) * pow(sea_melt_lift.x, melt);
	}
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
	if (spray_haze.x > 0.0) ALBEDO = mix(ALBEDO, spray_haze_open(spray_haze_nits(sf_daylight(), sf_sun_lux(), -dot(V, Ls), 0.25), sky_dome_nits(sea_gdt(normalize(vec3(-V.xy, 0.012)))), sf_daylight(), sf_sun_lux(), Ls.z) * water_exposure, spray_haze_share(spray_haze, spray_clock, max(cam.z - water_y, 0.0), -V, length(cam - wi), wi.xy, sea_wind.xy, true));
#endif
	ALBEDO = hot_probe_paint(ALBEDO, vec3(0.0, 1.0, 0.0));   // stress-shot switch (look/hot_probe), off in play
	}   // profiling: flat
}
