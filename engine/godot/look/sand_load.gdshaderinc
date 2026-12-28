// SAND LYING ON A BODY 0.1.0 (28 Dec 2026, sand thread; Gary: "Can sand accumulate and fall off the surfaces of these creatures"; plans/better_sand/DESIGN.md 7: "its back carries a dusted amount that slides
// off as it moves"). A map of the body seen from above, worked out by look/sand_load_step.gdshader (adapters/godot/sand_back.gd). A body's own program reads it: one picture, no second skin.
// In vertex(): VERTEX.y += load_mm(VERTEX.xz) * 0.001. In fragment(): how much sand shows = load_seen(mm, spot), its slope = load_slope(xz).
uniform sampler2D sand_load : filter_linear, repeat_disable, hint_default_black;      // R: mm of sand
uniform float sand_load_m = 0.5;        // m, the map's side, the body's middle in its middle
uniform vec4 flap = vec4(0.0, 0.0, 1.0, 1.0);      // a ray's wings: m at the tip, where its wave stands, m half span, waves a metre along it
#define LOAD_N 96.0
float flap_y(vec2 p) { float a = abs(p.x) / flap.z; return flap.x * a * a * (sin(flap.y - p.y * flap.w) + 0.35); }
float load_mm(vec2 p) { return textureLod(sand_load, p / sand_load_m + 0.5, 0.0).r; }
vec2 load_slope(vec2 p) { float e = 1.3 * sand_load_m / LOAD_N; return vec2(load_mm(p + vec2(e, 0.0)) - load_mm(p - vec2(e, 0.0)), load_mm(p + vec2(0.0, e)) - load_mm(p - vec2(0.0, e))) * 0.001 / (2.0 * e); }
