// Ground surface 0.3.0 (engine thread; 0.3.0 test level thread 28 Nov: WS_BAKED sand fields): the shared world material M_Ground_Blend (WorldSurface.ush GroundBlend, Textures thread,
// generated into look/world_surface.gdshaderinc by tools/ws_to_godot.py), lit through the ported lagoon water like the seabed.
// Locked art bible v1.6 colours come in as uniforms (look/world_textures.gd), tiles colour-free as in Unreal.
// Frame: the library works in the island frame (x east, y north, z up, metres); Godot (x, y, z) -> island (x, -z, y).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;
// WS_BAKED: the sand's fixed noise fields from textures baked once at load (adapters/godot/sand_bake.gd); sand_on = 0 = all procedural
#define WS_BAKED
uniform sampler2D sandA : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sandB : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sandC : filter_linear_mipmap_anisotropic, repeat_disable;   // hooks v4: the debris noise's coarse octaves
uniform vec4 sand_box = vec4(0.0, 0.0, 1.0, 1.0);   // island xy (m) of the first texel centre, span to the last
uniform vec2 sand_px = vec2(2.0);
uniform float sand_on = 0.0;
#include "res://look/world_surface.gdshaderinc"
#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
varying vec3 v_fr;   // the fill ratio ALBEDO carries; light() takes it back out
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/sand_jewels.gdshaderinc"
#include "res://look/wet_ground.gdshaderinc"
#ifndef WS_FAR
#include "res://look/sand_close.gdshaderinc"
#endif
#ifdef SAND_MARKS
#include "res://look/sand_marks.gdshaderinc"      // touched sand (adapters/godot/sand_marks.gd); in no other program
#endif

// colour tiles WITHOUT source_color: the library (WorldSurface.ush) reads textures as stored and applies toLin itself; source_color linearised them twice (shell bits and rock tiles drew dark; sand audit 28 Nov)
uniform sampler2D rBC : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rN : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rORM : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tBC : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tN : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tORM : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cBC : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cN : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cORM : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gBC : repeat_enable, filter_linear_mipmap_anisotropic;      // T_Sand_Fine_BC: LINEAR grey multiplier, mean 0.5
uniform sampler2D gN : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gM : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dBC : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dN : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dM : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fA : filter_linear;
uniform sampler2D fB : filter_linear;
uniform sampler2D fC : filter_linear;
uniform sampler2D fD : filter_linear;
// Terrain's sand flow map T_SandFlow (maps_v19, seabed/unreal_port/sand_flow_map_v2.py from the lagoon floor_v4 flow; Style passed it 14 Nov):
// R,G = 0.5 + 0.5 c (cos 2t, sin 2t) island frame, B = dune trough, A = dune crest, same layout as the field maps (WS_MAPUV). Unreal's M_Seabed fed
// it to Ws_SandRipples; the Godot port passed zeros (sand audit 29 Nov, Gary "why wasn't the ue5 sand ported"), so ripples only took the calm
// families and dune troughs/crests (debris, film, grain sorting, glint weighting) read nothing. flow_on = 1 once WorldTextures loads the map.
uniform sampler2D sandFlow : filter_linear_mipmap, repeat_disable;
uniform float flow_on = 0.0;
uniform vec3 cSand; uniform vec3 cSandD; uniform vec3 cRock; uniform vec3 cCrev; uniform vec3 cTurf; uniform vec3 cCrust;
uniform vec3 cRubA; uniform vec3 cRubB; uniform vec3 cRubMid;
uniform vec3 mRock = vec3(0.5); uniform vec3 mTurf = vec3(0.5); uniform vec3 mCrust = vec3(0.5); uniform vec3 mGrain = vec3(0.5);
// contact shade (13 Dec, lagoon surfaces, blind A9: rock base meets the sand "in a knife line"): sand skirts carry their occlusion
// by the rock in UV2.x (1 open .. ~0.6 at the foot, export_pieces skirt); per instance, so only skirts read it (DressCell sets it).
// UV2.y over 1.5: the ground there is built with ripples as height, so none are drawn (tools/rock_cast/sand_bank.py: a drift that lies half on such ground and half beyond it)
instance uniform float contact_k = 0.0;
uniform float share = 1.0;           // sand share where the mesh carries none (lagoon floor: all sand)
uniform float lag_vertex = 0.0;      // 1: the vertex colour is the coarse lag's own dry paint (broken shell the current leaves), its alpha the share of plain sand (LayeredFloor; tools/floor/game_floor.py --lag)
uniform sampler2D lag_grain : repeat_enable, filter_linear_mipmap_anisotropic;   // the lag's single pieces (tools/floor/lag_grain.py): R rank, G tone, B how far inside its piece
uniform float lag_grain_m = 0.0;     // the tile's width in metres; 0 = the lag is an even wash
uniform float share_vertex = 0.0;    // 1: the sand share is the vertex colour's alpha (the streamed ground: TerrainPaint's reef zones)
// Sand glitter (sand audit, 28 Nov): the Better-sand Glitter (WorldSurface.ush, GLITTER_RECIPE.md) was built but never called (glit 0,
// sun straight up) and this material has no specular, so a facet that mirrors the sun could not show. glit = grains per pixel-cell
// density (recipe start 30 gave ~12 glints per Mpx at +10 L* in the game, under the bar 15-60 and +18 L*: 45 and 2.5), 1.5-8 m from the eye; glint_k = the facet's mirror strength
// against the sand's diffuse (GGX peak at roughness 0.28, F0 0.04, over albedo/pi: about 1.6). 0 = off.
uniform float glit = 45.0;
uniform float glint_k = 2.5;
uniform float glint_hot = 40.0;   // a hot grain (1 in 8, marked by roughness 0.14: a facet lined up squarely) mirrors this much more (sand audit 29 Nov, Gary 'max value increase'); 1 = off
uniform float slope_k = 1.0;             // the same gain, for one ground: a floor built with ripples brings its own (LayeredFloor, floor.json sand_slope)
uniform float own_ripples = 0.0;         // 1 = this ground is built with ripples as height, so the drawn ones stay off: they ran along the camera's view, across the built ones (floor.json own_ripples)
uniform float ripple_rest = 0.0;         // 1 = the drawn ripples stand in patches of 2 to 3 m that turn a little from one to the next, fork where they meet and fade into flat calm sand; 0 = one even field (the lagoon)
#include "res://look/shader_numbers.gdshaderinc"
global uniform vec3 water_sun_air;   // toward the sun in air (WorldRoot); refracted here for the facets under water
varying float glint_w;
// Close glints (sand audit 29 Nov, Gary "Port them"): the Unreal seabed sand v58's v23 sparkle + v27/v28 jewels (look/sand_jewels.gdshaderinc),
// inside 1.5 m where the shared glitter above stops. jewel_k = their strength (1 = Unreal's GGX peak), 0 = off.
uniform float jewel_k = 1.0;
varying vec3 jewel_spec;
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;   // Unreal's NetK: x the saved net strength (1 = the Unreal picture)
#include "res://look/style_light.gdshaderinc"
varying vec3 wpos;
// substrate record per vertex (5 Dec, streaming thread): CUSTOM2.x = hard (bare hard rock 0..1), CUSTOM2.y = frame (living reef framework 0..1),
// from WorldHeight.substrate_at. substrate_on = 0 (the lagoon tiles, no channel): hard 1, frame 0 = the look before.
uniform float substrate_on = 0.0;
uniform float rub_on = 1.0;   // 0: coarse hard ground off (A/B; GroundBlend G.rub, surfaces thread 11 Dec)
varying vec2 substrate;
varying vec3 wnorm;
varying vec3 v_rn;      // the shading normal with the ripple relief (view space), for the sun in light()
varying vec3 v_seam;     // "sand_seam": the soft dark foot of whatever stands on the sand (look/reef_light sun_in)
varying vec3 v_sun_k;   // ripple fill: the sun's paint / the fill's paint (1 off sand): the sun keeps the ripple tone the fill loses
varying float v_up;     // the fill's up share (fragment), so light() takes back out the same fill ratio ALBEDO carries
// The streamed ground's LIVE tier (adapters/godot/terrain_cells.gd use_ground; all-angles look 5 Dec): the same CDLOD morph as
// look/seabed_surface.gdshader (vertices in world space slide onto the FAR grid over morph_band from morph_eye), and over the same
// band this material's detail fades to the vertex paint, which is what the FAR tier draws: the hand-over is seamless in shape and
// colour. morph_band.y = 0 (every other user: the lagoon floor tiles): off.
uniform vec2 morph_band = vec2(0.0);
uniform vec3 morph_eye = vec3(0.0);
uniform float morph_step = 8.0;
varying float mfade;

void vertex() {
	mfade = 0.0;
#ifdef SAND_MARKS
	vec2 sm_cell = INSTANCE_CUSTOM.xy, sm_m = VERTEX.xz + INSTANCE_CUSTOM.zw; vec4 sm_r = sm_rest_at(sm_cell, sm_m); v_sm = vec3(sm_uv(sm_cell, sm_m), COLOR.a);
	float sm_h = textureLod(sm_marks, v_sm.xy, 0.0).r * 0.001 * v_sm.z;
	VERTEX.y = sm_r.x + sm_h; NORMAL = vec3(sm_r.y, sqrt(max(1.0 - dot(sm_r.yz, sm_r.yz), 0.0)), sm_r.z); COLOR = textureLod(sm_paint, (sm_cell * float(SM_REST) + sm_m / SM_REST_M + 0.5) / (float(SM_REST) * vec2(8.0, 4.0)), 0.0);
#endif
	if (morph_band.y > 0.0) {
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float m = clamp((length(w0.xz - morph_eye.xz) - morph_band.x) / (morph_band.y - morph_band.x), 0.0, 1.0);
		vec2 sxz = floor(w0.xz / morph_step + 0.5) * morph_step;
		if (m >= 1.0) {
			VERTEX.xz = sxz; VERTEX.y = CUSTOM0.x; NORMAL = CUSTOM0.yzw; COLOR = CUSTOM1;
		} else {
			VERTEX.xz = mix(w0.xz, sxz, m); VERTEX.y = mix(VERTEX.y, CUSTOM0.x, m);
			NORMAL = normalize(mix(NORMAL, CUSTOM0.yzw, m)); COLOR = mix(COLOR, CUSTOM1, m);
		}
		mfade = m;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef SAND_MARKS
	v_sm_n = NORMAL;
#else
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#endif
	substrate = substrate_on > 0.5 ? clamp(CUSTOM2.xy, 0.0, 1.0) : vec2(1.0, 0.0);
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
#ifdef SAND_MARKS
	vec3 sm_eye = CAMERA_POSITION_WORLD, sm_to = wpos - sm_eye; float sm_low = max(sm_r.x - wpos.y, 0.0), sm_high = sm_eye.y - sm_r.x - max(wpos.y - sm_r.x, 0.0);
	// where the way to this spot goes through a plane a few mm over the floor: a pit's bottom lies there, and so nearer than the floor and farther than the sand round it
	float sm_up = (0.0004 + 0.0014 * length(sm_to)) * mix(1.5, 1.0, clamp(sm_low / 0.004, 0.0, 1.0));
	// and where nothing is turned the piece dives under the floor again: no border, no two sands at one depth
	float sm_is = 0.0; for (int i = 0; i < 9; i++) { vec4 q = textureLod(sm_marks, v_sm.xy + vec2(float(i % 3 - 1), float(i / 3 - 1)) * 7.0 / SM_ATLAS, 0.0); sm_is += max(abs(q.r), abs(q.a)) / 9.0; }
	sm_up = mix(-0.0006, sm_up, smoothstep(0.1, 1.6, sm_is * v_sm.z));      // (gently: the light in the corners is read from this depth, and a lip of 2 mm had dark red nicks along it. Under half a mm no mark is seen)
	if (sm_high > 0.02) sm_to *= max(sm_high - sm_up, 0.01) / (sm_high + sm_low);
	vec4 sm_p = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wpos, 1.0)), sm_d = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(sm_eye + sm_to, 1.0));
	sm_p.z = sm_r.w > 0.5 ? sm_d.z / sm_d.w * sm_p.w : -sm_p.w; POSITION = sm_p;      // (rock or nothing under it: left out)
#endif
}
void fragment() {
	vec3 P = vec3(wpos.x, -wpos.z, wpos.y);
#ifdef SAND_MARKS
	vec4 sm = texture(sm_marks, v_sm.xy); if (max(abs(sm.r), abs(sm.a)) * v_sm.z < 0.10 && sm.g * v_sm.z < 0.02) discard;      // where nothing is turned the floor itself is seen; the piece ends a hair over it, for where the two crossed a thin dark line lay round every mark
	 vec2 sm_px = vec2(SM_SOFT, 0.0), sm_t = 1.0 / SM_ATLAS; float sm_k = v_sm.z;
	vec2 sm_g = vec2(texture(sm_marks, v_sm.xy + sm_px.xy * sm_t).r - texture(sm_marks, v_sm.xy - sm_px.xy * sm_t).r, texture(sm_marks, v_sm.xy + sm_px.yx * sm_t).r - texture(sm_marks, v_sm.xy - sm_px.yx * sm_t).r) * (sm_k * SM_RELIEF * 0.001 / (2.0 * SM_SOFT * SM_CELL));
	wnorm = normalize(vec3(v_sm_n.x / max(v_sm_n.y, 0.2) - sm_g.x, 1.0, v_sm_n.z / max(v_sm_n.y, 0.2) - sm_g.y));
	float sm_by = max(abs(sm.r), abs(sm.a)), sm_turned = clamp(smoothstep(0.6, 3.0, abs(sm.r)) + sm.g * smoothstep(0.15, 0.9, sm_by), 0.0, 1.0) * sm_k, sm_deep = (1.0 - exp(-max(sm.a - sm.r, 0.0) / 6.0)) * sm_k;
#endif
	vec3 N = normalize(vec3(wnorm.x, -wnorm.z, wnorm.y));
	vec3 rel = wpos - CAMERA_POSITION_WORLD; float l = length(rel); vec3 v = rel / max(l, 1e-3);
	float fp = l * max(length(dFdx(v)), length(dFdy(v)));
	bool far_look = water_mirror_fp > 0.0 && (CAMERA_VISIBLE_LAYERS & (1u << 19u)) != 0u; if (far_look) fp = max(fp, water_mirror_fp);   // the water's mirror: a small picture that the waves break up
	WsG Wg = wsNewG();
	WsGround G; G.kind = 0.; G.share = share_vertex > 0.5 ? COLOR.a : share; G.flow = vec2(0.); G.trough = 0.; G.crest = 0.; G.vc = COLOR.rgb; G.hard = substrate.x; G.frame = substrate.y;
	G.rub = rub_on * (substrate_on > 0.5 ? smoothstep(0.35, 0.60, substrate.x) * (1.0 - smoothstep(0.70, 0.95, G.share)) : 0.0);   // coarse hard ground: the record's bare hard reef under a thin loose film (TerrainPaint: share rises with loose cover), never the lagoon floor (no substrate)
#ifdef WS_SAND_ONLY
	G.share = 1.0; G.rub = 0.0;   // a piece of plain sand (adapters/godot/ground_split.gd): said here, so that nothing of the rock is in the program
#endif
	if (flow_on > 0.5) { vec4 sf = texture(sandFlow, WS_MAPUV(P.xy)); G.flow = sf.rg * 2.0 - 1.0; G.trough = sf.b; G.crest = sf.a; }
	G.open0 = vec3(1e5); G.open1 = vec3(1e5); G.floorZ = 0.; G.rockT = 0.30; float built = contact_k * step(1.5, UV2.y); G.noRipple = max(max(water_ripple_off, own_ripples), built); G.haze = 0.;   // noRipple: test lever AO_RIPPLE_OFF=1 (A22 table-shadow bands: ripple relief under fill light?)
#ifdef SAND_MARKS
	G.noRipple = max(G.noRipple, sm_turned);
#endif
	if (ripple_rest > 0.0 && built < 0.5 && fp < 0.08) {   // (past that no ripple is drawn)
		float lie = vn3(Wg, vec3(P.xy / 2.6, 5.3)) + 0.35 * (vn3(Wg, vec3(P.xy / 0.9, 9.1)) - 0.5), turn = 0.6 + 4.0 * (vn3(Wg, vec3(P.xy / 3.4, 2.7)) - 0.5);
		G.noRipple = max(G.noRipple, ripple_rest * (1.0 - smoothstep(0.36, 0.56, lie)));
		if (flow_on < 0.5) G.flow = ripple_rest * vec2(cos(2.0 * turn), sin(2.0 * turn));   // each patch takes the nearest of the rule's eight fixed directions
	}
	G.glit = glit; G.cam = vec3(CAMERA_POSITION_WORLD.x, -CAMERA_POSITION_WORLD.z, CAMERA_POSITION_WORLD.y); vec2 sh = water_sun_air.xz / 1.333; vec3 sw = normalize(vec3(sh.x, sqrt(max(1.0 - dot(sh, sh), 0.0)), sh.y));   // Snell: the sun's direction under water
	G.sun = vec3(sw.x, -sw.z, sw.y); if (water_sun_air.y <= 0.0 || far_look) G.glit = 0.;
	G.cSand = cSand; G.cSandD = cSandD; G.cRock = cRock; G.cCrev = cCrev; G.cTurf = cTurf; G.cCrust = cCrust;
	G.cRubA = cRubA; G.cRubB = cRubB; G.cRubMid = cRubMid; G.mRock = mRock; G.mTurf = mTurf; G.mCrust = mCrust; G.mGrain = mGrain;
	WsSurf S = GroundBlend(Wg, P, N, fp, G, rBC, rN, rORM, tBC, tN, tORM, cBC, cN, cORM, gBC, gN, gM, dBC, dN, dM, fA, fB, fC, fD);
#ifndef WS_FAR
	vec2 sc_x = dFdx(P.xy), sc_y = dFdy(P.xy);
	if (sand_close > 0.0 && !far_look && N.z > 0.7) {      // form between the grain and the built ripples (look/sand_close.gdshaderinc), on loose sand alone
		vec4 sc = sand_close_at(P.xy, sc_x, sc_y, l); float sc_k = smoothstep(0.7, 0.9, N.z) * smoothstep(0.55, 0.9, G.share) * (1.0 - G.rub) * (1.0 - mfade);
#ifdef SAND_MARKS
		sc_k *= 1.0 - sm_turned;      // (sand that has been touched has lost it)
#endif
		vec3 sc_n = vec3(-sc.xy * sc_k, 0.0), sc_c = pow(vec3(mix(1.0, sc.z, sc_k)), vec3(0.8, 1.0, 1.2)) * mix(vec3(1.0), vec3(0.97, 0.90, 0.80), sc.w * sc_k * sand_close_form.z * 4.0);
		S.n = normalize(S.n + sc_n); S.alb *= sc_c; Wg.rfN = normalize(Wg.rfN + sc_n); Wg.rfAlb *= sc_c;
	}
#endif
	ALBEDO = mix(S.alb, COLOR.rgb, mfade);   // streamed ground: fade to the FAR tier's paint over the morph band
	vec3 lag_c = COLOR.rgb; float lag_a = COLOR.a, lag_s = 1.0;
	if (lag_vertex > 0.5 && lag_grain_m > 0.0) {   // near: whole pieces, as many as the share says; once a pixel is wider than a piece: the same share as a wash
		vec2 lp = P.xy / lag_grain_m, lx = dFdx(lp), ly = dFdy(lp); vec3 lg = textureGrad(lag_grain, lp, lx, ly).rgb; float near_k = 1.0 - smoothstep(0.004, 0.009, fp);
		float lit = lg.z - textureGrad(lag_grain, lp + G.sun.xy * 0.003 / lag_grain_m, lx, ly).z;   // the side of a piece that faces the sun
		float much = 1.0 - lag_a, on = 1.0 - smoothstep(-0.07, 0.07, lg.x - much * 0.80 + 0.07);   // even the thickest lag leaves sand between its pieces: packed edge to edge they read as paving
		lag_a = mix(lag_a, 1.0 - on * smoothstep(0.30, 0.55, lg.z), near_k); lag_s = 1.0 - 0.25 * much * near_k;   // round pieces, and the sand down between them in shade
		lag_c *= mix(1.0, (0.68 + 0.62 * lg.y) * (0.60 + 0.50 * lg.z) * (1.0 + 0.9 * lit), near_k);
	}
	if (lag_vertex > 0.5) ALBEDO = mix(lag_c, ALBEDO * lag_s, lag_a);   // before the wet law: the lag is wet, too
	float wet_k = water_sand_wet * smoothstep(0.0, 0.05, water_y - wpos.y), contact = mix(1.0, clamp(UV2.x, 0.0, 1.0), contact_k);
	ALBEDO = wet_albedo(ALBEDO, wet_k);   // under water = wet: deeper and warmer, from the paint itself
	ALBEDO *= contact;
	ROUGHNESS = S.rough;
	glint_w = glit > 0.0 ? S.glint * mix(1.0, glint_hot, S.ghot) : 0.0;   // the glint's light, energy-kept (14 Dec, glint bugs): the dot's share of its grain's fixed mirror light (WorldSurface Glitter ge), no longer decoded from the roughness pull (which lit every far 1-3 px dot like a near one)
	AO = S.ao;
	jewel_spec = vec3(0.0);
	vec2 xc = P.xy * 100.0, xdx = dFdx(xc), xdy = dFdy(xc);   // derivatives outside the branch (undefined inside non-uniform flow)
#ifndef WS_FAR
	if (jewel_k > 0.0 && l < 1.5 && !far_look && S.rough > 0.8 && water_sun_air.y > 0.0) {   // bare sand only (debris 0.55, glitter 0.28), sun up
		float caus = caustic_net(wpos, water_y - wpos.y, water_sun_w, max(fp, 1e-4), TIME);
		float tj = water_caus_k.y >= 0.0 ? water_caus_k.y : TIME;   // held with the net for shots (AO_CAUS_T)
		vec3 Vi = -vec3(v.x, -v.z, v.y);
		SandJewel J = sand_close_glints(xc, xdx, xdy, N, normalize(S.n), Vi, G.sun, l * 100.0, caus, tj);
		jewel_spec = sand_jewel_spec(J) * jewel_k;
		AO = mix(AO, 1.0, max(J.gm, J.jm));
	}
#endif
	vec3 ng = normalize(vec3(S.n.x, S.n.z, -S.n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(ng, 0.0)).xyz);
	v_rn = NORMAL;
	// RIPPLE FILL (look thread 13 Dec, won blind vs A22-TAA on player/key/wide, gate tie, atoll same): under fill-only light (Godot's
	// ambient, SSIL, AO, the water's diffuse fill, the sand bounce) the sand ripples' relief, tone and AO read as straight even stripes
	// (table-shadow bands); in sun the light net hides them. Root: the fill took the ripple-shaded normal/paint/AO. Now the one ground
	// blend (WorldSurface.ush GroundBlend) also hands back its sand normal, paint and AO without the ripple term (WsG rfN/rfAlb/rfAo),
	// the fill uses those, and light() gives the sun the full relief (v_rn) and the ripple tone (v_sun_k). Rock, debris and grain stay.
	vec3 nf = ng; float ao_f = S.ao; v_sun_k = vec3(1.0);
	if (Wg.rfOk > 0.5) {
		nf = normalize(vec3(Wg.rfN.x, Wg.rfN.z, -Wg.rfN.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(nf, 0.0)).xyz);
		vec3 a_sun = ALBEDO;
		ALBEDO = mix(Wg.rfAlb, COLOR.rgb, mfade);
		if (lag_vertex > 0.5) ALBEDO = mix(lag_c, ALBEDO * lag_s, lag_a);
		// wet in the shade too (floor thread found it 22 Dec): the fill's paint (rfAlb) skipped the wet law and the skirt contact shade, so
		// every light but the sun (sky, bounce, shade) landed on DRY sand (~25 % too bright, ~45 % too blue in shade). AO_SAND_WET_FILL=0 = as before
		if (water_sand_wet_fill > 0.5) ALBEDO = wet_albedo(ALBEDO, wet_k) * contact;
		v_sun_k = a_sun / max(ALBEDO, vec3(1e-3));
		ao_f = Wg.rfAo;
		AO *= ao_f / max(S.ao, 1e-3);
	}
	// the water's diffuse light (as seabed_surface): sky from above, sand from below, through the depth
	float z = max(water_y - wpos.y, 0.0);
	float up = 0.5 + 0.5 * nf.y;
	v_up = up;
	// "sand_deep": a paint darkened for bright shallow sand goes brown where the sun is a third weaker, so a place may give its deep floor a paint of its own
	float deep = water_sand_deep > 0.0 ? smoothstep(water_sand_deep_m, water_sand_deep_m + 2.0, z) : 0.0;
	float paint_k = mix(water_sand_k, water_sand_deep, deep), pale_k = mix(water_sand_pale, water_sand_deep_pale, deep);
	if (paint_k != 1.0)   // v8 lever (AO_SAND_K, value plan: the lit sand was a third of the key frame near white): the floor's paint x k, full inside the caustic pools (the light mass lives there)
		ALBEDO *= mix(paint_k, 1.0, max(caus_pool1(wpos, water_caus_pool0), caus_pool1(wpos, water_caus_pool1)));
	if (pale_k > 0.0) ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722))), pale_k);
	float far_k = exp(-water_sand_far * max(l - 10.0, 0.0));   // how much of its own paint the floor still has with the way to the eye (a level's "sand_far"): far dunes melt into the water
	ALBEDO.r *= water_sand_red * mix(1.0, water_sand_deep_red, deep) * far_k;   // with their red given back whole, as gold corals need it, they stood grey-brown in it
	ALBEDO.b = mix(ALBEDO.g * 1.3, ALBEDO.b, far_k);   // and with the red gone alone, mint green (2 Jan 2027): cream is yellow under its red. Far dunes G/B .96 before the water's .84; now .83 before .79
	v_seam = water_sand_seam > 0.0 ? sun_in(screen_ao(SCREEN_UV), vec2(0.5, 0.92), water_sand_seam, vec3(1.0), 0.0) : vec3(1.0);
#ifdef SAND_MARKS
	v_seam *= sm_sun(v_sm.xy, sm.r * sm_k * 0.001, vec2(sw.x, sw.z) / max(sw.y, 0.2), sm_k);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(wpos + vec3(0.0, max(-sm.r, 0.0) * 0.001 * sm_k + 0.0005, 0.0), 1.0)).xyz;      // the uncut floor over a pit would shade it: shadows are asked for at the floor, the rim's own is sm_sun
	ALBEDO *= mix(1.0, 0.94, sm_deep); v_seam *= 1.0 - 0.42 * sm_deep; ao_f *= 1.0 - 0.16 * sm_deep; AO *= 1.0 - 0.16 * sm_deep;      // less light falls into a hollow, more of the sun's is lost than of the sky's, so it cools as any shade here. In its paint it would be a stain, not a form
#endif
	vec3 nemo_b = ALBEDO * w_bounce_at(z, 2.0 * up - 1.0);   // style A shared sand bounce (0 otherwise)
	if (water_fill_ao > 0.5) {   // the fill through Godot's ambient (occluded by SSAO / SSIL / AO); light() divides the ratio back out
		v_fr = w_fill_here(wpos, nf, z, up);
		AO = ao_reef(min(AO, screen_ao(SCREEN_UV)), v_fr, z, up);   // CORTAO when on (look/screen_ao.gdshaderinc)
		v_fr *= ao_own(AO, ALBEDO, 0.0);
		v_fr *= mix(vec3(1.0), vec3(0.64, 1.02, 1.22), water_sand_cool) * mix(1.0, water_sand_deep_shade, deep);   // ART: warmth belongs to sand in the sun; in shade cream without it read as mud (critics, 25 Dec), film stills have it blue-grey
		ALBEDO *= v_fr;
	} else {
		EMISSION = ALBEDO * ao_f * w_fill_at(z, up);   // nits; Godot applies the exposure
		AO = 0.0;                  // no Godot ambient on top
	}
	EMISSION += nemo_b * ao_f * screen_ao(SCREEN_UV);
}
#ifdef SAND_MARKS
// the light was worked out for the place the picture's depth names, which is the floor's plane and not the pit's bottom: ask for it by that distance, else a pit's middle falls back to the other sum with a hard edge
#undef SUN_SCREEN
#define SUN_SCREEN(p) sun_screen_at(FRAGCOORD.xy, VIEWPORT_SIZE, sm_drawn(INV_PROJECTION_MATRIX, FRAGCOORD.xy / VIEWPORT_SIZE, FRAGCOORD.z))
float sm_drawn(mat4 inv, vec2 uv, float d) { vec4 q = inv * vec4(uv * 2.0 - 1.0, d, 1.0); return length(q.xyz / q.w); }
#endif
void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0);
	// the sun's beam at this depth, with the light net (look/sun_under.gdshaderinc, one copy with the creatures)
	vec3 sun_k = (LIGHT_IS_DIRECTIONAL ? sun_under(SUN_SCREEN(wpos), wpos, sun_under_pixel_m(wpos, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), TIME, caustic_strength * caus_face(dot(v_rn, LIGHT)) * caus_far(length(wpos - INV_VIEW_MATRIX[3].xyz)) * caus_pool(wpos)) : w_lamp_k(wpos));   // LIGHT_UNDER with the relief normal
	if (LIGHT_IS_DIRECTIONAL) sun_k *= v_seam;
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = v_fr;   // ALBEDO carries the fill ratio: take it back out
	// ROUND 3a slope gain (sand thread 18 Dec; Journey's sand, Edwards GDC 2013): under water the refracted sun stays near vertical, so real
	// sand form (the floor mesh, metre scale) changes Lambert by 1-3 % and the light net hides it. The sun sees the mesh normal's horizontal part
	// x g (the ripple relief rides on top unchanged), floored at 0.45 of a flat floor so slip faces read as soft shade, never black.
	// Gentle ground only (mesh up > 0.8): rock faces keep the physical law. The fill keeps the ungained normal (it is in fragment()).
	float nl = dot(v_rn, LIGHT);
	float slope_gain = water_sand_slope * slope_k;
	vec3 dv = vec3(0.0), gn = wnorm;
#ifdef SAND_MARKS
	gn = v_sm_n;      // the floor's own slope has this gain under a mark, too; the mark's has the one below
#endif
	if (slope_gain != 1.0) {
		vec3 mg = normalize(vec3(gn.x * slope_gain, gn.y, gn.z * slope_gain));
		float kg = smoothstep(0.80, 0.92, gn.y);
		dv = (VIEW_MATRIX * vec4((mg - gn) * kg, 0.0)).xyz;
		float nl_flat = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
		nl = max(dot(normalize(v_rn + dv), LIGHT), mix(nl, 0.45 * nl_flat, kg));
	}
#ifdef SAND_MARKS      // the marks' own slopes always with that gain: at noon a pit's wall is else as bright as its floor
	vec3 sm_gain = normalize(vec3(wnorm.x + SM_SLOPE * (wnorm.x - v_sm_n.x), wnorm.y, wnorm.z + SM_SLOPE * (wnorm.z - v_sm_n.z)));
	nl = max(dot(normalize(v_rn + dv + (VIEW_MATRIX * vec4(sm_gain - wnorm, 0.0)).xyz), LIGHT), 0.25 * nl);      // (without dv the sand round a mark was lit as if level: a pale patch with an edge)
#endif
	DIFFUSE_LIGHT += style_nl(nl) * sun_att * LIGHT_COLOR / PI * sun_k * v_sun_k / fr;   // style light law (look/style_light: nemo wrap)
	if (jewel_spec.r + jewel_spec.g + jewel_spec.b > 0.0)   // the grain's mirror, not the sand's diffuse: undo Godot's x ALBEDO (which carries the fill ratio too)
		DIFFUSE_LIGHT += jewel_spec * clamp(dot(v_rn, LIGHT), 0.0, 1.0) * sun_att * LIGHT_COLOR * sun_k / max(ALBEDO, vec3(0.02));
	DIFFUSE_LIGHT += glint_w * glint_k * sun_att * LIGHT_COLOR / PI * sun_k * v_sun_k / fr;   // the facet mirrors the sun (shadow and light net act on it)
}
