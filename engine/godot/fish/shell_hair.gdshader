// Shell hair 0.3.0: what one sees through on an animal in a jointed shell (creatures/shell/kit.py), a surface of its own beside fish/shell.gdshader: bristles, fringes and filter fans (Hairs), and soft flesh
// (COLOR.b = 1: an anemone's fingers), whose picture's alpha says how much of it stands in the light's way.
// Half a tenth of a millimetre falls between two pixels at arm's length: a hair broke into dots. So it is drawn a pixel wide at least, and what it is wider than it should be it lets
// through again. Truly see-through, drawn after everything solid: only the finest level has it, within arm's length, where no water lies between. UV2.x = which edge and how far it lies from the hair's middle line (units).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float unit = 0.03;            // m
uniform float least = 1.1;            // pixels
#define CL_WRAP 0.9
#include "res://look/creature_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
varying float cover;
varying float shade;
varying float soft;
void vertex() {
	shade = COLOR.g; soft = COLOR.b; float half_ = abs(UV2.x) * unit, px = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), want = max(half_, 0.5 * least * px);
	cover = clamp(half_ / want, 0.0, 1.0); if (soft < 0.5) VERTEX += normalize(TANGENT) * sign(UV2.x) * (want - half_);
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}
void fragment() {
	vec4 skin = texture(albedo_tex, UV); float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), held = soft > 0.5 ? clamp(mix(skin.a, 1.0, 0.85 * edge * edge) * 0.94 + 0.05, 0.0, 1.0) : min(pow(cover, 0.6) * 1.05, 1.0);      // (looked at along its skin even clear flesh is milk)
	if (soft > 0.5 && !FRONT_FACING) discard;
	cl_dalb = skin.rgb; cl_n = NORMAL; cl_mir = vec4(0.0); cl_bl = 0.8; cl_fill = vec3(1.0); ALBEDO = vec3(0.0); METALLIC = 0.0; ROUGHNESS = mix(0.45, 0.16, soft); SPECULAR = 0.0;
	float z = water_y - cl_wpos.y; vec3 fl = z > 0.0 ? 0.5 * (creature_fill_veiled(z, 0.9) + creature_fill_veiled(z, 0.4)) : water_amb_ref;
	EMISSION = cl_dalb * fl * mix(shade, 1.0, mix(0.5, 0.75, soft)) * mix(1.0, 0.75 + 0.6 * edge, soft); ALPHA = held;
}
