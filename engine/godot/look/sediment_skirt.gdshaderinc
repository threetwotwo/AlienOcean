// Sediment skirt (12 Dec, lagoon surfaces: the hard rock/sand seam, coherence round 1 fault 1; STYLE_AB A "soft sediment skirt at every
// rock foot"): sand settles over the lowest 12-24 cm of a piece above the sand it was seated on (DressCell.seat writes seat_y per
// instance), thicker on up-facing skin, its top edge broken by a broad 1-2 m field. Off unless skirt_k > 0 (DressCell: AO_STYLE=nemo
// or AO_SKIRT=1), so today's picture is unchanged.
instance uniform float seat_y = -10000.0;
uniform float skirt_k = 0.0;
uniform float skirt_h = 0.18;
uniform float skirt_crease = 0.0;
uniform vec3 skirt_c : source_color = vec3(0.92, 0.85, 0.71);
float skirt_field(vec2 p) {
	return 0.5 + 0.25 * sin(p.x * 3.1 + 1.7 * sin(p.y * 2.3)) + 0.25 * sin(p.y * 4.3 + 1.3 * sin(p.x * 3.7));
}
vec3 sediment_skirt(vec3 alb, vec3 wp, vec3 wn) {
	if (skirt_k <= 0.0 || seat_y < -9999.0) return alb;
	float th = skirt_h * (0.67 + 0.66 * skirt_field(wp.xz));
	float f = 1.0 - smoothstep(0.25 * th, th, wp.y - seat_y);
	f *= mix(0.55, 1.0, smoothstep(-0.2, 0.6, wn.y));
	vec3 c = mix(alb, skirt_c, f * skirt_k);
	// the crease (blind A9 "knife line"): the same occlusion the sand skirt carries at the foot, so rock and sand darken together
	return c * mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 0.6 * th, wp.y - seat_y)), skirt_k * skirt_crease);
}
