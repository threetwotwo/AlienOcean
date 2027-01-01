// The motes of the marine snow, one at a time (split out of look/marine_snow.gdshader 23 Dec 2026, 60 fps thread; not one number changed): where the
// mote of a cell is now and what it is, how the eddies push it about, and how much of the light toward the eye it holds along one ray.
// Two shaders draw them: look/marine_snow.gdshader walks every pixel's ray through the cells; look/marine_snow_quads.gdshader draws one small quad a mote.
vec4 hash44(vec4 p) {               // Hoskins, as Unreal's
	p = fract(p * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p += dot(p, p.wzxy + 33.33);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}
vec3 rotv(vec3 v, vec3 ax, float c, float s) { return v * c + cross(ax, v) * s + ax * dot(ax, v) * (1.0 - c); }
const float MOTE_C = 0.25;         // m: one cell, at most one mote in it
const float MOTE_LARGE = 0.035;   // of 20 to a cubic metre
struct Mote { vec4 h4; vec4 h2; vec3 sp; float s; float typ; float ext; float life; };   // its hashes; where it is (the water's frame), its lobe's size, its kind, how far it reaches, 0..1 as it leaves and enters its cell
// drifts: thicker in some patches than others, slowly changing. pm: 1 m along the ray
float mote_share(vec3 pm, float occ, float t) {
	float pn = sin(dot(pm, vec3(0.9, 1.7, 0.31)) + 0.21 * t) + sin(dot(pm, vec3(-0.6, 0.4, 1.3)) - 0.17 * t)
		+ 0.6 * sin(dot(pm, vec3(1.9, 0.8, -1.1)) + 0.13 * t);
	return occ * clamp(0.25 + 0.42 * (pn + 1.9), 0.15, 1.75);
}
Mote mote_at(vec3 cell, vec4 h4, float occL, float smax, float t, float large) {      // large: which share of them are clumps
	const float C = MOTE_C;
	vec4 h2 = hash44(cell.xyzx + 71.37);
	float u = min(h4.w / occL, 0.999);
	float smin = 0.00015;
	float big = step(h2.x, large);
	float s = 0.5 * smin / sqrt(1.0 - u * (1.0 - (smin / smax) * (smin / smax)));
	s = mix(s, 0.0018 + 0.0045 * h2.y * h2.y, big);
	float pick = h2.z;
	float typ = pick < 0.15 ? 8.0 : 7.0;
	if (s > 0.0006) typ = pick < 0.32 ? 0.0 : pick < 0.56 ? 1.0 : pick < 0.64 ? 2.0 : pick < 0.76 ? 3.0 : pick < 0.86 ? 4.0 : pick < 0.94 ? 5.0 : 6.0;
	float ext = s * (typ < 0.5 ? 5.6 : typ < 1.5 ? 8.8 : typ < 2.5 ? 7.6 : typ < 3.5 ? 4.8 : typ < 4.5 ? 7.0 : typ < 5.5 ? 2.1 : typ < 6.5 ? 2.5 : typ < 7.5 ? 4.2 : 3.8);
	float r1 = fract(h2.w * 7.31 + h2.y * 3.17);
	float vs = typ < 0.5 ? (0.4 + 0.6 * r1) : typ < 1.5 ? (0.02 + 0.08 * r1) : typ < 2.5 ? (0.3 + 0.3 * r1) : typ < 3.5 ? (0.05 + 0.15 * r1)
		: typ < 4.5 ? (0.2 + 0.3 * r1) : typ < 5.5 ? 0.05 : typ < 6.5 ? 0.3 : typ < 7.5 ? (0.05 + 0.25 * r1) : (1.0 + 1.0 * r1);
	vs *= 0.001;
	if (((typ > 0.5 && typ < 1.5) || (typ > 2.5 && typ < 4.5)) && r1 < 0.08) vs = -0.0002 - 0.0002 * r1 / 0.08;
	float mg = min(0.45, (0.02 + ext + 0.01) / C);
	float fz = fract(h4.z + t * vs / ((1.0 - 2.0 * mg) * C));
	float life = smoothstep(0.0, 0.08, fz) * smoothstep(1.0, 0.92, fz);
	// y is up here (Unreal's z): it sinks down through its cell
	vec3 sp = (cell + vec3(mg + (1.0 - 2.0 * mg) * h4.x, mg + (1.0 - 2.0 * mg) * (1.0 - fz), mg + (1.0 - 2.0 * mg) * h4.y)) * C;
	return Mote(h4, h2, sp, s, typ, ext, life);
}
vec3 mote_wander(Mote m, float t) {
	vec3 sp = m.sp; vec4 h4 = m.h4;
	vec3 swirl = vec3(sin(dot(sp, vec3(9.1, -2.2, 4.3)) + 0.55 * t), 0.7 * sin(dot(sp, vec3(2.9, 7.7, -5.1)) + 0.61 * t + 2.1),
		sin(dot(sp, vec3(-3.7, 3.1, 8.6)) + 0.43 * t + 1.3));
	vec3 wob = 0.013 * swirl + 0.007 * sin(t * (0.21 + 0.25 * h4.yzx) + 6.2832 * h4.zxy);
	return wob;
}
// its shape: up to 10 soft pieces laid out from its hashes, turning slowly about its own axis. rel: from the eye; sb2: the blur of lens and pixel, m2
float mote_shape(vec4 h4, vec4 h2, float s, float typ, vec3 rel, vec3 dir, float sb2, float t) {
	vec3 ax = normalize(h2.yzw - 0.5 + 1e-3);
	float om = (0.12 + 0.5 * h2.x) / (1.0 + s * 300.0);
	float ang = h4.x * 6.2832 + (t * om + 0.8 * sin(t * om * 0.7 + h4.y * 6.28) + 0.4 * sin(t * (0.21 + 0.2 * h2.w) + h4.z * 6.28)) * (h2.y < 0.5 ? -1.0 : 1.0);
	float rc = cos(ang), rs = sin(ang);
	vec3 pos = vec3(0.0);
	vec3 dw = normalize(h2.zwx - 0.5 + 1e-3);
	vec3 bend = normalize(h4.yzw - 0.5 + 1e-3);
	float sum = 0.0, strands = 0.0;
	int K = typ < 0.5 ? 8 : typ < 1.5 ? 10 : typ < 2.5 ? 7 : typ < 3.5 ? 1 : typ < 4.5 ? 8 : typ < 5.5 ? 10 : typ < 6.5 ? 10 : 1;
	float kw = typ < 0.5 ? 1.0 : typ < 1.5 ? 1.5 : typ < 2.5 ? 1.1 : typ < 3.5 ? 0.7 : typ < 4.5 ? 1.0 : typ < 5.5 ? 1.4 : typ < 6.5 ? 1.3 : typ < 7.5 ? 1.0 : 0.5;
	float fK = float(K);
	for (int j = 0; j < 10; j++) {
		if (j >= K) break;
		float fj = float(j);
		vec4 hj = hash44(vec4(h4.xyz * 97.0 + fj * 13.7, fj + h4.w * 31.0));
		vec3 rj = hj.xyz * 2.0 - 1.0;
		vec3 la = pos, lb = pos;
		float r = s, seg = 0.0, rag = 0.0, wj = 1.0;
		vec3 xa = vec3(0.0), xb = vec3(0.0);
		float xr = 0.0, xseg = 0.0, xrag = 0.0, xw = 0.0;
		if (typ < 0.5) {            // floc: lumps clumped together, branching, ragged, in a faint veil
			if (hj.w < 0.3) pos *= 0.35;
			dw = normalize(dw * 0.4 + rj); pos += dw * s * (0.45 + 0.5 * hj.w);
			pos *= min(1.0, 2.6 * s / max(length(pos), 1e-6));
			la = pos; lb = pos;
			r = s * (0.3 + 0.45 * hj.y * hj.y + 0.2 * hj.w); rag = 0.6; wj = 0.7 + 0.6 * hj.z;
			if (j == 0) { xr = s * 2.0; xw = 0.12; }
		} else if (typ < 1.5) {     // strand: a thin curling thread of mucus with the odd knot
			la = pos; bend = normalize(bend + 0.45 * rj); dw = normalize(dw + 0.24 * cross(dw, bend)); pos += dw * s * 0.8; lb = pos;
			r = s * 0.11 * (0.55 + 0.9 * sin(3.1416 * (fj + 0.5) / fK)) * (0.7 + 0.6 * hj.w); seg = 1.0; wj = 0.6 + 0.8 * hj.z;
			if (hj.w > 0.85) { xa = lb; xb = lb; xr = r * 2.6; xrag = 0.4; xw = 0.8; }
		} else if (typ < 2.5) {     // chain: beads on a gently curving line (a diatom chain)
			dw = normalize(dw * 5.0 + rj); pos += dw * s * 0.85 * (0.85 + 0.3 * hj.w); la = pos; lb = pos;
			r = s * 0.3 * (0.85 + 0.3 * hj.y); rag = 0.08;
			if (j > 0) { xa = la - dw * s * 0.85; xb = la; xr = r * 0.22; xseg = 1.0; xw = 0.3; }
		} else if (typ < 3.5) {     // flake: a thin translucent sheet, a bright line edge-on
			r = s * 1.6;
		} else if (typ < 4.5) {     // comet: a lump trailing a curving, fading tail
			if (j == 0) { r = s * 0.65; rag = 0.45; }
			else {
				la = pos; bend = normalize(bend + 0.3 * rj); pos += normalize(dw + 0.25 * bend) * s * 0.85; dw = normalize(dw + 0.25 * bend); lb = pos;
				r = s * 0.36 * (1.0 - fj / fK); seg = 1.0; wj = 1.0 - fj / fK;
			}
		} else if (typ < 5.5) {     // coil: a coiled thread, wound unevenly
			float rh = s * 1.2 * (1.0 - 0.035 * fj), rh2 = s * 1.2 * (1.0 - 0.035 * (fj + 1.0));
			float pa0 = fj * 0.42, pa1 = pa0 + 0.42;
			la = vec3(rh * cos(pa0), rh * sin(pa0), s * (0.12 * fj - 0.6)); lb = vec3(rh2 * cos(pa1), rh2 * sin(pa1), s * (0.12 * fj - 0.48));
			r = s * 0.1 * (0.7 + 0.5 * hj.y); seg = 1.0;
		} else if (typ < 6.5) {     // star: fine spines around a small core (a radiolarian)
			if (j == 0) { r = s * 0.38; rag = 0.3; }
			else { la = vec3(0.0); lb = normalize(rj + 1e-3) * s * (1.0 + 1.2 * hj.w); r = s * 0.06 * (0.7 + 0.6 * hj.y); seg = 1.0; wj = 0.7 + 0.5 * hj.z; }
		} else if (typ < 7.5) {     // speck: a single grain, round or a short rod
			la = -dw * s * hj.w * 1.2; lb = dw * s * hj.w * 1.2; seg = step(0.5, hj.w); r = s;
		} else {                    // pellet: a small dense rod (a faecal pellet)
			la = -dw * s * (1.0 + hj.w); lb = dw * s * (1.0 + hj.w); r = s * 0.7; seg = 1.0;
		}
		if (typ > 2.5 && typ < 3.5) {
			vec3 n0 = normalize(h2.xyz - 0.5 + 1e-3);
			vec3 nv = rotv(n0, ax, rc, rs);
			vec3 FA = rel + rotv(la, ax, rc, rs);
			vec3 pa = FA - dot(FA, dir) * dir;
			float cs = abs(dot(nv, dir));
			vec3 e1 = normalize(cross(nv, dir) + 1e-5), e2 = cross(dir, e1);
			float th = 0.06 * r;
			float fs1 = r * r + sb2, fs2 = r * r * cs * cs + th * th + sb2;
			float fx = dot(pa, e1), fy = dot(pa, e2);
			float fq = fx * fx / fs1 + fy * fy / fs2;
			fq *= 1.0 + 0.18 * (sin(fx * 4.1 / r + hj.x * 6.28) + sin(fy * 3.3 / max(sqrt(fs2), 1e-5) + hj.y * 6.28));
			float rimv = 1.0 + 0.6 * smoothstep(0.4, 1.0, fq);
			sum += kw * 0.8 * (r * sqrt(r * r * cs * cs + th * th)) / sqrt(fs1 * fs2) * exp(-fq) * rimv;
		} else {
			for (int pp = 0; pp < 2; pp++) {
				if (pp == 1 && xw <= 0.0) break;
				vec3 qa = pp == 0 ? la : xa, qb = pp == 0 ? lb : xb;
				float pr = pp == 0 ? r : xr, pseg = pp == 0 ? seg : xseg, prag = pp == 0 ? rag : xrag;
				vec3 A = rel + rotv(qa, ax, rc, rs);
				vec3 B = rel + rotv(qb, ax, rc, rs);
				vec3 pa = A - dot(A, dir) * dir;
				vec3 ab = (B - dot(B, dir) * dir) - pa;
				float tt = clamp(-dot(pa, ab) / max(dot(ab, ab), 1e-14), 0.0, 1.0);
				vec3 dv = pa + ab * tt;
				float d2 = dot(dv, dv);
				float re = pr;
				if (prag > 0.0) {
					vec3 dn = dv / sqrt(d2 + 0.01 * pr * pr);
					vec3 g1 = normalize(hj.xyz - 0.5 + 1e-3), g2 = normalize(hj.yzw - 0.5 + 1e-3), g3 = normalize(hj.wxy - 0.5 + 1e-3);
					float rn = sin(dot(dn, g1) * (2.0 + 2.0 * hj.w) + hj.x * 6.28) + sin(dot(dn, g2) * (3.3 + 2.0 * hj.x) + hj.y * 6.28)
						+ sin(dot(dn, g3) * (5.1 + 2.0 * hj.y) + hj.z * 6.28) + 0.6 * sin(sqrt(d2) / pr * (4.0 + 3.0 * hj.z) + hj.w * 6.28);
					re = pr * (1.0 + prag * 0.28 * rn);
				}
				float amp = mix(pr * pr / (pr * pr + sb2), pr / sqrt(pr * pr + sb2), pseg);
				float pv = amp * exp(-d2 / (re * re + sb2));
				if (pp == 1) sum += kw * xw * pv;
				else if (seg > 0.5 && typ < 5.5) strands = max(strands, kw * wj * pv);
				else sum += kw * wj * pv;
			}
		}
	}
	sum += strands;
	return sum;
}
vec3 mote_tint(float typ, float hc) { return typ > 7.5 ? vec3(0.8, 0.62, 0.45) : hc < 0.6 ? vec3(1.0) : hc < 0.82 ? vec3(0.86, 1.0, 0.78) : hc < 0.93 ? vec3(1.0, 0.88, 0.7) : vec3(0.92, 0.95, 1.0); }
float mote_phase(float fwd_g, float ct) {   // Unreal: brighter looking toward the sun (forward scattering), phase = min(0.3 + 0.7 HG, 4)
	float g = clamp(fwd_g, 0.0, 0.95);
	float hg = (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * ct, 1e-4), 1.5);
	return min(0.3 + 0.7 * hg, 4.0);
}
