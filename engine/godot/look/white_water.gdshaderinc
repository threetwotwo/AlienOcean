#ifndef WHITE_WATER_INC
#define WHITE_WATER_INC
// White water 0.1.0 (29 Dec 2026): a recorded event of moving water (tools/white_water/flip.cpp: a breaking wave that really fell over) played back on the sea. The record is a displacement of the still surface, as the
// sea's own waves are, so the same mesh maths, the same water and the same light draw it; it may fold over itself, which no sum of waves can.
// Two programs of look/sea_top use this: WHITE_WATER = the event's own fine mesh; WHITE_HOLE = the sea round it, which makes room.
const int WW_MAX = 12;
global uniform mat4 ww_a;      // the first four events' places: island x, y of the middle, heading (cos, sin); a column each
global uniform mat4 ww_b;
global uniform mat4 ww_c;
global uniform mat4 ww_a2;     // length m, width m, how much it is there (0..1), 1 = in use
global uniform mat4 ww_b2;
global uniform mat4 ww_c2;
// How foam dies (Gary, 29 Dec: "make sure they die off in a good way"): holes open in it and grow, what is left between them is lace, the lace thins to threads and clots down the wind, and those go last (tools/white_water/foam_age.py: a tile that
// says how long each spot lasts). x = where, m along the wind and across it; c = how much foam is left, 1..0: just that share is white. Gives how white it is here and how thick it lies. One tile and the same tile a third as large, in place of forty noises
uniform sampler2D ww_age : filter_linear_mipmap_anisotropic, repeat_enable;
vec2 ww_dies(vec2 x, float c, float along) {
	vec2 p = x / vec2(4.0 * along, 4.0); float lod = log2(max(max(length(dFdx(x)), length(dFdy(x))), 1e-4) * 128.0), near_ = 1.0 - smoothstep(2.6, 5.4, lod), far_ = smoothstep(6.4, 9.0, lod);
	// three sizes of the same: what a wave leaves is torn into fields some metres wide, those into lace, and that into froth. (One size alone was a leopard's coat, and far off, where its holes are smaller than a pixel, a grey smear)
	float r = 0.9 * (texture(ww_age, vec2(p.x * 0.97 - p.y * 0.24, p.x * 0.24 + p.y * 0.97) * vec2(0.115, 0.165) + 0.61).r - 0.5);
	float mid = texture(ww_age, p).r - 0.5, few = texture(ww_age, vec2(p.x * 0.94 - p.y * 0.34, p.x * 0.34 + p.y * 0.94) * 3.1 + 0.27).r - 0.5; r += mid + 0.30 * few;
	c = clamp(c, 0.0, 1.0); float t = 1.0 - 2.0 * c, over = r - 0.86 * t * (0.72 + 0.28 * t * t);      // (the share under which three such tiles laid together fall)
	return vec2(mix(smoothstep(0.0, mix(0.55, 0.12, near_), over + 0.2 * (1.0 - near_)), c, far_) * smoothstep(0.0, 0.03, c), mix(clamp(0.10 + 0.75 * over + 0.50 * mid + 0.45 * few, 0.0, 1.0), 0.45, far_));      // (thick in the middle of its walls, thin at every edge)
}
// Foam's body (Gary, 29 Dec, film 3: "make the foam layer more foamy/add more thickness"): puffs grown on puffs (tools/white_water/foam_skin.py). r = height 0..1, g = how much sky it sees, ba = slope along x and y / 4 + .5
uniform sampler2D ww_skin : filter_linear_mipmap_anisotropic, repeat_enable;
const float WW_SKIN_M = 5.0;                // a tile of it, m
vec4 ww_puffs(vec2 x) {      // the skin at x (in tiles): height 0..1, sky seen, slope
	vec4 big = texture(ww_skin, x), few = texture(ww_skin, vec2(x.x * 0.8 - x.y * 0.6, x.x * 0.6 + x.y * 0.8) * 4.3 + 0.37); vec2 fs = (few.ba - 0.5) * 4.0;
	return vec4(0.80 * big.r + 0.20 * few.r, big.g * mix(1.0, few.g, 0.6), (big.ba - 0.5) * 4.0 + 0.6 * vec2(fs.x * 0.8 + fs.y * 0.6, -fs.x * 0.6 + fs.y * 0.8));
}
#ifdef WHITE_VEIL
uniform sampler2D ww_veil : filter_linear_mipmap_anisotropic, repeat_enable;      // tools/white_water/foam_cloud.py: the sky's own clouds, laid on the water. r = how full (every value as often), g = the round heads on the full parts, ba = slope / 2 + .5
vec4 ww_folds(vec2 x) {      // x: m along the wind and along the crests. How full it is here 0..1, slope both ways, heads. (29 Dec: "Soft cloudy wisps. Can you use cloud work?")
	vec4 b = texture(ww_veil, x / 16.0); return vec4(b.r, (b.ba - 0.5) * 2.0, b.g);
}
float ww_wisps(float full, float heads, float m) {      // the share m of the water is under it: a thin skin that lets the water through, a full heart (as look/sky_map dens)
	float x = clamp((full - 1.0 + m) / (0.30 + 0.45 * m), 0.0, 1.0); return 1.0 - exp(-1.7 * pow(x, 1.25) * (0.20 + 1.5 * heads));
}
global uniform float sea_clock;         // the waves' own clock, s
global uniform float sea_top_sd;        // how high the crests of the whole sea stand: their spread, m (FftSea)
// the light inside a crest, nits, seen along the look d (from the eye on, island frame): sun (lux, toward Ls) and sky (lux) come in at the wave's back and top, cross the water in between and leave toward the eye. One law for both sides of the surface
vec3 ww_through(vec2 X, vec3 d, vec3 Ls, float sun, vec3 sky) {
	float h = 0.0; vec2 big = vec2(0.0); for (int c = 0; c < 3; c++) { vec3 u = vec3(X / sea_c_sel(sea_patch, c), float(c)); h += texture(sea_disp, u).z; big += (c == 2 ? 0.5 : 1.0) * texture(sea_deriv, u).xy; }
	float up_ = smoothstep(-0.2, 2.3, h / sea_top_sd), lens_ = mix(9.0, 1.9, up_), dh = max(length(d.xy), 1e-3), lh = max(length(Ls.xy), 1e-3);      // (h in spreads: 2.3 is a high crest. lens_: metres of water behind this spot)
	float face_ = smoothstep(-0.10, 0.45, dot(big, d.xy) / dh), behind = clamp(0.5 + 0.5 * dot(Ls.xy, d.xy) / (dh * lh), 0.0, 1.0);      // (the wave's face, not each ripple's: a ripple that looked away was a dark blot)
	float cw = cos(acos(clamp(dot(Ls, d), -1.0, 1.0)) / 1.333), fwd = 0.51 / (12.566 * pow(1.49 - 1.4 * cw, 1.5));      // (water sends most of the light on, forward: g .7)
	vec3 through = exp(-(water_a + vec3(0.02, 0.0, 0.055)) * lens_);
	return vec3(0.42, 1.0, 0.98) * (sun * mix(vec3(1.0), water_sun_in, 0.5) * (0.055 + fwd * behind) * (1.0 - 0.5 * clamp(Ls.z, 0.0, 1.0)) + 0.30 * sky / PI * vec3(0.75, 1.0, 0.95)) * through * (1.0 - exp(-0.8 * lens_)) * up_ * up_ * mix(0.25, 1.0, face_);
}
#endif
float ww_window(vec2 uv, float there) {      // 1 where the event owns the water, 0 at its rim
	vec2 e = min(uv, 1.0 - uv); return there * smoothstep(0.05, 0.23, e.x) * smoothstep(0.05, 0.30, e.y);
}
vec2 ww_uv(vec2 X, vec4 at, vec4 sz) { vec2 d = X - at.xy; return vec2(d.x * at.z + d.y * at.w, -d.x * at.w + d.y * at.z) / sz.xy + 0.5; }
bool ww_taken(vec2 X) {      // does an event draw the sea here?
	for (int i = 0; i < WW_MAX; i++) {
		vec4 at = i < 4 ? ww_a[i] : (i < 8 ? ww_b[i - 4] : ww_c[i - 8]), sz = i < 4 ? ww_a2[i] : (i < 8 ? ww_b2[i - 4] : ww_c2[i - 8]); if (sz.w < 0.5) continue;
		vec2 uv = ww_uv(X, at, sz); if (min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)) > 0.0 && sz.z > 0.0 && min(uv.x, uv.y) > 0.042 && max(uv.x, uv.y) < 0.958) return true;      // (the event's own sheet goes on under it for another .036 of its width, lying as the sea lies: so no gap can open between the two)
	}
	return false;
}
#ifdef WHITE_WATER
uniform sampler2DArray ww_rec : filter_linear, repeat_disable;      // along, height (m), foam; a layer a picture
uniform sampler2DArray ww_ride : filter_linear, repeat_disable;     // which water lies there: two shifts of the foam's pattern (m, along and across), that take turns (tools/white_water/record.cpp)
uniform float ww_turns = 14.0;               // pictures one of them lasts
uniform vec4 ww_dim;                        // the record's length and width m, how many pictures, texels along
uniform vec4 ww_at;                         // island x, y of its middle, heading cos, sin
uniform vec4 ww_run;                        // the picture now (with its fraction), how many times larger than life, how much it is there, texels across
varying vec2 ww_p;
const float WW_BODY_M = 0.42;               // how high the thickest foam stands over the water it lies on, m (x the event's size)
varying vec2 ww_q;                          // how little each of the two patterns is drawn out here, 0..1
float ww_heap(float air) { return smoothstep(0.10, 0.60, air); }      // how much of that height foam with so much air has
vec2 ww_wind(vec2 v, vec2 wd) { return vec2(dot(v, wd), dot(v, vec2(-wd.y, wd.x))); }
float ww_open(vec2 uv) { float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); return mix(textureLod(ww_rec, vec3(uv, a), 0.0).w, textureLod(ww_rec, vec3(uv, a + 1.0), 0.0).w, f - a); }      // how much of the sky it sees
vec3 ww_tap(vec2 uv) { float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); return mix(textureLod(ww_rec, vec3(uv, a), 0.0).xyz, textureLod(ww_rec, vec3(uv, a + 1.0), 0.0).xyz, f - a) * vec3(ww_run.yy, 1.0); }
vec4 ww_shift(vec2 uv, out float first) {      // the two shifts here, life size, and how much of the first is shown. Each starts afresh while the other is seen
	float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); first = smoothstep(0.12, 0.88, 1.0 - abs(2.0 * fract(f / ww_turns + 0.25 * sin(TAU * (uv.x + 0.3 * uv.y)) + 0.25 * sin(TAU * (0.7 * uv.y - 0.6 * uv.x) + 1.0)) - 1.0));      // (every place at its own moment: record.cpp own())
	return mix(textureLod(ww_ride, vec3(uv, a), 0.0), textureLod(ww_ride, vec3(uv, a + 1.0), 0.0), f - a) * ww_run.y;
}
vec2 ww_turn(vec2 l) { return vec2(l.x * ww_at.z - l.y * ww_at.w, l.x * ww_at.w + l.y * ww_at.z); }
vec3 ww_long(vec2 X) {      // the great waves alone (over some 60 m): what the event rides on. (Averaged over 94 m as it was, the 180 m wave itself lost a third of its height, and the event's foot met the sea at a bank 2 m high)
	vec3 D = vec3(0.0); for (int k = 0; k < 4; k++) D += 0.25 * textureLod(sea_disp, vec3((X + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 15.6) / sea_patch.x, 0.0), 3.0).xyz; return D;
}
vec3 ww_vertex(vec2 uv, vec3 cam, float surf, float w_, float nq_, out vec2 still, out vec2 calm) {
	vec2 sz = ww_dim.xy * ww_run.y, l = (uv - 0.5) * sz; still = ww_at.xy + ww_turn(l);
	// at its rim it reads the waves as coarsely as the sea's own mesh does there: read finer, the two stood up to 2 m apart and a black gap ran round the event
	vec2 gi, odd; float dl, m; sea_grid(still - round(cam.xy / SEA_SNAP) * SEA_SNAP, nq_, gi, odd, dl, m); float de = mix(max(dl * (1.0 + m), SEA_D0), max(sz.x / 256.0, SEA_D0), smoothstep(0.03, 0.4, w_));
	vec3 F = sea_disp_at(still, de), r = ww_tap(uv); vec3 all_ = textureLod(sea_disp, vec3(still / sea_patch.x, 0.0), 0.0).xyz;
	vec3 lg = ww_long(still), D = lg + (1.0 - w_) * (all_ - lg) + mix(1.0, 0.55, w_ * w_) * (F - all_) + w_ * vec3(ww_turn(vec2(r.x, 0.0)), r.y);      // (the sea's shorter waves stay whole until the event itself is there: all of it gone over within a few metres drew the water at its foot out to four times its length, and the foam on it into a comb)
	{      // the foam's own body lifts the sheet: puffs of half a metre and more; the smaller ones are drawn (sea_foam_shade)
		vec2 e = vec2(1.0 / ww_dim.w, 1.0 / ww_run.w); vec3 a = ww_tap(uv + vec2(e.x, 0.0)), b = ww_tap(uv - vec2(e.x, 0.0)), g = ww_tap(uv + vec2(0.0, e.y)), h = ww_tap(uv - vec2(0.0, e.y));
		vec3 pu = vec3(2.0 * e.x * sz.x + a.x - b.x, 0.0, a.y - b.y), pv = vec3(g.x - h.x, 2.0 * e.y * sz.y, g.y - h.y);
		// a pattern the water has drawn out more than about twice its length reads as silk, not as foam: there the other one, which started later, takes over sooner
		{ float n_; vec4 da = ww_shift(uv + vec2(e.x, 0.0), n_) - ww_shift(uv - vec2(e.x, 0.0), n_), db = ww_shift(uv + vec2(0.0, e.y), n_) - ww_shift(uv - vec2(0.0, e.y), n_); vec3 G = vec3(dot(pu, pu), dot(pu, pv), dot(pv, pv)); float dg = max(G.x * G.z - G.y * G.y, 1e-6);
		for (int k = 0; k < 2; k++) { vec2 xu = vec2(2.0 * e.x * sz.x, 0.0) + (k == 0 ? da.xy : da.zw), xv = vec2(0.0, 2.0 * e.y * sz.y) + (k == 0 ? db.xy : db.zw); vec3 F_ = vec3(dot(xu, xu), dot(xu, xv), dot(xv, xv));
			float tr = 0.5 * (G.z * F_.x - 2.0 * G.y * F_.y + G.x * F_.z) / dg, dt = max((F_.x * F_.z - F_.y * F_.y) / dg, 0.0), ro = sqrt(max(tr * tr - dt, 0.0)), far_ = sqrt(max(tr + ro, 1e-6)), near_ = sqrt(max(tr - ro, 1e-6)), odd_ = max(far_, 1.0 / near_); float q_ = 1.0 - smoothstep(1.7, 3.6, odd_); calm[k] = q_; } }
		vec3 n = normalize(cross(pu, pv)); float up = 0.0, first; vec4 go = ww_shift(uv, first);
		for (int k = 0; k < 2; k++) up += (k == 0 ? first : 1.0 - first) * textureLod(ww_skin, ww_wind(still + ww_turn(k == 0 ? go.xy : go.zw), ww_at.zw) / (ww_run.y * WW_SKIN_M), 5.0).x;
		D += vec3(ww_turn(n.xy), n.z) * (ww_heap(r.z) * w_ * WW_BODY_M * ww_run.y * (0.15 + 1.5 * up));
	}
	// Two meshes meet at the rim, and their corners do not match: the one stands a hand over the other, and a look that slips in between sees neither (a row of black or pale dashes). So the sheet's last strip bends: on the far side up, over the sea's cut edge;
	// on the near side down, a skirt under it. The strip lies over water that both draw alike
	vec2 er = min(uv, 1.0 - uv), side = er.x * sz.x < er.y * sz.y ? vec2(sign(uv.x - 0.5), 0.0) : vec2(0.0, sign(uv.y - 0.5));
	float lie = clamp(4.0 * dot(ww_turn(side), normalize(still - cam.xy)), -1.0, 1.0); D.z += (lie > 0.0 ? 0.09 : 0.26) * de * lie * (1.0 - smoothstep(0.006, lie > 0.0 ? 0.085 : 0.054, min(er.x, er.y)));
	vec3 w = vec3(still + D.xy, surf + D.z); vec2 cv = w.xy - cam.xy; w.z -= dot(cv, cv) / (2.0 * SEA_CURVE_M) * sea_bends(cam.z - surf); return w;
}
vec3 ww_normal(out float foam, out float high) {      // of the recorded sheet, island frame; it may look down
	vec2 e = vec2(1.0 / ww_dim.w, 1.0 / ww_run.w), sz = ww_dim.xy * ww_run.y; vec3 c = ww_tap(ww_p), a = ww_tap(ww_p + vec2(e.x, 0.0)), b = ww_tap(ww_p - vec2(e.x, 0.0)), g = ww_tap(ww_p + vec2(0.0, e.y)), h = ww_tap(ww_p - vec2(0.0, e.y));
	vec3 pu = vec3(2.0 * e.x * sz.x + (a.x - b.x), 0.0, a.y - b.y), pv = vec3(g.x - h.x, 2.0 * e.y * sz.y, g.y - h.y), n = normalize(cross(pu, pv)); foam = c.z; high = c.y / ww_run.y;
	return vec3(ww_turn(n.xy), n.z);
}
#endif
#endif
