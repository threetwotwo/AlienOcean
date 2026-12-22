// The reef in big soft shapes, for its image in the surface (water and light thread, 22 Dec 2026): from the floor map's two captures (light, tops), each
// texel the mean over about 1.2 m: rgb = the light of what stands over the sand there (nits), a = how high the ground stands (world y, m). One small
// pass when the floor map changes (adapters/godot/sea_floor_map.gd); read by look/sea_under.gdshader
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D light_map : filter_nearest;
uniform sampler2D top_map : filter_nearest;
uniform float floor_y = 0.0;
void fragment() {
	vec3 l = vec3(0.0); float lw = 0.0, h = 0.0, hw = 0.0; vec2 px = 1.0 / vec2(textureSize(top_map, 0));
	for (int j = -3; j <= 3; j++) for (int i = -3; i <= 3; i++) {
		float w = (4.0 - abs(float(i))) * (4.0 - abs(float(j))); vec2 u = UV + vec2(float(i), float(j)) * px;
		vec4 t = textureLod(top_map, u, 0.0), a = textureLod(light_map, u, 0.0);
		float y = t.a > 0.5 ? t.r / max(t.g, 1e-4) : floor_y, k = w * smoothstep(0.15, 0.6, y - floor_y) * step(0.5, a.a);
		h += w * y; hw += w; l += k * a.rgb; lw += k;
	}
	COLOR = vec4(l / max(lw, 1e-3), h / hw);
}
