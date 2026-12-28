// The specks a bite carries (fish/suction.gd): small opaque discs that face the eye, drawn long where they fly. Each is placed from its own three random numbers and the
// volume the mouth has taken so far; no state, no transparency. The first six tenths float in front of the mouth, the rest comes out under the gill covers.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
#include "res://look/screen_ao.gdshaderinc"

uniform vec3 home; uniform vec3 sink; uniform vec3 ahead;      // where they float (their middle), where the mouth is, which way it faces
uniform float field = 0.05; uniform float gape = 0.02; uniform float took = 0.0; uniform float took_was = 0.0;
uniform float shown = 0.0; uniform bool morsel = false; uniform float out_s = -1.0; uniform float seed = 0.0;
uniform vec3 slit; uniform vec3 slit2; uniform vec3 back; uniform vec3 side; uniform vec3 upward; uniform vec3 swim;
uniform vec3 ground = vec3(0.0, -1e9, 0.0); uniform vec3 ground_n = vec3(0.0, 1.0, 0.0); uniform float sand = 0.0;      // the ground it feeds off, which way it faces, how much of what is stirred is its grains
uniform vec3 snow_colour : source_color = vec3(0.86, 0.84, 0.74);
uniform vec3 sand_colour : source_color = vec3(0.80, 0.70, 0.52);
varying flat vec3 cl_col;

const float OUT_FROM = 0.6;
const float SIZE = 0.022;      // DEFAULT: a speck's radius, in gapes
const float MORSEL = 0.17;      // DEFAULT: ... and that of the one speck a fish that snaps at specks is after (a copepod), warm where the rest are pale: one must see what it goes for
const float PX = 0.75;         // DEFAULT: never under this many pixels of radius: a finer one twinkles

vec3 drawn_in(vec3 p, float v) { vec3 d = p - sink; float r = length(d); return sink + d * (pow(max(r * r * r - v, 0.0), 1.0 / 3.0) / max(r, 1e-6)); }

void vertex() {
	vec4 h = INSTANCE_CUSTOM; vec3 g = fract(h.xyz + seed * vec3(1.0, 1.7, 2.3)); vec3 p, was; float s = SIZE * gape * mix(0.4, 1.0, pow(fract(g.y * 5.7 + g.z), 4.0)); float grain = step(fract(g.x * 7.31), sand);
	bool it = morsel && h.w < 0.004;
	if (h.w < OUT_FROM) {
		float ct = mix(-0.35, 1.0, g.x), st = sqrt(1.0 - ct * ct), a = TAU * g.y; vec3 u = normalize(cross(ahead, vec3(0.31, 0.9, 0.2))), w = cross(ahead, u);
		p = home + (ahead * ct + (u * cos(a) + w * sin(a)) * st) * field * (0.1 + 0.9 * pow(g.z, 0.75));      // denser toward the mouth: that is where it looks
		if (sand > 0.0) { float up = dot(p - ground, ground_n), low = 0.02 * gape; p += ground_n * ((grain > 0.5 ? low : max(up, low)) - up); }
		p += 0.04 * gape * sin(TIME * (0.7 + g.zxy) + 6.28 * g.yzx) * (1.0 - grain);
		was = drawn_in(p, took_was); p = drawn_in(p, took);
		if (it) { was = drawn_in(home, took_was); p = drawn_in(home, took); s = MORSEL * gape; }
		s *= smoothstep(0.12, 0.3, length(p - sink) / gape);      // in at the mouth: gone
	} else {
		float lag = 0.22 * g.x, t = out_s - lag; vec3 slot = g.y < 0.5 ? slit : slit2; float sg = g.y < 0.5 ? 1.0 : -1.0; float spread = fract(g.y * 2.0) - 0.5;
		vec3 way = normalize(back * 1.1 + side * sg * 0.6 + upward * (spread * 1.0 - 0.15) + (g.zxy - 0.5) * 0.5); float reach = gape * mix(1.0, 2.6, g.z);
		vec3 from = slot + swim * lag + upward * spread * gape * 1.3; float k = 1.0 - exp(-4.0 * max(t, 0.0)), k0 = 1.0 - exp(-4.0 * max(t - 0.016, 0.0));
		p = from + way * reach * k - vec3(0.0, 0.12, 0.0) * gape * max(t, 0.0) * (0.5 + 3.0 * grain); was = from + way * reach * k0; s *= smoothstep(0.0, 0.05, t) * 1.15;
	}
	s *= shown;
	vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz, vw = (VIEW_MATRIX * vec4(was, 1.0)).xyz; vec2 fly = vp.xy - vw.xy; float len = length(fly);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : -vp.z) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); float least = PX * px; float few = clamp(SIZE * gape / least, 0.0, 1.0);
	s = s > 0.05 * SIZE * gape && (it || fract(g.x * 13.7 + g.z * 5.3) <= few) ? max(s, least) : 0.0;      // (drawn bigger than they are, so fewer of them: a small mouth's cloud was a white tuft of cotton, clownfish family 24 Dec)
	vec2 ax = len > 1e-6 ? fly / len : vec2(1.0, 0.0); vec2 q = VERTEX.xy; q.x *= 1.0 + min(0.5 * len / max(s, 1e-6), 2.0);
	vp.xy += (ax * q.x + vec2(-ax.y, ax.x) * q.y) * s; UV = VERTEX.xy;
	VERTEX = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz; VERTEX = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + 0.6 * (INV_VIEW_MATRIX[2].xyz)); cl_col = mix(snow_colour, sand_colour, grain) * mix(0.45, 0.85, g.y); if (it) cl_col = vec3(0.86, 0.36, 0.10);
}

void fragment() { if (dot(UV, UV) > 1.0) discard; ALBEDO = cl_col; ROUGHNESS = 1.0; SPECULAR = 0.0; AO = min(AO, screen_ao(SCREEN_UV)); }      // (specks near a mouth or the floor take the same contact shade as they do)
