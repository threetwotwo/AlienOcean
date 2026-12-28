// The eggs of a clownfish on their stone, 0.2.0 (stories thread, 25 Dec 2026): each a grain of its own tone, glued on with a dark foot, paler at the tip, laid in small clumps that are not equally ripe.
// With one colour for all, the patch was a flat orange scrap from three metres (critics of the calm garden). The screen's shade between them: tests/test_screen_ao_gate.gd.
shader_type spatial;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
varying vec3 pl_pos;
#include "res://look/plain_light.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.48, 0.18, 0.07, 1.0);
varying vec3 tone;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float soft(vec3 p) { vec3 i = floor(p), f = p - i; f *= f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() {
	pl_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float own = fract(float(INSTANCE_ID) * 0.618034), clump = soft(MODEL_MATRIX[3].xyz * 85.0), foot = smoothstep(-0.003, 0.0022, VERTEX.y);      // (clumps of about 12 mm)
	tone = mix(vec3(0.62, 0.55, 0.52), vec3(1.25, 1.36, 1.50), smoothstep(0.15, 0.85, clump)) * (0.72 + 0.56 * own) * mix(0.35, 1.2, foot);
}
void fragment() { ALBEDO = tint.rgb * tone; ROUGHNESS = 0.45; AO = min(AO, screen_ao(SCREEN_UV)); }
