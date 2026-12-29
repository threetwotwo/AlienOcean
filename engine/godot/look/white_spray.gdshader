// The spray of a recorded event (adapters/godot/white_water.gd): each quad is one parcel's recorded flight through the storm wind over the wave (tools/white_water/wind.cpp). It is born where the water is torn, grows as the
// air stirs it, thins and is gone. Drawn out along its way, soft against what stands behind it.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/sky_dome.gdshaderinc"
#define SEA_READ 1.0
#define WHITE_WATER
#include "res://look/caustics.gdshaderinc"
#include "res://look/sea_waves.gdshaderinc"
#include "res://look/white_water.gdshaderinc"
#include "res://look/spray_shreds.gdshaderinc"
global uniform vec3 water_sun_air;
global uniform float water_sun_lux;
global uniform vec4 sea_wind;
uniform sampler2DArray ww_fly : filter_nearest, repeat_disable;      // x, y, z in m from the event's middle, w = whole part: 40ths of a metre half its width, + 128 where it is drops and strings (else mist); fraction: 5 bits how much is left, 3 bits how open to the sky it lies in its cloud
uniform float ww_thick = 1.0;
uniform float ww_grow = 1.0;      // far off each parcel stands for more of them
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec4 q_; varying flat vec4 g_; varying vec2 co; varying vec3 lit; varying vec3 wp;
vec4 fly(ivec2 c, int f) { return texelFetch(ww_fly, ivec3(c, f), 0); }
void vertex() {
	int id = int(UV2.x + 0.5); ivec2 c = ivec2(id & 127, id >> 7); float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001); int a = int(f); vec4 A = fly(c, a), B = fly(c, a + 1); float k = f - float(a);
	ivec2 qq = ivec2(round(vec2(fract(A.w), fract(B.w)) * 256.0)); float la = float(qq.x >> 3) / 31.0, lb = float(qq.y >> 3) / 31.0, open_ = float(qq.x & 7) / 7.0; bool one = la > 0.0 && lb > 0.0 && lb <= la + 0.04 && floor(B.w) >= floor(A.w) - 1.0; vec3 p, v; float size, left; float drops = step(127.5, max(A.w, B.w)); A.w -= 128.0 * step(128.0, A.w); B.w -= 128.0 * step(128.0, B.w);
	if (one) { open_ = mix(open_, float(qq.y & 7) / 7.0, k); p = mix(A.xyz, B.xyz, k); v = B.xyz - A.xyz; size = mix(floor(A.w), floor(B.w), k) / 40.0; left = mix(la, lb, k); } else if (la > 0.0) { p = A.xyz; v = vec3(0.3, 0.0, 0.0); size = floor(A.w) / 40.0; left = la * (1.0 - k); } else { left = 0.0; }
	float s = ww_run.y; vec3 cam = sea_isl(CAMERA_POSITION_WORLD); vec2 l = p.xy * s, st = ww_at.xy + ww_turn(l);
	vec3 w = vec3(st, water_y + p.z * s) + ww_long(st) * vec3(1.0); vec3 d = w - cam; float away = length(d); left = max(left - 0.13, 0.0) / 0.87 * ww_run.z * smoothstep(6.0, 26.0, away); left *= sqrt(left);      // (what is left of it goes fast: a veil that hung on lay over the white water like fog)
	if (left < 0.004) { VERTEX = vec3(0.0); POSITION = vec4(0.0, 0.0, 2.0, 1.0); q_ = vec4(0.0); g_ = vec4(0.0); co = vec2(0.0); lit = vec3(0.0); wp = vec3(0.0); }
	else {
		vec3 dir = d / away, vv = vec3(ww_turn(v.xy), v.z) * s; vv -= dir * dot(vv, dir); float vl = length(vv); vec3 ax = vl > 1e-4 ? vv / vl : vec3(0.0, 0.0, 1.0), up = normalize(cross(ax, dir)); float gr = min(1.0, (drops > 0.5 ? 1.7 : 1.2) * pow(ww_dim.x / 40.0, 0.85)), R = max(size * s * gr, 0.0012 * away), ln; float r1 = ss_rnd(vec2(float(id), 1.0), 3u), r3 = ss_rnd(vec2(float(id), 2.0), 3u); if (drops > 0.5) { R *= 0.7 + 1.3 * r1 * r1; left *= 0.25 + 0.75 * r3; } else R = max(R, 0.45 * s * gr * (0.7 + 0.6 * r1)); R *= ww_grow; ln = R + 0.3 * vl;
		co = UV * 2.0 - 1.0; wp = w + ax * co.x * ln + up * co.y * R; VERTEX = sea_gdt(wp); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
		float age = drops > 0.5 ? (size - 0.12) / 0.22 : pow(max(size - 0.14, 0.0) / 0.42, 1.25); q_ = vec4(left * ww_thick * (drops > 0.5 ? 0.38 : 0.024 * gr * gr * s * s / (3.14 * R * ln)), R, away, float(id)); g_ = vec4(drops, clamp(0.3 + age / 1.8, 0.0, 1.0), ln / R, open_);
		vec3 e = 0.36 * sky_dome_nits(vec3(0.0, 1.0, 0.0)) + 0.32 * (sky_dome_nits(vec3(0.5793, 0.5736, 0.5793)) + sky_dome_nits(vec3(-0.5793, 0.5736, -0.5793)));
		lit = (vec3(1.0, 0.97, 0.9) * water_sun_lux * max(normalize(water_sun_air).y, 0.0) / 3.1416 + e) * mix(1.0, 1.6, clamp((sea_wind.z - 15.0) / 11.0, 0.0, 1.0)) * water_exposure;
	}
}
void fragment() {
	float r2 = dot(co, co); if (r2 >= 1.0 || q_.x <= 0.0) discard;
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(d, 1e-7), 1.0); float gap = length(v.xyz / v.w) - length(sea_gdt(wp) - CAMERA_POSITION_WORLD);
	float near_ = clamp((gap + 0.1) / (0.5 * q_.y + 0.1), 0.0, 1.0), a, side = 0.5; uint who = uint(q_.w) * 7919u;
	if (g_.x > 0.5) {      // drops and strings, flung together: torn along their way, no outline of the card's
		vec2 h = co * vec2(g_.z, 1.0) * q_.y / max(0.35, q_.y) + float(who & 1023u) * 1.37; h.y += 0.25 * (ss_n(h * 2.0, who + 1u) - 0.5); float px = max(length(dFdx(h)), length(dFdy(h)));
		float n0 = ss_n(h * vec2(1.6, 3.2), who), n1 = ss_n(h * vec2(4.0, 9.0) + n0, who + 3u), n2 = ss_n(h * vec2(10.0, 25.0) + n1, who + 5u), n3 = ss_n(h * vec2(31.0, 58.0), who + 9u), n = 0.36 * n0 + 0.28 * n1 + 0.20 * mix(0.5, n2, 1.0 - smoothstep(0.02, 0.06, px)) + 0.16 * mix(0.5, n3, 1.0 - smoothstep(0.009, 0.026, px));
		float body = 1.0 - smoothstep(0.0, 1.0, r2 + 0.5 * (n0 - 0.5)); a = (1.0 - exp(-2.3 * q_.x * near_ * smoothstep(0.50 + 0.06 * g_.y, 0.86, n + 0.30 * (body - 0.6)))) * smoothstep(1.0, 0.75, r2); side = 0.3 + 0.5 * n1 + 0.15 * co.y; }
	else { vec2 p = vec2(co.x * g_.z * 0.5, co.y * 1.3) + float(who & 255u) * 0.37; float n = 0.6 * ss_n(p * 1.6, who) + 0.4 * ss_n(p * vec2(3.1, 5.0), who + 3u); a = 1.0 - exp(-q_.x * 2.0 * (1.0 - r2) * (1.0 - r2) * smoothstep(0.15, 0.85, n) * 2.2 * near_); side = 0.35 + 0.4 * n + 0.2 * co.y; }      // mist
	if (a < 0.003) discard;
	ALBEDO = 0.95 * lit * mix(vec3(0.44, 0.49, 0.55), vec3(1.0), g_.w) * mix(0.7, 1.15, clamp(side, 0.0, 1.0)); ALPHA = a;
}
