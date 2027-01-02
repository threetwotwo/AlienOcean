#version 450
// How much light a school of thousands leaves at every place in it 0.1.0 (2 Jan 2027; why: look/school_shade.gdshaderinc). Three passes a picture:
//   LAY  every fish lays its cross-section into the eight cells round it;  (turn 1: the cells emptied)   FILL  the cells as a picture, m2 of fish to a m3;   MARCH  from every cell toward the sun and ten other ways
layout(local_size_x = 64) in;
struct Fish { vec4 pv; vec4 ep; vec4 cs; vec4 tt; vec4 own; vec4 aw; vec4 was; };
layout(set = 0, binding = 0, std140) uniform Now { uvec4 n; vec4 at; vec4 sun; vec4 o; vec4 k; vec4 her; vec4 ray; } u;      // cells, fish; lowest corner, a cell's width (m); toward the sun, alpha; origin, bl; cross-section (bl2), what of it stops the sun, the sky, -
layout(set = 0, binding = 1, std430) restrict readonly buffer B { Fish fish[]; };
layout(set = 0, binding = 2, std430) restrict buffer D { uint cell[]; };
layout(set = 0, binding = 3, r32f) uniform restrict writeonly image3D thick;
layout(set = 0, binding = 4) uniform sampler3D thick_;
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image3D left;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image3D round_;      // what comes level from +x, -x, +z, -z: a silver side mirrors it
layout(push_constant, std430) uniform Push { uint turn_; uint pad0; uint pad1; uint pad2; } pc;
ivec3 spot(uint i) { return ivec3(i % u.n.x, (i / u.n.x) % u.n.y, i / (u.n.x * u.n.y)); }
#ifdef STEP_LAY
void main() {
	uint i = gl_GlobalInvocationID.x; if (pc.turn_ == 1u) { if (i < u.n.x * u.n.y * u.n.z) cell[i] = 0u; return; }
	if (i >= u.n.w) return; Fish q = fish[i]; float r = u.o.w * q.own.x; vec3 g = (u.o.xyz + mix(q.was.xyz, q.pv.xyz, u.sun.w) * u.o.w - u.at.xyz) / u.at.w - 0.5; ivec3 b = ivec3(floor(g)); vec3 f = g - vec3(b);
	if (u.her.w > 0.0) { vec3 d = u.at.xyz + (g + 0.5) * u.at.w - u.her.xyz; r *= sqrt(smoothstep(0.7, 1.0, distance(d, u.ray.xyz * clamp(dot(d, u.ray.xyz), 0.0, u.ray.w)) / u.her.w)); }      // (these throw a true shadow: fish/school_draw.glsl CAST)
	for (int k = 0; k < 8; k++) { ivec3 s = ivec3(k & 1, (k >> 1) & 1, k >> 2), c = b + s; if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, ivec3(u.n.xyz)))) continue;
		vec3 w = mix(1.0 - f, f, vec3(s)); atomicAdd(cell[c.x + int(u.n.x) * (c.y + int(u.n.y) * c.z)], uint(w.x * w.y * w.z * r * r * u.k.x * 65536.0)); }
}
#endif
#ifdef STEP_FILL
void main() { uint i = gl_GlobalInvocationID.x; if (i < u.n.x * u.n.y * u.n.z) imageStore(thick, spot(i), vec4(float(cell[i]) / 65536.0 / (u.at.w * u.at.w * u.at.w), 0.0, 0.0, 0.0)); }
#endif
#ifdef STEP_MARCH
const int STEPS = 12; const float FAR = 16.0;      // m
float through(vec3 q, vec3 way) {      // m2 of fish to a m2 of light on the way out (the same steps from everywhere: past the box there is nothing. Steps that ended at its wall changed the light as the box went on)
	vec3 v = way * FAR / (vec3(u.n.xyz) * u.at.w); float sum = 0.0, a = 0.0;
	for (int i = 1; i <= STEPS; i++) { float b = pow(float(i) / float(STEPS), 1.4); sum += textureLod(thick_, q + v * 0.5 * (a + b), 0.0).r * (b - a); a = b; }      // (short steps first: what stands close counts most)
	return sum * FAR;
}
void main() {
	uint i = gl_GlobalInvocationID.x; if (i >= u.n.x * u.n.y * u.n.z) return; ivec3 c = spot(i); vec3 q = (vec3(c) + 0.5) / vec3(u.n.xyz); float sky = exp(-u.k.z * through(q, vec3(0.0, 1.0, 0.0))); vec4 side;
	for (int k = 0; k < 4; k++) { float t = 1.5708 * float(k) + 0.4; sky += exp(-u.k.z * through(q, vec3(0.66 * cos(t), 0.75, 0.66 * sin(t)))); vec3 w = k < 2 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0); side[k] = exp(-u.k.z * through(q, (k & 1) == 0 ? w : -w)); }
	imageStore(left, c, vec4(exp(-u.k.y * through(q, u.sun.xyz)), sky / 5.0, dot(side, vec4(0.25)), exp(-u.k.z * through(q, vec3(0.0, -1.0, 0.0))))); imageStore(round_, c, side);
}
#endif
