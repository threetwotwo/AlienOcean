// RAIN, what every rain program shares 0.1.0 (1 Jan 2027, thread "Make rain and wet surfaces real"; Gary: "10/10 rain. Photo refs. And how rain interacts with surfaces.")
// Set by adapters/godot/rain.gd. No rain: rain_k.x = 0 and nobody draws or reads anything.
#ifndef RAIN_AIR
#define RAIN_AIR
global uniform vec4 rain_k;      // x how hard it rains (0 none, 1 = 50 mm an hour, a tropical downpour), y the rain's clock s, zw metres sideways for each metre fallen (world x, z)
uint rain_mix(uint a) { a ^= a >> 16u; a *= 0x7feb352du; a ^= a >> 15u; a *= 0x846ca68bu; return a ^ (a >> 16u); }
vec3 rain_h3(int a, int b, int c) { uint h = rain_mix(uint(a) * 73856093u ^ uint(b) * 19349663u ^ uint(c) * 83492791u); return vec3(float(h & 2047u), float((h >> 11u) & 2047u), float(h >> 22u) * 2.0) / 2048.0; }
float rain_n(vec2 p) { ivec2 i = ivec2(floor(p)); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(rain_h3(i.x, i.y, 7).x, rain_h3(i.x + 1, i.y, 7).x, f.x), mix(rain_h3(i.x, i.y + 1, 7).x, rain_h3(i.x + 1, i.y + 1, 7).x, f.x), f.y); }
// rain never falls evenly: it comes in sheets that walk with the wind (0.35 .. 1.6, mean about 1). p = world xz on the ground below
float rain_sheets(vec2 p) { vec2 q = p - rain_k.zw * 6.0 * rain_k.y; float n = 0.65 * rain_n(q / 17.0) + 0.35 * rain_n(q / 5.5 + 31.0); return mix(0.35, 1.6, smoothstep(0.25, 0.75, n)); }
// ONE DROP, ONE EVENT: the crown that jumps up (look/rain_splash) and the ring that runs out (look/rain_sea) are the same hit. Six nets of squares lie turned on the still water, each square is struck again and again,
// each time somewhere else in it. Nets 0..3: drops of 1 to 2 mm, 4..5: the big ones.
const int RAIN_NETS = 6;
void rain_net(int l, out float side, out float life, out vec2 ax) { side = l > 3 ? 0.42 : 0.17; life = l > 3 ? 0.62 : 0.36; float a = float(l) * 1.7 + 0.4; ax = vec2(cos(a), sin(a)); }
// square c of net l: where in it (from its middle, in squares), how old the hit is 0..1, a number of its own; false: no drop this time
bool rain_hit(int l, ivec2 c, float life, out vec2 at, out float age, out float own) {
	float t = rain_k.y / life + rain_h3(c.x, c.y, l * 101 + 3).x; int n = int(floor(t)) & 1023; age = fract(t); vec3 d = rain_h3(c.x ^ (n * 7919), c.y + n * 31, l); at = (d.xy - 0.5) * 0.24; own = d.z / max(rain_k.x * 1.15, 1e-3); return own < 1.0;
}
// 0 where the ship's glass ball stands between p and the cloud the rain falls from: it is dry inside, and in its lee
global uniform vec4 ship_lens;      // the ball's middle, its radius m (adapters/godot/vessel_rig.gd; 0 = none near)
float rain_roof(vec3 p) { if (ship_lens.w <= 0.0) return 1.0; vec3 u = normalize(vec3(-rain_k.z, 1.0, -rain_k.w)), o = ship_lens.xyz - p; float a = dot(o, u); return a < -ship_lens.w || dot(o - u * a, o - u * a) > ship_lens.w * ship_lens.w || (a < 0.0 && dot(o, o) > ship_lens.w * ship_lens.w) ? 1.0 : 0.0; }
#endif
