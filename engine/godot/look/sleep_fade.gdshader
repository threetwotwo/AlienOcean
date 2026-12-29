// Sleep fade 0.1.0 (sky thread, 28 Dec 2026): the picture going dark as light does: stop by stop, so the moon, a glint, a lamp last longest, and at the end the blue black behind closed eyes.
// adapters/godot/sleep_fade.gd wears it, only while she falls asleep or wakes.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float shut = 0.0;                              // 0 the picture, 1 the dark
uniform vec3 ink = vec3(0.020, 0.030, 0.058);          // as shown on the screen
const float STOPS = 7.0;

void fragment() {
	vec3 c = pow(texture(screen, SCREEN_UV).rgb, vec3(2.2)) * exp2(-STOPS * shut);
	c = mix(pow(c, vec3(1.0 / 2.2)), ink, smoothstep(0.45, 1.0, shut));
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;      // half a step of 8 bits: no bands in the dark
	COLOR = vec4(c + grain / 255.0 * step(0.001, shut), 1.0);
}
