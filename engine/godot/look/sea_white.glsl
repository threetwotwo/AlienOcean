#version 450
// Breaking seas 0.1.0 (29 Dec 2026, white water; Gary: "Focus on the physics / math first"): one step of the white water a gale's waves make, in the place of look/sea_foam.glsl (the everyday sea's) when a sea says "breakers".
// The map is the same: 1024 x 1024 over 400 m round the eye, kept where the water rests (each texel a parcel of still sea). What is worked out in it, each time from a measured rule:
//  1 WHEN a wave breaks. In deep water, when the water at its crest runs nearly as fast as the crest itself (Barthelemy et al. 2018: 0.85 of it). For a wave of slope ak a sum of sines has u/c = ak, and the steepest wave there is
//    (Stokes, Michell 1893) has ak = 0.443, where u/c is 1. So a crest whose own ak passes B_ON breaks. The same ak is how much the water is squeezed together along the wave's way there, which the cascades hold.
//  2 HOW LONG. Once it breaks it goes on until it has given away what was too steep: a lower mark, B_OFF. So a whitecap has a beginning, a life of about a wave's period and an end, and does not flicker at the mark.
//  3 THE ROLLER. The white water is a body that lies on the FRONT of the crest and is carried by it (Duncan 1981), at 0.8 of the wave's speed (measured .7 to .9: Callaghan et al. 2012). The wave's speed: c = sqrt(g / k), k from the crest itself.
//    It grows sideways along the crest, for its neighbours are nearly as steep. Behind the crest nothing carries it: it stays, and is foam
//    A small breaker is water sliding on water: under some 2 m/s it beats no air in and stays clear ("microbreakers", waves under 2 to 3 m long)
//  4 THE FOAM it leaves lies still in the water (this map moves with the water by itself) and dies away as exp(-t / tau), tau = 4.2 s in salt water (Callaghan et al. 2012; .2 to 10 s, longer after big breakers, whose bubbles go deeper)
//    0.2.0 (1 Jan 2027): and it lives as long as its breaker was big. What keeps it white is the bubbles coming up from below, and they were driven down as deep as the wave was high (Callaghan et al. 2013: "bubble plume controlled"; Deane & Stokes 2002).
//    With one life for all, every wave of three metres left as white a patch as the great crests, for as long: a sea strewn with white scraps, no streaks. The map's fourth number remembers the breaker while its foam lies there
// Out: r = foam (0-1), g = the roller (0-1), b = seconds since the sea last broke here (the spray reads it), a = how fast the breaker runs, m/s (where its foam still lies: how fast it ran)
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D disp[4];
layout(rgba16f, set = 0, binding = 1) uniform restrict readonly image2D deriv[4];
layout(rgba16f, set = 0, binding = 2) uniform restrict readonly image2D prevMap;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D outMap;
layout(set = 0, binding = 4, std140) uniform Foam {
	vec4 Map;      // centre x, y (island m), size m, dt s
	vec4 Prev;     // last step's centre x, y, the wind drift x, y m/s
	vec4 K;        // -, -, tau s, the sea's own push sideways (chop): what the sums are drawn wider by
	vec4 A;        // B_ON, B_OFF, how long a roller lives on without being fed (s), how fast a breaker must run to beat air in (m/s)
	vec4 Patch;    // the cascades' patch sizes m
} F;
layout(set = 0, binding = 5, std430) restrict readonly buffer White { vec4 Count; vec4 At[24]; float Im[]; } W;
const float N = 1024.0, G = 9.81, RUN = 0.80, BRK_CAP = 6.0, C_MEAN = 6.0, KEEP = 0.50;      // (C_MEAN: the breaker, m/s, whose foam lives K.z seconds)

vec4 tap(int c, bool d, vec2 X) {
	float L = F.Patch[c]; vec2 u = fract(X / L) * 256.0 - 0.5; ivec2 i0 = ivec2(floor(u)); vec2 f = u - vec2(i0); ivec2 a = (i0 + 256) & 255, b = (i0 + 257) & 255;
	vec4 v00 = d ? imageLoad(deriv[c], a) : imageLoad(disp[c], a), v10 = d ? imageLoad(deriv[c], ivec2(b.x, a.y)) : imageLoad(disp[c], ivec2(b.x, a.y));
	vec4 v01 = d ? imageLoad(deriv[c], ivec2(a.x, b.y)) : imageLoad(disp[c], ivec2(a.x, b.y)), v11 = d ? imageLoad(deriv[c], b) : imageLoad(disp[c], b);
	return mix(mix(v00, v10, f.x), mix(v01, v11, f.x), f.y);
}
vec4 old(vec2 uv) {      // the last map, between its texels
	if (any(lessThan(uv, vec2(0.001))) || any(greaterThan(uv, vec2(0.999)))) return vec4(0.0, 0.0, BRK_CAP, 0.0);
	vec2 p = uv * N - 0.5; ivec2 a = ivec2(floor(p)); vec2 f = p - vec2(a);
	return mix(mix(imageLoad(prevMap, a), imageLoad(prevMap, a + ivec2(1, 0)), f.x), mix(imageLoad(prevMap, a + ivec2(0, 1)), imageLoad(prevMap, a + ivec2(1, 1)), f.x), f.y);
}
float bend(vec3 m, vec2 d) { return -(m.x * d.x * d.x + m.y * d.y * d.y + 2.0 * m.z * d.x * d.y); }      // how much the water is squeezed along d

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy); if (at.x >= int(N) || at.y >= int(N)) return;
	vec2 X = F.Map.xy + ((vec2(at) + 0.5) / N - 0.5) * F.Map.z; float dt = F.Map.w; vec2 wd = length(F.Prev.zw) > 1e-5 ? normalize(F.Prev.zw) : vec2(1.0, 0.0);
	vec3 m[3]; vec3 all_ = vec3(0.0); float h[3]; vec2 up = vec2(0.0);
	for (int c = 0; c < 3; c++) { vec4 g = tap(c, true, X), a = tap(c, false, X); m[c] = vec3(g.z, g.w, a.w) / max(F.K.w, 0.1); all_ += m[c]; h[c] = a.z; up += (c == 2 ? 0.5 : 1.0) * g.xy; }
	// the way the wave runs here: the axis along which the water is squeezed most, to the wind's side
	float half_ = 0.5 * (all_.x - all_.y), r = sqrt(half_ * half_ + all_.z * all_.z), th = 0.5 * atan(-2.0 * all_.z, -(all_.x - all_.y)); vec2 dir = vec2(cos(th), sin(th)); dir *= dot(dir, wd) < 0.0 ? -1.0 : 1.0;
	dir = normalize(mix(wd, dir, clamp(4.0 * r, 0.0, 1.0)) + 1e-5 * wd); float ak = -0.5 * (all_.x + all_.y) + r;
	// the crest as a whole: how steep the sea is here with the waves shorter than some 10 m evened out along the crest. What rides on a great wave can set it off, but it is the great wave that goes on breaking, tens of metres along (and its front from the two long sets alone)
	vec2 along = vec2(-dir.y, dir.x); vec3 m1 = vec3(0.0); for (int i = 0; i < 6; i++) { ivec2 q = ivec2(floor(fract((X + along * (float(i) - 2.5) * 2.1) / F.Patch[1]) * 256.0)) & 255; vec4 g = imageLoad(deriv[1], q); m1 += vec3(g.z, g.w, imageLoad(disp[1], q).w); }
	float akl = bend(m[0] + m1 / (6.0 * max(F.K.w, 0.1)), dir);
	// how fast: each set of waves by its own length here (k = squeeze over height at a crest), weighed by what it gives to the steepness
	float cs = 0.0, ws = 1e-4; for (int c = 0; c < 3; c++) { float s = max(bend(m[c], dir), 0.0), k = clamp(s / max(h[c], 1e-3), (c == 0 ? 25.0 : 8.0) / F.Patch[c], 200.0 / F.Patch[c]); cs += s * sqrt(G / k); ws += s; }
	float c_ = (cs + 2e-4) / ws, cb = RUN * c_, air = smoothstep(0.75 * F.A.w, 1.5 * F.A.w, c_), front = -dot(up, dir);      // (front: how steep the sea falls the way the wave runs. Over 0 on its face)
	vec2 rest = (X - F.Prev.zw * dt - F.Prev.xy) / F.Map.z + 0.5, ran = (X - dir * cb * dt - F.Prev.xy) / F.Map.z + 0.5; vec4 was = imageLoad(prevMap, clamp(ivec2(floor(rest * N)), ivec2(0), ivec2(N - 1.0)));
	if (any(lessThan(rest, vec2(0.0))) || any(greaterThan(rest, vec2(1.0)))) was = vec4(0.0, 0.0, BRK_CAP, 0.0);
	// the roller: carried here from behind, and from its neighbours along the crest (it grows sideways at about half its own speed)
	vec2 side = vec2(-dir.y, dir.x) * 0.55 * cb * dt / F.Map.z; float keep = smoothstep(KEEP * F.A.x, KEEP * F.A.x + 0.06, akl), on = air * smoothstep(F.A.x, F.A.x + 0.10, ak) * mix(0.25, 1.0, keep);
	float roll = old(ran).g; roll = max(roll, keep * max(old(ran + side).g, old(ran - side).g) * exp(-dt / 1.6));
	roll = clamp(roll + on * dt / 0.18, 0.0, 1.0) * exp(-dt / mix(0.15, F.A.z, keep));
	// the foam: what the roller has passed over is white, and stays where the water is
	float foam = was.r * exp(-dt / max(F.K.z * clamp(was.a / C_MEAN, 0.2, 1.7), 0.1)), most = mix(0.35, 1.0, smoothstep(2.0, 6.5, cb)); foam = max(foam, foam + (most - foam) * (1.0 - exp(-dt * 7.0 * smoothstep(0.12, 0.7, roll))));
	float s = on > 0.6 && was.b > 2.0 ? 0.0 : min(was.b + dt, BRK_CAP);
	imageStore(outMap, at, vec4(foam, roll, s, mix(was.a, cb, was.r < 0.04 ? 1.0 : 0.35 * smoothstep(0.05, 0.3, roll))));
}
