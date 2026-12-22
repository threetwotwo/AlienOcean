// Ribbon seagrass 0.1.0 (thread "Rebuild the seagrass", 22 Dec 2026): tufts of broad ribbons grown by tools/lagoon_dress/grow_meadow.py,
// one instance a leaf (adapters/godot/grass_field.gd, style "ribbon"). Lit by the lagoon water like the seabed.
// - shape: a leaf is a curve, not a card. It leaves the tuft at its own lean (COLOR.xy), arches to the lean of its tip (COLOR.zw), keeps
//   its length, turns a little about itself, and ends round. Its face is shaded as a soft shallow channel, so it reads as a ribbon.
// - motion: the water's own current (look/water_sway.gdshaderinc). The foot answers it at once, the tip late (a long, soft leaf comes
//   back slowly), so a swell runs up the leaf instead of rocking it.
// - light: what a leaf has above it decides how dark it is (canopy height, INSTANCE_CUSTOM.z): dark feet, light backs, one mass from afar.
//   A leaf takes light on the side the light falls and lets some through to the other, so it glows against the sun.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"

#define PUSHERS 32
uniform vec4 pushers[PUSHERS];        // xyz world, w = radius x strength (0 = unused); GrassField, every frame
uniform vec4 push_bound = vec4(0.0, -1e6, 0.0, 0.0);
uniform float thin_start = 6.0;       // m: beyond this fewer, wider leaves
uniform float thin_end = 28.0;
uniform float thin_min = 0.125;        // the share of leaves left at thin_end
uniform float min_px = 1.5;           // no leaf is drawn thinner than this many pixels, also seen edge-on
uniform float bow = 2.0;              // where along the leaf it turns over: 1 = evenly, more = nearer the tip
uniform float twist = 0.9;            // rad: how far a leaf turns about itself, root to tip (each its own share)
uniform float channel = 0.55;         // how rounded a leaf's face is shaded across its width
uniform float stiff_lo = 0.6;         // s: the foot's answer to the water
uniform vec3 col_root : source_color = vec3(0.13, 0.25, 0.23);
uniform vec3 col_mid : source_color = vec3(0.34, 0.49, 0.38);
uniform vec3 col_tip : source_color = vec3(0.60, 0.71, 0.53);
uniform vec3 col_old : source_color = vec3(0.47, 0.55, 0.42);
uniform vec3 col_through : source_color = vec3(0.45, 0.66, 0.36);   // light that has passed through a leaf
uniform float through_k = 0.55;
uniform float canopy_k = 2.0;         // how fast light is lost going down into the meadow (leaf area over a point at the sand)
uniform float sheen = 0.10;           // velvet: pale at grazing angles
uniform float up_mix = 0.45;          // the leaf's light normal bent toward up, near; all the way to 0.85 by thin_end
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.0;

varying vec3 wpos;
varying vec3 nrm;      // world: the leaf's upper face
varying vec3 acr;      // world: across the leaf
varying float h01;
varying float u11;     // -1 .. 1 across
varying float open_;   // light left at this point, 1 = nothing above
varying float age;
varying float tone;
varying float far_;

float hash11(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float rank_of(float phase) { return fract(phase * (61.8034 / 6.28318530718)); }   // GrassField.rank (same sum)
vec3 dir_of(vec2 b) { float m = length(b); return vec3(m > 1e-5 ? b.x * sin(m) / m : 0.0, cos(m), m > 1e-5 ? b.y * sin(m) / m : 0.0); }
vec2 soft_cap(vec2 b, float a, float c) { float m = length(b); return m > a ? b * ((a + (c - a) * tanh((m - a) / (c - a))) / m) : b; }

// the water's push on this leaf: how far a quick and a slow part of it have been carried (m)
void sway2(vec2 at, float t0, float t1, out vec2 d0, out vec2 d1) {
	d0 = sway_mean * t0; d1 = sway_mean * t1;
	float a0 = 1.0 / (t0 * t0), a1 = 1.0 / (t1 * t1);
	for (int i = 0; i < SWAY_WAVES; i++) {
		float w = sway_k[i].z, th = dot(sway_k[i].xy, at) + sway_k[i].w, c = cos(th), s = sin(th), w2 = w * w;
		d0 += sway_u[i].xy * ((c / t0 - w * s) / (a0 + w2));
		d1 += sway_u[i].xy * ((c / t1 - w * s) / (a1 + w2));
	}
}

vec2 lean(float h, vec2 foot, vec2 tip, vec2 d0, vec2 d1, float L) {   // the turn from upright at height share h, as a vector (rad)
	float s = pow(h, bow);
	return soft_cap(mix(foot, tip, s) + (d0 * (1.0 - h) + d1 * h) * (h / (0.62 * L)), 1.7, 2.35);
}

void vertex() {
	// COLOR: xy = the foot's lean, zw = the tip's (rad, world x z). INSTANCE_CUSTOM: phase, age 0..1, canopy height (m), tone
	h01 = UV.y; u11 = UV.x * 2.0 - 1.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	float W = length(MODEL_MATRIX[0].xyz), L = length(MODEL_MATRIX[1].xyz);
	float ph = INSTANCE_CUSTOM.x; age = INSTANCE_CUSTOM.y; tone = INSTANCE_CUSTOM.w;
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;      // the sea floor map's camera: no distance (as look/seagrass.gdshader)
	float dist = length(root - CAMERA_POSITION_WORLD);
	far_ = ortho ? 0.0 : smoothstep(thin_start, thin_end, dist);
	float k = mix(1.0, thin_min, far_);
	float keep = step(rank_of(ph), k);
	vec2 foot = COLOR.xy, tip = COLOR.zw, d0 = vec2(0.0), d1 = vec2(0.0);
	float stiff = 0.75 + 0.5 * hash11(ph * 2.71);
	if (sway_tau > 0.0) sway2(root.xz, stiff_lo / stiff, sway_tau / stiff, d0, d1);
	vec3 rt = root + dir_of(mix(foot, tip, 0.45)) * L * 0.92;      // about where the tip rests
	if (keep > 0.5 && length(rt - push_bound.xyz) < push_bound.w + L) for (int i = 0; i < PUSHERS; i++) {
		vec4 p = pushers[i];
		if (p.w <= 0.0) continue;
		vec3 d = rt - p.xyz; float r = p.w + 0.5 * L, dl = length(d.xz), s = clamp(1.0 - length(d) / r, 0.0, 1.0);
		if (s > 0.0) { vec2 o = d.xz / sqrt(dl * dl + 0.0225) * s * s * (3.0 - 2.0 * s) * L * 1.6 * clamp(p.w / 0.3, 0.0, 1.0); d0 += o * 0.6; d1 += o; }
	}
	float h = h01;
	// the curve: the sum of its directions from the foot up (4-point Gauss)
	vec3 c = h * L * (0.173927 * (dir_of(lean(h * 0.069432, foot, tip, d0, d1, L)) + dir_of(lean(h * 0.930568, foot, tip, d0, d1, L)))
		+ 0.326073 * (dir_of(lean(h * 0.330009, foot, tip, d0, d1, L)) + dir_of(lean(h * 0.669991, foot, tip, d0, d1, L))));
	vec3 t = dir_of(lean(h, foot, tip, d0, d1, L));
	float rest = 0.02 * smoothstep(0.0, 0.2, h), dy = c.y - rest;           // a leaf that hangs that low lies on the sand
	c.y = rest + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h));
	// across the leaf: level where it hangs over, so its broad side faces up; it turns about its own length a little
	vec2 bt = tip + d1 / (0.62 * L);
	vec3 a0 = normalize(vec3(-bt.y, 0.0, bt.x) + vec3(1e-4, 0.0, 0.0));
	a0 = normalize(a0 - t * dot(a0, t));
	float tw = (hash11(ph * 5.71) - 0.5) * 2.0 * twist * (0.35 + 0.65 * h) + (hash11(ph * 3.3) - 0.5) * 0.9 * (1.0 - h);
	vec3 n0 = cross(a0, t);
	acr = a0 * cos(tw) + n0 * sin(tw);
	nrm = cross(acr, t);
	if (nrm.y < 0.0) { nrm = -nrm; }
	float px = (ortho ? 1.0 : dist) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float hw = 0.5 * W * UV2.x / sqrt(k);
	vec3 wp = root + c + acr * (u11 * hw);
	// never thinner than min_px, also edge-on: pushed out along the screen
	vec3 ve = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 sp = cross(t, ortho ? vec3(0.0, -1.0, 0.0) : ve); float sl = length(sp);
	if (sl > 1e-3) { sp /= sl; float pr = dot(acr, sp) * hw; float need = 0.5 * min_px * px * min(UV2.x * 1.5, 1.0); wp += sp * (sign(pr) * max(need - abs(pr), 0.0)) * u11; }
	if (keep < 0.5) wp = root;
	float y = (root.y + c.y - root.y) / max(INSTANCE_CUSTOM.z, 0.1);
	open_ = exp(-canopy_k * max(1.0 - y, 0.0));
	wpos = wp; VERTEX = wp; NORMAL = nrm;
	PORT_VIEW(wp);
}

void fragment() {
	MIRROR_CLIP(wpos)
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = normalize(nrm), a = normalize(acr);
	float fine = 1.0 - far_;
	n = normalize(n + a * (u11 * channel * fine));                       // a shallow channel, not a card
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), mix(up_mix, 0.85, far_)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);                // the upper face's, for both faces (the engine turns it over on back faces)
	vec3 c = mix(col_root, col_mid, smoothstep(0.0, 0.42, h01));
	c = mix(c, mix(col_tip, col_old, smoothstep(0.7, 1.0, age)), smoothstep(0.35, 1.0, h01));
	c *= 1.0 + 0.10 * tone;
	c *= 1.0 + 0.10 * fine * smoothstep(0.55, 1.0, abs(u11));            // thin margins let more light through
	ALBEDO = c;
	ROUGHNESS = 0.8; SPECULAR = 0.12;
	AO = mix(0.25, 1.0, open_); AO_LIGHT_AFFECT = 0.0;
	float z = max(water_y - wpos.y, 0.0);
	if (water_fill_ao > 0.5) { AO = min(AO, screen_ao(SCREEN_UV)); ALBEDO *= w_fill_ratio(z, 0.8); }
	else { EMISSION = ALBEDO * AO * w_fill(z, 0.8); AO = 0.0; }
	SPECULAR *= open_;
	BACKLIGHT = c * col_through * through_k;
}

void light() {
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = w_Td(z) / w_Td(water_zref);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : length(wpos - INV_VIEW_MATRIX[3].xyz)) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float caus = caustic_sun(wpos, water_y - wpos.y, water_sun_w, px, TIME, caustic_strength);
	if (!LIGHT_IS_DIRECTIONAL) { corr = w_lamp_k(wpos); caus = 1.0; }
	vec3 fr = vec3(1.0);
	if (water_fill_ao > 0.5) fr = w_fill_ratio(z, 0.8);
	float nl = dot(NORMAL, LIGHT), nv = dot(NORMAL, VIEW);
	vec3 lit_ = ATTENUATION * LIGHT_COLOR / PI * corr * caus / fr * mix(open_, 1.0, 0.12);
	float same = smoothstep(-0.15, 0.15, nl * nv);                       // seen from the side the light falls on
	float w = clamp((abs(nl) + 0.25) / 1.25, 0.0, 1.0);
	DIFFUSE_LIGHT += lit_ * w * same;
	DIFFUSE_LIGHT += lit_ * w * (1.0 - same) * BACKLIGHT / max(ALBEDO, vec3(1e-3)) ;
	DIFFUSE_LIGHT += lit_ * sheen * pow(1.0 - abs(nv), 3.0) / max(ALBEDO, vec3(0.05)) * 0.5;
}
