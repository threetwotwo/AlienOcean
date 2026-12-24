// Comb jelly 0.1.0 (dark hallway key frame, 23 Dec): a body of clear jelly with eight rows of beating combs, and a rainbow that runs down them.
// The rainbow is not painted and does not glow. Each comb is a stack of regular layers of cilia: a mirror for one narrow colour, red when light strikes it straight and blue to
// violet the more it slants (Welch and others 2006, Phys Rev E 73 041916: saturated colours over the whole visible range as the angle changes). The combs tip to and fro one after the
// other, so each passes through all its colours and bands run from the top to the mouth. No light, no rainbow: in the dark it takes what lamp stands near.
// Beat: 5 a second, about 23 combs to a wave (Pleurobrachia, J Exp Biol 183:149). When it is touched it lights up itself, blue-green, under its rows: `glow`.
// Mesh (creatures/cave/cave_life.py comb_jelly): COLOR r = 0 body, 0.5 gut, 1 comb row; g = the row's number / 8; b = the row's strength; UV = down from the top, across the row.
// See-through, so it is drawn after the water's own pass (render_priority 2) and carries the water between it and the eye itself, as a bubble does.
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, ambient_light_disabled, shadows_disabled, specular_schlick_ggx;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"

instance uniform float beat = 0.0;       // waves that have run down the rows so far (fish/comb_jelly.gd)
instance uniform float glow = 0.0;       // its own light, 0 .. 1
uniform float combs = 110.0;             // in a row
uniform float waves = 4.8;               // that run on a row at one time: about 23 combs each
uniform float red_nm = 690.0;            // the colour a comb throws straight back
uniform float mirror = 1.5;              // how much of its colour a comb throws back
uniform float milk = 0.05;               // how milky the jelly is, face on
uniform vec3 glow_colour = vec3(0.10, 0.75, 1.0);

varying vec3 wpos;
varying vec3 axis;                       // from the top to the mouth, world
varying flat vec3 v_tr;                  // what the water leaves of its light on the way to the eye
varying flat vec3 v_haze;                // and the water's own light in front of it
varying vec3 comb;                       // the way this comb's layers face, view space
varying vec2 kind;                       // combs here, jelly here

vec3 hue(float nm) {                     // the colour of a narrow band; nothing outside what an eye sees
	vec3 a = (vec3(nm) - vec3(612.0, 545.0, 458.0)) / vec3(42.0, 38.0, 30.0); vec3 c = exp(-0.5 * a * a); c.r += 0.30 * exp(-0.5 * pow((nm - 425.0) / 20.0, 2.0)); return c;
}

void vertex() {
	vec3 p = VERTEX;
	float u = clamp(UV.x, 0.0, 1.0); float s = 1.0 + 0.025 * sin(6.2832 * (beat * 0.07 - 0.6 * u)) * u; p.xz *= s;      // soft: a slow swell toward its lips
	VERTEX = p; wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz; axis = -normalize(MODEL_MATRIX[1].xyz);
	vec3 cam = INV_VIEW_MATRIX[3].xyz, to = MODEL_MATRIX[3].xyz - cam; float far = max(length(to), 1e-3), z = max(water_y - cam.y, 0.0);
	v_tr = z > 0.0 ? exp(-w_c_eye() * far) : vec3(1.0); v_haze = z > 0.0 ? w_glow(to / far, z, far) : vec3(0.0);
	PORT_VIEW(wpos);
}

void fragment() {
	MIRROR_CLIP(wpos)
	vec3 N = normalize(NORMAL), V = VIEW; if (dot(N, V) < 0.0) N = -N;
	float z = max(water_y - wpos.y, 0.0), nv = dot(N, V); vec3 col = vec3(0.0); float a = 0.0; comb = N; kind = vec2(0.0);
	vec3 round_ = w_fill_at(z, 0.5);
	if (COLOR.r > 0.75) {
		vec3 T = normalize((VIEW_MATRIX * vec4(axis, 0.0)).xyz); T = normalize(T - N * dot(T, N));
		float row = floor(COLOR.g * 8.0 + 0.5), at = UV.x * combs / 0.78, px = fwidth(at), n = floor(at), f = fract(at) - 0.5;
		float seen = 1.0 - smoothstep(0.35, 0.8, px); float ph = fract(mix(UV.x * combs / 0.78, n, seen) / combs * waves - beat + 0.13 * floor(row * 0.5));      // the two rows of a quarter beat together
		float tip = ph < 0.30 ? mix(-0.75, 0.95, smoothstep(0.0, 0.30, ph)) : mix(0.95, -0.75, smoothstep(0.30, 1.0, ph));      // rad: a quick stroke, a slow way back
		comb = N * cos(tip) + T * sin(tip);
		float body_ = mix(0.72, smoothstep(0.50, 0.34, abs(f)), seen) * (1.0 - 0.6 * smoothstep(0.55, 1.0, abs(UV.y)));
		kind.x = COLOR.b * body_;
		float c = abs(dot(V, comb)); vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-V, comb), 0.0)).xyz;
		col = hue(red_nm * c) * w_fill_at(z, clamp(0.5 + 0.5 * back.y, 0.0, 1.0)) * mirror * kind.x;      // the light of the water all round, as this comb mirrors it
		col += round_ * 0.10 * kind.x; a = 0.12 * kind.x;
		float pulse = 0.55 + 0.45 * sin(6.2832 * (UV.x * 1.5 - beat * 0.25)); col += glow_colour * (glow * 1.1 * pulse * COLOR.b * (1.0 - 0.5 * abs(UV.y))) / max(water_exposure, 1e-12);
	} else {
		float gut = step(0.25, COLOR.r), rim = pow(1.0 - nv, 2.4); kind.y = gut > 0.5 ? 0.34 : milk + 0.42 * rim;
		vec3 pale = gut > 0.5 ? vec3(0.95, 0.80, 0.86) : vec3(0.86, 0.95, 1.0); a = gut > 0.5 ? 0.30 : milk * 0.6 + 0.22 * rim;
		vec3 up_ = (INV_VIEW_MATRIX * vec4(N, 0.0)).xyz; col = pale * w_fill_at(z, 0.5 + 0.5 * up_.y) * kind.y + glow_colour * (glow * (0.05 + 0.10 * rim)) / max(water_exposure, 1e-12);
	}
	if (!FRONT_FACING) { col *= 0.7; a *= 0.7; }      // the far wall, seen through the jelly
	ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 0.3; EMISSION = col * v_tr + v_haze * a; ALPHA = a; NORMAL = N;
}

void light() {
	float z = max(water_y - wpos.y, 0.0); vec3 corr = LIGHT_IS_DIRECTIONAL ? w_sun_at(z) * water_lit_tint : w_lamp_k(wpos);
	vec3 lit_ = ATTENUATION * LIGHT_COLOR / PI * corr * v_tr;
	if (kind.x > 0.0) { vec3 H = normalize(LIGHT + VIEW); float c = abs(dot(H, comb)); SPECULAR_LIGHT += lit_ * hue(red_nm * c) * mirror * kind.x * smoothstep(0.45, 0.85, c); }      // the lamp itself, mirrored by the combs that lean the right way
	else SPECULAR_LIGHT += lit_ * vec3(0.86, 0.95, 1.0) * kind.y * (0.35 + 0.65 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0));      // jelly lets light in from every side
}
