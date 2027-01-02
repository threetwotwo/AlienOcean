// Plankton at the skin 1.0.0 (29 Dec 2026, thread "Make creatures glow through the plankton"; Gary: "Reuse the modifier that atlas uses for fish hologram ? Modify for shear points"): Atlas's hologram points
// (adapters/godot/atlas_light.gd sample()), each lit by how hard the water shears at that very point of the skin. The water's cells are 15 cm wide and know nothing of a fin's edge: this does.
//   how fast the skin goes there (it swims and bends) less how fast the water beside it goes = the slip; shear at a skin goes with slip^1.5
//   dark where the skin faces forward (beak, forehead, front edges), brightest at edges and where the water leaves the body (Rohr, Latz et al., J. Exp. Biol. 201, 1998; adapters/godot/plankton_skin.gd gives each point its sharpness)
// 2.0.0 (29 Dec 2026, Gary: "Silhouettes could be thicker with falloff, hugging the model, while being brighter at points where water and shearing are wildest", "the smaller the animal, the faster and wilder it should
// be to get same brightness", "a very hard thin white line. Make it softer"): the points no longer lie on the skin as a line. They fill the layer of water the skin drags along: dense at the skin, thinning outward, thicker
// toward the tail and where it is torn, washed back with the flow, each a soft ball as wide as the layer. What a ball gives is shared out over what it covers, so the glow is the same however many points there are.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://fish/giant_lift.gdshaderinc"
uniform sampler3D water : filter_linear, repeat_enable;      // m/s, look/plankton_water.glsl
uniform vec3 box_mid; uniform vec3 box = vec3(1.0);
uniform mat4 was;              // where the body was a moment ago
uniform float step_s = 0.0167;
uniform float phase = 0.0; uniform float phase_was = 0.0; uniform bool bends = false;
uniform vec3 neon = vec3(0.0, 0.8, 8.0); uniform vec3 neon_hot = vec3(0.0, 3.6, 28.0);      // the picture's own numbers: all the light the rim can have, and where it is torn the most
uniform float level = 1.0;
uniform float full = 2.3;      // m/s of slip that lights all
uniform float layer_m = 0.07;   // how thick the layer is at the middle of the body
uniform float share_m2 = 0.0007; uniform float more_at_edges = 5.0;      // m2 of skin a point stands for, and how much thicker they lie on an edge
uniform float sea_y = 0.0;      // the still sea's height
uniform int parts = 0; uniform vec4 part[96];      // a body on a skeleton: its parts, front end and radius, back end and radius, how fast each end goes
varying float v_k; varying float v_hot;
void vertex() {
	vec3 a = VERTEX + NORMAL * 0.004, b = a, n = NORMAL;
	if (bends) {
		float e = 0.004 * len_m, y = lift_at(VERTEX, COLOR, phase); a.y += y; b.y += lift_at(VERTEX, COLOR, phase_was);
		n = normalize(n - vec3(mode == 1 ? (lift_at(VERTEX + vec3(e, 0.0, 0.0), COLOR, phase) - y) / e : 0.0, 0.0, (lift_at(VERTEX + vec3(0.0, 0.0, e), COLOR, phase) - y) / e) * n.y);
	}
	vec3 at = (MODEL_MATRIX * vec4(a, 1.0)).xyz, v = (at - (was * vec4(b, 1.0)).xyz) / max(step_s, 1e-3), wn = normalize(mat3(MODEL_MATRIX) * n);
	if (parts > 0) { float least_d = 1e9; for (int i = 0; i < parts; i++) { vec3 p = part[i * 4].xyz, q = part[i * 4 + 1].xyz - p; float h = clamp(dot(at - p, q) / max(dot(q, q), 1e-6), 0.0, 1.0), d = length(at - p - q * h) - part[i * 4].w; if (d < least_d) { least_d = d; v = mix(part[i * 4 + 2].xyz, part[i * 4 + 3].xyz, h); } } }
	vec3 o = abs(at - box_mid) / box; float in_box = 1.0 - smoothstep(0.42, 0.485, max(o.x, max(o.y, o.z)));
	vec3 slip = v - 0.5 * textureLod(water, at / box, 0.0).xyz * in_box; float go = length(slip), ahead = dot(wn, slip) / max(go, 1e-3), edge = UV2.x;
	float k = pow(clamp((go - 0.12) / full, 0.0, 1.5), 1.5) * mix(0.32, 1.0, 1.0 - smoothstep(-0.05, 0.6, ahead)) * mix(0.45, 3.4, edge) * (1.0 + 1.2 * smoothstep(0.05, 0.7, -ahead));
	if (bends) k *= mix(0.35, 1.0, smoothstep(0.02, 0.35, VERTEX.z / len_m + 0.5));      // beak, lips and forehead part the water smoothly: only a thin rim there, so that the shape closes (Gary, 29 Dec 2026: "Head area needs rim too") and one still sees which way it swims
	// wildest: where the water beside the skin goes one way and the water behind it another
	vec3 back = -slip / max(go, 1e-3); float wild = length(textureLod(water, (at + wn * 0.12) / box, 0.0).xyz - textureLod(water, (at + back * 0.2) / box, 0.0).xyz) * in_box;
	k *= 0.7 + 1.6 * smoothstep(0.15, 1.6, wild);
	k *= 1.25 / (1.0 + 0.3 * k);      // the wildest flick stays a glow round the animal and does not paint it over
	float over = smoothstep(0.0, 0.12, at.y - sea_y); k *= mix(1.0, 0.9 * exp(-max(at.y - sea_y, 0.0) / max(v.y, 1.5) / 0.30), over);      // in the air only what still runs off it shines: brightest where it has just left the water, out a moment later, so that there is no hard cut at the surface (Gary, 29 Dec 2026)
	float u = bends ? clamp(VERTEX.z / len_m + 0.5, 0.0, 1.0) : 0.5, h = -log(1.0 - 0.95 * UV.x), thick = layer_m * (0.55 + 0.9 * u) * (0.8 + 0.9 * min(k, 1.6));
	vec3 skin = at; at += (wn * 0.8 * h + back * h * (0.5 + 1.3 * edge)) * thick; at.y -= over * h * thick * 1.5;
	float ball = max(thick * (0.55 + 0.45 * h), 3.2 * sqrt(share_m2 / (1.0 + more_at_edges * edge)));      // on a whale the points lie far apart: never smaller than what lets several lie over each other, else it is grains
	if (CAMERA_POSITION_WORLD.y > sea_y) ball *= 1.8;      // seen from over the sea the waves scatter it: soft, no string of beads along an edge
	float beat = 0.45 + 0.55 * (0.5 + 0.5 * sin(TIME * (5.0 + 8.0 * UV.y) + UV.x * 91.0));      // each point is a few living things that flash and rest
	vec3 e3 = (VIEW_MATRIX * vec4(at, 1.0)).xyz; float turned = 1.0 - abs(dot(normalize(e3), normalize(mat3(VIEW_MATRIX) * wn)));
	// (an edge that looks at the eye, a gill's or a lip's, is no outline: it stays dark, else a small fish has blotches on its side)
	// (a fin's edge is a line, a trunk's rim is a whole curved flank seen edge-on: without its share of more the fins stay without a rim; Gary, 29 Dec 2026: "Fins too")
	v_hot = smoothstep(0.75, 1.7, k);      // the hottest alone: tail tips, fins' back edges in a wild turn (Gary: "accent of white hot where the activity is hottest"); look/agx_post living() makes the white of it
	 v_k = k * mix(1.0, 3.5, edge * (1.0 - smoothstep(-0.1, 0.6, ahead))) * beat * mix(0.03, 1.0, mix(turned * turned * turned, 0.7 * smoothstep(0.35, 0.85, turned), edge)) * in_box * exp(-0.05 * length(e3)) * min(share_m2 / (1.0 + more_at_edges * edge) / (1.2 * ball * ball), 0.5);
	float px = 2.0 * ball * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(-e3.z, 0.05), least = 1.6 * VIEWPORT_SIZE.y / 1080.0 + 0.6;
	v_k *= min(1.0, px * px / (least * least)); POINT_SIZE = clamp(px, least, 90.0);      // smaller than a pixel: fainter instead
	POSITION = v_k < 0.0005 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * vec4(e3, 1.0);
	// the light stands behind the body, as deep as the body is thick: it shows round it and never on it (deeper by what it stands out toward the eye: a small fish head-on had a pale patch on its face), so even a small fish in its wildest turn stays a dark shape (Gary: "I want strong silhouettes", "Use it to enhance the style")
	if (bends && v_k >= 0.0005) { vec4 c = PROJECTION_MATRIX * vec4(e3 * (1.0 + (0.09 * len_m + 1.5 * max(dot(at - skin, normalize(CAMERA_POSITION_WORLD - skin)), 0.0)) / max(length(e3), 0.1)), 1.0); POSITION.z = c.z / c.w * POSITION.w; }
	if (CAMERA_POSITION_WORLD.y > sea_y && at.y < sea_y) {      // from over the sea the surface hides what is under it: the point stands just over the waves on the way to the eye, fainter (the waves scatter it), and only the side turned to the eye shows
		v_k *= 0.6; vec3 up = CAMERA_POSITION_WORLD - at; float to = clamp((sea_y + 0.6 - at.y) / max(up.y, 1e-3), 0.0, 0.95); vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + up * to, 1.0);
		POSITION.z = c.z / c.w * POSITION.w; if (dot(wn, up) < 0.0 && edge < 0.3) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		// a fin on the far side lies behind the trunk: its light does not come through the body (it was a bright spot on a diving dolphin's side); nor does a back fin's lie on the back below it (a round spot there, 2 Jan 2027)
		if (bends && u < 0.75) { vec2 d = (inverse(MODEL_MATRIX) * vec4(up, 0.0)).xy; float t = -dot(VERTEX.xy, d) / max(dot(d, d), 1e-6); v_k *= smoothstep(0.055, 0.1, length(VERTEX.xy + d * t) / len_m); }
	}
}
// neon blue, never white (Gary, 29 Dec 2026: "the rim is burning hot white when it should be more very neon blue"): thousands of balls add up, and past the film's white every colour goes pale. So they do not add, they cover:
// each brings the picture nearer to one full blue, and no number of them goes past it
void fragment() {
	vec2 p = POINT_COORD * 2.0 - 1.0; float e = 11.3 * level * v_k * max(exp(-3.0 * dot(p, p)) - 0.05, 0.0), a = 1.0 - exp(-e / neon.b);
	ALBEDO = mix(neon, neon_hot, v_hot) * a; ALPHA = a;
}
