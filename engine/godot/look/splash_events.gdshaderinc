#ifndef SPLASH_EVENTS
#define SPLASH_EVENTS
// Thrown water 0.1.0 (bubble and splash thread, 28 Dec 2026): one list of places where a body broke the surface (adapters/godot/sea_touch.gd _throw), one row each:
//   0: x, still level y, z, when (s)      1: the body's own speed there (m/s), the radius of the ring of contact m
//   2: how fast the water leaves (m/s), its rise over the level (rad), a drop's radius m, kind (0 going in, 1 coming out, 2 running off, 3 along the top, 4 the jet after)
//   3: the row before it of the same part (-1 none; for kind 2 instead: how high over the water it left, m), the part's own number (its sixteenths: which row of this dive), the way it leans to (rad), how much (0..1)
// Everything below hangs on the row and a number alone, so nothing is simulated, and the game's side (core/m40_splash/splash_flight.gd) works out the same drop.
uniform sampler2D thrown_rows : filter_nearest;
uniform vec3 wind = vec3(0.0);        // m/s over the water
uniform float now = 0.0;             // the game's clock, on the rows' own zero
uniform int newest = 0;               // the last row written: only the rows still flying are drawn, the newest first (SeaTouch.flush)
const int ROWS = 384;                 // SeaTouch.ROWS
int row_no(int i) { return (newest - i + ROWS) % ROWS; }
struct Row { vec3 at; float t0; vec3 v; float r; float u; float rise; float drop; float kind; float before; float who; float lean; float bias; };
Row row_of(int i) {
	vec4 a = texelFetch(thrown_rows, ivec2(0, i), 0), b = texelFetch(thrown_rows, ivec2(1, i), 0), c = texelFetch(thrown_rows, ivec2(2, i), 0), d = texelFetch(thrown_rows, ivec2(3, i), 0);
	return Row(a.xyz, a.w, b.xyz, b.w, c.x, c.y, c.z, c.w, d.x, d.y, d.z, d.w);
}
uint sp_mix(uint h) { h ^= h >> 16u; h *= 2246822519u; h ^= h >> 13u; h *= 3266489917u; h ^= h >> 16u; return h; }
float sp_rnd(uint a, uint b) { return float(sp_mix(a * 747796405u + b * 2891336453u + 1013904223u) >> 8u) / 16777216.0; }
float sp_wave(float a, float n, uint who) {      // a smooth uneven line round the ring, n bumps, 0..1
	float x = fract(a / 6.2831853) * n, i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f);
	return mix(sp_rnd(who, uint(i)), sp_rnd(who, uint(mod(i + 1.0, n))), f);
}
// how fast it leaves this way, x the row's own speed: a few strong fingers, weak places, gaps
float sp_finger(float a0, Row q) {
	float a = a0; uint w = uint(q.who); a += q.kind > 2.5 && q.kind < 3.5 ? 0.45 * sin(q.t0 * 2.3 + float(w)) + 0.2 * sin(q.t0 * 5.9) : 0.0;      // (a bow wave stands, but never still)
	float big = sp_wave(a, 4.0, w), mid = sp_wave(a + 0.7, 9.0, w + 77u), fine = sp_wave(a, 23.0, w + 191u);
	float f = 0.28 + 0.98 * big * big * big + 0.42 * mid * mid + 0.24 * fine * fine;      // (one or two tongues lead)
	if (q.kind > 2.5 && q.kind < 3.5) f = mix(f, 0.75, 0.55);      // a bow parts the water evenly
	f *= 1.0 + q.bias * cos(a - q.lean); return 1.8 * tanh(f / 1.8);      // (no scrap flies off alone)
}
// a way round the ring drawn toward the strong places: what flies there flies together, a jet and not a fence
float sp_gather(float a, Row q, float by) { float f0 = sp_finger(a - 0.16, q), f1 = sp_finger(a + 0.16, q); return a + clamp((f1 - f0) * by, -0.30, 0.30); }
vec3 sp_dir(float a) { return vec3(cos(a), 0.0, sin(a)); }
// flight with air drag: k = 1 / s the drag's rate, falling no faster than 9.81 / k
// In moving air it ends up at the wind's own speed: the finer it is the sooner (air: the wind it meets, SplashFlight.BLOWN of the whole)
uniform vec4 dry_ball = vec4(0.0);      // the ship's cabin: its middle and radius (HazeProgram.ball). Nothing thrown flies through its glass: lying half out she had blades of water standing on her seat (2 Jan 2027)
bool sp_dry(vec3 p, float r) { return dry_ball.w > 0.0 && distance(p, dry_ball.xyz) < dry_ball.w + r; }
vec3 sp_fly(vec3 p, vec3 v, float k, float t, vec3 air) { float e = (1.0 - exp(-k * t)) / k; vec3 w = vec3(0.0, -9.81 / k, 0.0) + air; return p + (v - w) * e + w * t; }
float sp_life(float u) { return clamp(2.5 + 0.25 * (u - 4.0), 2.5, 6.0); }
vec3 sp_speed(vec3 v, float k, float t, vec3 air) { vec3 w = vec3(0.0, -9.81 / k, 0.0) + air; return w + (v - w) * exp(-k * t); }
global uniform vec3 plankton_glow;      // nits: at night torn water shines by itself (adapters/godot/plankton.gd)
global uniform vec4 sea_wind; global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform vec3 water_sun_in; global uniform float water_sky_nits; global uniform float water_exposure;
#include "res://look/sky_dome.gdshaderinc"
// nits of white water seen along 'toward' (from the eye), its own soft side turned to n: the sun from its side and a little through it (more with the sun behind), the sky from above, the sea's blue from below (under a closed sky it is grey). The sun's colour is the foam's
// where its light comes from: the sun; on a night of glowing plankton the sea under it, so its undersides are bright and its tops go dark
vec3 sp_from() { return plankton_glow.b > 0.0 ? vec3(0.28, -0.95, 0.12) : normalize(water_sun_air); }
vec3 sp_light(vec3 toward, vec3 n, vec3 sky) {
	vec3 L = normalize(water_sun_air); float up = smoothstep(-0.02, 0.05, water_sun_air.y), c = dot(L, toward), g = 0.62, ph = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5);
	vec3 sun = mix(vec3(1.0, 0.95, 0.84), water_sun_in, 0.4) * water_sun_lux * up * (1.02 * clamp(0.26 + 0.74 * dot(n, L), 0.0, 1.0) + 0.05 * min(ph, 5.0));
	return plankton_glow * mix(1.7, 0.12, clamp(0.5 + 0.5 * n.y, 0.0, 1.0)) + 0.90 * (sun + PI * sky * mix(mix(vec3(0.74, 0.81, 0.84), vec3(0.42, 0.78, 0.92), smoothstep(4000.0, 30000.0, water_sun_lux * up)), vec3(1.0), 0.5 + 0.5 * n.y) * (0.75 + 0.25 * n.y)) / PI * mix(1.0, 1.8, clamp((sea_wind.z - 15.5) / 10.9, 0.0, 1.0));      // (the sun's colour as the foam takes it, look/sea_foam_shade: in the evening what flew was grey over rosy foam. SF_STORM_SKY, look/sea_foam_shade: white water stands out against a storm sky)
}
vec3 sp_sky() { return 0.45 * sky_dome_nits(vec3(0.0, 1.0, 0.0)) + 0.28 * (sky_dome_nits(vec3(0.7, 0.55, 0.45)) + sky_dome_nits(vec3(-0.7, 0.55, -0.45))); }
#endif
