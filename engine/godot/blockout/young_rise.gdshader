// Young fish just hatched, 0.2.0 (ecosystem thread, 24 Dec 2026): each instance is an egg's place; INSTANCE_CUSTOM = (when it opened, s; two random numbers; its pace). From there the little fish goes out from the stone, up toward the light, and with the
// water; all of it is worked out here, so four hundred cost the processor nothing. blockout_hatch.gd has the same way in where_().
shader_type spatial;
render_mode cull_disabled;
uniform float clock = 0.0;
#include "res://blockout/young_way.gdshaderinc"
#include "res://look/water_physics.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
varying vec3 pl_pos;
#include "res://look/plain_light.gdshaderinc"
varying vec3 tint;

void vertex() {
	vec4 c = INSTANCE_CUSTOM; float t = clock - c.x; vec3 egg = MODEL_MATRIX[3].xyz; vec3 p = way(egg, max(t, 0.0), c);
	vec3 f = normalize(way(egg, max(t, 0.0) + 0.06, c) - p + vec3(0.0, 1e-5, 0.0)); vec3 z = normalize(cross(f, vec3(0.13, 1.0, 0.07))); vec3 y = cross(z, f);
	vec3 off = p - eye; float l = max(length(off), 1e-3); p += off / l * 0.20 * exp(-l * l / 0.05);
	float k = smoothstep(0.0, 0.25, t) * step(0.0, t) * smoothstep(top_y - 0.05, top_y - 0.35, p.y); vec3 v = VERTEX * k;
	v.z += 0.0011 * k * sin(clock * 34.0 + 60.0 * c.y - VERTEX.x * 900.0) * smoothstep(0.002, -0.004, VERTEX.x);      // the tail beats, the head hardly
	VERTEX = (VIEW_MATRIX * vec4(p + f * v.x + y * v.y + z * v.z, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(f * NORMAL.x + y * NORMAL.y + z * NORMAL.z, 0.0)).xyz);
	pl_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0); tint = COLOR.rgb;
}
void fragment() { ALBEDO = tint; ROUGHNESS = 0.3; SPECULAR = 0.6; AO = min(AO, screen_ao(SCREEN_UV)); }
