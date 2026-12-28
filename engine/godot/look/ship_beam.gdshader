// THE LIGHT OF A SHIP'S LAMP IN THE WATER (28 Dec 2026, thread "Design and build the ships"; Gary: "Can the flashlight be better? ... Optics stuff"). Until then a painted cone, seen only from the side: from her seat there was no beam at all.
// Now the water's own glow along each line of sight: how much of the lamp's light the drifting fine stuff throws to the eye, summed over the way that line goes through the cone, up to what stands there. So it is right from every side, also
// from beside the lamp. The cone it is drawn on (made here from one of radius 1 and length 1) is only the room in which there is something to sum: its far side, so that it is there with the eye inside.
// Unshaded = in the camera's units: as strong to the eye by night as by day; by day the bright water hides it, as it does with a real lamp. After the underwater layer: render_priority 3.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float lit = 0.0; uniform float strength = 0.10;
uniform vec3 colour = vec3(1.0, 0.60, 0.28);
uniform float core = 0.32;      // the tangent of the core's half angle
uniform float reach = 13.0;      // m
const float LENS = 0.12;      // m, the glass it starts from
const vec3 TAKES = vec3(0.30, 0.075, 0.060);      // 1/m the water takes of red, green, blue: the beam starts warm and ends green
varying vec3 at_; varying vec3 eye_;
void vertex() { float z_ = -VERTEX.z * reach; VERTEX = vec3(VERTEX.xy * (LENS + core * 1.7 * z_), -z_); at_ = VERTEX; eye_ = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 d = at_ - eye_; float till = length(d); d /= till;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0); float stands = length(q.xyz / q.w); till = min(till, stands);
	// where the line of sight comes nearest to the lamp's axis: most of the light is there, so the steps are laid close round it
	float from = 0.0; vec3 sum = vec3(0.0); vec2 e = eye_.xy, v = d.xy; float mid = clamp(-dot(e, v) / max(dot(v, v), 1e-4), 0.0, till);
	const int N = 10; float was = 0.0;
	for (int i = 1; i <= N; i++) {
		float s = float(i) / float(N), t = s * s * till; float m = 0.5 * (was + t), step_ = t - was; was = t;
		vec3 p = eye_ + d * m; float z = -p.z; if (z < 0.02) continue;
		float w = LENS + core * z, r = length(p.xy) / w; float disc = exp(-1.6 * r * r) + 0.16 * exp(-0.55 * r * r); disc *= 1.0 - smoothstep(1.25, 1.7, r);      // a bright core, a little light round it
		sum += disc * step_ / (1.0 + 9.0 * core * core * z * z) * exp(-TAKES * (z + m)) * (1.0 - smoothstep(0.6, 1.0, z / reach));
	}
	ALBEDO = colour * sum * lit * strength;
}
