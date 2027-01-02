// A fish of a far group 0.3.0 (ecosystem thread, 24 Dec 2026; adapters/godot/far_life.gd): the school's fish with the fewest triangles, for one under 14 pixels long (far_life.gd OWN_PX; longer ones are the school's own fish). The script says once a frame where the group is on its
// round; where each fish is in it, how it drifts, turns and beats its tail is worked out here, so a fish more costs the script nothing. far_life.gd place() is the same sum for the checks: change both.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// THE LIGHT IS EVERY OTHER FISH'S (look/creature_light, 30 Dec 2026). Until then this shader had a sum of its own: always the whole sun, no light net, no drifting shade, no rock's shadow, and from below the
// sunlit sand's raw cream, which filled the shade side: a school of evenly lit paper fish, warm in cold water. The same faults had been cured in the school's light on 12 and 24 Dec and never came here.
// So: no light of its own in any fish's shader (tests/test_far_belong.gd B3).
#include "res://look/creature_light.gdshaderinc"
#include "res://look/silver_plates.gdshaderinc"
#include "res://look/port_view.gdshaderinc"

uniform sampler2D rounds : filter_nearest, repeat_disable;      // a row a round: N + 1 points of it, evenly spaced (world, m)
instance uniform vec4 on_round;      // m along the round, the way it goes (1 / -1), s since it last turned about, m/s
instance uniform vec4 round_is;     // the round's row, its length (m), the tail's beat (rad), s of its clock
instance uniform float reach = 0.09;      // body lengths the tail swings out to a side
// the coat, as fish/creature_school has it
uniform vec4 albedo : source_color = vec4(1.0); uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable; uniform float use_albedo_tex = 0.0;
uniform int alpha_mode = 0; uniform float alpha_cut = 0.5; uniform float fin_see = 0.0; uniform float fin_see_alpha_min = 0.0; uniform float px_small_see = 0.0; uniform float cs_back_dark = 0.0;
uniform float silver = 0.0; uniform float silver_diffuse = 0.3; uniform float silver_gain = 1.0; uniform float metallic = 0.0; uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap, repeat_disable; uniform float use_mr_tex = 0.0;
uniform float silver_grey = 0.0; uniform float silver_shine = 0.0; uniform vec4 shine_shape = vec4(0.26, 2.2, 0.75, 0.3); uniform float shine_wide = 0.15; uniform float shine_spread = 0.3;
uniform float mirror_neutral = 0.0; uniform float mirror_lobe = 0.0; uniform float mirror_lobe_small = 0.0;
const float TURN_S = 0.9;       // as far_life.gd

vec3 at(float s, int row, int n) { float u = mod(s, round_is.y) / round_is.y * float(n); int k = min(int(u), n - 1); return mix(texelFetch(rounds, ivec2(k, row), 0).xyz, texelFetch(rounds, ivec2(k + 1, row), 0).xyz, u - float(k)); }

void vertex() {
	// INSTANCE_CUSTOM: m behind the first, m to the side, m up, its phase (rad); the instance's scale = its length
	float size = length(MODEL_MATRIX[1].xyz), ph = INSTANCE_CUSTOM.w; int row = int(round_is.x + 0.5), n = textureSize(rounds, 0).x - 1;
	float s = on_round.x - INSTANCE_CUSTOM.x; vec3 p = at(s, row, n), f = normalize(at(s + 0.6, row, n) - at(s - 0.6, row, n));
	vec3 side = normalize(vec3(-f.z, 0.0, f.x)); float w = 0.35 + 0.05 * ph;
	p += side * (INSTANCE_CUSTOM.y + 0.30 * sin(w * round_is.w + ph)); p.y += INSTANCE_CUSTOM.z + 0.12 * sin(0.7 * w * round_is.w + 2.0 * ph);
	float t = clamp((on_round.z - 0.5 * fract(ph * 3.7)) / TURN_S, 0.0, 1.0), r = 3.14159265 * (on_round.y > 0.0 ? 1.0 - t : t);      // each turns about in its own moment
	vec3 h = f * cos(r) + side * sin(r) + side * (0.30 * w * cos(w * round_is.w + ph) / max(abs(on_round.w), 0.2));
	vec3 x = normalize(h), z = normalize(cross(x, vec3(0.0, 1.0, 0.0))), y = cross(z, x);
	vec3 v = VERTEX; float b = clamp(0.5 - v.x, 0.0, 1.3), beat = round_is.z + ph;
	v.z += reach * (0.12 + 0.88 * b * b) * sin(beat - 5.5 * b);
	vec3 wp = p + (x * v.x + y * v.y + z * v.z) * size, wn = x * NORMAL.x + y * NORMAL.y + z * NORMAL.z;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	cl_wpos = wp; CREATURE_PLACE
	PORT_VIEW(wp);
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 col = albedo; if (use_albedo_tex > 0.5) col *= texture(albedo_tex, UV);
	if (alpha_mode == 1 && col.a < alpha_cut) discard;
	float see = alpha_mode == 1 ? clamp(fin_see * (1.0 + px_small_see) * (1.0 - max(col.a, fin_see_alpha_min)), 0.0, 0.9) : 0.0;      // (the water shows through a fin)
	float sv = 0.0, dye = 0.0, tint = 0.0, seen_ = 1.0; vec3 base = col.rgb;
	if (silver > 0.0) { dye = plate_dye(base); tint = plate_tint(base); sv = plate_share(metallic * (use_mr_tex > 0.5 ? texture(metallic_tex, UV).b : 1.0), silver, dye, base); if (silver_shine > 0.0) { vec3 to_ = normalize(INV_VIEW_MATRIX[3].xyz - cl_wpos); seen_ = plate_seen(wn, plate_face(wn, to_, shine_shape.z), to_); } base = plate_scatter(base, sv, dye, tint, silver_diffuse); }
	vec3 coat = base * (1.0 - see) * (1.0 - cs_back_dark * smoothstep(-0.1, 0.6, wn.y));
	cl_dalb = coat; cl_n = NORMAL; cl_fill = vec3(1.0); cl_bl = 0.0; cl_mir = vec4(0.0);
	ALBEDO = vec3(0.0); SPECULAR = 0.0; METALLIC = 0.0; ROUGHNESS = 0.8;
	EMISSION = coat * (cl_wpos.y < water_y ? creature_fill_veiled(water_y - cl_wpos.y, 0.5 + 0.5 * wn.y) : water_amb_ref);
	if (sv > 0.0) {      // a silver side is a mirror that stands upright: it shows the level water, a little of that over and under it (creature_school mirror_lobe)
		vec3 to = normalize(cl_wpos - INV_VIEW_MATRIX[3].xyz), pn = normalize(vec3(wn.x, 0.0, wn.z) + vec3(1e-4, 0.0, 0.0)), r = reflect(to, pn), env = vec3(0.0); vec2 h = normalize(r.xz + vec2(1e-5, 0.0)); float el = asin(clamp(r.y, -1.0, 1.0));
		for (int i = -1; i <= 1; i++) { float e = clamp(el + 0.8 * float(i) * (mirror_lobe + mirror_lobe_small), -1.55, 1.55); env += (2.0 - abs(float(i))) * 0.25 * creature_water_env_by(cl_wpos, vec3(h.x * cos(e), sin(e), h.y * cos(e)), 1.0); }
		vec3 mir = plate_mirror(col.rgb, dye, tint, mirror_neutral), face = plate_face(wn, -to, shine_shape.z);
		vec3 back = silver_gain * mir * plate_grey(env, silver_grey, r.y);
		if (seen_ < 1.0) back = mix(plate_edge(mir, creature_water_env_by(cl_wpos, reflect(to, wn), 1.0), cl_wpos.y < water_y ? creature_fill_veiled(water_y - cl_wpos.y, 0.5 + 0.5 * wn.y) : water_amb_ref), back, seen_);
		EMISSION += (1.0 - see) * sv * back;
		if (silver_shine > 0.0) EMISSION += (1.0 - see) * silver_shine * seen_ * plate_throw(face, face, -to, shine_shape.x, shine_spread, shine_wide, plate_open(col.rgb)) * plate_lit(cl_wpos) * plate_back(mir, sv, dye, shine_shape.w);
	}
	if (see > 0.0) EMISSION += see * creature_behind(INV_VIEW_MATRIX[3].xyz);
	EMISSION = creature_in_water(EMISSION, INV_VIEW_MATRIX[3].xyz);
}
