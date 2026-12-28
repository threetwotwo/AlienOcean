// SAND ON A BODY, ONE STEP 0.1.0 (28 Dec 2026, sand thread): what lies on a back (look/sand_load.gdshaderinc). The ground's rules once more (look/sand_marks_step.gdshader): steeper than its angle of rest it runs,
// downhill as the body lies NOW (its tilt and its push together), to a neighbour or over the edge; shaking loosens it; water that streams past takes it from the thin places first; what sinks out of the water settles on it.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://look/sand_load.gdshaderinc"
uniform sampler2D was : filter_nearest, repeat_disable;
uniform sampler2D form : filter_nearest, repeat_disable;       // the body from above: R its height m, G 1 = body
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 tilt = vec2(0.0);       // how steeply it lies, along its own x and z
uniform float loose = 0.0;           // 0..1, how hard it shakes
uniform float flow = 0.0;            // m/s past it
uniform float tall = 0.0;            // m the body's top stands over its rim: what sinks down gathers at the rim first
uniform float rain = 0.0;            // mm a second that settle on it
uniform float dt = 0.0;
uniform float when = 0.0;
uniform float bare = 0.0;            // 1: nothing lies on it yet
float grain(float mm) { return round(mm * 64.0) / 64.0; }
void fragment() {
	ivec2 q = ivec2(FRAGCOORD.xy); float cell = sand_load_m / LOAD_N; vec2 p = (vec2(q) + 0.5) * cell - 0.5 * sand_load_m; vec2 f = texelFetch(form, q, 0).rg; float s = 0.0;
	if (f.g > 0.5 && bare < 0.5) {
		s = texelFetch(was, q, 0).r; float h = (f.r + flap_y(p) + dot(tilt, p)) * 1000.0 + s, dh = 0.0;
		for (int k = 0; k < 8; k++) {
			ivec2 o = ivec2[](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(1, 1), ivec2(-1, -1), ivec2(1, -1), ivec2(-1, 1))[k]; float far = k < 4 ? 1.0 : 1.41421;
			vec2 po = p + vec2(o) * cell, g = texelFetch(form, q + o, 0).rg; float so = g.g > 0.5 ? texelFetch(was, q + o, 0).r : 0.0, ho = g.g > 0.5 ? (g.r + flap_y(po) + dot(tilt, po)) * 1000.0 + so : h - 8.0 * far;
			float hold = 0.6249 * cell * 1000.0 * far * mix(0.55 + 1.1 * textureLod(noise, (p + po) * 0.5 / 0.022 / 64.0, 0.0).r, 0.12, loose), d = ho - h;      // it breaks away in sheets, here sooner than there
			float ex = max(abs(d) - hold, 0.0) * (k < 4 ? 0.10 : 0.05); dh += d > 0.0 ? grain(min(ex, so * 0.11)) : -grain(min(ex, s * 0.11));
		}
		float thin = textureLod(noise, vec2(p.x / 0.018, p.y / 0.05) / 64.0 + 0.37, 0.0).r, off = max(flow - 0.10 - 0.30 * thin, 0.0) * 5.0 + loose * 0.5;
		s += dh; float gone = s * (1.0 - exp(-off * dt)) + (off > 0.05 ? 0.35 * dt : 0.0); s -= min(floor(gone * 64.0 + fract(textureLod(noise, vec2(q) * 0.377 + when * 0.618034, 0.0).r + when * 0.618034)) / 64.0, s);
		float falls = mix(0.25, 1.75, smoothstep(0.25, 0.75, textureLod(noise, p / 0.055 / 64.0 + 0.71, 0.0).r)) * (tall > 0.0 ? mix(1.55, 0.45, clamp(f.r / tall, 0.0, 1.0)) : 1.0);      // in patches
		s += floor(rain * dt * falls * 64.0 + fract(textureLod(noise, vec2(q) * 0.291 + when * 0.7548, 0.0).r + when * 0.7548)) / 64.0;
	}
	COLOR = vec4(max(s, 0.0), 0.0, 0.0, 1.0);
}
