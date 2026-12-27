// Shell 0.1.0: the skin of an animal in a jointed shell (shrimps, crabs), lit as every creature is. The bones move it (Skeleton3D), so this only shades.
// Mesh: creatures/shell/kit.py. COLOR r = how much light comes through (thin hems, petals), g = shade from its neighbours at rest, b = 1 on an eye.
// A shell is a hard, smooth coat over a milky layer: broad soft sheen, a little of the sun through every thin edge. No fog here: the underwater view quad fogs every pixel.
shader_type spatial;
render_mode depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float normal_scale = 1.0;
uniform float roughness = 0.14;
uniform float rim = 0.55;             // how much of the water it mirrors at a grazing angle
uniform float eye_k = 6.0;            // art gain, as fish/parted.gdshader
uniform float through = 0.75;         // how much of the light behind a thin plate comes out in front
uniform float milk = 0.12;            // light that wanders inside the pale layer and fills its shade side
uniform float clearness = 0.62;       // how much of the water behind shows through the thin parts
#include "res://look/creature_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
varying vec3 kind;

void vertex() {
	kind = COLOR.rgb;
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}

void fragment() {
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(TANGENT * t.x * normal_scale + BINORMAL * t.y * normal_scale + NORMAL * t.z);
	NORMAL = n;
	cl_n = n;
	METALLIC = 0.0;
	float wet = kind.b, rough = mix(roughness, 0.08, wet);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	cl_mir = vec4(0.0);
	cl_bl = kind.r * through;
	cl_fill = vec3(1.0);
	cl_dalb = texture(albedo_tex, UV).rgb;
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);      // a pale shell is not chalk: seen on the slant one looks deeper into its milky layer, cool in the shade, and the thin hems let the water shine through
	float pale = smoothstep(0.25, 0.7, min(cl_dalb.r, min(cl_dalb.g, cl_dalb.b)));
	cl_dalb *= mix(vec3(1.0), vec3(1.0, 0.84, 0.76), pale * (1.0 - wet) * 0.8 * (1.0 - kind.g)) * mix(vec3(1.0), vec3(0.84, 0.89, 1.0), pale * (1.0 - wet) * 0.45 * edge * edge);      // where plates face each other the light goes to and fro in warm flesh
	cl_dalb = mix(cl_dalb, vec3(0.62, 0.86, 0.98), 0.6 * pale * kind.r * smoothstep(0.2, 0.9, edge));
	float glass = smoothstep(0.3, 0.6, kind.r) * (1.0 - pale) * (1.0 - wet) * smoothstep(0.10, 0.28, cl_dalb.g / max(cl_dalb.r, 0.01));      // (dense red pigment shuts it) a clear flank: deep and warm where the eye looks straight into it, light where it looks along the skin
	cl_dalb *= mix(vec3(1.0), mix(vec3(0.95, 0.80, 0.66), vec3(1.75, 1.75, 1.70), smoothstep(0.08, 0.62, edge)), glass);
	ALBEDO = vec3(0.0);     // the fill comes from the water model alone (cl_own_fill), never twice
	float ao = screen_ao(SCREEN_UV) * kind.g;
	AO = ao;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float z = water_y - cl_wpos.y, up = 0.5 + 0.5 * wn.y;
	vec3 fl = z > 0.0 ? mix(creature_fill_veiled(z, up), creature_fill_veiled(z, mix(up, 1.0 - up, 0.5)), clamp(milk + 0.4 * cl_bl, 0.0, 1.0)) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, wn);
	if (bx.x >= 0.0) fl = bx;
	fl *= mix(vec3(0.62, 0.70, 0.86), vec3(1.12), smoothstep(-0.55, 0.75, wn.y));      // form: its lower half lies in its own shade, cool, its back in the open water's light
	vec3 back = reflect(-vw, wn);
	float f = (0.02 + (max(1.0 - rough, 0.02) - 0.02) * mix(rim, 1.0, wet) * pow(1.0 - clamp(dot(wn, vw), 0.0, 1.0), 5.0)) * 0.7 * cl_spec_own * mix(1.0, eye_k, wet * smoothstep(0.5, 0.7, back.y));
	vec3 lit = cl_dalb * fl;
	if (glass > 0.01) lit = mix(lit, creature_water_env(cl_wpos, normalize(-vw + 0.25 * wn)) * mix(vec3(1.0), cl_dalb * 1.8, 0.75), clearness * glass * (0.45 + 0.55 * smoothstep(0.10, 0.6, edge)));      // the water behind it, bent and tinted by the flesh it shines through
	EMISSION = (lit + f * creature_water_env(cl_wpos, back)) * ao;
}
