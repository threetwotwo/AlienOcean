// Where a kelp leaf grows and how it would hang if nothing touched it. Read by two programs, so the leaf that is moved (look/kelp_leaf.glsl) is the leaf that is drawn (look/kelp_body.gdshaderinc).
#define KELP_LEAF 1.55
#define KELP_BULB 0.18
#define KELP_LOW 0.72
#define KELP_BARE 0.55      // share of an old plant's stems that have lost their leaves below the roof: the bundle is seen, and the leaves of the others hang in rows
struct KelpLeaf { vec3 side; vec3 d0; vec3 d1; float len; float bl; float size; float slim; float run; float amp; float top; };
float h11(float n) { return fract(sin(n * 12.9898 + 0.7) * 437.585); }
// a leaf's own number, the same in both programs to the last bit: which leaf of its stretch (0..1), its stem's phase, which stretch
float kelp_own(float leaf, float ph, float stretch) { return (floor(fract(leaf + fract(ph * 3.7 + stretch * 0.37) * 0.618) * 1021.0) + 0.5) / 1021.0; }
// which way the leaf runs at v (0 bulb .. 1 tip)
vec3 leaf_dir(float v, vec3 d0, vec3 d1, vec3 side, float t, float q, float amp) {
	float s = smoothstep(-0.15, 0.95, v); vec3 d = mix(d0, d1, s);
	float cu = fract(q * 7.31), roll = (cu * cu * 2.6 - 0.25) * (fract(q * 3.77) > 0.35 ? 1.0 : -1.0) * v * v; vec3 up_ = cross(d1, side); d = normalize(d + up_ * clamp(4.0 * dot(up_, d0), -1.0, 1.0) * 4.0 * s * (1.0 - s) * 0.8 * max(0.2 - dot(d0, d1), 0.0)); d = d * cos(roll) + up_ * sin(roll);      // (a leaf that leaves its bulb upward and ends hanging goes over in an arch: a straight mix of the two ways runs through nothing and turns over in one place) each leaf its own curl: most hang, some roll over at the end
	return normalize(d + (up_ * sin(5.2 * v - t * (1.3 + 0.5 * q) + q * 40.0) + side * 0.55 * sin(3.6 * v - t * (0.9 + 0.4 * q) + q * 71.0)) * amp * v);
}
// a stem never grew straight: the stems of a plant twine round each other
void kelp_twine(float s, float ph, inout vec3 p, inout vec3 T) {
	float w = smoothstep(0.2, 2.5, s) * (0.05 + 0.10 * fract(ph * 3.1)), k1 = 1.1 + 0.7 * fract(ph * 5.7); vec3 e = normalize(cross(T, vec3(0.3, 0.1, 1.0))), e2 = cross(T, e);
	p += w * (e * sin(s * k1 + ph * 3.0) + e2 * cos(s * k1 * 0.83 + ph * 5.0)); T = normalize(T + w * k1 * (e * cos(s * k1 + ph * 3.0) - e2 * 0.83 * sin(s * k1 * 0.83 + ph * 5.0)));
	float b = smoothstep(0.2, 3.0, s) * (0.09 + 0.09 * fract(ph * 7.9)), k2 = 0.50 + 0.20 * fract(ph * 2.3); p += b * (e * sin(s * k2 + ph) + e2 * sin(s * k2 * 1.31 + ph * 4.0)); T = normalize(T + b * k2 * (e * cos(s * k2 + ph) + e2 * 1.31 * cos(s * k2 * 1.31 + ph * 4.0)));      // and each bows its own way, slowly: none is a pole
}
float kelp_young(float s, float L) { float tip = clamp((L - s) / 2.0, 0.0, 1.0); return 1.0 - tip; }
// st: the stem's length, own phase, leaf size, age | at: place on its stretch 0..1, begin: where the stretch starts (m), under: m below the surface | slim: what is already left of it by distance
KelpLeaf kelp_leaf(vec3 T, vec3 lean, float s, vec4 st, float at, float mine, float begin, float under, float slim) {
	KelpLeaf q; float L = st.x, ph = st.y; q.top = smoothstep(3.5, 1.0, under);
	// an old frond has lost leaves low down, some stretches more than others: stems show, and a plant is no bottle brush. The roof stays whole
	float low = 1.0 - smoothstep(9.0, 3.0, under), patch_ = 0.5 + 0.5 * sin(s * (0.55 + 0.3 * fract(ph * 7.3)) + ph * 11.0), there = mix(mix(0.62, 1.0, max(patch_, q.top)), mix(KELP_LOW, 0.62, patch_ * patch_), low * min(st.w, 1.0)); there = mix(there, 0.04, step(h11(ph * 4.7), KELP_BARE) * smoothstep(6.5, 9.0, under + 1.2 * sin(ph * 17.0)) * smoothstep(0.35, 0.5, st.w));
	q.slim = slim * clamp((there - h11(mine * 61.0)) * 6.0 + 0.5, 0.0, 1.0); if (s > L - 0.02 || s < (0.8 + 0.5 * mine) * mix(0.2, 1.0, smoothstep(5.5, 9.0, L))) q.slim = 0.0;      // (a short young stem still has its lowest leaves; an old one has worn them off)
	
	if (st.w > 1.5 && s < 2.0 + 0.8 * mine) q.slim = 0.0;      // (the plant that marks a short cut stands bare to over her head: a pale bundle of stems in a dark wall)
	float tip = 1.0 - kelp_young(s, L); q.size = mix(0.28, 1.0, tip * (2.0 - tip)) * mix(0.55, 1.0, smoothstep(0.5, 4.0, s)) * st.z * (0.80 + 0.40 * h11(mine * 91.0)) * (1.0 + 0.45 * q.top);      // (the ones that lie in the sun at the surface grow largest)
	// leaves stand to both sides by turns, and the pair turns slowly round the stem; where the stem lies along the surface they hang to its sides and down
	vec3 h = normalize(cross(T, normalize(vec3(cos(ph), 0.12, sin(ph))))), hb = cross(T, h); float k = floor(at * 64.0 + 0.5) + begin * 21.0, a = mod(k, 2.0) * 3.14159265 + s * 0.8 + (mine - 0.5) * mix(0.7, 1.9, q.top); vec3 out_ = h * cos(a) + hb * sin(a); q.side = cross(T, out_);
	q.len = KELP_LEAF * q.size * mix(0.35, 1.0, q.slim) * (0.95 + 0.35 * h11(mine * 43.0)); q.bl = KELP_BULB * mix(0.5, 1.0, sqrt(q.size)); vec3 flow_ = clamp(lean, vec3(-1.2), vec3(1.2)); q.run = length(flow_); q.amp = 0.22 + 0.34 * min(q.run, 1.0);
	vec3 comb_ = flow_ / (q.run + 0.16); q.d0 = normalize(out_ * 0.50 + T * 0.30 + comb_ * 0.85); q.d1 = normalize(out_ * 0.17 + comb_ * (0.95 + 1.6 * min(q.run, 1.0)) + vec3(0.0, -2.1 + 0.6 * h11(mine * 17.0) + 0.6 * sin(s * 1.7 + ph * 9.0), 0.0) + T * 0.1 + q.side * (h11(mine * 37.0) - 0.5) * 0.7);      // however weak the water, all leaves of a stem trail the same way: combed, as in every photo
	return q;
}
