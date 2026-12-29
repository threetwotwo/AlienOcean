// Hull wave 0.1.0 (look/hull_wave.glsl works it out): the wall of water a ship's hull throws, drawn as one body: a few skins, one inside the other, on the same moving sheet. The heart is whole while the sheet is young; the outer ones are its breath of drops, wider the
// longer it has flown. Where it leaves the hull it is glass, green with the light behind it; within a third of a second it has beaten air into itself and is white. It tears along the way it was thrown: threads, not holes; what is torn off is flown on by SprayParcels.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/sky_dome.gdshaderinc"
uniform sampler2D place : filter_nearest, repeat_disable; uniform sampler2D speed : filter_nearest, repeat_disable; uniform sampler2D roots : filter_nearest, repeat_disable;
uniform sampler2D grain : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 row;      // the newest row, how far into the next, its number, s a row
global uniform float water_y; global uniform vec3 water_sun_air; global uniform float water_sun_lux; global uniform float water_sky_nits; global uniform float water_exposure;
const int S = 96, AGES = 96; const float SHELLS = 5.0;
varying vec3 at_; varying vec3 n_; varying vec4 q_;      // q_: m along the hull, m along its way, age s, skin (-1 inside .. 1 outside)
varying vec4 w_;      // how thick m, how much was thrown here (0..1), fallen (1 .. 0), -
varying float k_;      // how many times longer than when it was painted it has been drawn out
varying flat float rail_;      // 1: it pours off the deck
varying flat vec3 sun_; varying flat vec3 sky_; varying flat vec3 low_; varying flat vec3 white_; varying flat float soft_;

vec4 bit(int x, int j, out float age) {
	if (j <= 0) { vec4 r = texelFetch(roots, ivec2(x, 0), 0); age = 0.0; return r; }
	int back = j - 1, r = (int(row.x) - back + AGES) % AGES; age = texelFetch(speed, ivec2(x, r), 0).w; return texelFetch(place, ivec2(x, r), 0);
}
void vertex() {
	int x = int(VERTEX.x + 0.5), j = int(VERTEX.y + 0.5), sd = x / S, i = x % S; float c = VERTEX.z / (SHELLS - 1.0) * 2.0 - 1.0, g, g1; vec4 a = bit(x, j, g); int xl = sd * S + max(i - 1, 0), xr = sd * S + min(i + 1, S - 1), ju = max(j - 1, 0), jd = min(j + 1, AGES - 1);
	vec4 l = bit(xl, j, g1), r = bit(xr, j, g1), u = bit(x, ju, g1), d = bit(x, jd, g1); vec4 far1 = bit(sd * S + max(i - 3, 0), j, g1), far2 = bit(sd * S + min(i + 3, S - 1), j, g1), far3 = bit(x, max(j - 5, 0), g1), far4 = bit(x, min(j + 5, AGES - 1), g1), far5 = bit(x, min(j + 2, AGES - 1), g1); vec3 ds = r.xyz - l.xyz, da = d.xyz - u.xyz, n = cross(ds, da); float area = length(n) / max(float((xr - xl) * (jd - ju)), 1.0); n = length(n) > 1e-6 ? normalize(n) : vec3(0.0, 0.0, 1.0); n *= sd % 2 == 0 ? 1.0 : -1.0;
	float fallen = g < 0.0 ? exp(g / 0.25) : 1.0, age = j <= 0 ? 0.0 : (float(j - 1) + row.y) * row.w, whole = 0.25 * (l.w + r.w) + 0.5 * a.w;
	float swell = (sd > 1 ? 0.05 + 0.25 * age : 0.10 + 0.75 * age) * smoothstep(0.0, 0.004, whole); vec3 p = a.xyz + n * c * swell * 0.5 * (g < 0.0 ? 0.4 : 1.0);
	vec3 w = vec3(p.x, p.z + water_y, -p.y); at_ = w; n_ = vec3(n.x, n.z, -n.y); float s = float(i) / float(S - 1);
	q_ = vec4(60.0 * (1.0 - pow(1.0 - s, 1.5)) + 31.0 * float(sd), (row.z - float(j - 1) - row.y * 0.0) * row.w * 8.0, age, c); if (j <= 0) q_.y = (row.z + row.y) * row.w * 8.0;
	float rim_ = 0.22 * (smoothstep(0.0, 0.008, far1.w) + smoothstep(0.0, 0.008, far2.w) + smoothstep(0.0, 0.008, far4.w) + smoothstep(0.0, 0.008, far5.w)) + 0.12 * smoothstep(0.0, 0.008, far3.w);      // (how much water there is all round, to a metre or two: 1 inside, a half at the rim. There it dissolves)
	w_ = vec4(whole / max(area, 1e-3), rim_ * smoothstep(0.0, 0.004, min(min(l.w, r.w), a.w)), fallen, smoothstep(float(AGES - 2), float(AGES - 14), float(j)));
	k_ = length(da) / max(float(jd - ju) * row.w * 8.0, 1e-3); rail_ = sd > 1 ? 1.0 : 0.0; if (sd > 1) { w_.y = smoothstep(0.0, 0.0012, whole); }
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0)); if (whole < 1e-6) POSITION = vec4(0.0, 0.0, -2.0, 1.0);
	vec3 L = normalize(water_sun_air); float beam_ = water_sun_lux * max(L.y, 0.0), clear_ = smoothstep(0.08, 0.45, beam_ / max(beam_ + PI * water_sky_nits, 1e-3));
	vec3 up_ = sky_dome_nits(vec3(0.0, 1.0, 0.0)), side_ = 0.5 * (sky_dome_nits(normalize(vec3(0.8, 0.5, 0.3))) + sky_dome_nits(normalize(vec3(-0.8, 0.5, -0.3)))); vec3 sk = 0.55 * up_ + 0.45 * side_; sk = mix(sk, vec3(dot(sk, vec3(0.2126, 0.7152, 0.0722))), 0.75);
	sun_ = step(0.0, L.y) * water_sun_lux * vec3(1.0, 0.95, 0.86) / PI; sky_ = sk * mix(3.0, 2.3, clear_); low_ = sk * mix(vec3(0.92, 1.05, 1.06), vec3(1.30, 1.42, 1.42), clear_); white_ = mix(vec3(0.94, 0.955, 0.95), vec3(1.0, 0.975, 0.92), clear_); soft_ = mix(0.45, 0.66, clear_);      // (white water sends light on from drop to drop: in the shade of a sunny day it is a pale blue white, never stone)
}
void fragment() {
	float age = q_.z, c = q_.w; vec2 q = q_.xy; vec3 V = normalize(at_ - CAMERA_POSITION_WORLD), n = normalize(n_), L = normalize(water_sun_air);
	// threads: drawn out along the way it was thrown, the longer the older. Three sizes of the same tile
	vec4 t1 = texture(grain, vec2(q.x / 9.0, q.y / 20.48 + 0.05 * c)), t2 = texture(grain, vec2(q.x / 2.6 + 0.07 * c, q.y / 8.0 + 0.3)), t3 = texture(grain, vec2(q.x / 0.75 + 0.11 * c, q.y / 3.2 + 0.7));
	// (young water is drawn out in threads; once it is in the air it gathers in clots, round as cloud. All threads, its rim was a row of needles)
	// (drawn out along its way a painted clot becomes a hair: the finer paint comes in as the sheet stretches, so a clot stays a clot)
	float o_ = clamp(log2(max(k_, 1.0)), 0.0, 4.0), o0 = exp2(floor(o_)), ow = smoothstep(0.0, 1.0, fract(o_)); vec2 qa = vec2(q.x, q.y * o0), qb = vec2(q.x, q.y * o0 * 2.0);
	vec4 u1 = mix(texture(grain, vec2(qa.x / 7.0 + 0.4, qa.y / 8.0 + 0.06 * c)), texture(grain, vec2(qb.x / 7.0 + 0.4, qb.y / 8.0 + 0.06 * c)), ow), u2 = mix(texture(grain, vec2(qa.x / 2.1 + 0.05 * c, qa.y / 2.56)), texture(grain, vec2(qb.x / 2.1 + 0.05 * c, qb.y / 2.56)), ow); float clot = smoothstep(0.12, 0.65, age);
	float f = mix(0.42 * t1.r + 0.36 * t2.r + 0.22 * t3.r, 0.52 * u1.r + 0.48 * u2.r, clot), fill = 1.0 - exp(-w_.x / mix(0.045, 0.010, rail_)), old = smoothstep(0.25, 2.2, age);
	float out_ = abs(c), rim = 1.0 - smoothstep(0.35, 1.0, w_.y), gone = smoothstep(0.45, 1.75, age), need = 0.06 + 0.80 * gone + 0.30 * out_ + 0.62 * rim + 0.75 * (1.0 - fill);      // (gone: it has flown long enough to be drops and mist; those are SprayParcels'. Kept whole it stood there as peaks of ice)
	float a = smoothstep(need, need + mix(0.22, 0.55, max(out_, old)), f + 0.10) * mix(0.80, 0.42, out_) * mix(0.22, 1.0, fill) * w_.z * w_.w * smoothstep(0.0, 0.25, w_.y) * mix(1.0, smoothstep(0.0, 0.45, abs(dot(n, V))), smoothstep(0.15, 0.7, age) * (1.0 - 0.6 * rail_));      // (seen edge on, along the top of its arch, it is thin breath and not a cut edge)
	float white = clamp(smoothstep(0.02, 0.24, age + 0.22 * (f - 0.5) + 0.12 * rail_) + 0.5 * out_ + 0.7 * rim, 0.0, 1.0);
	// its own bumps, and the light: sun from in front, sun through it, the sky over it, the dark sea under it
	vec3 tx = normalize(dFdx(at_)), ty = normalize(cross(n, tx)); n = dot(n, V) > 0.0 ? -n : n; vec2 b = mix(0.9 * (t1.ba - 0.5) + 1.1 * (t2.ba - 0.5), 1.2 * (u1.ba - 0.5) + 1.5 * (u2.ba - 0.5), clot) + 0.8 * (1.0 - clot) * (t3.ba - 0.5); vec3 m = normalize(n + b.x * tx + b.y * ty);
	float nl = dot(m, L), front = max(0.75 * nl + 0.25, 0.0), thru = max(-nl, 0.0) * 0.60 + 0.18 * pow(max(dot(V, L), 0.0), 6.0), up = 0.5 + 0.5 * m.y, heads = mix(soft_, 1.20, smoothstep(0.14, 0.80, mix(0.45 * t1.r + 0.55 * t2.r, 0.45 * u1.r + 0.35 * u2.r + 0.20 * u2.g, clot))) * mix(0.72, 1.06, 0.5 + 0.5 * c);      // (bright heads, dark hollows between them, and what lies inside is darker than what lies outside)
	vec3 lit = sun_ * (0.75 * front + thru) + mix(low_, sky_, smoothstep(0.0, 0.85, up)); vec3 foam_ = lit * white_ * heads;
	vec3 R = reflect(V, m); float fr = 0.02 + 0.6 * pow(1.0 - abs(dot(V, m)), 5.0); vec3 glass = vec3(0.05, 0.30, 0.26) * (sky_ * 0.9 + sun_ * (0.35 * front + 1.4 * thru)) + fr * sky_dome_nits(normalize(vec3(R.x, abs(R.y) + 0.05, R.z)));
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r; if (d > 1e-7) { vec4 e = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0); a *= smoothstep(-0.01, 0.01 + 0.5 * smoothstep(0.35, 1.2, age), -e.z / e.w + (VIEW_MATRIX * vec4(at_, 1.0)).z); }      // (old spray goes over softly into what it blows against; young water lies on the plate)
	ALBEDO = mix(glass, foam_, white) * water_exposure; ALPHA = clamp(a, 0.0, 1.0);
}
