// Coral own shape 0.1.0 (reef thread, 25 Dec 2026; Gary: "Looking too copy pasted"): a few shapes stand hundreds of times in a garden, so each coral is bent, stretched and leaned a little on its own.
// Everything comes from its place (MODEL_MATRIX[3].xyz), so all its levels, its shadow and the mirror's copy bend alike and nothing has to be stored.
//   stretch  taller and slimmer, or lower and wider: own_k x 5.5 %
//   bend     each of the three directions is pushed by a slow wave over another one, stronger with height above the foot: branches near each other move alike and never tear, other sides of the coral move differently
// The foot (y = 0 of its own frame) never moves. At own_k 1 no point moves more than 0.15 of the coral's height, so its solid blocks still fit (tools/reef/own_shape.py).
// own_k 0 = as before. Things under about 12 cm (shells, broken bits) keep their shape.
uniform float own_k : hint_range(0.0, 3.0) = 0.0;
vec3 own_seed(vec3 at) { vec3 p = fract(at * vec3(0.7313, 0.6137, 0.8719) + vec3(0.137, 0.713, 0.391)); p += dot(p, p.yzx + 19.19); return fract((p.xxy + p.yzz) * p.zyx); }
void coral_own(inout vec3 v, inout vec3 n, mat4 M, float r) {      // r = the coral's reach in metres
	float s = length(M[1].xyz), k = own_k * smoothstep(0.10, 0.16, r);
	vec3 h = own_seed(M[3].xyz), g = own_seed(M[3].zxy + 7.7);
	vec3 q = v * s / r;                                      // the coral as a thing one reach big
	float up = max(q.y, 0.0), a = 0.07 * k;
	vec3 t = q.yzx * 3.0 + 6.2832 * h, w = vec3(sin(t.x), 0.45 * sin(t.y), sin(t.z)), c = 3.0 * vec3(cos(t.x), 0.45 * cos(t.y), cos(t.z));
	vec2 z = 1.0 + 0.055 * k * (2.0 * g.x - 1.0) * vec2(-0.7, 1.0);      // across, up
	v = (q * z.xyx + a * up * w) * r / s;
	n = normalize((n - a * (up * vec3(n.z * c.z, n.x * c.x, n.y * c.y) + vec3(0.0, q.y > 0.0 ? dot(n, w) : 0.0, 0.0))) / z.xyx);
}
