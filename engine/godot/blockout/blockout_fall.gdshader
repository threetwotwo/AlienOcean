// Blockout fall 0.2.1 (blockout kit, 23 Dec 2026): sand that pours over an edge, as pale streaks in still water. Stand-in: each streak falls at
// its own even speed (sand clouds sink at about 0.5 to 1.5 m/s) and spreads a little on the way; its place comes from INSTANCE_CUSTOM.
// 0.2.0: solid grains with gaps between them. As a see-through film (0.1.0) it was never seen: the underwater view is drawn over everything see-through.
shader_type spatial;
render_mode cull_disabled;
#include "res://look/water_physics.gdshaderinc"
uniform float drop = 30.0;               // m
uniform float spread = 0.06;             // m wider for each metre fallen
uniform vec3 base : source_color = vec3(0.90, 0.88, 0.80);
varying float down;
varying vec2 at;
varying flat float own;                   // which streak
void vertex() {
	down = fract(INSTANCE_CUSTOM.r + TIME * mix(0.6, 1.4, INSTANCE_CUSTOM.g) / drop);
	at = UV; own = INSTANCE_CUSTOM.r;
	vec3 mid = MODEL_MATRIX[3].xyz + vec3((INSTANCE_CUSTOM.b - 0.5) * 2.0 * spread * down * drop, -down * drop, (INSTANCE_CUSTOM.a - 0.5) * 2.0 * spread * down * drop);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - mid) + vec3(1e-5, 0.0, 0.0));
	vec3 p = mid + side * VERTEX.x * (1.0 + 1.6 * down) + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(normalize(CAMERA_POSITION_WORLD - mid) + vec3(0.0, 0.8, 0.0), 0.0)).xyz);
}
float grain(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233)) + own * 57.0) * 43758.5453); }
void fragment() {
	ALBEDO = base; ROUGHNESS = 1.0; SPECULAR = 0.0;
	AO = min(AO, screen_ao(SCREEN_UV));   // CORTAO, as every lit material
	float soft = (1.0 - smoothstep(0.1, 0.5, abs(at.x - 0.5))) * (1.0 - smoothstep(0.2, 0.5, abs(at.y - 0.5)));
	vec2 g = at * vec2(5.0, 96.0);         // round grains of about 2 cm
	if (length(fract(g) - 0.5) > 0.5 || grain(floor(g)) > 0.75 * soft * smoothstep(0.0, 0.04, down) * (1.0 - smoothstep(0.75, 1.0, down))) discard;      // the grains fall with their streak
}
