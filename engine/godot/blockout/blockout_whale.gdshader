// Blockout whale shark 0.1.0 (ecosystem thread, 23 Dec 2026): a plain stand-in skin that says which animal it is: dark back, pale belly, rows of white spots with a pale bar between them, a dark open mouth.
// It is laid out in body lengths (UV = across and back from the nose, UV2.x = up), so it moves with the animal.
shader_type spatial;
render_mode cull_back;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"   // aquarium/port windows: the per-vertex apparent position (sandbox thread 18 Dec)
#include "res://look/screen_ao.gdshaderinc"

uniform vec3 back : source_color = vec3(0.30, 0.34, 0.38);
uniform vec3 belly : source_color = vec3(0.80, 0.80, 0.76);
uniform float crowns = 0.0;                        // light of the glowing crowns it swims over, nits: from below, blue-green
varying vec3 at;                                  // in body lengths: across, up, back from the nose
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	at = vec3(UV.x, UV2.x, UV.y);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	PORT_VIEW(wpos);   // seen through a window from air: drawn where the bent light shows it (look/port_view.gdshaderinc)
}

void fragment() {
	float up = at.y + 0.022; float side = abs(at.x);
	vec2 q = vec2(at.z, atan(at.y + 0.01, side + 1e-4) * mix(0.085, 0.05, smoothstep(0.3, 0.7, at.z))) / vec2(0.030, 0.022) * mix(1.6, 1.0, smoothstep(0.10, 0.24, at.z)); vec2 c = fract(q) - 0.5; vec2 aa = fwidth(q);
	float spot = 1.0 - smoothstep(0.28 - aa.x, 0.28 + aa.x, length(c)); float bar = (1.0 - smoothstep(0.04, 0.04 + aa.x * 1.5, abs(abs(c.x) - 0.5))) * 0.22;
	float far = clamp(max(aa.x, aa.y) - 0.6, 0.0, 1.0);
	float on_back = smoothstep(-0.012, 0.006, up);
	vec3 a = mix(back, belly, max(spot, bar) * 0.85 * (1.0 - far) + 0.18 * far);
	a = mix(belly, a, on_back);
	a = mix(a, vec3(0.03), step(at.z, 0.0015));                                                      // the open mouth
	EMISSION = a * crowns * vec3(0.10, 0.90, 0.78) * (0.15 + 0.85 * smoothstep(0.7, -1.0, wnrm.y));
	ALBEDO = a; ROUGHNESS = 0.8; SPECULAR = 0.2; AO = min(AO, screen_ao(SCREEN_UV));
}
