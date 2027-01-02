// Sea waves 0.2.0 (water surface thread; 0.2.0 sea speed thread: taps along the view only where needed): reading the FFT sea (adapters/godot/fft_sea.gd) for the sea mesh and its
// shading. Ported from lagoonwater v98:
//   sea_vertex_world()  = LW_VS_HLSL: nested square rings round the camera (snap 0.25 m), each vertex moved by every
//                         cascade its spacing can carry (fade from 4 to 8 vertices per shortest wave), morph between
//                         rings, the planet's curvature (R 200 km).
//   sea_slope()         = FFT_SLOPE_HLSL: the drawn slope at a pixel (4 taps along the view, each cascade faded out
//                         by the pixel's footprint with its un-drawn slope variance kept as roughness; the short swell's
//                         ripples steeper on the long waves' crests (RipplesOnSwell 2); the 2.56 m and 0.32 m tiles
//                         broken by three turned copies (caus_tb_*: the same blend the light net uses).
//   Changes for Godot: the cascades are mipmapped (wrap-averaged), so each read takes the mip of the pixel's footprint
//   across the view instead of v98's single level (LESSONS water, tank v361); v98's 4-tap box on the 250 m cascade
//   is that mip. Gusts (v94 x1) and the ripple texture (LAB_RIPPLES 0) are off, as saved. No foam (the lagoon's
//   whitecap share is 0 at 2 m/s).
// Frames: island (x east, y north, z up) = Godot (x, -z, y). Textures read uv = island xy / patch.
#include "res://look/mip_bias.gdshaderinc"
#if defined(WHITE_WATER) || defined(WHITE_HOLE)
#define SEA_SHORT_WAVES
#endif
global uniform sampler2DArray sea_disp : filter_linear_mipmap, repeat_enable;
global uniform sampler2DArray sea_deriv : filter_linear_mipmap, repeat_enable;
global uniform vec4 sea_patch;
global uniform float sea_px;             // how many drawn pixels a read of the waves covers, seen from under water (SeaFreshEffect.FINEST)
#ifndef SEA_READ
#define SEA_READ sea_px                  // seen from the air (look/sea_top) one pixel, as it always was: there the fine waves carry the glitter
#endif
global uniform vec4 sea_ring_hi;
global uniform vec4 sea_mom_x;
global uniform vec4 sea_mom_y;
global uniform vec4 sea_mom_r;
global uniform float sea_on;
// 0.2.0 profiling switches (sea speed thread; WaterChecks writes them in, AO_SEA_PROF, 0 in play): bits strip the sea's work to
// find where its cost goes on a GPU without timers. 1 = flat colour (no shading at all: what is left is the mesh, its
// passes and blending), 2 = no wave displacement in the vertex shader, 4 = no per-pixel slope, 8 = no march / landing
// (sea_top) and no window march (sea_under), 16 = no foam. Sea_top only (6 Dec): 64 no sparkle, 128 no static floor,
// 256 no sky dome in the mirror, 512 no crest glow, 1024 no water body light (lit faces), 2048 no floor search. From below:
// 2048 no shafts, 16384 the shafts summed for each pixel here and not read from the half size picture.
#include "res://look/water_checks.gdshaderinc"
#ifndef SEA_PROF
#define SEA_PROF 0
#endif
const int sea_prof = SEA_PROF;      // a number, so that what is left out is not in the program
const float SEA_D0 = 0.0625;        // v98 GEO: finest ring spacing m
const float SEA_SNAP = 0.25;        // camera snap m
const float SEA_CURVE_M = 2.0e5;    // v6: the open water's planet radius
const float SEA_CHOP = 1.0;
const float SEA_MOD = 2.0;          // the tank's RipplesOnSwell
const float SEA_SHARP = 1.0;        // v96: the true value for 4 taps
const float SEA_TAP1 = 0.5;         // 0.2.0: 1 tap under this many mip texels of stretch along the view (sea_taps)
const float SEA_TAP2 = 2.0;         // 0.2.0: the v98 4-tap box from this many (2 taps slide into 4 over the half texel below)

#ifdef SEA_SHORT_WAVES
const float SEA_GATHER = 0.80;      // how far a storm's crest may gather its water (1 = to a knife's edge; .72 until 29 Dec, 17:55 Bangkok)
const float SEA_PUSH[4] = float[4](1.0, 1.0, 0.40, 0.15);      // a storm: which part of its way sideways each set of waves really goes (sea_disp_at says why). Whoever works out the drawn surface's slope or squeeze asks here too
const float SEA_RIPPLE[4] = float[4](1.0, 1.0, 0.85, 0.42);      // how steep each band is drawn from above: ripples of a hand's width at their full steepness were crumpled foil by the eye; what is left out is in the mirror's roughness (look/sea_top, sv)
#endif

vec3 sea_isl(vec3 g) { return vec3(g.x, -g.z, g.y); }
vec3 sea_gdt(vec3 i) { return vec3(i.x, i.z, -i.y); }

float sea_c_sel(vec4 v, int c) { return c == 0 ? v.x : (c == 1 ? v.y : (c == 2 ? v.z : v.w)); }

// sideways push and height (island m) of the cascades a ring of spacing de can carry, at still-water point X
vec3 sea_disp_at(vec2 X, float de) {
	vec3 D = vec3(0.0); float mb = mip_bias();
#ifdef SEA_SHORT_WAVES
	float held = 0.0, most = mix(SEA_GATHER, 0.50, smoothstep(0.25, 1.5, de));
#endif
	for (int c = 0; c < 4; c++) {
		float L = sea_c_sel(sea_patch, c);
		float lmin = L / sea_c_sel(sea_ring_hi, c);
		float w = c == 0 ? 1.0 : clamp((lmin / de - 4.0) / 4.0, 0.0, 1.0);
#ifdef SEA_SHORT_WAVES
		// 29 Dec, the storm (Gary: "are the actual waves good enough"): each set of waves went out where the mesh could not carry its shortest one, so 60 m from the eye all waves of 5 to 47 m lay flat, painted and not raised. It goes out by its longest
		// one now, and the map's coarser levels take the short ones away first
		w = c == 0 ? 1.0 : clamp((sea_c_sel(sea_patch, c - 1) / sea_c_sel(sea_ring_hi, c - 1) / de - 4.0) / 4.0, 0.0, 1.0); float more = c == 0 ? 0.0 : 1.9 * clamp((8.0 - lmin / de) / 4.0, 0.0, 1.0);      // (1.9: a wave wants eight squares of the mesh; on four its crest was a row of teeth, seen in motion)
#else
		const float more = 0.0;
#endif
		if (w > 0.0) {
			float lod = max(log2(max(de, 1e-5) * 256.0 / L) + more, 0.0);
#ifdef SEA_SHORT_WAVES
			vec4 at_ = w * textureLod(sea_disp, vec3(X / L, float(c)), lod - mb); vec3 pinch = vec3(w * textureLod(sea_deriv, vec3(X / L, float(c)), lod - mb).zw, at_.w);
			// A crest may come to a point, never through itself. The push sideways gathers the water at a crest; where several waves meet it gathered more than there was, the sheet crossed itself and stood open with its grey underside up. So
			// there is only so much gathering to be had (1 = all the water; most = SEA_GATHER, nearer to 1 the crest was a crease as in cloth; less where the net is coarse), and the long waves take their share first, each band held back by what the longer
			// ones left it. (All bands held back by one number was wrong: it changed from one ripple to the next, and tore at the metres the long waves push)
			float sq = -0.5 * (pinch.x + pinch.y) + sqrt(0.25 * (pinch.x - pinch.y) * (pinch.x - pinch.y) + pinch.z * pinch.z), room = max(most - held, 0.04), f = sq > 1e-3 ? room * (1.0 - exp(-sq / room)) / sq : 1.0; held += max(sq, 0.0) * f;
			if (c > 1) f = SEA_PUSH[c];      // (the waves under 6 m push a fixed part of their way. Held back point by point they folded MORE, 1.05 % of the sea against .04 % so: the holding changes within the few centimetres they push. Counted on the sea's own maps, plans/whitewater/lab/fold.py)
			D += vec3(at_.xy * f, at_.z);
#else
			D += w * textureLod(sea_disp, vec3(X / L, float(c)), lod - mb).xyz;
#endif
		}
	}
	return D;
}

// how far a point at the lens (island m) stands over the sea as the mesh round the eye draws it: its own waves (spacing SEA_D0), the sideways push undone.
// The lens is 5 cm from the eye, so 1 mm of height is 25 pixels: whoever asks where the water stands at the lens asks here (look/waterline_post.glsl holds a copy)
float sea_lens_over(vec3 p, float surf) {
	vec2 X = p.xy; vec3 D = vec3(0.0);
	for (int it = 0; it < 3; it++) { D = sea_disp_at(X, SEA_D0); X = p.xy - D.xy; }
	return p.z - (surf + D.z);
}
const float SEA_LENS_HAIR = 0.0005; // m: the mesh runs straight between its points, up to .2 mm off the wave. The water under the lens reaches this far up behind it (the sea is drawn over it), so no bare line shows between the two

float sea_bends(float over) { return smoothstep(0.0, 1.0, over); }   // how much of the bend an eye so many m over the level sees

#ifdef SEA_TOUCH
#include "res://look/sea_touch.gdshaderinc"
#endif
// the sea mesh vertex: lp = the mesh vertex (island xy, rings centred at 0), cam = island camera, surf = still level.
// Returns the world point (island) and writes the still-water point.
// the grid's own place of a vertex: how wide its ring's squares are (dl), how far it has gone over to the next ring's (m), and whether that ring has it at all (odd). Whatever is laid on the waves' height must go over the same way, or the rings
// gape where they meet: a black blade through the picture
void sea_grid(vec2 lp, float nq, out vec2 idx, out vec2 odd, out float dl, out float m) {
	float W0 = SEA_D0 * nq;
	float cheb = max(abs(lp.x), abs(lp.y));
	float l = max(0.0, ceil(log2(max(cheb, 1e-3) / W0) - 1e-3));
	dl = SEA_D0 * exp2(l);
	m = clamp((cheb / (W0 * exp2(l)) - 0.70) / 0.25, 0.0, 1.0);
	idx = round(lp / dl);
	odd = idx - 2.0 * floor(idx * 0.5);
}
#ifdef SEA_SHORT_WAVES
// 0.1.0 (29 Dec): is this corner of the net well out of the picture? Then no wave is asked for it: a storm's net has 16 times as many corners as the calm one, and two thirds of them stand behind the eye or beside the picture. Well out: by more than
// the highest wave and two squares of the net, so no triangle with a corner in the picture ever loses its shape. flat_ = where it stands without waves
bool sea_unseen(vec2 lp, vec3 cam, float surf, float nq, mat4 view, mat4 proj, out vec3 flat_) {
	vec2 idx, odd; float dl, m; sea_grid(lp, nq, idx, odd, dl, m); vec2 X = round(cam.xy / SEA_SNAP) * SEA_SNAP + idx * dl, off = X - cam.xy; float sink = dot(off, off) / (2.0 * SEA_CURVE_M);
	flat_ = vec3(X, surf - sink * sea_bends(cam.z - surf)); vec3 e = (view * vec4(flat_.x, flat_.z, -flat_.y, 1.0)).xyz; float room = 14.0 + 4.0 * dl; vec2 k = vec2(abs(proj[0][0]), abs(proj[1][1]));
	return e.z > room || any(greaterThan((abs(e.xy) * k + e.z) / sqrt(k * k + 1.0), vec2(room)));
}
#endif
vec3 sea_vertex_world(vec2 lp, vec3 cam, float surf, float nq, out vec2 still) {
	vec2 idx, odd; float dl, m; sea_grid(lp, nq, idx, odd, dl, m);
	vec2 C = round(cam.xy / SEA_SNAP) * SEA_SNAP;
	vec2 X = C + idx * dl;
	float de = dl * (1.0 + m);
	vec3 D = vec3(0.0);
#ifdef SEA_TOUCH
	float wash_ = 0.0, touch_ = 0.0;      // (between two rings of the net a corner must lie on the line of its neighbours, here as in the waves: else the sheet has cracks)
#endif
	if (sea_on > 0.5 && (sea_prof & 2) == 0) {
		D = sea_disp_at(X, de);
		if (m > 0.0 && odd.x + odd.y > 0.5) {
			vec3 Dc = vec3(0.0);
			for (int t = 1; t < 5; t++) {
				vec2 sg = vec2(float((t - 1) & 1) * 2.0 - 1.0, float((t - 1) >> 1) * 2.0 - 1.0);
				vec3 Dn = sea_disp_at(X + sg * odd * dl, de); Dc += 0.25 * Dn;
#ifdef SEA_TOUCH
				vec2 Xn = X + sg * odd * dl; wash_ += 0.25 * wash_z(Xn + Dn.xy, Dn.z); touch_ += 0.25 * touch_lift(Xn + Dn.xy, Xn, cam, de);
#endif
			}
			D = mix(D, Dc, m);
		}
	}
	still = X;
	vec3 world = vec3(X + D.xy, surf + D.z);
#ifdef SEA_TOUCH
#if defined(WHITE_WATER) || defined(WHITE_HOLE) || defined(SEA_WAKE)
	world.z += wake_lift(X, de);
#endif
	{ float z_ = wash_z(world.xy, D.z); world.z += (m > 0.0 && odd.x + odd.y > 0.5 ? mix(z_, wash_, m) : z_) - D.z; }
	float tl_ = touch_lift(world.xy, X, cam, de); world.z += m > 0.0 && odd.x + odd.y > 0.5 ? mix(tl_, touch_, m) : tl_;      // what bodies do to it (look/sea_touch.gdshaderinc)
#endif
	vec2 cv = world.xy - cam.xy;
	// The sea bends down with distance for an eye over it. Under water it runs level: bent, its far side (past 550 m for an eye 0.75 m down) came down below
	// the horizon and shone through the pass in the reef as a straight blue bar (swimmer views, 23 Dec). Over the first metre above the level it eases in
	world.z -= dot(cv, cv) / (2.0 * SEA_CURVE_M) * sea_bends(cam.z - surf);
	return world;
}

// 0.2.0 (sea speed thread, 28 Nov): how many of the 4 taps along the view a cascade read needs. The taps stand in for
// the footprint's stretch along the view (the mip already covers it across). r = that stretch in texels of the mip being
// read (along = the stretch m, fpa = the footprint across the view m; the read's texel is max(fpa, L / 256)). 4 taps
// (the v98 box) wherever r >= 2: the grazing sea is drawn exactly as before. Under that the waves (8+ texels long,
// band-limited by sea_ring_hi) barely change over the stretch, so 2 taps, then 1 under r = 0.5. No seams: the taps
// slide together as r falls, so at each switch the fewer taps sit exactly where the pairs met (independent review,
// 28 Nov: the 2 taps at +-0.2795 of the stretch hold the 4-tap box's spread).
float sea_tap_r(float along, float fpa, float L) { return along / max(fpa, L / 256.0); }
int sea_taps(float r) { return r < SEA_TAP1 ? 1 : (r < SEA_TAP2 - 0.5 ? 2 : 4); }
float sea_tap_off(int k, int n, float r) {          // tap k's place along the stretch (-0.5 .. 0.5)
	if (n == 1) return 0.0;
	if (n == 2) { float o = 0.2795 * smoothstep(SEA_TAP1, 2.0 * SEA_TAP1, r); return k == 0 ? -o : o; }
	float sm = smoothstep(SEA_TAP2 - 0.5, SEA_TAP2, r);
	float o = (k == 0 || k == 3) ? mix(0.2795, 0.375, sm) : mix(0.2795, 0.125, sm);
	return k < 2 ? -o : o;
}

// the drawn slope at a pixel: (dh/dx, dh/dy) island, and the slope variance the pixel does not draw.
// x = the pixel's island xy, Xl = its still-water point, cam = island camera, P = island pixel point.
// 0.2.0: sea_slope_j also hands back cascades 0-1's squeeze sums (jxx, jyy, jxy) where it read them at mip 0 (jl = 1),
// the very reads sea_foam_read's fold takes, so the foam reuses them (sea_foam_read_j) instead of reading them again.
// lp (22 Dec, water and light thread): the shortest reach of water read, m: waves under ~2 lp are averaged out (0 = the pixel's own footprint).
// The surface from below reads its mirror through this, so the ceiling keeps the waves' larger shapes while the net on the sand, which the
// short waves draw, stays crisp
#ifdef WHITE_WATER
varying float ww_w;      // how far a recorded event (look/white_water) owns this spot: the 250 m tile's slope gives way to its own
#endif
vec3 sea_slope_j(vec2 x, vec2 Xl, vec3 P, vec3 cam, float fine3, float lp, out vec3 jc0, out vec3 jc1, out vec2 jl) {
	jc0 = vec3(0.0); jc1 = vec3(0.0); jl = vec2(0.0);
	if (sea_on < 0.5 || (sea_prof & 4) != 0) return vec3(0.0, 0.0, 0.0047);
	vec3 vr = P - cam;
	float vl = max(length(vr), 1e-3);
	vec3 vu = vr / vl;
	float pa = max(max(length(dFdx(vu)), length(dFdy(vu))) * SEA_READ, 1e-7);
	float mu = max(abs(vu.z), 0.02);
	float fpa = vl * pa;                                  // m across the view
	vec2 alongv = vu.xy * (fpa / mu);
	float alongl = length(alongv);
#ifdef SEA_SHORT_WAVES
	// (how much water a pixel holds was told as if the sea lay level. A storm's steep back, seen nearly along itself, holds ten times that: its ripples fell between the pixels and stood there as a weave of dots, picture by picture another one. Now it is told by the sheet itself)
	vec2 px_ = dFdx(Xl) * SEA_READ, py_ = dFdy(Xl) * SEA_READ; float lx_ = length(px_), ly_ = length(py_), ar_ = abs(px_.x * py_.y - px_.y * py_.x); alongv = lx_ > ly_ ? px_ : py_; alongl = max(max(lx_, ly_), 1e-6); fpa = max(max(ar_ / alongl, 0.25 * alongl), fpa); mu = 1.0;
#endif
	float fp = max(max(fpa, 0.25 * fpa / mu), max(lp, 1e-5));
	vec3 tbw = caus_tb_weights(x);
	float sx = 0.0, sy = 0.0, dxx = 0.0, dyy = 0.0, dxy = 0.0, vxx = 0.0, vyy = 0.0;
	float j0xx = 1.0, j0yy = 1.0, j0xy = 0.0;
	float md = 1.0, mb = mip_bias();
#ifdef SEA_SHORT_WAVES
	float held = 0.0;
#endif
#ifdef SEA_FINE_TOP
	vec2 ripple = vec2(0.0);
#endif
	for (int c = 0; c < 4; c++) {
		float L = sea_c_sel(sea_patch, c);
		float tx = L / sea_c_sel(sea_ring_hi, c) * 0.125 * SEA_SHARP;
		float w = 1.0 - smoothstep(tx, 4.0 * tx, fp);
#ifdef SEA_FINE_TOP
		if (c == 3) w = 1.0 - smoothstep(0.5, 1.0, log2(fp / tx) / 4.6);      // (a storm seen from the air: waves of 4 to 67 cm. They all went out where the shortest did, 6 m from the eye, and the near sea was glass. The map's coarser levels take the short ones away first)
#endif
		if (c == 2) {
			float J0m = j0xx * j0yy - j0xy * j0xy;
			float v0 = SEA_CHOP * SEA_CHOP * (sea_mom_x.x + sea_mom_y.x + sea_mom_x.y + sea_mom_y.y);
			md = clamp(1.0 + SEA_MOD * (1.0 - J0m), 0.3, 2.5) * inversesqrt(1.0 + SEA_MOD * SEA_MOD * v0);
#ifdef SEA_SHORT_WAVES
			md = clamp(md, 0.70, 1.10);      // (every part of the sea has its ripples: nearly none in the hollows and all of them on the crests stood there as furry patches on glass. Before, 1.25 at most: a storm's crests gather the water so hard that every ripple there stood twice as steep as it was: most of them turned their backs, flat dark flecks. A crest makes its ripples a quarter steeper, then they break)
#endif
		}
		float gm = c >= 2 ? md * (c == 3 ? clamp(fine3, 0.0, 1.0) : 1.0) : 1.0;
		float lod = max(log2(max(max(fpa, lp), 1e-5) * 256.0 / L), 0.0);
		float tr = sea_tap_r(alongl, fpa, L);
		int nk = sea_taps(tr);
		float fk = 1.0 / float(nk);
		vec3 a = vec3(0.0), b = vec3(0.0);
		// 0.2.0: the finest cascade adds nothing where fine3 is 0 (the top side): its reads are skipped
		if ((w > 0.0 || c < 2) && !(c == 3 && fine3 <= 0.0)) {
			for (int v = 0; v < 3; v++) {
				float wv = (c < 2) ? (v == 0 ? 1.0 : 0.0) : tbw[v];
				if (wv > 0.001) {
					vec2 rc = v == 0 ? vec2(1.0, 0.0) : (v == 1 ? vec2(0.8, 0.6) : vec2(0.28, 0.96));
					vec3 av = vec3(0.0), bv = vec3(0.0);
					for (int k = 0; k < 4; k++) {
						if (k >= nk) break;
						vec2 xk = Xl + alongv * sea_tap_off(k, nk, tr);
						vec2 xv = (c < 2 || v == 0) ? xk : (v == 1 ? caus_tb_x1(xk) : caus_tb_x2(xk));
						vec3 uk = vec3(xv / L, float(c));
						vec4 g4 = textureLod(sea_deriv, uk, lod - mb);
						float dxy_ = textureLod(sea_disp, uk, lod - mb).w;
						av += fk * g4.xyz;
						bv += fk * vec3(g4.w, dxy_, 0.0);
					}
					if (c >= 2 && v > 0) {
						// each copy's slope and squeeze turned back into the world (g' = R^T g, J' = R^T J R)
						vec2 gv = vec2(rc.x * av.x + rc.y * av.y, -rc.y * av.x + rc.x * av.y);
						float jxx = av.z, jyy = bv.x, jxy = bv.y;
						float cc = rc.x * rc.x, ss = rc.y * rc.y, cs2 = rc.x * rc.y;
						float nxx = cc * jxx + 2.0 * cs2 * jxy + ss * jyy;
						float nyy = ss * jxx - 2.0 * cs2 * jxy + cc * jyy;
						float nxy = (cc - ss) * jxy + cs2 * (jyy - jxx);
						av = vec3(gv, nxx);
						bv = vec3(nyy, nxy, bv.z);
					}
					a += wv * av;
					b += wv * bv;
				}
			}
		}
		a *= gm; b *= gm;
#ifdef WHITE_WATER
		if (c == 0) { a *= 1.0 - ww_w; b *= 1.0 - ww_w; }
#endif
#ifdef SEA_SHORT_WAVES
		{      // (the slope belongs to the sheet as it is drawn, held back like it. It was worked out from the whole push: where that folds, the slope ran off to a wall, and dark scribbles stood on smooth water)
			float sq = -0.5 * (a.z + b.x) + sqrt(0.25 * (a.z - b.x) * (a.z - b.x) + b.y * b.y), room = max(SEA_GATHER - held, 0.04), f = c > 1 ? SEA_PUSH[c] : (sq > 1e-3 ? room * (1.0 - exp(-sq / room)) / sq : 1.0); held += max(sq, 0.0) * f; a.z *= f; b *= f;
		}
#endif
#ifdef SEA_FINE_TOP
		a.xy *= SEA_RIPPLE[c];
		if (c > 1) { ripple += w * a.xy; a = vec3(0.0); b = vec3(0.0); }      // (kept apart from the great waves' squeeze: the slope is divided by it, and at a crest that gathers its water five times over every ripple stood five times as steep. The sunny side of a near wave looked like rock)
#endif
		sx += w * a.x; sy += w * a.y;
		dxx += w * a.z; dyy += w * b.x; dxy += w * b.y;
		float un = (1.0 - w * w) * gm * gm;
#ifdef SEA_FINE_TOP
		if (c == 3) un = max(un, clamp(log2(fp / tx) / 4.6, 0.0, 1.0) * gm * gm);      // (what the coarser levels took away is still there, as roughness)
#endif
		vxx += un * sea_c_sel(sea_mom_x, c);
		vyy += un * sea_c_sel(sea_mom_y, c);
		if (c < 2) {
			j0xx += a.z; j0yy += b.x; j0xy += b.y;
			if (lod <= 0.0) { if (c == 0) { jc0 = vec3(a.z, b.x, b.y); jl.x = 1.0; } else { jc1 = vec3(a.z, b.x, b.y); jl.y = 1.0; } }
		}
	}
	vxx += sea_mom_r.x * md * md;
	vyy += sea_mom_r.y * md * md;
	vec3 nn = vec3(dxy * sy - sx * (1.0 + dyy), sx * dxy - (1.0 + dxx) * sy, (1.0 + dxx) * (1.0 + dyy) - dxy * dxy);
	nn.z = max(nn.z, 0.05 * length(nn.xy) + 1e-4);
	vec2 g = -nn.xy / nn.z;            // the slope of the surface as drawn (the crests' squeeze in it)
#ifdef SEA_FINE_TOP
	g += ripple;
#endif
	return vec3(g, vxx + vyy);
}
vec3 sea_slope(vec2 x, vec2 Xl, vec3 P, vec3 cam, float fine3) {
	vec3 j0, j1; vec2 jl;
	return sea_slope_j(x, Xl, P, cam, fine3, 0.0, j0, j1, jl);
}
