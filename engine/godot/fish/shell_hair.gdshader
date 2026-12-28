// Shell hair 0.1.0: the bristles, fringes and filter fans of an animal in a jointed shell (creatures/shell/kit.py Hairs): thin ribbons, a surface of their own beside fish/shell.gdshader.
// Half a tenth of a millimetre falls between two pixels at arm's length: a hair broke into dots. So it is drawn a pixel wide at least, and what it is wider than it should be it loses again as a share of
// its pixels, another one each frame: the game's own smoothing over time makes one clear thread of it. UV2.x = which edge and how far it lies from the hair's middle line (units).
shader_type spatial;
render_mode depth_draw_opaque;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float unit = 0.03;            // m
uniform float least = 1.1;            // pixels
#define CL_WRAP 0.9
#include "res://look/creature_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
global uniform vec4 sea_god;
varying float cover;
varying float shade;
void vertex() {
	shade = COLOR.g; float half_ = abs(UV2.x) * unit, px = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), want = max(half_, 0.5 * least * px);
	cover = clamp(half_ / want, 0.0, 1.0); VERTEX += normalize(TANGENT) * sign(UV2.x) * (want - half_);
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}
void fragment() {
	if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + sea_god.y * 0.618034) > cover * 1.25 + 0.06) discard;
	cl_dalb = texture(albedo_tex, UV).rgb; cl_n = NORMAL; cl_mir = vec4(0.0); cl_bl = 0.8; cl_fill = vec3(1.0); ALBEDO = vec3(0.0); METALLIC = 0.0; ROUGHNESS = 0.45; SPECULAR = 0.0;
	float z = water_y - cl_wpos.y; vec3 fl = z > 0.0 ? 0.5 * (creature_fill_veiled(z, 0.9) + creature_fill_veiled(z, 0.4)) : water_amb_ref;
	EMISSION = cl_dalb * fl * mix(shade, 1.0, 0.5);
}
