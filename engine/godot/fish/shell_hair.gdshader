// Shell hair 0.3.0: what one sees through on an animal in a jointed shell (creatures/shell/kit.py), a surface of its own beside fish/shell.gdshader: bristles, fringes and filter fans (Hairs), and soft flesh
// (COLOR.b = 1; .97: jelly, an anemone's fingers, clear with a wet line; .85: a body that thins out toward its rim, as a liver inside a glass shrimp; .70: a wall of glass, seen by its marks and its rim, .66 its far side, paler; .74 and .76 a clear limb), whose picture's alpha says how much of it stands in the light's way.
// Half a tenth of a millimetre falls between two pixels at arm's length: a hair broke into dots. So it is drawn a pixel wide at least, and what it is wider than it should be it lets
// through again. Truly see-through, drawn after everything solid: only the finest level has it, within arm's length, where no water lies between. UV2.x = which edge and how far it lies from the hair's middle line (units).
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, shadows_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float unit = 0.03;            // m
uniform float least = 1.6;            // pixels
uniform float marks = 1.0;            // how much of the light behind the marks in a wall of glass keep, and what lies inside it: under 1 a fish it walks on still shows through a body whose pale marks cover half of it (its red ones stay)
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float shell_coat = 0.0;           // 1: where the marks on a wall of glass are dense they are a coat of shell and lit like one (fish/shell.gdshader): its grain, its own shade underneath, broken glints. 0: they glow like the glass they lie in
uniform float coat_rough = 0.30;
uniform float window_k = 1.0;         // how strong the wet window of light along its back is: on dark flesh a full one is a stripe of grey paint
uniform float rim_pow = 3.2;          // how thin the bright rim of a wall of glass is: a small animal seen from afar needs a broader one, or its outline is a row of dots
uniform float rim_light = 0.0;        // the light that runs along inside a wall of clear glass and leaves it at its outline: a fine bright line round the animal. 0: its rim only mirrors the water beside it, and before that same water nobody sees it
uniform float mirrors = 1.0;          // how much its walls mirror: beside a fish's flank there is less bright water to mirror than in the open
#define CL_WRAP 0.9
#include "res://look/creature_light.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"      // (own_shade: where one sees through it, the screen's shade is that of what lies behind it, so it takes the one worked out in its maker)
varying float cover;
varying float shade;
varying float soft;
varying vec3 water_lets;       // what the water between leaves of its light, and what that water adds: the underwater view was drawn before this
varying vec3 water_adds;
void vertex() {
	shade = COLOR.g; soft = COLOR.b; float half_ = abs(UV2.x) * unit, px = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), want = max(half_, 0.5 * least * px);
	cover = clamp(half_ / want, 0.0, 1.0);
	if (soft < 0.5) {      // a hair is round: its ribbon turns to the eye, or one that is seen edge on breaks into dots
		vec3 across = normalize(TANGENT), eye = normalize((CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * mat3(MODEL_MATRIX)), flat_ = cross(cross(normalize(NORMAL), across), eye); float turn = length(flat_);
		VERTEX += (turn > 0.05 ? flat_ / turn : across) * sign(UV2.x) * want - across * UV2.x * unit;
	}
	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE
	PORT_VIEW(cl_wpos);
	vec3 way = cl_wpos - CAMERA_POSITION_WORLD; float far = length(way); water_lets = vec3(1.0); water_adds = vec3(0.0);
	if (CAMERA_POSITION_WORLD.y < water_y) { water_lets = exp(-w_c_eye() * far); water_adds = w_glow(way / max(far, 1e-4), max(water_y - CAMERA_POSITION_WORLD.y, 0.0), far); }
	if (soft > 0.72 && soft < 0.78) { bool from_left = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).x < 0.0; if ((from_left == (COLOR.a > 0.5)) != (soft > 0.75)) VERTEX = vec3(0.0); }      // (a clear limb is there twice, laid on before the body and after it: only the right one is drawn)
}
void fragment() {
	vec2 gx = dFdx(UV), gy = dFdy(UV); float tip = min(1.0, 6.0 * length(vec2(gx.y, gy.y)) / (length(vec2(gx.x, gy.x)) + 1e-9)); gx.x *= tip; gy.x *= tip;      // where a piece closes in one point: as in fish/shell.gdshader (there the slivers of its net are thinner than a pixel, and what they say of its slope is wild too: an anemone's finger had a hole of two pixels in its tip)
	vec4 skin = textureGrad(albedo_tex, UV, gx, gy); if (soft > 0.5 && soft < 0.72) skin.a *= mix(1.0, marks, smoothstep(0.08, 0.25, skin.g)); else if (soft > 0.78 && soft < 0.95) skin.a *= marks * marks; float edge = (1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * (soft > 0.5 && soft < 0.72 && shell_coat < 0.5 ? 1.0 : smoothstep(0.1, 0.5, tip)) /* (a wall of clear glass is a broad plate: at its outline its picture is squeezed too, but its rim must stay one unbroken line) */, glass = soft > 0.5 && soft < 0.78 ? 1.0 : 0.0, cloud = soft > 0.78 && soft < 0.95 ? 1.0 : 0.0, stem = soft > 0.72 && soft < 0.78 ? 1.0 : 0.0, gel = soft > 0.95 && soft < 0.985 ? 1.0 : 0.0, held = soft > 0.5 ? clamp(mix(skin.a, 1.0, mix(0.85 * edge * edge, 0.50 * edge * edge * edge, max(glass, gel)) * (1.0 - cloud)) * 0.94 + 0.05 * (1.0 - glass - cloud), 0.0, 1.0) * mix(1.0, pow(1.0 - edge, mix(2.0, 0.3, skin.a)), cloud) : min(pow(cover, 0.6) * 1.05, 0.975);      // (never quite 1, or a hair writes its depth where it is wide and not where it is thin, and a grey ring stands round its root; looked at along its skin even clear flesh is milk)
	if (soft > 0.5 && !FRONT_FACING) discard;
	float dense = shell_coat * glass * smoothstep(0.50, 0.92, skin.a);
	if (dense > 0.0) { vec3 t = textureGrad(normal_tex, UV, gx, gy).xyz * 2.0 - 1.0; t.z = sqrt(max(1.0 - dot(t.xy, t.xy), 0.0)); NORMAL = normalize(mix(NORMAL, normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z), dense)); }
	held = mix(max(held, dense * step(0.68, soft)), min(mix(skin.a, 0.90, step(0.875, soft) * smoothstep(0.66, 0.97, edge)) * 1.02, 1.0) * smoothstep(0.0, mix(0.16, 0.05, step(0.875, soft)), 1.0 - edge), shell_coat * cloud); skin.a = max(skin.a, dense); /* milky flesh under a shell gets half the light, the shell keeps the rest: with all of it honey went to cream */ cl_dalb = skin.rgb * mix(vec3(1.0), mix(vec3(0.92), vec3(1.42, 1.26, 1.02), max(cloud, stem) * edge * edge), shell_coat * max(cloud, glass * (1.0 - dense) * step(soft, 0.78))); cl_n = NORMAL; cl_mir = vec4(0.0); cl_bl = mix(0.8, 0.22, dense); cl_fill = vec3(1.0); ALBEDO = vec3(0.0); METALLIC = 0.0; ROUGHNESS = mix(mix(0.45, 0.16, soft), coat_rough, dense); SPECULAR = 0.0;
	float z = water_y - cl_wpos.y; vec3 fl = z > 0.0 ? 0.5 * (creature_fill_veiled(z, 0.9) + creature_fill_veiled(z, 0.4)) : water_amb_ref;
	vec3 bx = w_box_radiance(cl_wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)); if (bx.x >= 0.0) fl = bx;      // the light of this very place, as on its solid parts (fish/shell.gdshader): lit as in open water, clear flesh glowed like cream under a roof of coral
	float own_k = 1.0;
	EMISSION = cl_dalb * fl * own_shade(mix(shade, 1.0, mix(0.5, 0.75, soft))) * mix(1.0, 0.75 + 0.6 * edge * (1.0 - shell_coat), soft);
	if (shell_coat * cloud > 0.0) { float up_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y; EMISSION *= mix(vec3(0.58, 0.48, 0.40), vec3(1.22, 1.18, 1.10), smoothstep(-0.80, 0.70, up_)); }      // (a full body: lit from above, warm and dim below, where the light comes through it)
	if (dense > 0.0) {      // as in fish/shell.gdshader: its lower half lies in its own cool shade, its back in the open water's light
		vec3 dn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), dv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); float up = 0.5 + 0.5 * dn.y; vec3 df = bx.x >= 0.0 ? bx : z > 0.0 ? creature_fill_veiled(z, up) : water_amb_ref;
		df *= mix(vec3(0.62, 0.70, 0.86), vec3(1.12), smoothstep(-0.55, 0.75, dn.y)); float f = 0.7 * (0.02 + (0.98 - coat_rough) * 0.16 * pow(1.0 - clamp(dot(dn, dv), 0.0, 1.0), 5.0));
		EMISSION = mix(EMISSION, (cl_dalb * df + f * mix(creature_water_env(cl_wpos, reflect(-dv, dn)), df, 0.6)) * shade, dense);
	}
	if (glass + gel > 0.5) {      // glass is seen by what it mirrors: at its rim the water beside it, along its back a thin wet window of the light above. Both lie over the skin's own colour
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), away = reflect(-vw, wn);
		float win = smoothstep(0.962, 0.990, dot(wn, normalize(vw + vec3(0.0, 1.15, 0.0)))) * step(0.0, wn.y) * mix(0.80, 0.45, gel) * window_k, rim = mix(0.80, 0.55, gel) * mix(pow(edge, rim_pow), 0.14 * pow(edge, 8.0), shell_coat), far_wall = step(soft, 0.68), own = min(skin.a * 1.05, 1.0) * mix(1.0, 0.40, far_wall), mir = mirrors * max(rim, win) * mix(1.0, 0.5, far_wall) * (1.0 - 0.75 * dense) * mix(1.0, smoothstep(0.05, 0.14, skin.a), shell_coat);
		vec3 sees = mix(creature_water_env(cl_wpos, away) * 1.5, 1.7 * creature_water_env(cl_wpos, vec3(0.0, 1.0, 0.0)), win / max(mir, 0.001)); sees += rim_light * fl * smoothstep(0.50, 0.92, edge) * mix(1.0, 0.35, far_wall);
		float milk = gel * smoothstep(0.42, 0.80, edge); own = max(own, max(0.92 * milk, shell_coat * glass * 0.80 * pow(edge, 3.0) * mix(1.0, 0.5, far_wall))); EMISSION *= mix(1.0, mix(0.80, 1.28, milk), gel);      // (a petal of jelly is seen by its rim: there one looks through its whole wall lengthwise, and it is white)
		held = own + mir * (1.0 - own); own_k = own / max(held, 0.001); EMISSION = mix(sees * (1.0 - 0.5 * own) , EMISSION, own_k); cl_dalb *= own_k;
	}
	held = mix(held, 1.0, smoothstep(0.6, 0.9, dense) * step(soft, 0.80));
	EMISSION = EMISSION * water_lets + water_adds; cl_dalb *= water_lets; ALPHA = held * mix(1.0, smoothstep(0.0, 0.22, 1.0 - edge), gel);      // (jelly has no hard outline)
}
