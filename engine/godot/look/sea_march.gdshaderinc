// Sea march 0.5.0 (0.5.0: the last step reaches tmax; 0.4.0: things across the water hide the ray too) (water surface thread, 28 Nov 2026; Gary: "water surface refraction wobble. it should be a root fix,
// physically correct for all object underwater. not just a patch fix for player model"): the ray bent at the surface,
// followed through the screen's depth until it meets whatever the screen holds there: sand, rock, grass, a body, a fish,
// alike. One model for every pixel and every object, from above (look/sea_top, the ray down into the water) and from
// below (look/sea_under, the ray up out of it). The screen was drawn along straight rays; this asks where the bent ray
// really ends, so a thing under the waves is seen where the waves put it, and moves as they move.
// 0.2.0 (independent review): one affine clip-space ray (no matrix per step); steps grow along the ray, jittered per pixel
// (and per frame under a temporal pass) so a thin fish is never stepped over the same way twice; a step that crosses from
// in front of the screen's picture to behind it is halved to the crossing, and is a hit only if the gap closes there (a
// surface). If it stays open, the ray passed behind a silhouette (her legs between the eye and the floor beyond): the march
// goes on, and a later step that comes out just under a surface is a hit; if it never does, the miss reports where it went
// behind (occ) so the caller can say what lies there without the screen.
// 0.3.0 (water surface artifacts thread, 28 Nov 2026; Gary: "many artifacts/smearing/not physically correct"): the bent
// ray lives in one medium. Refracted down into the water it can only end on something under the water; refracted up out
// of it, only on something above. 0.2.0 asked the screen's depth alone, with a tolerance that grew with the step (metres on
// a long step), so a ray passing a metre behind her dry head or shoulders "met" them and the water showed a copy of her
// dry body under the surface (the pale torn band and doubled arms), a pale rim round her head from above, and fish
// stamped onto fish behind them. Now a hit needs (1) the screen's point to be on the ray's side of the water (`side` +1:
// at or below p0's level + `wet_m`, the local wave height; -1: at or above it) and (2) the gap closed to a surface's
// thickness, not a step's length. The march is deterministic (no per-frame jitter): under TAA / FSR the jitter was never
// resolved on a transparent surface (it writes no motion vectors), so it showed as dotted, fuzzy fringes (no-jitter rule).
// The crossing test and the hidden ray's stand-in follow find_refracted_scene() in Godot-RealisticEnvironments
// (github.com/itzMeerkat/Godot-RealisticEnvironments, addons/ocean_system/shaders/spatial/water.gdshaderinc, MIT,
// (c) 2024 Ethan Truong, 2026 itzMeerkat; Gary shared it 28 Nov): a crossing is a surface only if the screen just before it
// is not far deeper (else the ray slipped behind a silhouette); a ray that stays hidden behind something meets what the
// screen can't show, and the underwater scene a few pixels back from where it went behind stands in (no separate map, so
// no stamped patches). A hidden ray is never re-accepted on a loose tolerance (0.2.0's "came out under a surface").
// Needs sea_gdt (look/sea_waves.gdshaderinc). p0, dir, cam: island coords (z up); perspective camera. Returns t (0 = miss).

float sea_lin(float d, mat4 ip) { return -(ip[2][2] * d + ip[3][2]) / (ip[2][3] * d + ip[3][3]); }   // m in front of the eye

float sea_ign(vec2 f) { return fract(52.9829189 * fract(dot(f, vec2(0.06711056, 0.00583715)))); }   // interleaved gradient noise

// is the screen's point on this pixel (view depth ls) on the ray's side of the water? pr: the ray's point, w its view depth
bool sea_wet(vec3 pr, float w, float ls, vec3 cam, float z0, float side, float wet_m) {
	vec3 ps = cam + (pr - cam) * (ls / max(w, 1e-4));
	return side * (ps.z - z0) <= wet_m;
}

float sea_march(vec3 p0, vec3 dir, float tmax, int n, float jit, mat4 pvm, mat4 ip, sampler2D dtex, vec3 cam, float side, float wet_m, out vec2 uv, out vec3 occ) {
	vec4 c0 = pvm * vec4(sea_gdt(p0), 1.0);
	vec4 c1 = pvm * vec4(sea_gdt(dir), 0.0);
	uv = vec2(0.0); occ = vec3(0.0);
	vec2 px = 1.0 / vec2(textureSize(dtex, 0));
	vec2 u0 = c0.xy / c0.w * 0.5 + 0.5;
	float t0 = 0.0;
	bool behind0 = false;                                    // the surface pixel itself is in front of the scene
	bool hidden = false;
	for (int i = 1; i <= n; i++) {
		// 0.5.0 (water thread, 4 Dec; dark hard-edged patches on the lagoon from 30 m): the last step lands ON tmax. It stopped at
		// ((n - 0.5) / n)^1.7 of it (0.73 at 3 steps), so a floor a little deeper than the caller's guess was never reached
		float t = tmax * pow((float(i) - 1.0 + jit) / (float(n) - 1.0 + jit), 1.7);
		vec4 cp = c0 + c1 * t;
		if (cp.w <= 1e-4) break;
		vec2 u = cp.xy / cp.w * 0.5 + 0.5;
		if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) break;   // off the screen
		float ds = textureLod(dtex, u, 0.0).r;
		float ls = ds > 1e-7 ? sea_lin(ds, ip) : 1e9;
		// behind: the ray is behind a scene point that is in its own medium (the sky, or anything across the water, is
		// nothing it can meet: the ray passes it)
		bool past = ds > 1e-7 && cp.w >= ls;                  // behind whatever the screen shows here
		bool behind = past && sea_wet(p0 + dir * t, cp.w, ls, cam, p0.z, side, wet_m);
		// 0.4.0: behind something across the water (her head over it, seen through the surface past her): the ray can't
		// meet it, but the screen can't show what lies behind it either, so it is hidden there just the same. 0.3.0 let
		// the ray pass and, finding nothing, fell back to the floor without the screen: a flat pale patch past her head
		// seen from above (Gary 13:41Z, waterline_shots AO_WL_VIEWS=shore)
		if (past && !behind && !hidden) {
			vec2 ul0 = (c0.xy + c1.xy * t0) / (c0.w + c1.w * t0) * 0.5 + 0.5;
			vec2 sp = (u - u0) / px;
			vec2 back = length(sp) > 1e-4 ? normalize(sp) * 3.0 * px : vec2(0.0);
			occ = vec3(clamp(ul0 - back, vec2(0.0), vec2(1.0)), max(t0, 1e-3));
			hidden = true;
		}
		if (behind && !behind0) {                            // crossed in (t0, t): a surface, or a silhouette passed behind
			float lo = t0, hi = t, gh = cp.w - ls;
			vec2 uh = u, ul = (c0.xy + c1.xy * t0) / (c0.w + c1.w * t0) * 0.5 + 0.5;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (lo + hi);
				vec4 cm = c0 + c1 * m;
				vec2 mu = cm.xy / cm.w * 0.5 + 0.5;
				float md = textureLod(dtex, mu, 0.0).r;
				float ml = md > 1e-7 ? sea_lin(md, ip) : 1e9;
				if (md > 1e-7 && cm.w >= ml && sea_wet(p0 + dir * m, cm.w, ml, cam, p0.z, side, wet_m)) { hi = m; gh = cm.w - ml; uh = mu; }
				else { lo = m; ul = mu; }
			}
			float wl = c0.w + c1.w * lo, wh = c0.w + c1.w * hi;
			float dI = wh - wl;                              // the ray's own depth change over the last bracket
			float dl = textureLod(dtex, ul, 0.0).r;
			float sl = dl > 1e-7 ? sea_lin(dl, ip) : 1e9;     // the scene just before the crossing
			float sh = wh - gh;                              // and just after
			float thick = 0.04 + 0.004 * wh;
			bool silhouette = sl > sh + dI + 6.0 * thick;
			if (gh <= dI + thick && !silhouette) { uv = uh; return hi; }
			if (!hidden) {                                   // a few pixels back from the silhouette, so filtering misses it
				vec2 sp = (uh - u0) / px;                    // the ray's direction on the screen, in pixels
				vec2 back = length(sp) > 1e-4 ? normalize(sp) * 3.0 * px : vec2(0.0);
				occ = vec3(clamp(ul - back, vec2(0.0), vec2(1.0)), max(lo, 1e-3));
			}
			hidden = true;
		}
		behind0 = behind;
		t0 = t;
	}
	return 0.0;
}
