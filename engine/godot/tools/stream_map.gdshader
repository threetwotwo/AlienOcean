// Map view of the streamed ground for tools/stream_shots.gd (open world streaming thread, 4 Dec 2026): the same CDLOD morph as
// look/seabed_surface.gdshader (so tiers meet exactly as in the game), drawn unshaded as a hill-shaded relief map with the water
// left out, so the island, flank and abyss read from above. tier_tint colours LIVE / FAR / HORIZON; 1 = paint colours.
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec2 morph_band = vec2(0.0);
uniform vec3 morph_eye = vec3(0.0);
uniform float morph_step = 8.0;   // the next coarser tier's vertex spacing (m): full CDLOD morph slides vertices onto its grid
uniform vec3 tier_tint = vec3(1.0);
uniform float exposure = 1.0;
varying float wy;
void vertex() {
	if (morph_band.y > 0.0) {
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float m = clamp((length(w0.xz - morph_eye.xz) - morph_band.x) / (morph_band.y - morph_band.x), 0.0, 1.0);
		vec2 sxz = floor(w0.xz / morph_step + 0.5) * morph_step;   // the nearest coarse vertex (vertices are in world space)
		if (m >= 1.0) {                                            // exactly the coarse vertex: shared with the coarser tier
			VERTEX.xz = sxz; VERTEX.y = CUSTOM0.x; NORMAL = CUSTOM0.yzw; COLOR.rgb = CUSTOM1.rgb;
		} else {
			VERTEX.xz = mix(w0.xz, sxz, m); VERTEX.y = mix(VERTEX.y, CUSTOM0.x, m);
			NORMAL = normalize(mix(NORMAL, CUSTOM0.yzw, m)); COLOR.rgb = mix(COLOR.rgb, CUSTOM1.rgb, m);
		}
	}
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 0.35 + 0.65 * max(dot(n, normalize(vec3(-0.5, 0.8, -0.35))), 0.0);
	float depth = clamp(-wy / 1200.0, 0.0, 1.0);                     // deeper = darker blue
	vec3 base = mix(COLOR.rgb, vec3(0.10, 0.22, 0.38), sqrt(depth) * 0.85);
	ALBEDO = base * shade * tier_tint * exposure;
}
