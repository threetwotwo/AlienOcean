// Shell 0.2.0: the skin of an animal in a jointed shell (shrimps, crabs), lit as every creature is. The bones move it (Skeleton3D), so this only shades.
// Mesh: creatures/shell/kit.py. COLOR r = how much light comes through (thin hems, petals), g = shade from its neighbours at rest, b = 1 on an eye.
// A shell is a hard, smooth coat over a milky layer: broad soft sheen, a little of the sun through every thin edge. No fog here: the underwater view quad fogs every pixel.
// COLOR a = what a piece is made of (kit.py): dense; a clear rod or blade, whose colour follows from the way light has to go through it; or a window into the body, looked through step by step.
// An eye is a clear ball over a dark floor: the spot in it is where the facets that look straight at you swallow the light, so it goes with whoever looks, as far as the eye's own way allows.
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
uniform float flesh_k = 0.60;          // how much of it one unit of the body holds
uniform float organ_k = 13.0;
uniform vec3 stain = vec3(0.97, 0.74, 0.36);      // what light keeps of each colour on its way through that flesh
uniform float rod_k = 1.0;           // how dense a clear limb is straight through its middle
uniform float blade_k = 0.50;         // the same for a clear blade looked at square on
uniform float pupil = 0.50;           // rad: how wide the dark spot of an eye is, from its middle
uniform float pupil_soft = 0.21;       // how wide its edge is, of its own width (.21 = a crisp spot, .4 = many facets that see you by half)
uniform float follow = 0.62;          // how much of the way from the eye's own look to the viewer it goes
uniform float lash = 0.55;            // how dark the shade of the brow makes the upper side of an eye
uniform float eye_rim = 0.30;         // how much light the flanks of the ball keep
uniform float glint_on = 0.0;         // how far that window goes with the eye's own axis: on an eye whose pupil is painted it must lie on the pupil
uniform float eye_rough = 0.07;       // a wet ball; .3 = a dull one
uniform float glint_up = 1.0;         // how far that window stands from the middle of the eye, as one looks at it
uniform float glint = 0.968;          // how small the bright window in a wet eye is (cosine from its middle)
uniform float eye_deep = 0.0004;      // m: how far under the clear cornea the colour lies
uniform vec4 iris = vec4(0.0);          // a coloured ring round the dark spot: its colour, and how far out it reaches (rad from the middle; 0 = none). An eye all white with a black dot in it reads as a toy's
uniform vec3 eye_glow : source_color = vec3(0.86, 0.52, 0.16);      // light that has been through the ball and comes out low on its far side
uniform float wrap_k = 0.42;
#define CL_WRAP wrap_k
#define CL_FLESH
#include "res://look/creature_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
varying vec3 kind;
varying float jelly;                    // 1 on soft clear flesh with nothing in it (an anemone's fingers)
varying vec4 spot;                     // where this skin lies in the body at rest (x forward, y left, z up), w = 1 on a window into it; on an eye x = cosine from the way it looks
varying vec2 lean;                     // 1 on a clear rod, 1 on a clear blade

void vertex() {
	kind = COLOR.rgb;
	bool window = COLOR.a > 0.095; lean = vec2(COLOR.a > 0.045 && COLOR.a < 0.072 ? 1.0 : 0.0, COLOR.a >= 0.072 && !window ? 1.0 : 0.0);
	spot = vec4(UV2.x, (COLOR.a - 0.1) / 0.45 - 1.0, UV2.y, inside_box.z > inside_box.x && window ? 1.0 : 0.0);
	jelly = inside_box.z <= inside_box.x && window ? 1.0 : 0.0;
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
}

// how far the picture moves when a point moves by d (view space, metres) along the skin
vec2 uv_of(vec3 d, vec3 p, vec3 g, vec2 uv) { vec3 a = dFdx(p), b = dFdy(p), u = cross(b, g), v = cross(g, a); vec2 x = dFdx(uv), y = dFdy(uv); float k = dot(a, u); return vec2(dot(d, u * x.x + v * y.x), dot(d, u * x.y + v * y.y)) / (abs(k) < 1e-14 ? 1e-14 : k); }

void fragment() {
	vec2 gx = dFdx(UV), gy = dFdy(UV); float tip = min(1.0, 6.0 * length(vec2(gx.y, gy.y)) / (length(vec2(gx.x, gy.x)) + 1e-9)); gx.x *= tip; gy.x *= tip;      // where a piece closes in one point its whole round lies under one pixel: without this the reader takes a coarse picture there and a dot of the neighbouring piece's colour shows
	vec3 g = normalize(NORMAL), t = textureGrad(normal_tex, UV, gx, gy).xyz * 2.0 - 1.0;
	t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0));
	vec3 n = normalize(TANGENT * t.x * normal_scale + BINORMAL * t.y * normal_scale + NORMAL * t.z);
	float glazed = textureGrad(albedo_tex, UV, gx, gy).a, wet = kind.b * smoothstep(0.3, 0.7, glazed), thin = lean.x + lean.y; n = normalize(mix(n, g, wet));      // (an eye's ball under its cup of shell has alpha 0: no eye there, the cup's own dull skin)
	NORMAL = n;
	cl_n = n;
	METALLIC = 0.0;
	float gloss = (1.0 - thin) * (1.0 - spot.w) * (1.0 - jelly) * (1.0 - wet); float rough = mix(mix(roughness, 0.10, max(jelly, thin)), eye_rough, wet); glazed = mix(glazed, 0.5, kind.b * (1.0 - wet)); float pit = mix(1.0, smoothstep(0.02, 0.16, glazed), gloss); rough = mix(rough, mix(0.60, rough, glazed), gloss);      // (a dense piece keeps in its picture's alpha how glazed it is: pores, folds and worn places are dull; a deep pit, 0, mirrors nothing: its own walls stand before the light)
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	cl_mir = vec4(0.0); cl_spec_here = cl_spec_own * pit;
	cl_bl = kind.r * through;
	cl_fill = vec3(1.0);
	vec2 uv = UV; vec3 look = VIEW;
	if (wet > 0.01) {      // the way the eye looks, read off this point's own frame (the picture runs up the ball toward its pole): right however the bone has turned it. And its colour lies under a clear cornea
		float c = clamp(spot.x, -1.0, 1.0); vec3 own = normalize(g * c - normalize(BINORMAL) * sqrt(1.0 - c * c)); look = normalize(mix(own, VIEW, follow * smoothstep(-0.5, 0.4, dot(own, VIEW))));
		vec3 ray = normalize(-VIEW - 0.28 * g); uv += clamp(uv_of((ray - g * dot(ray, g)) * eye_deep / max(-dot(ray, g), 0.35), VERTEX, g, UV), vec2(-0.0026), vec2(0.0026)) * wet;
	}
	vec4 skin = textureGrad(albedo_tex, uv, gx, gy); cl_dalb = skin.rgb;
	float nv = clamp(dot(n, VIEW), 0.0, 1.0), edge = 1.0 - nv;      // a pale shell is not chalk: seen on the slant one looks deeper into its milky layer, cool in the shade, and the thin hems let the water shine through
	float pale = smoothstep(0.25, 0.7, min(cl_dalb.r, min(cl_dalb.g, cl_dalb.b)));
	cl_dalb *= mix(vec3(1.0), vec3(1.0, 0.84, 0.76), pale * (1.0 - wet) * 0.8 * (1.0 - kind.g)) * mix(vec3(1.0), vec3(0.84, 0.89, 1.0), pale * (1.0 - wet) * 0.45 * edge * edge);      // where plates face each other the light goes to and fro in warm flesh
	cl_dalb = mix(cl_dalb, vec3(0.62, 0.86, 0.98), 0.6 * pale * kind.r * smoothstep(0.2, 0.9, edge) * (1.0 - thin * (1.0 - skin.a)));
	float glass = (1.0 - spot.w) * (1.0 - thin * (1.0 - skin.a)) * smoothstep(0.3, 0.6, kind.r) * (1.0 - pale) * (1.0 - wet) * smoothstep(0.10, 0.28, cl_dalb.g / max(cl_dalb.r, 0.01)) * (1.0 - jelly);      // (dense red pigment shuts it) a clear flank: deep and warm where the eye looks straight into it, light where it looks along the skin
	cl_dalb *= mix(vec3(1.0), mix(vec3(0.95, 0.80, 0.66), vec3(1.75, 1.75, 1.70), smoothstep(0.08, 0.62, edge)), glass);
	if (wet > 0.01) {      // the ball: a dark spot that goes with the viewer, soft where facets half see him, a darker lash of shade under the brow, and the light that went in above comes out low on the far side
		float a = acos(clamp(dot(g, look), -1.0, 1.0)), up_ = dot(g, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)), hole = smoothstep(pupil * (1.01 + pupil_soft), pupil * (1.01 - pupil_soft), a), low = smoothstep(0.45, -0.75, up_ + 0.25 * dot(g, look));
		vec3 ball = cl_dalb * mix(eye_rim, 1.0, smoothstep(1.50, 0.70, a)) * (1.0 - lash * smoothstep(0.0, 0.9, up_)); ball += eye_glow * (0.10 + 0.75 * low) * smoothstep(pupil * 0.95, pupil * 1.25, a) * smoothstep(1.65, 0.7, a) * (0.35 + cl_dalb);
		float ring = iris.w > 0.0 ? smoothstep(iris.w * 1.06, iris.w * 0.94, a) : 0.0, in_ = clamp((a - pupil) / max(iris.w - pupil, 0.01), 0.0, 1.0); ball = mix(ball, iris.rgb * (mix(0.50, 1.0, smoothstep(0.0, 0.55, in_)) * mix(1.0, 0.22, smoothstep(0.62, 1.0, in_)) + 0.9 * low * smoothstep(0.1, 0.5, in_)) * (1.0 - 0.6 * lash * smoothstep(0.0, 0.9, up_)), ring);
		cl_dalb = mix(cl_dalb, mix(ball, vec3(0.004, 0.0035, 0.006) + eye_glow * 0.03 * low, hole), wet);
	}
	// A clear body is not a painted surface: the eye's ray goes in, bends at the shell, and gathers flesh and organs until it leaves on the far side. Short ways (the rim) let the water through.
	vec3 gone = vec3(0.0); float even = jelly;
	if (spot.w > 0.5 && skin.a < 0.97) {
		mat3 to_body = transpose(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX); vec3 gb = normalize(to_body * n), e = normalize(to_body * -VIEW); gb = vec3(-gb.z, -gb.x, gb.y); e = normalize(vec3(-e.z, -e.x, e.y) - 0.35 * gb);
		vec3 sum = vec3(0.0), q = spot.xyz + e * 0.045; float left = 1.0, way = 0.0; const float DT = 0.065;
		for (int i = 0; i < 13; i++) {
			vec2 at = vec2((q.x - inside_box.x) / (inside_box.z - inside_box.x), (inside_box.w - q.z) / (inside_box.w - inside_box.y)); at.y = clamp(at.y, 0.01, 0.99) * 0.5;
			vec3 far = textureLod(inside_tex, at + vec2(0.0, 0.5), 0.0).rgb; float in_ = smoothstep(-0.03, 0.02, far.r - abs(q.y)), org = organ_k * smoothstep(-0.03, 0.10, far.g - abs(q.y)) * step(0.02, far.g);
			float k = (flesh_k + org) * in_, a = 1.0 - exp(-k * DT); sum += left * a * mix(flesh * 0.62, textureLod(inside_tex, at, 0.0).rgb, org / (flesh_k + org)) * mix(1.0, 0.72, float(i) / 12.0); left *= 1.0 - a; way += in_ * DT; q += e * DT;
		}
		cl_dalb = mix(sum, cl_dalb, skin.a); gone = left * (1.0 - skin.a) * pow(stain, vec3(way * 2.4)) * 1.5; cl_bl = max(cl_bl, 1.0 * (1.0 - skin.a)); even = 0.6 * (1.0 - skin.a);
	}
	if (thin > 0.5) {      // a clear limb or blade: long ways through it are deep in colour and glow, short ones let the water behind shine through; its light comes from every side
		float open = 1.0 - skin.a, way = lean.x * nv * rod_k + lean.y * min(1.0 / max(nv, 0.22), 3.2) * blade_k; vec3 tint = flesh / max(flesh.r, max(flesh.g, flesh.b)); float held = 1.0 - exp(-1.3 * way);
		vec3 deep = 0.62 * flesh * pow(tint, vec3(0.35 + 0.9 * way)); cl_dalb = mix(deep * held, cl_dalb, skin.a); gone = open * (1.0 - held) * pow(tint, vec3(0.8 * way + 0.25)); cl_bl = max(cl_bl, mix(kind.r, 1.0, open)); even = 0.75 * open;
	}
	if (jelly > 0.5) {      // soft flesh: water shines through its middle, light gathers in its skin where one looks along it
		float open = 1.0 - skin.a; cl_dalb = mix(cl_dalb, cl_dalb * vec3(1.10, 1.12, 1.06) + 0.10, open * smoothstep(0.35, 0.95, edge)); gone = open * mix(vec3(0.44, 0.49, 0.50), vec3(0.15), smoothstep(0.2, 0.9, edge)) * (0.40 + 0.8 * cl_dalb); cl_dalb *= 1.0 - 0.64 * open * (1.0 - smoothstep(0.3, 0.9, edge)); cl_bl = max(cl_bl, 1.0);
	}
	ALBEDO = vec3(0.0);     // the fill comes from the water model alone (cl_own_fill), never twice
	float hollow = mix(kind.g, 1.0, 0.65 * max(jelly, even));      // (between soft clear fingers the light goes through them)
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float z = water_y - cl_wpos.y, up = 0.5 + 0.5 * wn.y;
	vec3 fl = z > 0.0 ? mix(creature_fill_veiled(z, up), creature_fill_veiled(z, mix(up, 1.0 - up, 0.5)), clamp(milk + 0.4 * cl_bl, 0.0, 1.0)) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, wn);
	if (bx.x >= 0.0) fl = bx;
	fl *= mix(mix(vec3(0.62, 0.70, 0.86), vec3(1.12), smoothstep(-0.55, 0.75, wn.y)), vec3(1.0), even);      // form: its lower half lies in its own shade, cool, its back in the open water's light; clear flesh is lit through
	// The mesh's own shade and the screen's see the same neighbours: the darker one stands, never both (multiplied, white anemones went black in a tree's shade), then as on the bark beside it:
	// what the light grid has already taken is not taken again, and light goes to and fro between plates of one paint (look/reef_light.gdshaderinc ao_reef, ao_own).
	float a = ao_reef(min(hollow, mix(screen_ao(SCREEN_UV), 1.0, 0.5 * max(jelly, even))), fl / max(water_amb_ref, vec3(1e-9)), z, up);
	vec3 ao = a * ao_own(a, cl_dalb, 1.0); AO = a;
	vec3 back = reflect(-vw, wn);
	float f = (0.02 + (max(1.0 - rough, 0.02) - 0.02) * mix(rim, 1.0, wet) * pow(1.0 - clamp(dot(wn, vw), 0.0, 1.0), 5.0)) * 0.7 * pit * cl_spec_own * mix(1.0, eye_k, wet * smoothstep(0.62, 0.72, back.y + 0.10 * back.x));
	vec3 lit = cl_dalb * fl;
	lit += warm * (1.0 - wet) * smoothstep(5.0, 20.0, z) * smoothstep(1.4, 3.5, cl_dalb.r / max(cl_dalb.b, 0.01)) * dot(fl, vec3(0.0, 0.3, 0.7)) * cl_dalb * vec3(1.0, 0.75, 0.45);
	lit += violet * (1.0 - wet) * smoothstep(5.0, 20.0, z) * smoothstep(1.5, 4.0, min(cl_dalb.r, cl_dalb.b) / max(cl_dalb.g, 0.004)) * dot(fl, vec3(0.0, 0.3, 0.7)) * cl_dalb * vec3(1.0, 0.4, 1.0);
	if (glass > 0.01) lit = mix(lit, creature_water_env(cl_wpos, normalize(-vw + 0.25 * wn)) * mix(vec3(1.0), cl_dalb * 1.8, 0.75), clearness * glass * (0.45 + 0.55 * smoothstep(0.10, 0.6, edge)));      // the water behind it, bent and tinted by the flesh it shines through
	if (gone.r + gone.g + gone.b > 0.0) { vec3 behind = creature_water_env(cl_wpos, normalize(-vw + 0.15 * wn)); lit += gone * mix(behind, max(behind, fl * 0.95), jelly); }      // (soft flesh passes on the light of all sides: in the shade it glows, it does not go dark)
	vec3 mirrored = mix(creature_water_env(cl_wpos, back), fl, 0.85 * (1.0 - wet) * smoothstep(0.55, 0.95, edge));      // a shell is no clean mirror: looked at along its skin it throws back light from a wide fan, and half of that is the ground it stands on, not open water
	if (wet > 0.01) {      // the bright window every wet eye carries, up and to one side of where one looks into it, and a faint one low on the other
		vec3 sd = normalize(cross(vec3(0.0, 1.0, 0.0), vw) + vec3(1e-4)), h1 = normalize(mix(vw, normalize((INV_VIEW_MATRIX * vec4(look, 0.0)).xyz + 0.2 * vw), glint_on) + glint_up * (0.42 * vec3(0.0, 1.0, 0.0) + 0.24 * sd)), h2 = normalize(vw - 0.62 * vec3(0.0, 1.0, 0.0) - 0.30 * sd);
		float in_ = smoothstep(glint - 0.12 * (1.0 - glint), 1.0, dot(wn, h1)); vec3 sky = creature_water_env(cl_wpos, vec3(0.0, 1.0, 0.0));      // (the round of the bright surface: blue toward its hem, white where the sun stands in it; one even blue all over is a sticker)
		lit += wet * (smoothstep(0.0, 0.30, in_) * mix(sky * 1.15, vec3(max(sky.b, max(sky.r, sky.g))) * vec3(1.0, 0.99, 0.94) * 2.6, smoothstep(0.12, 0.75, in_)) + smoothstep(0.93, 0.99, dot(wn, h2)) * 0.10 * fl);
	}
	EMISSION = (lit + f * mirrored) * ao;
}
