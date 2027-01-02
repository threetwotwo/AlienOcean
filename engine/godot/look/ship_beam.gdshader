// THE LIGHT OF A SHIP'S LAMP IN THE WATER (28 Dec 2026, thread "Design and build the ships"; Gary: "Can the flashlight be better? ... Optics stuff"). Until then a painted cone, seen only from the side: from her seat there was no beam at all.
// Now the water's own glow along each line of sight: how much of the lamp's light the drifting fine stuff throws to the eye, summed over the way that line goes through the cone, up to what stands there. So it is right from every side, also
// from beside the lamp. The cone it is drawn on (made here from one of radius 1 and length 1) is only the room in which there is something to sum: its far side, so that it is there with the eye inside.
// Unshaded = in the camera's units: as strong to the eye by night as by day; by day the bright water hides it, as it does with a real lamp. After the underwater layer: render_priority 3.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
global uniform vec4 sea_god;      // .y: the frame the noise steps with (WorldRoot.noise_frame)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float lit = 0.0; uniform float strength = 0.60;
uniform vec3 colour = vec3(1.0, 0.60, 0.28);
uniform float core = 0.32;      // the tangent of the core's half angle
uniform float reach = 13.0;      // m
const float LENS = 0.12;      // m, the glass it starts from
const vec3 TAKES = vec3(0.17, 0.075, 0.070);      // 1/m the water takes of red, green, blue: the beam starts warm and ends green
varying vec3 at_; varying vec3 eye_;
void vertex() { float z_ = -VERTEX.z * reach; VERTEX = vec3(VERTEX.xy * 1.75 * (LENS + core * z_), -z_); at_ = VERTEX; eye_ = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 d = at_ - eye_; float till = length(d); d /= till;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0); float stands = length(q.xyz / q.w); till = min(till, stands);
	// only the piece of the line that lies inside the cone is summed: where it goes in and out (the cone's point lies a little behind the glass)
	float k = core * 1.7, k2 = k * k; vec3 o = eye_ - vec3(0.0, 0.0, LENS / core); float a = dot(d.xy, d.xy) - k2 * d.z * d.z, b = dot(o.xy, d.xy) - k2 * o.z * d.z, c = dot(o.xy, o.xy) - k2 * o.z * o.z, h = b * b - a * c; float from = 0.0;
	if (h > 0.0) { h = sqrt(h); float t1 = (-b - h) / a, t2 = (-b + h) / a; float lo = min(t1, t2), hi = max(t1, t2); if (a > 0.0) { from = max(from, lo); till = min(till, hi); } else if (d.z < 0.0) from = max(from, hi); else till = min(till, lo); } else if (a > 0.0) discard;
	if (abs(d.z) > 1e-4) { float g = (-0.02 - eye_.z) / d.z; if (d.z < 0.0) from = max(from, g); else till = min(till, g); }      // nothing behind the glass
	const int N = 8; vec3 sum = vec3(0.0); float jolt = fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588 * sea_god.y, vec2(0.06711056, 0.00583715)))), run = till - from; if (run <= 0.0) discard;      // (each dot of the picture starts a little further on: eight steps would show as eight rings)
	for (int i = 0; i < N; i++) {
		float s0 = (float(i) + jolt) / float(N), m = from + s0 * run; vec3 p = eye_ + d * m; float z = -p.z;
		float w = LENS + core * z, r = length(p.xy) / w; float disc = exp(-2.0 * r * r) + 0.08 * exp(-0.55 * r * r); disc *= 1.0 - smoothstep(1.15, 1.65, r);      // a bright core, a little light round it
		sum += disc * run / float(N) / (1.0 + 9.0 * core * core * z * z) * exp(-TAKES * (z + m)) * (1.0 - smoothstep(0.6, 1.0, z / reach));
	}
	ALBEDO = colour * sum * lit * strength;
}
