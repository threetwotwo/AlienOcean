// THE WASH OF A DUCTED JET 0.4.0 (28 Dec 2026, bubble thread). A real electric thruster under water leaves no white trail (Ifremer's photos of a diver behind one, image.ifremer.fr
// 00789/90147): it throws clear water, and that is seen only by what it does to the picture behind it, as air is over a hot road. So this layer has no colour of its own. It turns the
// picture here into the picture a little to the side. The air and the sand in the wash are the bubbles' own (adapters/godot/bubbles.gd _jets).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
const int ROWS = 16;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 way[ROWS];        // m, world: where the water that left at that moment is now; w: the moment (s) it left
uniform vec4 fat[ROWS];        // x: m, how wide it is there; y: 0..1 how hard it was thrown; z: its age, 0..1 of what is followed
uniform float bend = 0.040;    // m: how far it shifts what lies behind it, close to the jet
varying vec2 v_at; varying float v_on; varying vec3 v_wp; varying float v_age;

float h1(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float n2(vec2 p, float round_) {      // smooth noise, closing on itself after round_ cells across
	vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); float a = mod(i.x, round_), b = mod(i.x + 1.0, round_);
	return mix(mix(h1(vec2(a, i.y)), h1(vec2(b, i.y)), f.x), mix(h1(vec2(a, i.y + 1.0)), h1(vec2(b, i.y + 1.0)), f.x), f.y);
}
void vertex() {
	int i = int(UV.y + 0.5); vec3 c = way[i].xyz; vec3 t = way[min(i + 1, ROWS - 1)].xyz - way[max(i - 1, 0)].xyz; float l = length(t); t = l > 1e-5 ? t / l : vec3(0.0, 0.0, 1.0);
	vec3 a = normalize(cross(t, abs(t.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), b = cross(t, a); vec3 n = a * cos(UV.x * TAU) + b * sin(UV.x * TAU);
	vec3 w = c + n * fat[i].x; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * n);
	v_age = fat[i].z; v_on = fat[i].y * smoothstep(0.0, 0.06, v_age) * pow(1.0 - v_age, 1.3); v_at = vec2(UV.x, way[i].w); v_wp = w; PORT_VIEW(w);
}
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW))), thick = face * face * face;      // nothing at its edge: a wash has no outline
	float fine = mix(1.0, 0.45, v_age), turn = v_at.x * 6.0 + v_at.y * 9.0;                    // the eddies leave a turning fan, small at first
	vec2 p = vec2(turn, v_at.y * 24.0), q = vec2(turn * 2.0 + 3.0, v_at.y * 50.0);
	vec2 o = vec2(n2(p, 6.0), n2(p + vec2(0.0, 57.0), 6.0)) - 0.5 + 0.55 * fine * (vec2(n2(q, 12.0), n2(q + vec2(0.0, 91.0), 12.0)) - 0.5);
	float dist = length(v_wp - INV_VIEW_MATRIX[3].xyz); vec2 per_m = vec2(PROJECTION_MATRIX[0][0], abs(PROJECTION_MATRIX[1][1])) * 0.5 / max(dist, 0.2);
	vec2 to = clamp(SCREEN_UV + o * 2.0 * bend * thick * v_on * per_m, vec2(0.001), vec2(0.999));
	float zb = texture(depth_tex, to).r; if (zb > FRAGCOORD.z) discard;                                        // what stands before the wash is not bent by it (depth runs from 1 near to 0 far)
	vec3 here = textureLod(screen_tex, SCREEN_UV, 0.0).rgb, there = textureLod(screen_tex, to, 0.0).rgb;
	vec4 b = INV_PROJECTION_MATRIX * vec4(to * 2.0 - 1.0, max(zb, 1e-6), 1.0), bh = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(texture(depth_tex, SCREEN_UV).r, 1e-6), 1.0);
	float far_m = max(length(b.xyz / b.w), length(bh.xyz / bh.w));      // the picture is still without its water here: what lies far behind is bent as faintly as it is seen, the farther of the two places counting
	// 0.4.0 (found by the girl's suit thread: seen from the side her far leg had a black rim for a quarter of a second in each sprint). Beside her leg lies open water, bright in this picture and all but gone behind 30 m of haze on the
	// screen. Only the distance of the place looked up counted, her leg a few metres off, so the whole of that light was taken off the haze: under zero. Now the farther of the two counts, and what gets darker is a SHARE of what is there
	const vec3 EYE = vec3(0.2126, 0.7152, 0.0722); float low = min(dot(there, EYE) / max(dot(here, EYE), 1e-6), 1.0), k = 1.0 / (1.0 + 0.25 * max(far_m - dist, 0.0)); vec3 clear = exp(-w_c_eye() * max(far_m, dist));
	ALBEDO = max(there - here * low, vec3(0.0)) * clear * k; ALPHA = (1.0 - low) * clear.g * k;
}
