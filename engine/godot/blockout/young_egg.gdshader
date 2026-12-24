// The eggs of a clownfish on their stone, 0.1.0 (stories thread, 25 Dec 2026): one plain lit colour with the screen's shade between them, which Godot's own material does not get (tests/test_screen_ao_gate.gd).
shader_type spatial;
#include "res://look/screen_ao.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.62, 0.22, 0.07, 1.0);
void fragment() { ALBEDO = tint.rgb; ROUGHNESS = 0.35; AO = min(AO, screen_ao(SCREEN_UV)); }
