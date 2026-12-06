// God-ray cards 0.1.0 (look thread, Gary 5 Dec: "ask for cards for god rays, should improve quality and performance. accuracy will
// be hit, but done right no one will know"). Soft additive quads along the refracted sun, world-stable (adapters/godot/god_ray_cards.gd
// places one per hashed 6 m cell round the eye), instead of marching the light net along every view ray (look/god_rays.gdshaderinc).
// Each card turns round its own axis to face the eye; it fades when seen end-on (looking along the beam), near the lens, into the
// water's own loss with distance, where it meets geometry (soft depth), and with depth as the unscattered share of the sun goes
// (water_physics w_direct_share). Brightness from the same physics as the marched shafts: b x the sun at that depth x the phase toward
// the eye, x the card's width as the path through one shaft. INSTANCE_CUSTOM: x width m, y length m, z phase, w gain.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
global uniform float god_back;   // WorldRoot (AO_GOD_BACK), as look/god_rays.gdshaderinc

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float card_k = 1.0;   // art lever (WorldRoot.GOD_CARD_K)

varying vec3 v_w;      // world position of this fragment
varying vec2 v_uv;
varying vec4 v_cust;
varying float v_top_y;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;                       // the card's top, at the surface
	vec3 A = -normalize(water_sun_w);                    // the beam, downward
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 mid = o + A * INSTANCE_CUSTOM.y * 0.5;
	vec3 tv = cam - mid;
	vec3 side = cross(A, tv);
	side = length(side) > 1e-4 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	// QuadMesh 1 x 1: x across, y along (+0.5 = the top)
	vec3 w = o + side * VERTEX.x * INSTANCE_CUSTOM.x + A * (0.5 - VERTEX.y) * INSTANCE_CUSTOM.y;
	v_w = w; v_uv = vec2(VERTEX.x + 0.5, 0.5 - VERTEX.y); v_cust = INSTANCE_CUSTOM; v_top_y = o.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (cam.y >= water_y) discard;
	vec3 tv = v_w - cam;
	float dist = length(tv);
	vec3 V = tv / max(dist, 1e-4);
	vec3 A = -normalize(water_sun_w);
	float z = max(water_y - v_w.y, 0.0);
	// across: soft both sides; along: in over the first metre under the surface, out over the card's length
	float u = 2.0 * v_uv.x - 1.0;
	float across = pow(max(1.0 - u * u, 0.0), 2.0);
	float along = smoothstep(0.0, 0.08, v_uv.y) * pow(1.0 - v_uv.y, 1.5);
	// slow breathing with the waves above (each card its own phase): shafts come and go, never flicker
	float br = 0.65 + 0.35 * sin(TIME * 0.7 + v_cust.z * 6.2832) * sin(TIME * 0.43 + v_cust.z * 17.0);
	// end-on: a card seen along the beam is a line, fade it (|V.A| near 1)
	float side_on = 1.0 - pow(abs(dot(V, A)), 6.0);
	float nearf = smoothstep(0.8, 4.0, dist);
	// soft where it meets the scene behind
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_d = d <= 1e-7 ? 1e9 : length(vp.xyz / vp.w);
	float soft = clamp((scene_d - dist) / 1.5, 0.0, 1.0);
	// the physics: the sun's beam at this depth scattered toward the eye (as god_rays_gx's gsun), through the card's width
	float muw = max(water_sun_w.y, 0.05);
	vec3 Es = water_es0 * w_Td(z) / muw;
	float ct = dot(V, -A);
	vec3 ph = w_sun_phase(z, ct, muw) + god_back * 3.0 / (16.0 * PI) * (1.0 + ct * ct);   // + the even molecular share (as god_rays_gx)
	vec3 g = water_b * Es * ph * w_direct_share(z) * v_cust.x;
	// the water between the card and the eye
	vec3 T = exp(-(water_a + water_b * mix(1.0, 1.0 - W_G, water_glow_ms)) * dist);
	ALBEDO = g * T * (across * along * br * side_on * nearf * soft * v_cust.w * card_k) * water_exposure;
}
