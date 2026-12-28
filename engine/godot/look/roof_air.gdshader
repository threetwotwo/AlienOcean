// THE UNDERSIDE OF AIR THAT LIES UNDER ROCK 0.2.0 (28 Dec 2026, bubble thread; adapters/godot/roof_air.gd). Level water with air over it: from below it is a mirror for every look flatter than 41 degrees from
// straight up's edge (total reflection), and a window onto the dry rock for steeper ones. Its outline is the hollow's, rounded as the
// water's skin rounds it (roof_air.gd _round); at the rim the skin climbs to the rock, a thin bent line that is what the eye finds first.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/place_glow.gdshaderinc"
#include "res://look/place_lit.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float beams_k = 0.8; uniform float below_k = 0.5;
uniform vec4 hits[4];      // m, world: where air came in (x, z), s ago, how much
uniform float now = 0.0; uniform float full = 1.0;
varying vec3 v_wp; varying vec2 v_rim;      // how far out to its rim (0 to 1), m from the middle to the rim that way
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_wp = w; v_rim = UV;
	w += normalize(INV_VIEW_MATRIX[3].xyz - w) * 0.05;      // same place in the picture, a little nearer: the drawn rock is not to the centimetre the rock the air felt, and cut slots into it
	PORT_VIEW(w);
}
vec3 seen(vec2 uv, float d, mat4 inv_p, mat4 inv_v) { vec4 b = inv_p * vec4(uv * 2.0 - 1.0, max(d, 1e-6), 1.0); return (inv_v * vec4(b.xyz / b.w, 1.0)).xyz; }
float fres(float ci) { float s2 = 1.7769 * (1.0 - ci * ci); if (s2 >= 1.0) return 1.0; float ct = sqrt(1.0 - s2), rs = (1.333 * ci - ct) / (1.333 * ci + ct), rp = (1.333 * ct - ci) / (1.333 * ct + ci); return 0.5 * (rs * rs + rp * rp); }
void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz; if (eye.y > v_wp.y) discard;
	vec3 v = normalize(v_wp - eye); float dist = length(v_wp - eye);
	// it is never quite still: slow swells, and rings where a bubble came in
	vec2 p = v_wp.xz, g = 0.010 * vec2(cos(p.x * 9.0 + now * 1.3) + 0.6 * cos(p.y * 17.0 - now * 2.1), cos(p.y * 8.0 - now * 1.1) + 0.6 * cos(p.x * 15.0 + now * 1.9));
	for (int i = 0; i < 4; i++) { vec2 d = p - hits[i].xy; float l = length(d), a = hits[i].z, r = 0.32 * a, w = 0.075 + 0.06 * a; if (a < 2.0) g += d / max(l, 0.01) * hits[i].w * 0.45 * exp(-2.4 * a) * exp(-pow((l - r) / (1.6 * w), 2.0)) * cos((l - r) / w * 1.8); }
	g *= mix(0.25, 1.0, smoothstep(0.06, 0.28, v_rim.y));      // a small pool is held still by its own skin
	// its rim: over the last finger's breadth the skin curves up to the rock, and the whole of it bulges a little: a rounded, liquid body with a light and a dark side
	vec2 o = p - (MODEL_MATRIX[3].xz); o /= max(length(o), 1e-3); float in_ = (1.0 - v_rim.x) * v_rim.y, lip = 1.0 - smoothstep(0.0, 0.035, in_), px = max(fwidth(in_), 1e-4), near = clamp(in_ / px, 0.0, 1.0);
	g += o * (0.10 * v_rim.x * v_rim.x + 1.1 * lip * lip);
	vec3 n = normalize(vec3(g.x, 1.0, g.y));
	vec3 r = reflect(v, n); r.y = min(r.y, -0.02); r = normalize(r); float F = fres(clamp(dot(v, n), 0.0, 1.0));
	// what the mirror shows: the picture itself where the ray meets something in it, else the water
	vec3 hit = vec3(0.0); float got = 0.0, way = 9.0, s = 0.06;
	for (int i = 0; i < 22; i++) {
		vec3 q = v_wp + r * s; vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0); vec2 uv = c.xy / c.w * 0.5 + 0.5; if (c.w <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) break;
		vec3 b = seen(uv, textureLod(depth_tex, uv, 0.0).r, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX); float ahead = length(q - eye) - length(b - eye);
		if (ahead > 0.0 && ahead < 0.15 + s * 0.35) { vec2 e = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv); hit = textureLod(screen_tex, uv, 3.0).rgb; got = e.x * e.y * (1.0 - smoothstep(2.0, 7.0, s)); way = s; break; }
		s *= 1.27;
	}
	float z = max(water_y - v_wp.y, 0.0), cm = dot(w_c_obj(), vec3(0.2126, 0.7152, 0.0722)); vec3 c = w_c_eye(), share = place_speck(v_wp);
	// the hall below, by the same sum the eye sees it with (look/underwater_view.gdshader) and no brighter: walls where the picture has them, the water before them, and the sunbeams that stand in it. (0.2.0, 28 Dec
	// 2026: it was 2.2 times as bright and half grey, set on a film in which the rock threw no shade; in the cave's true light that was a pale plate on a dark roof)
	vec3 rf = normalize(vec3(r.x + 1e-3, r.y * 0.35, r.z)); vec3 glow = w_glow(rf, z + 1.5, 14.0) * place_glow(v_wp, rf, 14.0, cm, 0.5) * water_exposure, wall = exp(-c * 6.0) * w_floor_nits() * 0.35 * place_body(v_wp + r * 3.0) * water_exposure;
	vec4 fc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_wp + r * 3.0, 1.0); vec2 fu = fc.xy / max(fc.w, 0.1) * 0.5 + 0.5, fe = smoothstep(vec2(0.0), vec2(0.25), fu) * smoothstep(vec2(0.0), vec2(0.25), 1.0 - fu);      // the picture's own soft colours that way
	wall = mix(wall, min(textureLod(screen_tex, clamp(fu, 0.0, 1.0), 4.0).rgb, vec3(1.0)) * exp(-c * 4.0), fe.x * fe.y * smoothstep(0.1, 1.0, fc.w));
	float beams = 0.0; if (reef_light_k.w >= 0.0) for (int i = 0; i < 10; i++) beams += 0.1 * rock_sun(v_wp + rf * (0.5 + 0.9 * float(i)));
	vec3 far_ = wall + glow + beams_k * beams * w_glow(rf, z + 1.5, 9.0) * water_exposure;
	float sun = 0.0; if (reef_light_k.w >= 0.0) { for (int i = 0; i < 4; i++) sun += 0.25 * rock_sun(v_wp + vec3(i < 2 ? 0.05 : -0.05, -0.06, (i & 1) == 0 ? 0.05 : -0.05)); }      // where a beam strikes it, it flashes
	vec3 L = mix(far_, max(hit * exp(-c * way), far_ * 0.5), got * 0.8) * (1.0 + 2.5 * sun) * (1.0 + 0.55 * v_rim.x * dot(o, -normalize(water_sun_w.xz + vec2(1e-3, 0.0))));
	// the rim shines on the side that faces the light and goes dark on the other: no drawn outline
	L *= 1.0 + smoothstep(0.5, 0.95, lip) * mix(-0.25, 2.2, smoothstep(-0.5, 0.9, dot(o, -normalize(water_sun_w.xz + vec2(1e-3, 0.0)))));
	float a = mix(F, 1.0, below_k);      // (more than still water gives back when looked at from straight below, 2 in 100: an art gain, else the pool over her head is not seen)
	ALBEDO = max(L * exp(-c * dist) + w_glow(v, max(water_y - eye.y, 0.0), dist) * share * water_exposure, vec3(0.0)); ALPHA = a * full * near;
}
