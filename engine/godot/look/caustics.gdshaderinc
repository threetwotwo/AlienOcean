// The light net on the sand 0.3.0 (0.3.0 look thread 11 Dec: the net changes with depth past 5 m) (engine thread), ported from the Unreal lagoon (lagoonwater v98: CAUS_SLOPE_HLSL,
// CAUS_HLSL, CAUS_BLUR_HLSL, FFT_NET_HLSL, tb_weights / tb_x and the light function's strength line).
// Sunlight comes straight down through the waves and is bent by (1 - 1/1.333) x the slope where it enters, so the ray
// from x lands at X = x + h g(x), h = 0.24981 x depth. Three steps back find the x that lands on X; the bundle's area
// there is det(I + h H) and the light on X is 1 / area, never narrower than CAUS_EPS and never brighter than CAUS_CAP.
// The sun's tilt only slides the net (the entry point).
// Two readers of the same waves (look/caustic_waves.gdshaderinc), picked by the global water_caus_k.x:
//   1 = the map, as v98: adapters/godot/caustics_map.gd draws the net once a frame into water_caus_map (512 px over
//       the 2.56 m tile, r g b = 0.8, 2, 5 m deep); a lit point reads it at its sunlight's entry point.
//       Its slopes are the FFT sea's while that runs (look/caustics_slope.gdshader), else the 32 waves.
//   0 = no net; with CAUS_PER_PIXEL (checks only, look/caus_check.gdshaderinc) per pixel: the same maths on the 32 waves' sum at
//       every lit point (about 1000 sin/cos a copy).
// Both lay v98's three turned copies of the tile over each other (tile break), so the 2.56 m repeat does not show.
// Frame: the island's (x east, y north), metres. Godot (x, y, z) -> island (x, -z).
#include "res://look/caus_check.gdshaderinc"
#include "res://look/sun_own.gdshaderinc"
#ifdef AO_WATER_BOX      // (behind a tank's window the screen's pass is off, look/sun_screen.gdshaderinc)
#ifndef SUN_OWN
#define SUN_OWN
#endif
#endif
#include "res://look/caustic_waves.gdshaderinc"
#include "res://look/shader_numbers.gdshaderinc"
global uniform sampler2D water_caus_map : repeat_enable, filter_linear;
global uniform vec4 water_caus_k;      // x: 1 = read the map (over 1.5: and the deep net, whose tile is x m), 0 = per pixel; y: the net's time in s when >= 0 (stills, checks), else TIME; z: 1 = net off;
                                       // w: the net's strength change (style A nemo +0.3; 0 = today)
const float CAUS_S = 0.90;             // live Unreal strength: CausticStrength 0.70 + CausticPerStop 0.10 x ExposureBias 2.0
const float CAUS_HEADROOM = 2.0;       // live Unreal CausticHeadroom: the light function's ceiling, x plain sun
const float CAUS_MASK_M = 0.30;        // the light function fades in over the first 30 cm under the still surface
const float CAUS_TB_CELL = 7.0;        // v98 TB_CELL_M: the tile-break patches, m
// Past the deepest map layer the net is not held at that layer's contrast for ever (a 30 m slope used to get the 5 m net at full
// strength): the light spread over the sun's disc and the unresolved short waves (key frame v7c's lens spread, p50 1.1 deg) blurs
// the net's cells (about 25 cm at 5 m) once depth x spread passes their size, so its swing falls as 1 / sqrt(1 + (dz / L)^2),
// L = cell / spread = 0.25 / 0.0192 = 13 m: 0.7 at 18 m, 0.45 at 30 m, 0.25 at 60 m (Gary 28 Nov: clear in the shallow lagoon,
// a natural fade toward open water, not noisy).
const float CAUS_FADE_M = 13.0;
const float CAUS_DRIFT_K = 5.0;         // the net changes with depth past its deepest layer (caustic_net says why)
// 0.5.0 (24 Dec 2026): in water deeper than 3.5 m the net is the deep one (look/caustics_deep.gdshader says why), where a level draws it: water_caus_k.x is then its tile, m.
// Only the screen's pass reads it (CAUS_DEEP, look/sun_screen.glsl): the materials' own fallback keeps the shallow map and one sampler less.
#include "res://look/caus_deep.gdshaderinc"
#ifdef CAUS_DEEP
float caus_deep_net(vec2 X, float depth, float pixel_m) {
	float tile = water_caus_k.x, tx = tile / float(textureSize(water_caus_deep, 0).x);
	// under its deepest layer: an unrelated part of the net every fifth more depth, as below (caustic_net), and a swing that goes with depth
	float kz = depth > CAUS_DEEP_M.z ? CAUS_DRIFT_K * log(depth / CAUS_DEEP_M.z) : 0.0, kf = floor(kz);
	vec2 uv = X / tile + fract(vec2(0.618034, 0.381966) * kf);
	float r = pixel_m > 2.0 * tx ? min(0.35 * pixel_m, 6.0 * tx) / tile : 0.0;
	vec3 s = textureLod(water_caus_deep, uv, 0.0).rgb;
	if (r > 0.0) s = 0.25 * (textureLod(water_caus_deep, uv + vec2(r, 0.3 * r), 0.0).rgb + textureLod(water_caus_deep, uv + vec2(-0.3 * r, r), 0.0).rgb
		+ textureLod(water_caus_deep, uv + vec2(-r, -0.3 * r), 0.0).rgb + textureLod(water_caus_deep, uv + vec2(0.3 * r, -r), 0.0).rgb);
	if (kz > 0.0) {
		float kt = smoothstep(0.6, 1.0, kz - kf), b = textureLod(water_caus_deep, X / tile + fract(vec2(0.618034, 0.381966) * (kf + 1.0)), 0.0).b;
		s.b = max(1.0 + ((1.0 - kt) * (s.b - 1.0) + kt * (b - 1.0)) * inversesqrt(1.0 - 2.0 * kt * (1.0 - kt)), 0.0);
	}
	float c = depth < CAUS_DEEP_M.y ? mix(s.r, s.g, clamp(log2(depth / CAUS_DEEP_M.x) / log2(CAUS_DEEP_M.y / CAUS_DEEP_M.x), 0.0, 1.0))
		: mix(s.g, s.b, clamp(log2(depth / CAUS_DEEP_M.y) / log2(CAUS_DEEP_M.z / CAUS_DEEP_M.y), 0.0, 1.0));
	float dz = max(depth - CAUS_DEEP_M.z, 0.0) / CAUS_FADE_M;
	// only light that met no speck on its way down draws lines; what was thrown aside, by however little, lies evenly between them. b = the water's own scattering, /m, less the
	// seventh part that leaves by under half a degree, a line's width (ESTIMATE from ocean water's forward peak). The garden: 3 parts in 4 are left at 5 m, .6 at 8 m, .4 at 14 m
	float way = exp(-0.85 * dot(water_b, vec3(1.0 / 3.0)) * depth / max(water_sun_w.y, 0.2));
	return mix(1.0, c, inversesqrt(1.0 + dz * dz) * way);
}
#endif

// ---- v98's tile break: three copies of the tile (turned 0, 36.9, 73.7 deg and shifted), weighted by patches of 7 m
float caus_tb_w(vec2 x, float v) {
	vec2 q = x / CAUS_TB_CELL + vec2(13.7, 7.9) * v;
	vec2 i = floor(q); vec2 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = vec2(127.1, 311.7);
	vec4 h = fract(sin(vec4(dot(i, a), dot(i + vec2(1.0, 0.0), a), dot(i + vec2(0.0, 1.0), a), dot(i + vec2(1.0, 1.0), a))) * 43758.5453);
	return smoothstep(0.25, 0.75, mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y)) + 0.05;
}
vec3 caus_tb_weights(vec2 x) {
	vec3 w = vec3(caus_tb_w(x, 0.0), caus_tb_w(x, 1.0), caus_tb_w(x, 2.0));
	return w * inversesqrt(dot(w, w));
}
vec2 caus_tb_x1(vec2 x) { return vec2(0.8 * x.x - 0.6 * x.y + 37.31, 0.6 * x.x + 0.8 * x.y + 11.87); }
vec2 caus_tb_x2(vec2 x) { return vec2(0.28 * x.x - 0.96 * x.y + 5.17, 0.96 * x.x + 0.28 * x.y + 23.93); }

// ---- the per-pixel reader. Only with CAUS_PER_PIXEL (look/caus_check.gdshaderinc, CausticsMap.build_per_pixel): no level draws it, and its 40,000 instructions
// stood unread in every lit material's program, five times the rest of it, with the registers they need (M1, 24 Dec 2026, tools/m1_weight)
#ifdef CAUS_PER_PIXEL
// the x whose ray lands on X (x = X - h g(x), from the guess x)
vec2 caus_back(int o, vec2 X, vec2 x, int steps, float tt) {
	for (int n = 0; n < steps; n++) {
		vec2 s = vec2(0.0);
		for (int i = 0; i < CAUS_N; i++) {
			vec4 w = CAUS_K[i];
			s += CAUS_G[o + i] * cos(dot(w.xy, x) + w.z - 6.2831853 * fract(w.w * tt));
		}
		x = X - s;
	}
	return x;
}
// the light of the bundle that entered at x, x plain sun
float caus_focus(int o, vec2 x, float tt) {
	vec3 h = vec3(0.0);
	for (int i = 0; i < CAUS_N; i++) {
		vec4 w = CAUS_K[i];
		h += CAUS_H[o + i] * sin(dot(w.xy, x) + w.z - 6.2831853 * fract(w.w * tt));
	}
	float det = (1.0 + h.x) * (1.0 + h.y) - h.z * h.z;
	return min(inversesqrt(det * det + CAUS_EPS * CAUS_EPS), CAUS_CAP);
}
// one depth at X: the focus, softened over the sun's disc at that depth (the map: 8 ring taps and the centre; here 4
// and the centre, each ring tap starting from the centre's answer) and over the pixel (the map's reader: 4 taps at
// min(0.35 x pixel, 4 cm) once a pixel covers more than 1 cm; here the same radius widens the one ring)
float caus_level(int level, vec2 X, float pixel_m, float tt) {
	int o = level * CAUS_N;
	vec2 x = caus_back(o, X, X, 3, tt);
	float acc = caus_focus(o, x, tt);
	float rs = 0.7 * CAUS_SUN_RAD * CAUS_DEPTHS[level];
	float tx = CAUS_TILE / CAUS_PX;
	float rp = pixel_m > 2.0 * tx ? min(0.35 * pixel_m, 8.0 * tx) : 0.0;
	float r = sqrt(rs * rs + rp * rp);
	for (int k = 0; k < 4; k++) {
		float an = 1.5707963 * (float(k) + 0.5);
		vec2 Xk = X + r * vec2(cos(an), sin(an));
		acc += caus_focus(o, caus_back(o, Xk, Xk + (x - X), 2, tt), tt);
	}
	return acc / 5.0;
}
vec3 caus_pixel_at(vec2 X, int lo, float f, float pixel_m, float tt) {
	vec3 s = vec3(1.0);
	if (lo == 0) { if (f < 0.999) s.r = caus_level(0, X, pixel_m, tt); if (f > 0.001) s.g = caus_level(1, X, pixel_m, tt); }
	else { if (f < 0.999) s.g = caus_level(1, X, pixel_m, tt); if (f > 0.001) s.b = caus_level(2, X, pixel_m, tt); }
	return s;
}
#endif
// ---- the map's reader (v98 FFT_NET_HLSL): four taps over the pixel once it covers more than two texels
vec3 caus_map_at(vec2 X, float pixel_m) {
	float tx = CAUS_TILE / CAUS_PX;
	vec2 uv = X / CAUS_TILE;
	if (water_style > 0.5 && water_style < 1.5) pixel_m = max(pixel_m, 6.0 * tx);   // style A: the web's lines as broad soft bands (v7c), not thin white wires
	if (pixel_m > 2.0 * tx) {
		float r = min(0.35 * pixel_m, 8.0 * tx) / CAUS_TILE;
		return 0.25 * (textureLod(water_caus_map, uv + vec2(r, 0.3 * r), 0.0).rgb + textureLod(water_caus_map, uv + vec2(-0.3 * r, r), 0.0).rgb
			+ textureLod(water_caus_map, uv + vec2(-r, -0.3 * r), 0.0).rgb + textureLod(water_caus_map, uv + vec2(0.3 * r, -r), 0.0).rgb);
	}
	return textureLod(water_caus_map, uv, 0.0).rgb;
}
float caus_time(float time_s) { return (water_caus_k.y >= 0.0 ? water_caus_k.y : time_s) / CAUS_LOOP; }

// Past the deepest layer (5 m) the net was one picture held at every depth: down a steep wall under a high sun the entry
// point barely moves, so every point of a vertical line read the same cell and the net drew long pale vertical streaks
// (coordinator / surfaces thread, 11 Dec, the World Maker Wall). In real water the bright lines are focal sheets that keep
// their place only over a depth comparable to the depth they formed at (the cells grow with depth, the sheets cross and
// re-form), so the net a point sees changes with its own depth: an unrelated copy of the net every ~20% more depth
// (CAUS_DRIFT_K stretches per e-fold: 5 -> 6.1 -> 7.5 -> 9.1 -> 11 m ...; 2.5 left a third of the streaks, surfaces thread r01 11 Dec), cross-faded, the blend's swing kept to one copy's.
// Same idea as the deep god-ray beams (god_rays GOD_DRIFT_M), which read the same map. The lagoon (under 5 m) is unchanged.
vec3 caus_net_map(vec2 X, float pixel_m) {   // the map's three tile-break copies (v98 FFT_NET_HLSL)
	vec3 tb = caus_tb_weights(X);
	vec3 s = vec3(1.0);
	if (tb.x > 0.001) s += tb.x * (caus_map_at(X, pixel_m) - 1.0);
	if (tb.y > 0.001) s += tb.y * (caus_map_at(caus_tb_x1(X), pixel_m) - 1.0);
	if (tb.z > 0.001) s += tb.z * (caus_map_at(caus_tb_x2(X), pixel_m) - 1.0);
	return max(s, vec3(0.0));
}

// The net at a lit point (v98 FFT_NET_HLSL): wpos Godot world m, depth m under the still surface, sun_w the refracted
// sun (toward the sun, Godot frame), pixel_m the pixel's size on the ground. Returns x plain sun, mean ~1.
float caustic_net(vec3 wpos, float depth, vec3 sun_w, float pixel_m, float time_s) {
	if (depth <= 0.0 || water_caus_k.z > 0.5) return 1.0;
	vec2 e = wpos.xz + sun_w.xz * (depth / max(sun_w.y, 0.2));   // where this point's sunlight came through the surface
	vec2 X = vec2(e.x, -e.y);
#ifdef CAUS_DEEP
	float deep = water_caus_k.x > 1.5 ? smoothstep(CAUS_DEEP_FROM.x, CAUS_DEEP_FROM.y, depth) : 0.0, dn = deep > 0.0 ? caus_deep_net(X, depth, pixel_m) : 1.0;
	if (deep >= 1.0) return dn;
#endif
	float nw = clamp(log2(max(depth, 1e-3) / CAUS_D0) / CAUS_DSTEP, 0.0, 2.0);
	// (only the map is read twice: the per-pixel net, for checks, is ~1000 sin/cos a copy and drifts without the cross-fade)
	float kz = depth > CAUS_DEPTHS[2] ? CAUS_DRIFT_K * log(depth / CAUS_DEPTHS[2]) : 0.0;
	float kf = floor(kz), kt = depth > CAUS_DEPTHS[2] ? smoothstep(0.6, 1.0, kz - kf) : 0.0;
	X += fract(vec2(0.618034, 0.381966) * kf) * 7.0;
	vec3 s = vec3(1.0);
	if (water_caus_k.x > 0.5) {
		s = caus_net_map(X, pixel_m);
		if (kt > 0.001) {
			vec3 s1 = caus_net_map(X - fract(vec2(0.618034, 0.381966) * kf) * 7.0 + fract(vec2(0.618034, 0.381966) * (kf + 1.0)) * 7.0, pixel_m);
			s = vec3(1.0) + ((1.0 - kt) * (s - 1.0) + kt * (s1 - 1.0)) * inversesqrt(1.0 - 2.0 * kt * (1.0 - kt));
		}
	}
#ifdef CAUS_PER_PIXEL
	else {
		vec3 tb = caus_tb_weights(X);
		float tt = caus_time(time_s);
		int lo = nw < 1.0 ? 0 : 1;
		float f = nw - float(lo);
		if (tb.x > 0.001) s += tb.x * (caus_pixel_at(X, lo, f, pixel_m, tt) - 1.0);
		if (tb.y > 0.001) s += tb.y * (caus_pixel_at(caus_tb_x1(X), lo, f, pixel_m, tt) - 1.0);
		if (tb.z > 0.001) s += tb.z * (caus_pixel_at(caus_tb_x2(X), lo, f, pixel_m, tt) - 1.0);
		s = max(s, vec3(0.0));
	}
#endif
	float c = nw < 1.0 ? mix(s.r, s.g, nw) : mix(s.g, s.b, nw - 1.0);
	float dz = max(depth - CAUS_DEPTHS[2], 0.0) / CAUS_FADE_M;
	float net = mix(1.0, c, clamp(depth / CAUS_D0, 0.0, 1.0) * inversesqrt(1.0 + dz * dz) * w_direct_share(depth));
#ifdef CAUS_DEEP
	net = mix(net, dn, deep);
#endif
	return net;
}
// The sun's light function (Unreal M_LW_LF_Caustics): S = (CausticStrength + CausticPerStop x ExposureBias) x NetK,
// under water only, never over the headroom. net_k 1 = the saved Unreal picture.
// The net alone (a lamp over a tank)
float caustic_share(float depth, float net_k) { return CAUS_S * max(net_k, 0.0) * clamp(depth / CAUS_MASK_M, 0.0, 1.0) * max(1.0 + water_caus_k.w, 0.0); }
// The net c (x plain sun, mean 1) at the strength s. Up to s = 1 it is the waves' own, light and dark alike. Over 1 (a level's "net") only the bright lines grow, for the map's
// texels flatten just their peaks: the cells between them are wide and hold what the waves leave there. Stretched too, they went to a tenth of the sun: round blue holes on open sand (24 Dec)
// A level's "net_knots" (26 Dec 2026, the films' nets): weak lines step back, lines keep a body and the knots roll off softly (at NET_ROLL over plain sun) and don't burn out; "net_dark": the calm ground between stays light
const float NET_ROLL = 2.0;
float caustic_at(float c, float s, float top) {
	if (water_net_knots <= 0.0) return clamp(1.0 + (c < 1.0 ? min(s, 1.0) * water_net_dark : s) * (c - 1.0), 0.0, top);
	if (c < 1.0) return max(1.0 + min(s, 1.0) * water_net_dark * (c - 1.0), 0.0);
	float u = c - 1.0; u *= u / (u + water_net_knots);
	return min(1.0 + s * NET_ROLL * (1.0 - exp(-u / NET_ROLL)), top);
}
// ... and its ceiling: the shallow map's own, and in deep water the light a real line there reaches (traced at 8 m: one place in a hundred over 6 times plain sun)
float caustic_top(float depth) { return water_caus_k.x < 1.5 ? CAUS_HEADROOM : mix(CAUS_HEADROOM, 6.0, smoothstep(CAUS_DEEP_FROM.x, CAUS_DEEP_FROM.y, depth)); }
float caustic_lamp(vec3 wpos, float depth, vec3 sun_w, float pixel_m, float time_s, float net_k) {
	float s = caustic_share(depth, net_k);
	if (s <= 0.0) return 1.0;
	return caustic_at(caustic_net(wpos, depth, sun_w, pixel_m, time_s), s, caustic_top(depth));
}
// 0.4.0: how much of the sun comes through the surface at e (Godot x, z), x plain sun: the level's own bright places and what the long waves
// gather (adapters/godot/sun_map.gd). The shafts read the same map, so each ends in its bright patch. 1 where no map is drawn
global uniform sampler2D water_sun_map : repeat_disable, filter_linear;
global uniform vec4 water_sun_org;     // centre x, z, size m, the share away from the places (0 = no map)
float sun_places(vec2 e) {
	if (water_sun_org.w <= 0.0) return 1.0;
	vec2 uv = (e - water_sun_org.xy) / water_sun_org.z + 0.5, r = min(uv, 1.0 - uv);
	float k = smoothstep(0.0, 0.1, min(r.x, r.y));
	return k > 0.0 ? mix(water_sun_org.w, textureLod(water_sun_map, uv, 0.0).r, k) : water_sun_org.w;
}
vec2 sun_slope(vec2 e) {   // the same long waves' slope (island x, y), root mean square 1, 0 past the map
	if (water_sun_org.w <= 0.0) return vec2(0.0);
	vec2 uv = (e - water_sun_org.xy) / water_sun_org.z + 0.5, r = min(uv, 1.0 - uv);
	return smoothstep(0.0, 0.2, min(r.x, r.y)) * textureLod(water_sun_map, uv, 0.0).gb;
}
float sun_wave(vec2 e) {   // the same long waves' height (root mean square 1; their crests gather the bright patches), 0 past the map
	if (water_sun_org.w <= 0.0) return 0.0;
	vec2 uv = (e - water_sun_org.xy) / water_sun_org.z + 0.5, r = min(uv, 1.0 - uv);
	return smoothstep(0.0, 0.2, min(r.x, r.y)) * textureLod(water_sun_map, uv, 0.0).a;
}
float caustic_sun(vec3 wpos, float depth, vec3 sun_w, float pixel_m, float time_s, float net_k) {
	return caustic_lamp(wpos, depth, sun_w, pixel_m, time_s, net_k)
		* mix(1.0, sun_places(wpos.xz + sun_w.xz * (max(depth, 0.0) / max(sun_w.y, 0.2))), clamp(depth / CAUS_MASK_M, 0.0, 1.0));
}
// The net from one place in its map: no breaks between its copies, no second depth past the deepest layer. For what the screen's pass does not know
// (another camera's picture, a see-through thing): the full reader for those few pixels weighed a quarter of every material's program (24 Dec; Mac: 2 to 3.5 ms)
float caustic_net_plain(vec3 wpos, float depth, vec3 sun_w, float pixel_m) {
	if (depth <= 0.0 || water_caus_k.z > 0.5) return 1.0;
	vec2 e = wpos.xz + sun_w.xz * (depth / max(sun_w.y, 0.2)); float nw = clamp(log2(max(depth, 1e-3) / CAUS_D0) / CAUS_DSTEP, 0.0, 2.0);
	vec3 s = caus_map_at(vec2(e.x, -e.y), pixel_m); float dz = max(depth - CAUS_DEPTHS[2], 0.0) / CAUS_FADE_M;
	return mix(1.0, nw < 1.0 ? mix(s.r, s.g, nw) : mix(s.g, s.b, nw - 1.0), clamp(depth / CAUS_D0, 0.0, 1.0) * inversesqrt(1.0 + dz * dz) * w_direct_share(depth));
}
// The same where the net and the places are known already: seen = SUN_SCREEN(wpos) (look/sun_screen.gdshaderinc), a 0 = they are not
float caustic_sun_seen(vec4 seen, vec3 wpos, float depth, vec3 sun_w, float pixel_m, float time_s, float net_k) {
	if (seen.a < 0.5) {
#ifdef SUN_OWN
		return caustic_sun(wpos, depth, sun_w, pixel_m, time_s, net_k);
#else
		seen.r = caustic_net_plain(wpos, depth, sun_w, pixel_m); seen.g = sun_places(wpos.xz + sun_w.xz * (max(depth, 0.0) / max(sun_w.y, 0.2)));
#endif
	}
	return caustic_at(seen.r, caustic_share(depth, net_k), caustic_top(depth)) * mix(1.0, seen.g, clamp(depth / CAUS_MASK_M, 0.0, 1.0));
}
