// Sea seen from above 0.11.9 (0.11.9, sea speed thread 6 Dec: the same shading, reordered so less is held through the march, one march copy; 0.11.8: the straight-view stand-in only off the screen and looking down; 0.11.7: the march reaches past the floor, not just to it; 0.11.6: the stand-in takes the floor's cover, looks past bodies; 0.11.5: the body fallback only looking steeply down; 0.11.4: the off-screen fallback is the straight view, for bodies only; 0.11.3: a hidden ray's stand-in mirrored across the edge, not one point per edge; 0.11.2: a glint's width from the spread of the reflected ray, not its angle to the sun; 0.11.1: a ray off the screen asked again with less bend; 0.11.0: the sun lights the wave faces; water surface thread; 0.9.0: the bent ray marched through the screen, every object alike; 0.10.0: it ends only on things under the water, no jitter): the lagoon's top side on the FFT sea (look/sea_waves.gdshaderinc).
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
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
#include "res://look/sea_bathy.gdshaderinc"
#include "res://look/sea_floor_map.gdshaderinc"
#include "res://look/sea_march.gdshaderinc"
global uniform float sea_refract_k;     // art lever: the ripples' share of the bend down through the surface (FftSea, AO_REFRACT_K)
global uniform vec4 sea_god;            // god rays on, frame mod 8, frames averaged (TAA / FSR 2 / MetalFX temporal) 1/0 (WorldRoot)
#include "res://look/hot_probe.gdshaderinc"
global uniform vec3 water_sun_air;
global uniform float water_sun_lux;
#include "res://look/sea_foam_shade.gdshaderinc"   // the whitecaps' look (after the lines above: it uses them)
global uniform float water_sky_nits;   // the clear sky as a uniform dome, nits (sky lux / pi)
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
global uniform float sea_sparkle;       // 1 = the sparkling glitter (0.5.0), 0 = one smooth lobe as before (FftSea, AO_SPARKLE)
global uniform float sea_crest_glow;    // art lever on the light through the crests (1 = the tank's; FftSea)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float nq = 32.0;
uniform float sun_size = 1.0;
uniform float sea_body_veil = 1.0;     // art lever (0.8.2; 0.9.0: 1 = the true path, Gary asked for physically correct): how much water a body under the surface is seen through, x the true path
uniform float sea_face_lit = 1.0;      // art lever (0.11.0): the sun on the wave faces (1 = physical, 0 = the level sea's light everywhere, as before)
uniform float sea_horizon_lift = 1.0;   // art lever: how far up the sky the rough sea's mean mirrored ray comes from (1 = as measured)
varying vec2 still;
varying vec3 wi;

void vertex() {
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec2 lp = vec2(VERTEX.x, -VERTEX.z);
	vec2 st;
	wi = sea_vertex_world(lp, cam, water_y, nq, st);
	still = st;
	VERTEX = sea_gdt(wi);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float fresnel_air(float ci) {          // unpolarised, air -> water, n 1.333
	float st2 = (1.0 - ci * ci) / 1.776889;
	float ct = sqrt(max(1.0 - st2, 0.0));
	float rs = (ci - 1.333 * ct) / (ci + 1.333 * ct);
	float rp = (1.333 * ci - ct) / (1.333 * ci + ct);
	return 0.5 * (rs * rs + rp * rp);
}

void fragment() {
	if ((sea_prof & 1) != 0) { ALBEDO = vec3(0.004, 0.02, 0.05) * water_sky_nits * water_exposure; } else {   // profiling: flat (the whole shading below is the else branch)
	vec3 cam = sea_isl(CAMERA_POSITION_WORLD);
	vec3 sj0, sj1; vec2 sjl;
	vec2 s01; vec3 S = sea_slope_j(wi.xy, still, wi, cam, 0.0, sj0, sj1, sjl, s01);   // + cascades 0-1's squeeze for the foam (sea speed thread)
	vec3 V = normalize(cam - wi);                          // toward the eye (island)
	vec3 N = normalize(vec3(-S.x, -S.y, 1.0));
	vec3 Nw = N;                                           // the drawn wave facet (before the foam's relief and the edge-on lean)
	// the whitecaps (tank v374 foam look): the foam map drawn as lace and streaks; its 2 cm relief tilts the normal
	SeaFoam fo = sea_foam_read_j(still, wi, cam, nq, TIME, sj0, sj1, sjl);
	N = sea_foam_bump(N, fo.foam, still);
	N = normalize(N + vec3(0.0, 0.0, 2.0 * clamp((0.05 - dot(N, V)) / 0.05, 0.0, 1.0)));   // open water v144
	float ci = clamp(dot(N, V), 1e-3, 1.0);
	// 0.3.0: the waves too small to draw still tilt the mirror (S.z, their slope variance, grows with distance): averaged
	// over them the Fresnel never reaches 1 at the horizon and the mean reflected ray comes from higher, bluer sky
	// (Bruneton, Neyret & Holzschuch 2010, meanFresnel; as a ratio to the smooth case so the near sea is unchanged)
	// 0.8.0: Bruneton's sigma is the slope spread along the view (one axis); S.z sums both axes, so half of it (the sea is
	// near isotropic). Was the sum: the horizon's mirror ran ~0.4 where it should be ~0.55 (waterline thread, 28 Nov)
	float sv = sqrt(0.5 * max(S.z, 0.0));
	float R = fresnel_air(ci) * (pow(1.0 - ci, 5.0 * exp(-2.69 * sv)) / (1.0 + 22.7 * pow(sv, 1.5))) / max(pow(1.0 - ci, 5.0), 1e-6);
	R = min(R, fresnel_air(ci));
	vec3 Ls = sea_isl(normalize(water_sun_air));
	// through the surface: the true bend
	// 0.11.2 art lever (Gary 28 Nov 23:39: "too noisy", fish shattered from above): the view down through the surface bends
	// by sea_refract_k of the drawn ripples' tilt (1 = the true bend). At the lagoon's 2.5 m/s the true bend breaks a
	// trevally into fragments; the waves, glints, caustics and the reflection keep the full slope
	vec3 T = refract(-V, normalize(mix(vec3(0.0, 0.0, 1.0), N, sea_refract_k)), 1.0 / 1.333);   // down into the water
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	vec3 qg = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;   // what the straight view meets (Godot)
	vec3 q = sea_isl(qg);
	float h = clamp(wi.z - q.z, 0.0, 60.0);                // its depth under this bit of surface
	vec2 tl = T.xy / max(-T.z, 0.05);                       // m along per m down
	vec3 c = water_a + water_b;
	// the landing without the screen: the bent ray marched down through the floor map's heightfield to its top (0.9.0: 5
	// steps and the crossing; the old damped fixed point collapsed at walls), past it the floor beyond (sea_bathy). `wall`:
	// the ray entered the heightfield through its side (a rock), not through open floor
	// 0.10.0: the search reaches the floor under this point, not the depth of whatever the straight view meets: with her arm
	// 30 cm down it stopped at 1.3 m, mid-water, and the screen's picture "there" was her body again (the torn second copy
	// of her arms in the low view)
	float tf = (max(h, wi.z - floor_top(wi.xy)) + 1.0) / max(-T.z, 0.05);
	if ((sea_prof & 2048) == 0) {   // profiling 2048: no floor search
		float tm = min(tf, 40.0), tp = 0.0, gp = wi.z - floor_top(wi.xy);
		for (int k = 1; k <= 5; k++) {
			float t = tm * float(k) / 5.0;
			vec3 p = wi + T * t;
			float g = p.z - floor_top(p.xy);
			if (g <= 0.0) { tf = mix(tp, t, clamp(gp / max(gp - g, 1e-3), 0.0, 1.0)); break; }
			tp = t; gp = g;
		}
	}
	float Hg = max(tf * max(-T.z, 0.05), 0.0);
	// 0.9.0 (Gary 28 Nov: "a root fix, physically correct for all object underwater, not just a patch fix for player
	// model"): the bent ray is marched through the screen's depth (look/sea_march.gdshaderinc) to whatever it meets, the
	// same for sand, rock, grass, her and every fish: each is seen where the waves bend it, and moves as they move. Gone
	// with it: the straight-depth shift and its fixed-point pass (0.7.0), the refusal of nearer samples (0.8.1), and the
	// movers' capped wiggle and occlusion rule (0.8.2); those patched cases are what a march does by itself
	vec2 uvh = SCREEN_UV;
	vec3 occ = vec3(0.0);
	float th = 0.0;
	float fbw = 1.0;                                        // 0.11.5: the share of a fallback hit (1 = the bent march's own)
	// 0.11.7 (water thread, 4 Dec, the streamed island from 30 m: dark hard-edged patches across the lagoon): the march reaches
	// half again past the deeper of the two floor depths it knows (h: the straight view's, at a point up to 3x the depth further
	// on; Hg: the floor map's, or past it the coarse world depth map). It reached 1 m past: where the sand dips toward the eye
	// (rolling lagoon floor) the bent ray stopped above it, found nothing and drew the dark floor beyond
	float tmax = clamp((1.5 * max(Hg, h) + 1.5) / max(-T.z, 0.05), 1.0, 40.0);
	if (V.z > 0.03 && depth > 1e-7 && (sea_prof & 8) == 0) {
		// steps by the ray's length on the screen (4 px each, 3..12); one that moves under 1.5 px is the straight view
		vec4 ce = PROJECTION_MATRIX * VIEW_MATRIX * vec4(sea_gdt(wi + T * tmax), 1.0);
		float span = ce.w > 1e-4 ? length((ce.xy / ce.w * 0.5 + 0.5 - SCREEN_UV) * VIEWPORT_SIZE) : 1e3;
		if (span < 1.5) th = h / max(-T.z, 0.05);
		else {
			// 0.10.0: deterministic steps (no per-frame jitter: TAA can't resolve it on a surface without motion vectors);
			// hits only on what is under the water (sea_march 0.3.0), within the local wave height of this point's level
			// 0.11.1 (fish school thread's find, 28 Nov: fish under the lens vanished): looking down from close, the bent ray
			// is steeper than the straight one and its landing falls below the screen's edge, where the screen holds nothing.
			// 0.11.4 (look thread 28 Nov: her body under the surface in stacked bands in the low view): 0.11.1 asked again with
			// two fixed lesser bends (half, then none), so neighbouring pixels cut her into bands, each at another offset, and
			// easing the bend toward the edge instead drew the sand out into streaks (from a low view nearly every floor ray
			// lands far below the screen). Now one fallback, the straight view, and only for what the static floor can't
			// show: a hit on something standing clear of the floor (her, a fish). The floor itself keeps the static floor
			// sea speed thread, 6 Dec: the bent ray and the straight-view fallback share one march in a loop (one copy of
			// sea_march in the shader instead of two; the same two calls, in the same order). The count is read from sea_prof
			// (always 0 in play) so the compiler can't unroll it back into two copies
			vec2 uv0 = vec2(0.0);
			float t0 = 0.0;
			vec3 md = T;
			float mt = tmax;
			bool again = false;
			for (int mp = 0; mp < 2 + min(sea_prof, 0); mp++) {
				float tr = sea_march(wi, md, mt, clamp(int(span / 4.0), 3, 12), 0.5, PROJECTION_MATRIX * VIEW_MATRIX, INV_PROJECTION_MATRIX, depth_tex, cam, 1.0, 0.03 + 2.0 * sea_crest_sd, uvh, occ);
				if (mp == 1) { t0 = tr; break; }
				th = tr;
				if (th > 0.0 || occ.z > 0.0) break;
				uv0 = uvh;
				md = -V;
				mt = clamp((max(Hg, h) + 1.0) / max(V.z, 0.05), 1.0, 40.0);
				again = true;
			}
			if (again) {
				vec3 p0 = wi - V * t0;
				// 0.11.5 (look thread 29 Nov: in the low view her legs then hung on long and clear under the bent torso): the
				// straight view stands in for the bent ray only looking steeply down, where the two nearly agree (fish under
				// the lens). From low, what lies under the water truly reads shallower and the screen can't show it there:
				// the static floor stays, as before 0.11.1. Blended over the view's steepness, so no line across the screen
				fbw = smoothstep(0.6, 0.85, V.z);
				if (t0 > 0.0 && p0.z - floor_top(p0.xy) > 0.08 && fbw > 0.0) th = t0 * max(V.z, 0.05) / max(-T.z, 0.05);   // as a distance along T to the same depth
				else { th = 0.0; uvh = uv0; occ = vec3(0.0); }
			}
		}
	}
	// 0.10.0: a ray that went behind something and stayed hidden meets what the screen can't show: the underwater scene a
	// few pixels back from where it went behind stands in (sea_march's occ), at the floor's depth there
	// 0.11.3 (Mac proof 28 Nov: long stretched streaks of grass and sand among the fish, from above): every pixel whose ray
	// went behind the same edge took that one stand-in point, so a fish's edge was drawn out into a streak along the rays.
	// Now each takes its own: the landing it can't see, mirrored back across the edge onto the scene in front of it
	// (distinct rays, distinct points; the mirror stays on the near side, on the underwater scene the ray left)
	if (th <= 0.0 && occ.z > 0.0) {
		vec4 lq = PROJECTION_MATRIX * VIEW_MATRIX * vec4(sea_gdt(wi + T * tf), 1.0);
		vec2 lu = lq.w > 1e-4 ? lq.xy / lq.w * 0.5 + 0.5 : occ.xy;
		th = 0.0;
		// only the floor stands in for the floor: a mirrored point on something standing clear of it (the next fish, her)
		// would be a ghost copy. 0.11.6 (360 proof, 29 Nov: a pale ghost of her arms on the grass from overhead): the
		// floor's cover counts as floor (seagrass stands ~0.5 m: the old 0.25 m test threw it out and drew bare sand
		// there), and a point on her or a fish is looked past, twice and three times as far back, before the floor
		// without the screen draws (th 0)
		for (int mk = 1; mk <= 3 && th <= 0.0; mk++) {
			vec2 um = clamp(occ.xy + (occ.xy - lu) * float(mk), vec2(0.0), vec2(1.0));
			float dm = textureLod(depth_tex, um, 0.0).r;
			vec4 vm = INV_PROJECTION_MATRIX * vec4(um * 2.0 - 1.0, dm, 1.0);
			vec3 sm = sea_isl((INV_VIEW_MATRIX * vec4(vm.xyz / vm.w, 1.0)).xyz);
			if (dm > 1e-7 && sm.z - floor_top(sm.xy) <= 0.7) { uvh = um; th = max(tf, occ.z); }
		}
	}
	float hsc = th * max(-T.z, 0.0);                        // the depth of what the ray meets
	vec3 ph = wi + T * th;
	// art lever (sea_body_veil, 1 = the true path): a thing standing clear above the floor map is seen through this much more water
	float body = th > 0.0 ? smoothstep(0.08, 0.30, ph.z - floor_top(ph.xy)) : 0.0;
	vec3 scene = textureLod(screen_tex, uvh, 0.0).rgb;
	float edge = min(min(uvh.x, 1.0 - uvh.x), min(uvh.y, 1.0 - uvh.y));
	float wsc = th > 0.0 ? smoothstep(0.03, 0.12, V.z) * smoothstep(0.0, 0.03, edge) * fbw : 0.0;
	vec3 under = vec3(0.0);
	if (wsc < 1.0 && (sea_prof & 128) != 0) under = vec3(0.01) * water_exposure;   // profiling 128: no static floor
	else if (wsc < 1.0) {
		// where the march found nothing the screen can show (off the screen, ran out): the static floor: the screen's own
		// picture of the landing where the eye sees that very spot, else the floor map's light with the light net, else
		// the floor beyond's sand at that depth
		vec3 lw = wi + T * tf;
		{
			vec4 lc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(sea_gdt(lw), 1.0);
			vec2 luv = lc.xy / lc.w * 0.5 + 0.5;
			vec3 fl = vec3(-1.0);
			bool lon = lc.w > 0.0 && all(greaterThan(luv, vec2(0.002))) && all(lessThan(luv, vec2(0.998)));
			if (lon) {
				float dl = textureLod(depth_tex, luv, 0.0).r;
				vec4 vl = INV_PROJECTION_MATRIX * vec4(luv * 2.0 - 1.0, dl, 1.0);
				vec3 sl = sea_isl((INV_VIEW_MATRIX * vec4(vl.xyz / vl.w, 1.0)).xyz);
				if (dl > 1e-7 && distance(sl, lw) < 0.3 + 0.01 * distance(cam, lw)) fl = textureLod(screen_tex, luv, 0.0).rgb / max(water_exposure, 1e-12);
			}
			// 0.11.7 (water thread, 4 Dec: bands down the picture's sides and along its bottom, from above): where the landing is
			// off the screen (the ray's end falls past the picture's edge), the floor the straight view meets on this very pixel
			// stands in, lit as the screen lit it, when it is floor (not her, not a fish: those stay out, as 0.11.6). The floor map's
			// and the floor beyond's light are other estimates of the same sand and read as darker bands beside the screen's own.
			// 0.11.8 (look check LC1, 5 Dec: in Gary's low waterline view the meadow under the surface turned to sand and her legs
			// were drawn there): only off the screen, and only looking down (blended in over the view's steepness, as 0.11.5): from
			// low, the straight view's pixel is a different spot (far floor, her legs) and the static floor stays, as before
			vec3 fs = vec3(0.0);
			float fsw = 0.0;
			float hs = h;
			if (fl.x < 0.0 && !lon && depth > 1e-7) {
				// what it shows must be floor, in the map or past it (the floor beyond, coarser: a wider allowance). 0.11.8: where this
				// pixel shows her or a fish (her legs hanging under the surface in the low view), the nearest floor beside it on the
				// same row stands in, looked for out to 8 % of the width each side; the floor map's light read as a dark green ghost
				// of her legs there (look check LC1, 5 Dec)
				for (int k = 0; k < 7 && fsw <= 0.0; k++) {
					float dx = k == 0 ? 0.0 : (((k & 1) == 1) ? 1.0 : -1.0) * 0.02 * float(1 << ((k - 1) / 2));
					vec2 us = vec2(clamp(SCREEN_UV.x + dx, 0.0, 1.0), SCREEN_UV.y);
					float ds = k == 0 ? depth : textureLod(depth_tex, us, 0.0).r;
					if (ds <= 1e-7) continue;
					vec4 vs = INV_PROJECTION_MATRIX * vec4(us * 2.0 - 1.0, ds, 1.0);
					vec3 qs = k == 0 ? q : sea_isl((INV_VIEW_MATRIX * vec4(vs.xyz / vs.w, 1.0)).xyz);
					vec2 fu = floor_uv(qs.xy);
					bool inmap = water_floor_org.w > 0.5 && all(greaterThan(fu, vec2(0.0))) && all(lessThan(fu, vec2(1.0)));
					if (qs.z - floor_top(qs.xy) <= (inmap ? 0.7 : 1.2) && qs.z < wi.z) {
						fs = textureLod(screen_tex, us, 0.0).rgb / max(water_exposure, 1e-12); fsw = smoothstep(0.2, 0.4, V.z);
						hs = clamp(wi.z - qs.z, 0.0, 60.0);
					}
				}
			}
			if (fl.x < 0.0 && fsw < 1.0) {
				fl = floor_light(lw.xy);
				if (fl.x >= 0.0) fl *= caustic_sun(sea_gdt(lw), Hg, water_sun_w, 0.05, TIME, 1.0);
			}
			if (fl.x < 0.0) fl = sea_bathy_sand(Hg);
			float Lg = min(min(Hg, 60.0) / max(-T.z, 0.05), 400.0);
			under = fl * exp(-c * Lg) + w_glow(sea_gdt(T), 0.0, Lg);
			if (fsw > 0.0) {
				float Ls = min(min(hs, 60.0) / max(-T.z, 0.05), 400.0);
				under = mix(under, fs * exp(-c * Ls) + w_glow(sea_gdt(T), 0.0, Ls), fsw);
			}
			under *= water_exposure;
		}
	}
	if (wsc > 0.0) {
		float Lp = min(th, 400.0) * mix(1.0, sea_body_veil, body);
		under = mix(under, scene * exp(-c * Lp) + w_glow(sea_gdt(T), 0.0, Lp) * water_exposure, wsc);
	}
	float H = mix(Hg, hsc, wsc);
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
	vec3 rrs0 = mix(water_rrs, max(water_rrs, water_rrs_deep), sea_bathy_ss(20.0, 120.0, H));
	vec3 rrs = mix(rrs0, rrs0.z * vec3(0.03, 0.55, 1.0), sea_open_teal) * sea_open_gain;
	under += rrs * Ed / 0.98 * (vec3(1.0) - exp(-(water_kd + water_ku) * H)) * water_exposure;
	}
	// 0.4.0: light through the crests (tank v374 SEA_SHADE, Gary's "subsurface scattering to catch the light from the
	// other side"): the sun shines into the back of a wave and comes out through its thin top toward you. hn: height
	// on the wind waves (cascades 1-2; 0 in the troughs, 1 on the highest crests); th: the light's path through the
	// top (m: thin at the top, longer on bigger waves). On faces turned toward you, most with the sun behind the wave;
	// inside, the light scatters toward you (water, particles, the bubbles of a breaking crest), and near the sun it
	// is also seen straight through the top (a soft lobe round the sun: the crest is a rough lens).
	float crest = 0.0;
	for (int k = 1; k <= 2; k++) crest += texture(sea_disp, vec3(still / sea_c_sel(sea_patch, k), float(k))).z;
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
	// the foam lies opaque over the water (the mirror and the view through both give way to it); the bubble cloud
	// under and behind a whitecap adds its turquoise to the water
	// the mirror and the sun's glint (sea speed thread, 6 Dec: worked out here, after the march, the floor and the water's own
	// light, not before them: the same sums, but none of their values is held through the march, which keeps the shader smaller)
	vec3 Rd0 = reflect(-V, N);                            // the mirror ray of the drawn facet (the sun's glint)
	vec3 Rd = normalize(Rd0 + vec3(0.0, 0.0, sea_horizon_lift * 1.414 * sv));   // the mean mirrored ray from higher sky (1.414: as before the per-axis sigma; art lever)
	vec3 refl = (sea_prof & 256) == 0 ? sky_dome_nits(sea_gdt(Rd)) : vec3(water_sky_nits);   // profiling 256: no sky dome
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
	vec3 sun_c = up * vec3(1.0, 0.97, 0.9) * water_sun_lux;
	vec3 g_mean = sun_c / (6.2831853 * sig2) * exp(-0.5 * ang * ang / sig2);   // the glitter's average over the facets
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
	float sig2s = max(sigs, pow(1.5 * rw, 2.0));
	vec3 g_disc = sun_c / (6.2831853 * sig2s) * exp(-0.5 * ang * ang / sig2s);   // the drawn facets' own sharp sun
	vec2 tw_jx = dFdx(ms_p), tw_jy = dFdy(ms_p);
	vec2 tw_l2 = log2(max(max(abs(tw_jx), abs(tw_jy)) * 3.0, vec2(1.0)));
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
		tw += (tq == 0 ? 1.0 - tw_f : tw_f) * step(tw_h1 * 2.0, 1.0) * tw_pu * tw_dot * tw_nm / (0.5 * 0.3);
	}
	float tw_m = mix(1.0, tw, 0.6);
	refl += mix(g_disc + g_pts, g_mean * tw_m, ms_far) * sea_sparkle + g_mean * (1.0 - sea_sparkle);
	}
	ALBEDO = (R * refl * water_exposure + (1.0 - R) * under) * (1.0 - fo.foam)
		+ (sea_foam_top_nits(fo, N) + sea_foam_plume_nits(fo, R) + glow) * water_exposure;
	// 0.8.1: art direction: the last half degree of sea under the horizon melts into the sky's horizon (look/sky does the
	// same past the far plane). Physically the far sea sits a little darker than the haze above it, and beyond the reef
	// the deep's own blue made that a thin dark band a few pixels high, which read as a seam (Gary 28 Nov playtest)
	float melt = sea_horizon_melt * (1.0 - smoothstep(0.0, 0.012, V.z));
	if (melt > 0.0) ALBEDO = mix(ALBEDO, sky_dome_nits(sea_gdt(normalize(vec3(-V.xy, 0.0015)))) * water_exposure, melt);
	ALBEDO = hot_probe_paint(ALBEDO, vec3(0.0, 1.0, 0.0));   // stress-shot switch (look/hot_probe), off in play
	}   // profiling: flat
}
