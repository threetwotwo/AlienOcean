// Opening shafts 0.1.0 (look thread, v8 brief: 5-9 soft shafts at 10-15 % contrast, only in openings; adapters/godot/opening_shafts.gd).
// Each card hangs along the refracted sun from the surface down through its point on the floor of an opening, turned to face the eye
// round the beam. Its light is shaft_k x the water's own glow seen along the ray (so 0.12 reads as 12 % over the water behind,
// whatever the depth, sun or style), a soft round profile across, fading in under the surface and out into the floor, softened
// against the scene's depth, and breathing slowly. INSTANCE_CUSTOM: x width m, y depth m (floor to surface), z phase, w gain.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float shaft_k = 0.12;
uniform float through_roof = 0.0;   // 1 = the beam comes through a hole in a roof: lit as the open water is, not as the dim room (WorldRoot.roof_light is in water_fog_k)

varying vec3 v_w;
varying vec2 v_uv;
varying vec4 v_cust;

void vertex() {
	vec3 f = MODEL_MATRIX[3].xyz;                        // the shaft's point on the floor of the opening
	vec3 S = normalize(water_sun_w);
	float len = (water_y - f.y) / max(S.y, 0.2);
	vec3 o = f + S * len;                                // where it comes through the surface
	vec3 A = -S;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 mid = o + A * len * 0.5;
	vec3 side = cross(A, cam - mid);
	side = length(side) > 1e-4 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float wid = INSTANCE_CUSTOM.x * mix(0.8, 1.25, 0.5 - VERTEX.y);   // a cone: a little wider at the floor
	vec3 w = o + side * VERTEX.x * wid + A * (0.5 - VERTEX.y) * (len + 0.4);
	v_w = w; v_uv = vec2(VERTEX.x + 0.5, 0.5 - VERTEX.y); v_cust = INSTANCE_CUSTOM;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (cam.y >= water_y) discard;
	vec3 tv = v_w - cam;
	float dist = length(tv);
	vec3 V = tv / max(dist, 1e-4);
	float u = 2.0 * v_uv.x - 1.0;
	float across = exp(-3.5 * u * u) * (1.0 - u * u);
	float along = smoothstep(0.0, 0.12, v_uv.y) * (1.0 - smoothstep(0.7, 1.0, v_uv.y));
	along *= mix(1.0, 1.0 - smoothstep(-2.0, 0.3, v_w.y - (water_y - v_cust.y)), through_roof);      // a cave's beam starts at its hole (y depth = the hole's); in the open water over the roof it is lost in the light
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_d = d <= 1e-7 ? 1e9 : length(vp.xyz / vp.w);
	float soft = clamp((scene_d - dist) / 0.8, 0.0, 1.0);
	float nearf = smoothstep(0.4, 1.5, dist);
	float breathe = 0.8 + 0.2 * sin(TIME * 0.35 + v_cust.z) * sin(TIME * 0.23 + 1.7 * v_cust.z);
	float z0 = water_y - cam.y;
	vec3 bg = w_glow(V, z0, w_glow_reach());             // the water behind, as the eye's own ray sees it
	bg /= mix(1.0, max(water_fog_k, 0.02), through_roof);
	ALBEDO = bg * shaft_k * v_cust.w * across * along * soft * nearf * breathe * water_exposure;
}
