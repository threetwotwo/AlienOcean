// Glass pane 0.1.0 (sandbox thread, 11 Dec 2026): a flat pane of glass or acrylic as a box (adapters/godot/glass_pane.gd).
// Draws what the pane itself adds: its reflection (Godot's specular, F0 from n: 0.04 at n 1.5, mirror-smooth) and
// the colour of its own body where the eye's path through it is long (the green edge of float glass), from the exact
// path length inside the box (Beer-Lambert per band). Through the broad faces the path is the thickness, so the
// pane is near clear; the water behind a tank window is drawn by look/water_volume.gdshader, which owns the window's
// refraction and Fresnel loss (one place for each effect).
shader_type spatial;
render_mode blend_premul_alpha, cull_back, depth_draw_never, specular_schlick_ggx;

uniform vec3 half_size = vec3(0.5, 0.5, 0.01);   // model space half extents (m)
uniform vec3 absorb = vec3(0.0);                 // 1/m per band
uniform float n_glass = 1.49;
uniform vec3 body_colour = vec3(0.55, 0.75, 0.62);   // what the absorbed light leaves: the pane's own hue seen end on

vec2 box_hit(vec3 ro, vec3 rd, vec3 h) {
	vec3 inv = 1.0 / rd;
	vec3 t0 = (-h - ro) * inv; vec3 t1 = (h - ro) * inv;
	vec3 tn = min(t0, t1); vec3 tf = max(t0, t1);
	return vec2(max(max(tn.x, tn.y), tn.z), min(min(tf.x, tf.y), tf.z));
}

void fragment() {
	mat4 inv_model = inverse(MODEL_MATRIX);
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 frag_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 ro = (inv_model * vec4(cam_w, 1.0)).xyz;
	vec3 rd = normalize((inv_model * vec4(frag_w - cam_w, 0.0)).xyz);
	vec2 t = box_hit(ro, rd, half_size);
	float L = max(t.y - max(t.x, 0.0), 0.0) / n_glass * 1.0;   // inside the glass the ray bends toward the normal: shorter (first order)
	vec3 T = exp(-absorb * L);
	float a = clamp(1.0 - (T.r + T.g + T.b) / 3.0, 0.0, 0.97);
	float f0 = pow((n_glass - 1.0) / (n_glass + 1.0), 2.0);
	SPECULAR = clamp(f0 / 0.08, 0.0, 1.0);   // Godot maps SPECULAR 0.5 to F0 0.04
	ROUGHNESS = 0.02; METALLIC = 0.0;
	ALBEDO = body_colour * T * a;            // premultiplied: the body's colour only where it absorbs
	ALPHA = a;
}
