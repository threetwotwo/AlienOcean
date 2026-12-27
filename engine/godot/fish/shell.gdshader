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
uniform float warm = 1.6;              // red and orange pigment gives back some of the blue light it drinks, as the coral wood does (fluor_k in look/giant_coral.gdshaderinc): without it red goes brown in deep shade beside glowing bark
uniform float violet = 3.0;            // the same for purple pigment (red and blue over green): in the shade of violet roots a purple shrimp went grey
uniform float milk = 0.12;            // light that wanders inside the pale layer and fills its shade side
uniform float clearness = 0.62;       // how much of the water behind shows through the thin parts
uniform sampler2D inside_tex : source_color, filter_linear_mipmap, repeat_disable;      // upper half: colour of the organs seen from the side; lower half: how far the skin (r) and the organs (g) reach to either side
uniform vec4 inside_box = vec4(0.0);  // x0, z0, x1, z1 of that picture; empty = this animal is not clear
uniform vec3 flesh : source_color = vec3(0.93, 0.56, 0.17);      // the clear flesh between the organs
uniform float flesh_k = 0.95;          // how much of it one unit of the body holds
uniform float organ_k = 9.0;
#include "res://look/creature_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
varying vec3 kind;
varying float jelly;                    // 1 on soft clear flesh with nothing in it (an anemone's fingers)
varying vec4 spot;                     // where this skin lies in the body at rest (x forward, y left, z up), w = 1 on a clear piece

void vertex() {
	kind = COLOR.rgb;
	spot = vec4(UV2.x, (COLOR.a - 0.1) / 0.45 - 1.0, UV2.y, inside_box.z > inside_box.x && COLOR.a > 0.05 ? 1.0 : 0.0);
	jelly = inside_box.z <= inside_box.x && COLOR.a > 0.05 ? 1.0 : 0.0;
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
	float wet = kind.b, rough = mix(mix(roughness, 0.10, jelly), 0.08, wet);
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	cl_mir = vec4(0.0);
	cl_bl = kind.r * through;
	cl_fill = vec3(1.0);
	vec4 skin = texture(albedo_tex, UV); cl_dalb = skin.rgb;
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);      // a pale shell is not chalk: seen on the slant one looks deeper into its milky layer, cool in the shade, and the thin hems let the water shine through
	float pale = smoothstep(0.25, 0.7, min(cl_dalb.r, min(cl_dalb.g, cl_dalb.b)));
	cl_dalb *= mix(vec3(1.0), vec3(1.0, 0.84, 0.76), pale * (1.0 - wet) * 0.8 * (1.0 - kind.g)) * mix(vec3(1.0), vec3(0.84, 0.89, 1.0), pale * (1.0 - wet) * 0.45 * edge * edge);      // where plates face each other the light goes to and fro in warm flesh
	cl_dalb = mix(cl_dalb, vec3(0.62, 0.86, 0.98), 0.6 * pale * kind.r * smoothstep(0.2, 0.9, edge));
	float glass = (1.0 - spot.w) * smoothstep(0.3, 0.6, kind.r) * (1.0 - pale) * (1.0 - wet) * smoothstep(0.10, 0.28, cl_dalb.g / max(cl_dalb.r, 0.01)) * (1.0 - jelly);      // (dense red pigment shuts it) a clear flank: deep and warm where the eye looks straight into it, light where it looks along the skin
	cl_dalb *= mix(vec3(1.0), mix(vec3(0.95, 0.80, 0.66), vec3(1.75, 1.75, 1.70), smoothstep(0.08, 0.62, edge)), glass);
	// A clear body is not a painted surface: the eye's ray goes in, bends at the shell, and gathers flesh and organs until it leaves on the far side. Short ways (the rim) let the water through.
	vec3 gone = vec3(0.0);
	if (spot.w > 0.5 && skin.a < 0.97) {
		mat3 to_body = transpose(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX); vec3 g = normalize(to_body * n), e = normalize(to_body * -VIEW); g = vec3(-g.z, -g.x, g.y); e = normalize(vec3(-e.z, -e.x, e.y) - 0.35 * g);
		vec3 sum = vec3(0.0), q = spot.xyz + e * 0.045; float left = 1.0, way = 0.0; const float DT = 0.065;
		for (int i = 0; i < 13; i++) {
			vec2 at = vec2((q.x - inside_box.x) / (inside_box.z - inside_box.x), (inside_box.w - q.z) / (inside_box.w - inside_box.y)); at.y = clamp(at.y, 0.01, 0.99) * 0.5;
			vec3 far = textureLod(inside_tex, at + vec2(0.0, 0.5), 0.0).rgb; float in_ = smoothstep(-0.03, 0.02, far.r - abs(q.y)), org = organ_k * smoothstep(-0.03, 0.10, far.g - abs(q.y)) * step(0.02, far.g);
			float k = (flesh_k + org) * in_, a = 1.0 - exp(-k * DT); sum += left * a * mix(flesh, textureLod(inside_tex, at, 0.0).rgb, org / (flesh_k + org)) * mix(1.0, 0.72, float(i) / 12.0); left *= 1.0 - a; way += in_ * DT; q += e * DT;
		}
		cl_dalb = mix(sum, cl_dalb, skin.a); gone = left * (1.0 - skin.a) * pow(vec3(0.97, 0.74, 0.36), vec3(way * 2.4)) * 1.5; cl_bl = max(cl_bl, 1.0 * (1.0 - skin.a));
	}
	if (jelly > 0.5) {      // soft flesh: water shines through its middle, light gathers in its skin where one looks along it
		float thin = 1.0 - skin.a; cl_dalb = mix(cl_dalb, cl_dalb * vec3(1.10, 1.12, 1.06) + 0.10, thin * smoothstep(0.35, 0.95, edge)); gone = thin * mix(vec3(0.62), vec3(0.22), smoothstep(0.2, 0.9, edge)) * (0.45 + 0.9 * cl_dalb); cl_dalb *= 1.0 - 0.55 * thin * (1.0 - smoothstep(0.3, 0.9, edge)); cl_bl = max(cl_bl, 1.0);
	}
	ALBEDO = vec3(0.0);     // the fill comes from the water model alone (cl_own_fill), never twice
	float hollow = mix(kind.g, 1.0, 0.65 * jelly);      // (between soft clear fingers the light goes through them)
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float z = water_y - cl_wpos.y, up = 0.5 + 0.5 * wn.y;
	vec3 fl = z > 0.0 ? mix(creature_fill_veiled(z, up), creature_fill_veiled(z, mix(up, 1.0 - up, 0.5)), clamp(milk + 0.4 * cl_bl, 0.0, 1.0)) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, wn);
	if (bx.x >= 0.0) fl = bx;
	fl *= mix(vec3(0.62, 0.70, 0.86), vec3(1.12), smoothstep(-0.55, 0.75, wn.y));      // form: its lower half lies in its own shade, cool, its back in the open water's light
	// The mesh's own shade and the screen's see the same neighbours: the darker one stands, never both (multiplied, white anemones went black in a tree's shade), then as on the bark beside it:
	// what the light grid has already taken is not taken again, and light goes to and fro between plates of one paint (look/reef_light.gdshaderinc ao_reef, ao_own).
	float a = ao_reef(min(hollow, mix(screen_ao(SCREEN_UV), 1.0, 0.5 * jelly)), fl / max(water_amb_ref, vec3(1e-9)), z, up);
	vec3 ao = a * ao_own(a, cl_dalb, 1.0); AO = a;
	vec3 back = reflect(-vw, wn);
	float f = (0.02 + (max(1.0 - rough, 0.02) - 0.02) * mix(rim, 1.0, wet) * pow(1.0 - clamp(dot(wn, vw), 0.0, 1.0), 5.0)) * 0.7 * cl_spec_own * mix(1.0, eye_k, wet * smoothstep(0.5, 0.7, back.y));
	vec3 lit = cl_dalb * fl;
	lit += warm * (1.0 - wet) * smoothstep(5.0, 20.0, z) * smoothstep(1.4, 3.5, cl_dalb.r / max(cl_dalb.b, 0.01)) * dot(fl, vec3(0.0, 0.3, 0.7)) * cl_dalb * vec3(1.0, 0.75, 0.45);
	lit += violet * (1.0 - wet) * smoothstep(5.0, 20.0, z) * smoothstep(1.5, 4.0, min(cl_dalb.r, cl_dalb.b) / max(cl_dalb.g, 0.004)) * dot(fl, vec3(0.0, 0.3, 0.7)) * cl_dalb * vec3(1.0, 0.4, 1.0);
	if (glass > 0.01) lit = mix(lit, creature_water_env(cl_wpos, normalize(-vw + 0.25 * wn)) * mix(vec3(1.0), cl_dalb * 1.8, 0.75), clearness * glass * (0.45 + 0.55 * smoothstep(0.10, 0.6, edge)));      // the water behind it, bent and tinted by the flesh it shines through
	vec3 behind = creature_water_env(cl_wpos, normalize(-vw + 0.15 * wn)); lit += gone * mix(behind, max(behind, fl * 0.95), jelly);      // (soft flesh passes on the light of all sides: in the shade it glows, it does not go dark)
	vec3 mirrored = mix(creature_water_env(cl_wpos, back), fl, 0.85 * (1.0 - wet) * smoothstep(0.55, 0.95, edge));      // a shell is no clean mirror: looked at along its skin it throws back light from a wide fan, and half of that is the ground it stands on, not open water
	EMISSION = (lit + f * mirrored) * ao;
}
