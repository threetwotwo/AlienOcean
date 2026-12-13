// Sediment skirt (12 Dec, lagoon surfaces: the hard rock/sand seam, coherence round 1 fault 1; STYLE_AB A "soft sediment skirt at every
// rock foot"): sand settles over the lowest 12-24 cm of a piece above the sand it was seated on (DressCell.seat writes seat_y per
// instance), thicker on up-facing skin, its top edge broken by a broad 1-2 m field. Off unless skirt_k > 0 (DressCell: AO_STYLE=nemo
// or AO_SKIRT=1), so today's picture is unchanged.
instance uniform float seat_y = -10000.0;
uniform float skirt_k = 0.0;
uniform float skirt_h = 0.18;
uniform float skirt_crease = 0.0;
uniform vec3 skirt_c : source_color = vec3(0.92, 0.85, 0.71);
// JOIN (13 Dec, gap plan lever 1, blind A13 "stair-stepped rock-sand edge"): the rock blends into the ground it actually meets. DressCell
// (AO_JOIN=1) ray-bakes the drawn ground height under each seated rock (floor + sand skirts, 5 cm) into ground_h over ground_rect
// (x0, z0, size x, size z); the rock's lowest join_h above THAT height takes the sand colour and an up-facing normal, so the
// intersection line (which follows the floor's triangles = the steps) is never drawn as a colour/normal edge. Replaces the seat_y band.
uniform sampler2D ground_h : filter_linear, repeat_disable;
uniform vec4 ground_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float join_k = 0.0;
uniform float join_h = 0.16;
float join_f(vec3 wp) {
	if (join_k <= 0.0 || ground_rect.z <= 0.0) return 0.0;
	vec2 uv = (wp.xz - ground_rect.xy) / ground_rect.zw;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return 0.0;
	float dh = wp.y - texture(ground_h, uv).r;
	float th = join_h * (0.6 + 0.8 * (0.5 + 0.25 * sin(wp.x * 3.1 + 1.7 * sin(wp.z * 2.3)) + 0.25 * sin(wp.z * 4.3 + 1.3 * sin(wp.x * 3.7))));
	return join_k * (1.0 - smoothstep(0.0, th, dh));
}
float skirt_field(vec2 p) {
	return 0.5 + 0.25 * sin(p.x * 3.1 + 1.7 * sin(p.y * 2.3)) + 0.25 * sin(p.y * 4.3 + 1.3 * sin(p.x * 3.7));
}
vec3 sediment_skirt(vec3 alb, vec3 wp, vec3 wn) {
	if (skirt_k <= 0.0 || seat_y < -9999.0 || join_k > 0.0) return alb;   // the join replaces the flat seat_y band
	float th = skirt_h * (0.67 + 0.66 * skirt_field(wp.xz));
	float f = 1.0 - smoothstep(0.25 * th, th, wp.y - seat_y);
	f *= mix(0.55, 1.0, smoothstep(-0.2, 0.6, wn.y));
	vec3 c = mix(alb, skirt_c, f * skirt_k);
	// the crease (blind A9 "knife line"): the same occlusion the sand skirt carries at the foot, so rock and sand darken together
	return c * mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 0.6 * th, wp.y - seat_y)), skirt_k * skirt_crease);
}
