// Blockout ray 0.1.0 (28 Dec 2026, sand thread): the kit's grey ray (blockout_lives.gd RaySkin: same outline, same colours), moved on the graphics card, with sand on its back (look/sand_load.gdshaderinc).
shader_type spatial;
render_mode cull_disabled;
#include "res://look/plain_body_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/sand_load.gdshaderinc"
uniform vec3 base : source_color = vec3(0.36, 0.33, 0.30);
uniform vec3 sand_colour = vec3(0.78, 0.63, 0.385);
uniform float tail_down = 0.0;      // m its tail's end hangs lower
varying float eye; varying vec3 own;      // where on it, y 1 = its back
void vertex() {
	eye = COLOR.b; if (COLOR.r + COLOR.g + COLOR.b < 0.5) VERTEX.y -= tail_down * smoothstep(0.15, 0.36, VERTEX.z);
	own = vec3(VERTEX.x, COLOR.r, VERTEX.z); vec2 p = VERTEX.xz; float wing = COLOR.g, e = 0.004;      // g: 1 on the wings' disc, 0 on tail and eyes
	float s = wing * COLOR.r * load_mm(p) * 0.001; VERTEX.y += wing * flap_y(p) + s;
	NORMAL = normalize(NORMAL - wing * vec3((flap_y(p + vec2(e, 0.0)) - flap_y(p - vec2(e, 0.0))) / (2.0 * e), 0.0, (flap_y(p + vec2(0.0, e)) - flap_y(p - vec2(0.0, e))) / (2.0 * e)));
	bl_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(bl_pos);
}
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
void fragment() {
	float mm = own.y > 0.98 ? load_mm(own.xz) : 0.0, g = h2(floor(own.xz / 0.0012)), on = smoothstep(0.05, 0.9, mm + 0.7 * (g - 0.5) * step(0.03, mm));      // thin sand lies in single grains, the skin between them
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); vec2 d = load_slope(own.xz) * on * 0.8; nw = normalize(nw - (MODEL_NORMAL_MATRIX * vec3(d.x, 0.0, d.y)));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); ALBEDO = mix(base, sand_colour * mix(0.94, 1.04, g), on); ROUGHNESS = mix(0.6, 1.0, on); SPECULAR = mix(0.3, 0.05, on);
	ALBEDO *= 1.0 - 0.99 * eye; ROUGHNESS = mix(ROUGHNESS, 1.0, eye); SPECULAR *= 1.0 - eye;
	AO = min(AO, screen_ao(SCREEN_UV)); bl_fr = body_fill(bl_pos, nw); ALBEDO *= bl_fr; SPECULAR *= clamp(dot(bl_fr, vec3(0.33)), 0.0, 1.0);
}
