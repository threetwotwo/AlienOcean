// Sand close glints 0.1.0 (Audit lagoon slice gaps thread, 29 Nov 2026): a port of the Unreal seabed sand's two close glint passes,
// M_Seabed seabed_sand v58 (/mnt/project-files/world/textures/unreal/stages/seabed_sand_v58.py, the HLSL after "v27 jewels"), which
// the Godot port never carried over. Gary 29 Nov 01:40Z: "Port them" (the colourful glitter and starbursts he approved on 23 Oct,
// v28: "glints look good").
//   1. v23 sparkle: single clear grains (0.2 mm) whose facet mirrors the sun into the eye, 1.5 px dots, each blinking on its own clock
//      (~45 % on, ~1.25 s), more in the dark cells of the light net than on the bright lines.
//   2. v27/v28 jewels: in cells ~24 screen px wide, now and then one whole clear grain with a face turned to the light: a white-hot
//      core or lit face, a four-point star (arms 3.5-7 px, most small, a few big) and a coloured halo (a metal-like reflection, hue
//      round the star). They gather on the glitter path (toward the sun's mirror) and on the light net's lines, and pulse.
// Both live inside 1.5 m (Unreal's ghand: they fade over 1.0-1.5 m, where the shared Glitter in world_surface takes over out to 8 m).
// Units as Unreal: x = island xy in cm, jx/jy its screen derivatives, dist in cm. Frame: island (x east, y north, z up).
// Values = the v58 SAND_LOOK: Glint (0.55, 0.75, 0.12, 2.5), Jewel (0.08, 7.0, 0.85, 2500.0), grain tile FT 1.7 cm.
// Lighting (Godot side): the caller lights the result with the sun in light() as a GGX peak at the pixel's roughness (the pixel's
// normal is the half vector, so D = 1 / (pi a^2)), F0 0.08 (Unreal Specular 1 on a glinting grain) or the jewel's tint x 0.9 on its
// metal parts. Sun shadow and the light net act on it through ATTENUATION and sun_under, as in Unreal (no jewels in shade).

const vec4 SJ_GLINT = vec4(0.55, 0.75, 0.12, 2.5);
const vec4 SJ_JEWEL = vec4(0.08, 7.0, 0.85, 2500.0);
const float SJ_FT = 1.7;

struct SandJewel { float gm; float jm; float jmet; vec3 tint; float rough; };

vec3 sj_hash(vec2 id, float lv, float off) {
	vec3 g3 = fract(id.xyx * vec3(0.1031, 0.1030, 0.0973) + lv * 0.37 + off);
	g3 += dot(g3, g3.yzx + 33.33);
	return fract((g3.xxy + g3.yzz) * g3.zyx);
}

// x cm, jx/jy = dFdx/dFdy(x), nrm = the sand's shading normal, vw = toward the eye, Ld = toward the (refracted) sun, all island frame;
// dist_cm from the eye; caus = the light net here (mean ~1); T = seconds.
SandJewel sand_close_glints(vec2 x, vec2 jx, vec2 jy, vec3 VN, vec3 nrm, vec3 vw, vec3 Ld, float dist_cm, float caus, float T) {
	SandJewel R; R.gm = 0.0; R.jm = 0.0; R.jmet = 0.0; R.tint = vec3(1.0); R.rough = SJ_GLINT.z;
	float ghand = 1.0 - smoothstep(100.0, 150.0, dist_cm);
	if (ghand <= 0.0 || Ld.z <= 0.0) return R;
	vec4 Glint = SJ_GLINT, Jewel = SJ_JEWEL;
	float fw = max(length(jx), length(jy)) + 1e-5;
	float gcell = 0.035 * SJ_FT / 3.0;
	vec2 wob = 0.02 * vec2(sin(dot(x, vec2(0.041, 0.017)) - 1.9 * T) + 0.6 * sin(dot(x, vec2(-0.023, 0.052)) - 2.7 * T),
	                       sin(dot(x, vec2(0.013, -0.047)) - 2.3 * T) + 0.6 * sin(dot(x, vec2(0.057, 0.021)) - 1.6 * T));
	vec3 Lu0 = normalize(Ld + vec3(0.0, 0.0, 1e-4));
	vec3 Lu = normalize(Lu0 + vec3(wob, 0.0));
	vec3 Hv = normalize(Lu + vw);
	float jdet = jx.x * jy.y - jx.y * jy.x;
	jdet = (abs(jdet) < 1e-10) ? 1e-10 : jdet;
	float apx = abs(jdet);
	float glf = max(log2(max(fw * 3.0 / gcell, 1.0)), 0.0);
	float gl0 = floor(glf), gfr = glf - gl0;
	float th = max(Glint.w, 0.1) * 0.0174533 * 0.5;
	float c2c = 0.5 * (0.5 * th) * (0.5 * th);
	// 1. v23 sparkle
	float sglit = 0.0;
	for (int lv = 0; lv < 2; lv++) {
		float glv = gl0 + float(lv);
		float wl = (lv == 0) ? (1.0 - gfr) : gfr;
		float gsz = gcell * exp2(glv);
		vec2 gid = floor(x / gsz);
		vec3 gh = sj_hash(gid, glv, 0.0);
		vec3 g4 = fract(gh * vec3(7.13, 5.71, 3.37) + 0.21);
		vec2 cw = (gid + 0.25 + 0.5 * g4.xy) * gsz;
		float rg = gcell * (0.28 + 0.12 * g4.z);
		vec2 d = cw - x;
		vec2 sp = vec2(jy.y * d.x - jy.x * d.y, jx.x * d.y - jx.y * d.x) / jdet;
		float ing = 1.0 - smoothstep(0.7, 1.0, length(d) / rg);
		float area = clamp(3.14159 * rg * rg / apx, 0.0, 1.0);
		float n = exp2(2.0 * glv) * clamp(Glint.x, 0.0, 1.0);
		float cn = min(c2c * max(n, 1e-3), 0.09);
		float gth = acos(1.0 - gh.y * 0.3);
		float gph = 6.2831853 * gh.z;
		vec3 gt3 = vec3(sin(gth) * cos(gph), sin(gth) * sin(gph), 0.0) / max(cos(gth), 0.3);
		vec3 facet = normalize(nrm + gt3);
		float catch_ = exp(-(1.0 - dot(facet, Hv)) / cn) * step(gh.x, clamp(n, 0.0, 1.0));
		// refined (Gary 29 Nov "glints seem to be the same value"): a soft round point (gaussian, radius 0.55-0.95 px by grain) instead of
		// Unreal's hard 1.6 px disc, which read as square white pixels and shimmers under TAA
		float rpx = 0.55 + 0.4 * g4.z;
		float disc = max(exp(-dot(sp, sp) / (2.0 * rpx * rpx)), ing);
		float pl = catch_ * Glint.y * clamp(1.0 - (glv - 9.0) / 3.0, 0.0, 1.0);
		float hz = fract(gh.x * 91.37 + gh.y * 47.13 + gh.z * 13.71 + glv * 0.618);
		float gvis = clamp(area / 0.01, 0.0, 1.0) * clamp(1.25 - 0.4 * caus, 0.0, 1.0);
		// a gentle swell in and out (on ~45 % of a 1.25 s cycle as Unreal, but eased, never a pop: no-jitter rule)
		float ph = fract(T * 0.8 + gh.x * 13.7 + gh.z * 5.3);
		float blink = smoothstep(0.55, 0.68, ph) * (1.0 - smoothstep(0.88, 1.0, ph));
		// each grain its own brightness: a facet's size and how squarely it faces the sun vary, so most glints are faint, a few bright
		// (power law: brightness = h^3, 1 in 8 above half)
		float br = 0.08 + 0.92 * pow(fract(gh.z * 71.3 + gh.x * 3.1), 3.0);
		// and the grain's light is its share of the pixel (a 0.2 mm grain is a few % of a pixel at arm's length): nearer = brighter,
		// so the field reads in depth instead of one flat value (Unreal skipped this: every glint clipped to white)
		float cov = clamp(area * 8.0, 0.1, 1.0);
		sglit += wl * disc * step(hz, pl * gvis) * blink * br * cov;
	}
	// 2. v27/v28 jewels
	float jbest = 0.0, jmet = 0.0; vec3 jtint = vec3(1.0); float jrgh = Glint.z;
	float avis = clamp(3.14159 * (gcell * 0.34) * (gcell * 0.34) / apx, 0.0, 1.0);
	float jvis = clamp(avis / 0.01, 0.0, 1.0) * clamp(1.25 - 0.4 * caus, 0.0, 1.0);
	float jch = clamp(dot(Hv, VN), 0.05, 1.0);
	float jpath = exp(-(1.0 - jch * jch) / (jch * jch) / 0.64) * clamp(0.25 + 0.5 * caus, 0.0, 1.0);
	if (Jewel.x > 0.0 && jvis * jpath > 0.001) {
		float jf = max(log2(max(fw * 24.0 / gcell, 1.0)), 0.0);
		float jl0 = floor(jf), jfr = jf - jl0;
		float sq = sqrt(apx);
		for (int jv = 0; jv < 2; jv++) {
			float jl = jl0 + float(jv);
			float jw = (jv == 0) ? (1.0 - jfr) : jfr;
			float jsz = gcell * exp2(jl);
			vec2 jid = floor(x / jsz);
			vec3 jh = sj_hash(jid, jl, 0.5);
			float nj = (jsz / gcell) * (jsz / gcell) * clamp(Glint.x, 0.0, 1.0);
			float pj = min(Jewel.x * nj, jsz * jsz / apx / max(Jewel.w, 1.0)) * Glint.y / 0.75 * jpath;
			vec2 hq = floor(Hv.xy / 0.06 + jh.yz);
			vec3 k3 = fract(vec3(jh.x + hq.x * 0.1031, jh.y + hq.y * 0.1030, jh.z + jl * 0.0973));
			k3 += dot(k3, k3.yzx + 33.33);
			float ha = fract((k3.x + k3.y) * k3.z);
			vec2 tw2 = fract(Hv.xy / 0.06 + jh.yz);
			float al = (1.0 - abs(2.0 * tw2.x - 1.0)) * (1.0 - abs(2.0 * tw2.y - 1.0));
			if (ha > pj || al < 0.05) continue;
			vec3 j4 = fract(jh * vec3(7.13, 5.71, 3.37) + 0.21);
			vec2 jc = (jid + 0.25 + 0.5 * j4.xy) * jsz;
			float jr = gcell * (0.7 + 0.5 * j4.z);
			vec2 jd = jc - x;
			float jin = 1.0 - smoothstep(0.85, 1.0, length(jd) / jr);
			float jrpx = jr / sq;
			float big = clamp((jrpx - 1.5) / 2.0, 0.0, 1.0);
			float jph = 6.2831853 * jh.z * 1.7;
			vec2 fd = vec2(cos(jph), sin(jph)), fd2 = vec2(cos(jph + 1.2), sin(jph + 1.2));
			vec2 dn = -jd / jr;
			float u1 = dot(dn, fd), u2 = dot(dn, fd2);
			float fl = clamp((u1 - 0.2) * 10.0, 0.0, 1.0) * clamp((0.55 - u2) * 10.0, 0.0, 1.0) * jin * big;
			float ft = clamp((u1 - 0.2) / 0.6, 0.0, 1.0);
			vec2 dS = jd + fd * (jr * 0.6 * big);
			vec2 sp = vec2(jy.y * dS.x - jy.x * dS.y, jx.x * dS.y - jx.y * dS.x) / jdet;
			float r = length(sp);
			float ph = fract(T * 0.8 + jh.x * 13.7 + jh.z * 5.3);
			float pulse = 0.35 + 0.65 * smoothstep(0.0, 0.25, ph) * (1.0 - smoothstep(0.6, 0.95, ph));
			float st = smoothstep(0.05, 0.5, al) * pulse * jvis;
			float cr = min(min(jc.x - jid.x * jsz, (jid.x + 1.0) * jsz - jc.x), min(jc.y - jid.y * jsz, (jid.y + 1.0) * jsz - jc.y)) / sq;
			float lim = max(cr - 0.3, 0.0);
			float bj = fract(jh.x * 31.7 + jh.y * 17.3);
			float L = max(min(max(Jewel.y * (0.5 + 0.5 * bj * bj * bj) * sqrt(clamp(jrpx / 0.3, 0.0, 1.0)), 3.5) + 0.6 * jrpx, lim), 1e-3);
			vec2 a2 = abs(sp);
			float arm = max(exp(-a2.y * a2.y / 0.2) * pow(clamp(1.0 - a2.x / L, 0.0, 1.0), 1.5),
			                exp(-a2.x * a2.x / 0.2) * pow(clamp(1.0 - a2.y / L, 0.0, 1.0), 1.5));
			float hr = max(min(min(2.2, 1.5 * jrpx + 0.6) + 0.35 * jrpx, lim), 1e-3);
			float halo = exp(-2.0 * (r / hr) * (r / hr)) * step(r, lim);
			float core = clamp((0.9 - r) / 0.25, 0.0, 1.0);
			float hot = max(core, fl * (0.55 + 0.45 * ft));
			float jbr = 0.35 + 0.65 * bj;                              // refined: jewels vary in brightness too (big ones brightest)
			float gv = jw * st * jbr * max(max(hot, arm * 0.95), halo * 0.85);
			if (gv > jbest) {
				jbest = gv;
				float rim = fl * max(1.0 - clamp((u1 - 0.2) / 0.12, 0.0, 1.0), 1.0 - clamp((0.55 - u2) / 0.12, 0.0, 1.0));
				jmet = max(clamp(1.0 - hot, 0.0, 1.0) * clamp(halo * 1.4 + arm * 0.5, 0.0, 1.0), rim * 0.9);
				float hue = jh.z + 0.25 * atan(sp.y, sp.x + 1e-6) / 6.2831853 + 0.15 * r;
				vec3 tc = 0.5 + 0.5 * cos(6.2831853 * (hue + vec3(0.0, 0.33, 0.67)));
				jtint = 1.0 + (tc / max(max(tc.r, tc.g), max(tc.b, 1e-3)) - 1.0) * Jewel.z;
				float r_arm = 0.35 + 0.25 * clamp(1.0 - arm, 0.0, 1.0);
				float r_halo = 0.55 + 0.2 * clamp(1.0 - halo, 0.0, 1.0);
				float r_face = 0.45 - (0.45 - Glint.z) * ft;
				jrgh = (core > 0.5) ? Glint.z : ((rim > 0.5) ? 0.5 : ((fl > 0.5) ? r_face : ((arm * 0.95 >= halo * 0.85) ? r_arm : r_halo)));
			}
		}
	}
	R.gm = clamp(sglit, 0.0, 1.0) * ghand;
	R.jm = smoothstep(0.02, 0.12, jbest) * ghand * clamp(jbest * 1.6, 0.0, 1.0);   // refined: the star's own falloff carries through (was a hard step)
	R.jmet = R.jm * jmet;
	R.tint = jtint;
	R.rough = jrgh;
	return R;
}

// The pixel's sun mirror, as Unreal lit it: GGX peak (normal = half vector) at roughness r, x F0 / 4 (the 1 / (4 NL NV) with the
// sun's NL and a near-overhead eye folded in). Radiance per unit of sun irradiance; the caller multiplies by the sun.
vec3 sand_jewel_spec(SandJewel J) {
	float gm = max(J.gm, J.jm);
	if (gm <= 0.0) return vec3(0.0);
	float r = J.jm > 0.0 ? max(J.rough, 0.05) : max(SJ_GLINT.z, 0.05);
	float a = r * r;
	float D = 1.0 / (3.14159 * a * a);
	vec3 F0 = mix(vec3(0.08), J.tint * 0.9, J.jmet);
	return gm * D * F0 * 0.25;
}
