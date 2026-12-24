// Giant 0.1.0: the skin of a big swimmer (humpback, manta), bent on the GPU by the same swim law its stand-in, grab markers and
// collision hulls follow on the CPU (blockout/blockout_species.gd body_disp, wing_disp), so hands, hulls and skin never part.
// Mesh: creatures/giants/giants.py (metres, head toward -z, y up). COLOR r = out along a flipper, g = out along the flukes, b = 1 wing.
// Lit by look/creature_light.gdshaderinc with style A's own-fill path, as the fish are.
// No fog here: the underwater view quad fogs every pixel along the view ray.
shader_type spatial;
render_mode depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.0;     // 0 = no relief map (the manta's skin is smooth)
uniform float roughness = 0.5;
uniform int mode = 0;                 // 0 = body wave up and down (whale), 1 = wing flap (manta)
uniform float phase = 0.0;            // rad, set every frame by fish/giant_swimmer.gd (wrapped at 4 pi, so half-rate terms join)
uniform float len_m = 14.0;           // snout to tail (disc length for the manta)
uniform float half_span = 3.0;
uniform float amp = 0.09;
uniform float wave_k = 4.6;
uniform vec2 env_u = vec2(0.4, 1.0);
uniform float fin_u = 0.30;           // where a flipper is rooted: it rides the body there
uniform float through = 0.0;            // light through a thin wing: the share of the sun on its other side that comes out here (the includer's cl_backlight must be 1)
uniform vec3 paint = vec3(1.0);      // times the skin's own colour (a manta: the locked picture's own, greyer and cooler than its bare white belly)
uniform float fin_amp = 0.055;        // the flipper tip's slow stroke, in body lengths, at half the tail's beat
#define CL_THICK
#include "res://look/creature_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/port_view.gdshaderinc"

// how far the skin at object point p is lifted (m)
float lift(vec3 p, vec4 c) {
	float u = p.z / len_m + 0.5;
	if (mode == 1) {
		if (c.b < 0.5) return 0.0;
		float ax = min(abs(p.x) / half_span, 1.0);
		float fw = pow(clamp((ax - 0.067) / 0.933, 0.0, 1.0), 1.45);
		fw = fw * fw * (3.0 - 2.0 * fw);
		return sin(phase - 3.105 * ax - wave_k * (u - 0.5) * 2.6) * amp * half_span * fw;
	}
	if (c.r > 0.0) u = mix(fin_u, u, 0.35);
	float s = clamp((u - env_u.x) / (env_u.y - env_u.x), 0.0, 1.0);
	float y = amp * len_m * s * s * (3.0 - 2.0 * s) * sin(phase - wave_k * u - 0.5 * c.g * c.g);   // the fluke tips trail their root
	return y + fin_amp * len_m * c.r * c.r * sin(0.5 * phase - 1.2 * c.r);
}

void vertex() {
	float e = 0.004 * len_m;
	float y = lift(VERTEX, COLOR);
	float dz = (lift(VERTEX + vec3(0.0, 0.0, e), COLOR) - y) / e;
	float dx = 0.0;
	if (mode == 1) dx = (lift(VERTEX + vec3(e, 0.0, 0.0), COLOR) - y) / e;
	VERTEX.y += y;
	NORMAL = normalize(NORMAL - vec3(dx, 0.0, dz) * NORMAL.y);     // the exact normal of a height shift
	TANGENT = normalize(TANGENT + vec3(0.0, dx * TANGENT.x + dz * TANGENT.z, 0.0));
	BINORMAL = normalize(BINORMAL + vec3(0.0, dx * BINORMAL.x + dz * BINORMAL.z, 0.0));
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}

void fragment() {
	vec3 n = NORMAL;
	if (normal_scale > 0.0) {
		vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
		t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
		n = normalize(TANGENT * t.x * normal_scale + BINORMAL * t.y * normal_scale + NORMAL * t.z);
	}
	NORMAL = n;
	cl_n = n;
	METALLIC = 0.0;
	ROUGHNESS = roughness;
	SPECULAR = 0.0;
	cl_mir = vec4(0.0);
	cl_bl = through;
	cl_fill = vec3(1.0);
	cl_dalb = texture(albedo_tex, UV).rgb * paint;
	ALBEDO = vec3(0.0);     // the fill comes from the water model alone (cl_own_fill), never twice
	float ao = screen_ao(SCREEN_UV);
	AO = ao;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 fl = cl_wpos.y < water_y ? creature_fill_veiled(water_y - cl_wpos.y, 0.5 + 0.5 * wn.y) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, wn);
	if (bx.x >= 0.0) fl = bx;
	// wet skin in water: a weak mirror of the water, stronger at grazing (creature_school.gdshader, same law)
	float f = (0.02 + (max(1.0 - roughness, 0.02) - 0.02) * pow(1.0 - clamp(dot(wn, vw), 0.0, 1.0), 5.0)) * 0.7 * cl_spec_own;
	EMISSION = (cl_dalb * fl + f * creature_water_env(cl_wpos, reflect(-vw, wn))) * ao;
}
