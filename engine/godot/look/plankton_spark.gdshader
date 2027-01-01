// Plankton sparks 1.0.0 (29 Dec 2026): one small square a spark; its size, core, arms and halo are the open-water tank's (v189 / v279 / v284, the look Gary approved and locked), but each is a
// point that drifts with the water (look/plankton_water.glsl STEP_SPARKS) where the Unreal lab searched cells along every pixel's ray for them, its dearest pass.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D sparks : filter_nearest, repeat_disable;
uniform vec3 hue = vec3(0.0, 0.70, 11.3);
uniform float level = 1.0;
uniform float size_mm = 6.0;
varying flat vec4 v_px;      // sizes in pixels: halo, core, arms, half the square
varying flat float v_light;
void vertex() {
	ivec2 q = ivec2(INSTANCE_ID % 128, INSTANCE_ID / 128 * 2); vec4 a = texelFetch(sparks, q, 0), b = texelFetch(sparks, q + ivec2(0, 1), 0);
	POSITION = vec4(2.0, 2.0, 0.5, 1.0); v_light = 0.0; v_px = vec4(1.0);
	if (a.w > 0.003) {
		vec3 e = (VIEW_MATRIX * vec4(a.xyz, 1.0)).xyz; float d = length(e), pix = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), r = size_mm * 0.001 / (pix * d);
		if (e.z < -0.08) {
			float k = VIEWPORT_SIZE.y / 1080.0, small = b.x < 0.65 ? 0.62 : 1.0, near = clamp(r / k, 0.35, 1.0), big = small * (1.0 + b.y * b.y) * k, s = r / k;      // as on a picture 1080 pixels high
			v_px = vec4(clamp(min(1.8, 0.8 * near + 0.35 * s), 0.5, 4.0), min(max(0.6 + 0.4 * near, 0.5 * s), 1.1), clamp((1.5 + 2.0 * b.x * b.x * b.x) * near * near + 0.6 * s, 0.001, 7.0), 0.0) * big;
			v_px.w = max(max(2.0 * v_px.x, v_px.y + 1.0), v_px.z) + 1.0; v_light = a.w * exp(-0.08 * d) * smoothstep(0.35, 1.3, d) * (small < 1.0 ? 0.5 : 1.0);
			v_light *= mix(0.06, 1.0, smoothstep(0.3, 2.4, s));      // far off a spark is much smaller than the dot that draws it: thousands of them along a whale looked like grains of rice
			vec4 c = PROJECTION_MATRIX * vec4(e, 1.0); c.xy += VERTEX.xy * 2.0 * v_px.w * 2.0 / VIEWPORT_SIZE * c.w; POSITION = c;
		}
	}
}
const float MOST = 34.0;      // the picture's own number: a heart just past where blue turns white (look/agx_post living(): 10 to 24). Without a lid a strong one reached 900, and all of its halo past 24 turned white too: near the lens a flat white egg (Gary, 30 Dec 2026: "white orbs when she swims")
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * v_px.w, a = abs(p); float r = length(p), k = VIEWPORT_SIZE.y / 1080.0, w = 0.2 * k * k;
	float arm = max(exp(-a.y * a.y / w) * pow(clamp(1.0 - a.x / v_px.z, 0.0, 1.0), 1.5), exp(-a.x * a.x / w) * pow(clamp(1.0 - a.y / v_px.z, 0.0, 1.0), 1.5)), halo = exp(-2.0 * r * r / (v_px.x * v_px.x)), core = exp(-1.6 * r * r / max(v_px.y * v_px.y, 0.3));
	float shine = max(core, max(arm * 0.7, halo * 0.45));
	float l = hue.b * level * v_light; ALBEDO = hue * (MOST * (1.0 - exp(-l / MOST)) / hue.b) * shine; ALPHA = clamp(3.0 * ALBEDO.b, 1e-3, 1.0); ALBEDO /= ALPHA;      // (the same light; its alpha tells the finish how far it covers the sky)
}
