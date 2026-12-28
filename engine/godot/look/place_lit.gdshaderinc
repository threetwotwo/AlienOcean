// The light that falls on air under rock (27 Dec 2026, bubble thread): the place's own, as the eye opens to it, and where a sunbeam comes through, the sun (adapters/godot/rock_shade.gd's picture, as
// fish read it in look/creature_light.gdshaderinc). Without it her breath hung as black specks before the beams. 1 in open water. Needs look/place_glow.gdshaderinc first.
global uniform sampler2D god_rock_tex : filter_nearest, repeat_disable;
global uniform mat4 god_rock_vp;
global uniform vec4 god_rock_o;
global uniform vec4 god_rock_t;
float rock_sun(vec3 p) {      // 1 = a sunbeam reaches p
	if (god_rock_o.w < 0.5) return 0.0;
	vec4 c = god_rock_vp * vec4(p, 1.0); vec2 uv = vec2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5), r = min(uv, 1.0 - uv), s = textureLod(god_rock_tex, uv, 0.0).rg;
	return min(r.x, r.y) > 0.02 ? (s.g > 0.5 ? 1.0 - smoothstep(0.0, 0.2, dot(p - god_rock_o.xyz, god_rock_t.xyz) - god_rock_t.w - 0.12 - s.r) : 1.0) : 0.0;
}
vec3 place_lit(vec3 p) { return reef_light_k.w < 0.0 ? vec3(1.0) : max(place_body(p), vec3(rock_sun(p))); }
