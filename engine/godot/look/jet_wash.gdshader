// THE WASH OF A DUCTED JET (27 Dec 2026): the water a fan throws behind it, seen by the fine air and the stir in it. One tube for each jet, laid along the way its water
// really took (adapters/godot/jet_wash.gd), so it bends when she turns and stretches when she is fast. White threads that turn with the fan, soft at its edge, gone in under a metre.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
const int ROWS = 14;
uniform vec4 way[ROWS];        // m, world: where the water that left at that moment is now; w: the moment (s) it left
uniform vec4 fat[ROWS];        // x: m, how wide it is there; y: 0..1 how hard it was thrown; z: m from the jet
uniform float reach = 0.9;     // m: seen no farther than this behind the jet
uniform float strong = 0.42;   // how thick the threads are, 0..1
varying vec3 v_side; varying vec2 v_at; varying float v_on; varying float v_far;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p, float round_) {      // smooth noise, closing on itself after round_ cells across
	vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); float a = mod(i.x, round_), b = mod(i.x + 1.0, round_);
	return mix(mix(h1(vec2(a, i.y)), h1(vec2(b, i.y)), f.x), mix(h1(vec2(a, i.y + 1.0)), h1(vec2(b, i.y + 1.0)), f.x), f.y);
}
void vertex() {
	int i = int(UV.y + 0.5); vec3 c = way[i].xyz; vec3 t = way[min(i + 1, ROWS - 1)].xyz - way[max(i - 1, 0)].xyz; float l = length(t); t = l > 1e-5 ? t / l : vec3(0.0, 0.0, 1.0);
	vec3 a = normalize(cross(t, abs(t.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), b = cross(t, a); vec3 n = a * cos(UV.x * TAU) + b * sin(UV.x * TAU);
	vec3 w = c + n * fat[i].x; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * n);
	float d = fat[i].z / reach; v_far = d; v_on = fat[i].y * smoothstep(0.0, 0.05, d) * (1.0 - smoothstep(0.12, 1.0, d)); v_at = vec2(UV.x, way[i].w); PORT_VIEW(w);
}
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));                   // a tube is thick in its middle and thin at its edge
	float turn = v_at.x * 9.0 + v_at.y * 13.0;                                   // the threads leave a turning fan: a loose screw
	float a = n2(vec2(turn, v_at.y * 23.0), 9.0), b = n2(vec2(turn * 2.0 + 3.0, v_at.y * 61.0), 18.0), c = n2(vec2(v_at.x * 3.0 + 1.0, v_at.y * 14.0), 3.0);
	float froth = n2(vec2(turn * 3.0, v_at.y * 190.0), 27.0);                     // the air in it: grains of a few cm, so it reads as water and not as a beam of light
	float worn = mix(0.36, 0.60, smoothstep(0.03, 0.7, v_far));                  // near the fan it is one rope, farther on it frays
	float thread = smoothstep(worn, worn + 0.24, a * 0.34 + b * 0.26 + c * 0.10 + froth * 0.30);
	ALBEDO = vec3(0.42, 0.53, 0.57); ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);      // lit as the air in it is: from all round, most from above
	ALPHA = clamp(v_on * smoothstep(0.05, 0.75, face) * strong * (0.13 + 1.50 * thread), 0.0, 0.58);
	if (ALPHA < 0.004) discard;
}
