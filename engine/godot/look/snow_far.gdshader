// Far marine snow 0.1.0 (look thread, v8 brief: two snow layers; adapters/godot/snow_far.gd). Each speck's home is wrapped into a
// box round the eye (so the field never ends), carried by the water's drift and sinking slowly, drawn as a soft dot a few mm across
// but never under ~1.2 px (no shimmering sub-pixel specks), its core 3 x the water's glow behind it x snow_k, fading in past the near
// layer's reach and out into the haze, and softened against the scene.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/still_lens.gdshaderinc"      // before the water overhead no smoothing over time evens out TAA's little moves
#include "res://look/caustics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/sun_speck.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float box = 12.0;
uniform float snow_k = 1.0;
uniform vec3 drift = vec3(0.0);

varying vec3 v_w;
varying vec2 v_uv;
varying float v_b;
varying float v_px;
varying float v_sun;   // how the beam it drifts through lights it

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 home = MODEL_MATRIX[3].xyz + drift - vec3(0.0, INSTANCE_CUSTOM.w * TIME, 0.0)
		+ 0.05 * vec3(sin(TIME * 0.3 + INSTANCE_CUSTOM.z), sin(TIME * 0.21 + 2.0 * INSTANCE_CUSTOM.z), cos(TIME * 0.27 + INSTANCE_CUSTOM.z));
	vec3 p = cam + mod(home - cam, vec3(box)) - 0.5 * vec3(box);
	float dist = length(p - cam);
	float px_m = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);   // one pixel at this distance, m
	float s = max(INSTANCE_CUSTOM.x * 0.001, 1.2 * px_m);
	v_px = INSTANCE_CUSTOM.x * 0.001 / s;                // the size lost to the pixel floor dims it (sqrt: art, the field stays readable)
	vec3 rt = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
	vec3 w = p + (rt * VERTEX.x + up * VERTEX.y) * s * 2.0;
	v_sun = sun_speck(p, water_y - p.y, water_sun_w);
	v_w = w; v_uv = VERTEX.xy * 2.0; v_b = INSTANCE_CUSTOM.y;
	POSITION = still_lens(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(w, 1.0)).xyz);
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (cam.y >= water_y || v_w.y >= water_y) discard;
	vec3 tv = v_w - cam;
	float dist = length(tv);
	vec3 V = tv / max(dist, 1e-4);
	float r2 = dot(v_uv, v_uv);
	if (r2 > 1.0) discard;
	float dot_a = exp(-2.5 * r2);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_d = d <= 1e-7 ? 1e9 : length(vp.xyz / vp.w);
	if (scene_d < dist) discard;
	vec3 ad = abs(tv);
	float fade = smoothstep(2.0, 3.0, dist) * (1.0 - smoothstep(0.4, 0.5, max(ad.x, max(ad.y, ad.z)) / box));   // out at the wrap cube's faces (r3: a distance fade at box/2 hid most of the far field)
	float z0 = water_y - cam.y;
	vec3 bg = w_glow(V, z0, w_glow_reach());             // the water behind the speck: a speck reads as a share of it (3 at the core: 0.6 and 1.5 read as nothing at 1-2 px)
	ALBEDO = place_speck(v_w) * bg * 3.0 * snow_k * v_sun * v_b * sqrt(v_px) * dot_a * fade * water_exposure;
}
