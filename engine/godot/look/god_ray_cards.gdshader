// God-ray cards 0.2.0 (look thread). 0.1.0 (Gary 5 Dec: "ask for cards for god rays ... accuracy will be hit, but done right no one
// will know") drew each card as a hand-made soft stripe; Gary 6 Dec: "God rays cards look drastically different ... render from the
// real time god rays ... and make those into cards". The real-time shafts (look/god_rays.gdshaderinc god_acc) are the light net
// (water_caus_map) read at the point where each bit of water's sunlight came through the surface, summed along the view ray. A
// card that hangs along the beam holds the same entry point all the way down, so on a card the net becomes straight shafts along the
// beam, the shafts' own shape. So 0.2.0 reads that same net on the card, live (an offline bake could not follow the moving waves),
// instead of a drawn stripe: each card stands for a slab of water CELL thick round it (the full grid now, adapters/godot/
// god_ray_cards.gd), its net averaged across the slab, weighted by the march's haze exp(-a s), and lit by god_rays_gx's own sun,
// phase, depth fades and tint. card_k 1 = matched to the marched sum. INSTANCE_CUSTOM: x width m, y length m, z slab m, w gain.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/god_rays.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float card_k = 1.0;   // art lever (WorldRoot.GOD_CARD_K)

varying vec3 v_w;
varying vec2 v_uv;
varying vec4 v_cust;
varying vec3 v_side;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;                       // the card's top, at the surface
	vec3 A = -normalize(water_sun_w);                    // the beam, downward
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 mid = o + A * INSTANCE_CUSTOM.y * 0.5;
	vec3 side = cross(A, cam - mid);
	side = length(side) > 1e-4 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 w = o + side * VERTEX.x * INSTANCE_CUSTOM.x + A * (0.5 - VERTEX.y) * INSTANCE_CUSTOM.y;
	v_w = w; v_uv = vec2(VERTEX.x + 0.5, 0.5 - VERTEX.y); v_cust = INSTANCE_CUSTOM; v_side = side;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

// the net at one point of water, as god_acc reads it (the three tile-break copies by their weights: the march's one weighted pick, averaged)
float net_c(vec3 q) {
	float d = water_y - q.y;
	if (d <= 0.0) return 1.0;
	vec2 eg = q.xz + water_sun_w.xz * (d / max(water_sun_w.y, 0.2));
	vec2 e = vec2(eg.x, -eg.y);
	vec3 tb = caus_tb_weights(e);
	float W = tb.x + tb.y + tb.z;
	vec3 t0 = textureLod(water_caus_map, e / CAUS_TILE, 0.0).rgb;
	vec3 t1 = textureLod(water_caus_map, caus_tb_x1(e) / CAUS_TILE, 0.0).rgb;
	vec3 t2 = textureLod(water_caus_map, caus_tb_x2(e) / CAUS_TILE, 0.0).rgb;
	vec3 cs = max(vec3(1.0) + (tb.x * (t0 - 1.0) + tb.y * (t1 - 1.0) + tb.z * (t2 - 1.0)), vec3(0.0));
	float u = clamp(log2(max(d, 1e-3) / CAUS_D0) / CAUS_DSTEP, 0.0, 2.0);
	float c = (u < 1.0) ? mix(cs.r, cs.g, u) : mix(cs.g, cs.b, u - 1.0);
	float wdp = smoothstep(5.0, 12.0, d);
	if (wdp > 0.0) {
		vec2 pd = e / (CAUS_TILE * GOD_DEEP_K);   // the beam's cell drifts with depth, as god_acc 0.4.2 (GOD_DRIFT_M)
		float kz = d / GOD_DRIFT_M; float kf = floor(kz); float kt = smoothstep(0.6, 1.0, kz - kf);
		vec2 o0 = fract(vec2(0.618034, 0.381966) * kf) * 7.0, o1 = fract(vec2(0.618034, 0.381966) * (kf + 1.0)) * 7.0;
		float g0 = textureLod(water_caus_map, pd + o0, 0.0).b - textureLod(water_caus_map, pd + o0 + vec2(0.37, 0.61), 0.0).b;
		float g1 = kt > 0.0 ? textureLod(water_caus_map, pd + o1, 0.0).b - textureLod(water_caus_map, pd + o1 + vec2(0.37, 0.61), 0.0).b : 0.0;
		float cdp = 1.0 + W * 0.7071 * mix(g0, g1, kt) * inversesqrt(1.0 - 2.0 * kt * (1.0 - kt));
		c = mix(c, cdp, wdp);
	}
	return mix(1.0, c, clamp(d / CAUS_D0, 0.0, 1.0));
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (cam.y >= water_y) discard;
	vec3 tv = v_w - cam;
	float dist = length(tv);
	vec3 V = tv / max(dist, 1e-4);
	vec3 A = -normalize(water_sun_w);
	// across: a tent, so the neighbouring cards (width = 2 cells) sum to one; along: in under the surface, out at the card's end
	float u = 2.0 * v_uv.x - 1.0;
	float across = max(1.0 - abs(u), 0.0);
	float along = smoothstep(0.0, 0.04, v_uv.y) * smoothstep(1.0, 0.75, v_uv.y);
	// a ray crosses the card's slab over th / |V.N|: long where it runs near the card's plane, as the march does looking down a beam
	// (one entry point all the way: the spokes that meet at the antisolar point). Capped; only the last few degrees fade out
	float vn = abs(dot(V, normalize(cross(v_side, A))));
	float path_k = 1.0 / max(vn, 1.0 / 12.0);
	float side_on = smoothstep(0.01, 0.05, vn);
	float nearf = smoothstep(0.5, 3.0, dist);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_d = d <= 1e-7 ? 1e9 : length(vp.xyz / vp.w);
	float soft = clamp((scene_d - dist) / 1.5, 0.0, 1.0);
	// the slab this card stands for: the net averaged at 5 points through it along the view ray (as the march's 4-tap box)
	float th = v_cust.z * path_k;
	float c = 0.0;
	for (int k = 0; k < 5; k++) c += net_c(v_w + V * min(th, 30.0) * (float(k) - 2.0) * 0.2);
	c *= 0.2;
	float a = 3.0 / max(god_vis_m(), 0.1);
	float s_far = min(5.0 / a, mix(5.0, 3.5, clamp((god_vis_m() - 15.0) / 30.0, 0.0, 1.0)) / a);
	float haze = exp(-a * dist) * smoothstep(s_far, 0.8 * s_far, dist) * clamp(1.5 - dist * 0.02, 0.0, 1.0);
	float gx = haze * (c - 1.0) * th * across * along * side_on * nearf * soft * v_cust.w;
	// god_rays_gx's light: the sun at the eye's depth x the phase toward the eye, the deep gain, depth fades, path tint
	float z0 = water_y - cam.y;
	float muw = max(water_sun_w.y, 0.05);
	vec3 Es = water_es0 * w_Td(z0) / muw;
	float ct = dot(V, water_sun_w);
	float ph = (1.0 - W_G * W_G) / (4.0 * PI * pow(max(1.0 + W_G * W_G - 2.0 * W_G * ct, 1e-4), 1.5));
	ph += god_back * 3.0 / (16.0 * PI) * (1.0 + ct * ct);
	vec3 gsun = water_b * Es * ph * mix(1.0, god_deep, smoothstep(8.0, 20.0, water_eye_floor));
	float dzg = max(z0 - CAUS_DEPTHS[2], 0.0) / CAUS_FADE_M;
	gsun *= w_direct_share(z0) * inversesqrt(1.0 + dzg * dzg);
	vec3 kt = max(water_a + water_b - w_kd_at(z0) * V.y, vec3(0.0));
	gsun *= exp(-max(kt - kt.b, vec3(0.0)) * min(dist, god_vis_m() / 3.0));
	float gxe = gx > 0.0 ? gx : GOD_GAP * gx;                    // bright beams, soft gaps (god_rays_gx)
	ALBEDO = gsun * gxe * card_k * water_exposure;
}
