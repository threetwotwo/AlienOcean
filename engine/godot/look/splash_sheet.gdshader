// The thrown sheet 0.1.0 (bubble and splash thread, 28 Dec 2026): the thin skin of water that stands up round what goes in. One instance joins a row to the one before it of the same part (look/splash_events), all round the ring: every
// spot of it flies on its own arc, so it opens, leans and falls by itself. It is clear where it is young and whole; it thins as it is drawn out, opens in holes from the rim down, and what is left are ropes and drops.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, fog_disabled, shadows_disabled, blend_mix;
#include "res://look/splash_events.gdshaderinc"
varying vec4 v_s;                    // round the ring (rad), when it left (s), its age s, how thin 0..1
varying vec3 v_w;
varying flat vec4 v_l;               // the white water's light; how much of it is seen, 0 = not drawn (a ship's, from a ship's length away: single fingers of skin stood there like flames; the lumps carry it, look/splash_mist)
varying flat vec2 v_n;               // the part's number, 1 = a bow wave

vec3 at_row(Row q, float a, float t) {
	float f = sp_finger(a, q); vec3 d = sp_dir(a), v = q.v * 0.40 + q.u * f * (cos(q.rise) * d + vec3(0.0, sin(q.rise), 0.0)); return sp_fly(q.at + d * q.r, v, 0.9, t, wind * 0.35);
}
uniform float flown = 0.0;      // 1 = what a ship throws flies as parcels (look/spray_parcels): no clean sheet of it, that is the water of a small body in a laboratory. Metres wide it was a pane of broken glass
void vertex() {
	Row q = row_of(row_no(INSTANCE_ID)); POSITION = vec4(2.0, 2.0, 2.0, 1.0); v_l = vec4(0.0); v_s = vec4(0.0); v_w = vec3(0.0); v_n = vec2(0.0); float t = now - q.t0;
	bool whole = (q.kind < 1.5 || q.kind > 2.5) && !(flown > 0.5 && q.r > 1.0);
	if (whole && CAMERA_POSITION_WORLD.y > q.at.y && q.before >= 0.0 && t >= 0.0 && q.u > 0.0) {
		Row b = row_of(int(q.before)); float tb = now - b.t0, stand = 0.10 + 0.55 * sqrt(q.r); if (t < stand * 1.6 && tb >= t) {
			float a = UV.x * 6.2831853, m = UV.y; vec3 p = mix(at_row(q, a, t), at_row(b, a, tb), m); p.y = max(p.y, q.at.y - 0.05); v_w = p;
			vec3 pq = at_row(q, a, t), pb = at_row(b, a, tb); float drawn = length(pq - pb) / max(0.7 * q.u * (tb - t), 0.012) * (length((p - q.at).xz) + 0.02) / (q.r + 0.02);      // how many times its first width and length: it is that much thinner
			v_s = vec4(a, mix(q.t0, b.t0, m), mix(t, tb, m), max(clamp(mix(t, tb, m) / stand, 0.0, 1.6), 0.28 * (drawn - 1.0))); v_n = vec2(q.who, q.kind > 2.5 && q.kind < 3.5 ? 1.0 : 0.0);
			v_l = vec4(sp_light(normalize(p - CAMERA_POSITION_WORLD), normalize(vec3(cos(a), 0.6, sin(a))), sp_sky()), 1.0 - 0.75 * smoothstep(0.8, 2.2, q.r) * smoothstep(10.0, 45.0, length(p - CAMERA_POSITION_WORLD))); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
		}
	}
}
float vn(vec2 p, uint w) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); uint x = uint(int(i.x) + 4096), y = uint(int(i.y) + 4096);
	return mix(mix(sp_rnd(x * 7919u + y + w, 1u), sp_rnd((x + 1u) * 7919u + y + w, 1u), f.x), mix(sp_rnd(x * 7919u + y + 1u + w, 1u), sp_rnd((x + 1u) * 7919u + y + 1u + w, 1u), f.x), f.y); }
void fragment() {
	if (v_l.a < 0.05 || sp_dry(v_w, 0.0)) discard;
	uint w = uint(v_n.x); vec2 p = vec2(v_s.x * 5.0, v_s.y * 26.0);      // (round it, and along the way it was thrown: ropes run along)
	float holes = 0.55 * vn(p, w) + 0.30 * vn(p * vec2(2.7, 1.9) + 9.0, w + 3u) + 0.15 * vn(p * vec2(6.1, 4.2) + 4.0, w + 8u), thin = v_s.w * (v_n.y > 0.5 ? 1.0 : 1.35);      // (what a dive throws tears sooner than a bow's skin, which is fed all the time)
	float left = holes - mix(-0.05, 0.86, clamp(thin, 0.0, 1.0)); float px = fwidth(left) + 0.012, a = smoothstep(0.0, px * 1.5, left);
	vec2 pg = p * vec2(6.0, 8.5); float beads = 0.6 * vn(pg, w + 31u) + 0.4 * vn(pg * 2.3 + 5.0, w + 32u), gone = mix(-0.25, 0.78, smoothstep(0.30, 1.05, thin)), bs = fwidth(beads) + 0.05;      // what is left of a torn skin is beads of a centimetre on a thread, never a flat piece
	a *= smoothstep(gone - bs, gone + bs, beads); if (a < 0.01) discard;
	vec3 to = normalize(v_w - CAMERA_POSITION_WORLD), n = normalize(cross(dFdx(v_w), dFdy(v_w))); n *= -sign(dot(n, to)); n = normalize(n + 0.5 * vec3(vn(p * 1.7, w + 21u) - 0.5, vn(p * 1.7, w + 22u) - 0.5, vn(p * 1.7, w + 23u) - 0.5));
	float ci = clamp(-dot(n, to), 0.02, 1.0), fr = 0.04 + 0.96 * pow(1.0 - ci, 5.0);
	float lip = 1.0 - smoothstep(0.0, 0.10, left), white = clamp(0.75 * lip + 0.55 * smoothstep(0.35 - 0.30 * v_n.y, 0.9 - 0.45 * v_n.y, thin) + 0.35 * smoothstep(0.55, 0.8, holes), 0.0, 1.0);      // its torn edges are thick and full of air
	vec3 r = reflect(to, n); vec3 sky = sky_dome_nits(vec3(r.x, abs(r.y), r.z)); float sun = pow(max(dot(r, normalize(water_sun_air)), 0.0), 220.0) * water_sun_lux * 0.6 * step(0.0, water_sun_air.y);
	vec3 clear = sky * fr * 2.0 + vec3(sun) * fr + v_l.rgb * vec3(0.30, 0.72, 0.74) * 0.45; float ac = clamp(0.20 + 1.2 * fr, 0.0, 0.8);
	ALBEDO = mix(clear, v_l.rgb * (0.68 + 0.5 * beads), white) * water_exposure; ALPHA = a * v_l.a * mix(0.55 * ac, 0.90, white) * (1.0 - smoothstep(1.0, 1.55, thin)) * smoothstep(0.0, 0.02, v_s.z + 0.01);
}
