// Lantern sponge 0.1.0: a vase of glass threads that carries the day's light down to the algae inside it, so it glows gold (papers/sessile/lantern_sponge).
// Near: the threads are true geometry round a soft body of light (creatures/cave/cave_life.py). Further off one skin, with the same threads drawn on it by
// the same rule, so near and far are one lamp. Every light in the cave has a body you can see: this is one (Gary, 11 Nov).
// Mesh: COLOR r = 1 the light inside, 0.5 the far skin, 0 glass; g = how much light reaches it / 1.3. UV = once round, height.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
#include "res://look/sun_screen.gdshaderinc"

uniform vec3 glow_colour = vec3(1.0, 0.37, 0.004);      // deep amber: the picture's curve pales a bright colour, so (1, .47, .07) came out as wheat; this one as gold
uniform float glow = 1.7;             // in exposed units: 0.18 = middle grey, 1 = white: the same on the screen by day and in the dark
uniform float lit = 1.0;              // how full of light it is: follows the day above and runs out in the night (adapters/godot/lantern_sponges.gd)
uniform vec3 glass : source_color = vec3(0.52, 0.60, 0.58);      // clear threads throw little light back: what you see in them is what comes up from inside
uniform float strands = 22.0;
uniform float rings = 15.0;
uniform float wind = 0.50930;         // turns a thread makes from foot to lip (3.2 rad)

varying vec3 wpos;

float line(float x, float half_w, float px) { float d = abs(fract(x + 0.5) - 0.5); return clamp((half_w - d) / max(px, 1e-4) + 0.5, 0.0, 1.0) * min(1.0, half_w * 2.0 / max(px, half_w * 2.0)); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wpos); }

void fragment() {
	float n = COLOR.g * 1.3; float light_ = lit * n; float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 gold = glow_colour * glow * light_;
	vec3 inside = mix(gold, gold * vec3(1.0, 1.18, 1.3), smoothstep(0.7, 1.3, light_)) * mix(0.25, 1.0, face);      // hottest in the middle, where it is deepest
	vec3 thread = glow_colour * vec3(1.0, 1.20, 4.0) * glow * light_ * 0.75;      // the glass is lit from within
	float g = 1.0;
	if (COLOR.r > 0.75) { ALBEDO = vec3(0.02); EMISSION = inside / max(water_exposure, 1e-12); g = 0.0; }
	else {
		if (COLOR.r > 0.25) {
			vec2 w = fwidth(vec2(UV.y * wind * strands, UV.y * rings)) + fwidth(vec2(UV.x * strands, 0.0));
			g = max(max(line((UV.x - UV.y * wind) * strands, 0.075, w.x), line((UV.x + UV.y * wind) * strands, 0.075, w.x)), line(UV.y * rings - 0.75, 0.05, w.y));
			g = max(g, smoothstep(0.985, 1.0, UV.y));
		}
		float z = max(water_y - wpos.y, 0.0);
		ALBEDO = glass * g;
		EMISSION = (mix(inside * 0.85, thread, g)) / max(water_exposure, 1e-12) + ALBEDO * w_fill_at(z, 0.8) * screen_ao(SCREEN_UV);
	}
	ROUGHNESS = 0.25; SPECULAR = 0.4 * g; AO = 0.0; AO_LIGHT_AFFECT = 0.0;
}

void light() { float sun_att = SUN_ATT(wpos);
	float z = max(water_y - wpos.y, 0.0);
	vec3 corr = LIGHT_IS_DIRECTIONAL ? w_sun_at(z) : w_lamp_k(wpos);
	DIFFUSE_LIGHT += sun_att * LIGHT_COLOR / PI * corr * clamp((dot(NORMAL, LIGHT) + 0.4) / 1.4, 0.0, 1.0);
}
