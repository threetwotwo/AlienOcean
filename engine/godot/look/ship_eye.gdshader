// THE SHIP'S EYE (26 Dec 2026, thread "Design and build the ships"; Gary: "The ship is also a main character"): an iris of eight blades over a dark lens, and a ring of light round it.
// Everything that shows what it feels moves here: open = the iris, 0 shut .. 1 wide; ring = the light, full = how much of the ring is lit, from below: half of it while it rests, as on Atlas's eye. Drawn on one hollow plate (tools/small_sub/sub_b.py watcher), so it costs no more than a disc.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
uniform float radius = 0.138; uniform float open = 0.6; uniform float ring = 1.0; uniform float full = 1.0;
uniform vec3 light_ : source_color = vec3(0.45, 0.97, 0.90);
varying vec3 v_at; varying vec3 v_to; varying vec3 w_at;
void vertex() { v_at = VERTEX; w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_to = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX; }
float past(float v) { return clamp(v / max(fwidth(v), 1e-5) + 0.5, 0.0, 1.0); }
void fragment() {
	vec2 p = v_at.xy / radius; float r = length(p); vec3 to = normalize(v_to); vec2 lean = to.xy / max(-to.z, 0.25);
	vec3 day = w_fill_at(max(water_y - w_at.y, 0.0), 0.5) * water_exposure;      // unshaded = in the camera's units
	// the lens, sunk behind the blades: it shifts against them as one moves, a faint ring deep in it, a small warm heart
	vec2 q = p - lean * 0.22; float d = length(q); vec3 glass = vec3(0.004, 0.008, 0.012) + light_ * ring * (0.10 * exp(-pow((d - 0.42) / 0.07, 2.0)) + 0.05 * exp(-d * d * 9.0)); glass += vec3(1.0, 0.80, 0.55) * 0.5 * ring * exp(-dot(q, q) * 160.0);
	// eight blades: each lies over the next, they turn as they open
	float a = atan(p.y, p.x) + open * 1.25; float seg = TAU / 8.0; float s = mod(a, seg) - seg * 0.5; float hole = mix(0.012, 0.70, open); float edge = r * cos(s) + 0.10 * r * s;
	float leaf = 0.55 + 0.45 * (s / seg + 0.5); float slit = past(abs(s) * r - 0.006) * 0.6 + 0.4;
	vec3 blade = vec3(0.12, 0.15, 0.18) * leaf * slit * day + light_ * ring * 0.16 * leaf * smoothstep(0.35, 0.86, r); blade *= 0.55 + 0.45 * smoothstep(0.0, 0.10, edge - hole);
	vec3 c = mix(glass, blade, past(edge - hole));
	float band = past(0.092 - abs(r - 0.885)); float on = smoothstep(-0.10, 0.10, full * 2.3 - 1.15 - p.y / max(r, 1e-3)); c = mix(c, vec3(0.02, 0.05, 0.05) * day + light_ * light_ * ring * on * mix(1.35, 2.5, smoothstep(0.09, 0.0, abs(r - 0.885))), band);
	c += light_ * ring * 0.30 * exp(-pow((r - 0.895) / 0.10, 2.0)) * (1.0 - band) * on;
	ALBEDO = c;
}
