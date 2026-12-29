#ifndef WHITE_WATER_INC
#define WHITE_WATER_INC
// White water 0.1.0 (29 Dec 2026): a recorded event of moving water (tools/white_water/flip.cpp: a breaking wave that really fell over) played back on the sea. The record is a displacement of the still surface, as the
// sea's own waves are, so the same mesh maths, the same water and the same light draw it; it may fold over itself, which no sum of waves can.
// Two programs of look/sea_top use this: WHITE_WATER = the event's own fine mesh; WHITE_HOLE = the sea round it, which makes room.
const int WW_MAX = 12;
global uniform mat4 ww_a;      // the first four events' places: island x, y of the middle, heading (cos, sin); a column each
global uniform mat4 ww_b;
global uniform mat4 ww_c;
global uniform mat4 ww_a2;     // length m, width m, how much it is there (0..1), 1 = in use
global uniform mat4 ww_b2;
global uniform mat4 ww_c2;
float ww_window(vec2 uv, float there) {      // 1 where the event owns the water, 0 at its rim
	vec2 e = min(uv, 1.0 - uv); return there * smoothstep(0.03, 0.22, e.x) * smoothstep(0.03, 0.30, e.y);
}
vec2 ww_uv(vec2 X, vec4 at, vec4 sz) { vec2 d = X - at.xy; return vec2(d.x * at.z + d.y * at.w, -d.x * at.w + d.y * at.z) / sz.xy + 0.5; }
bool ww_taken(vec2 X) {      // does an event draw the sea here?
	for (int i = 0; i < WW_MAX; i++) {
		vec4 at = i < 4 ? ww_a[i] : (i < 8 ? ww_b[i - 4] : ww_c[i - 8]), sz = i < 4 ? ww_a2[i] : (i < 8 ? ww_b2[i - 4] : ww_c2[i - 8]); if (sz.w < 0.5) continue;
		vec2 uv = ww_uv(X, at, sz); if (min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)) > 0.0 && sz.z > 0.0 && min(uv.x, uv.y) > 0.022 && max(uv.x, uv.y) < 0.978) return true;      // (the event's own sheet goes on under it for another .016 of its width, lying as the sea lies: so no gap can open between the two)
	}
	return false;
}
#ifdef WHITE_WATER
uniform sampler2DArray ww_rec : filter_linear, repeat_disable;      // along, height (m), foam; a layer a picture
uniform sampler2DArray ww_ride : filter_linear, repeat_disable;     // which water lies there: two shifts of the foam's pattern (m, along and across), that take turns (tools/white_water/record.cpp)
uniform float ww_turns = 14.0;               // pictures one of them lasts
uniform vec4 ww_dim;                        // the record's length and width m, how many pictures, texels along
uniform vec4 ww_at;                         // island x, y of its middle, heading cos, sin
uniform vec4 ww_run;                        // the picture now (with its fraction), how many times larger than life, how much it is there, texels across
varying vec2 ww_p;
float ww_open(vec2 uv) { float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); return mix(textureLod(ww_rec, vec3(uv, a), 0.0).w, textureLod(ww_rec, vec3(uv, a + 1.0), 0.0).w, f - a); }      // how much of the sky it sees
vec3 ww_tap(vec2 uv) { float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); return mix(textureLod(ww_rec, vec3(uv, a), 0.0).xyz, textureLod(ww_rec, vec3(uv, a + 1.0), 0.0).xyz, f - a) * vec3(ww_run.yy, 1.0); }
vec4 ww_shift(vec2 uv, out float first) {      // the two shifts here, life size, and how much of the first is shown. Each starts afresh while the other is seen
	float f = clamp(ww_run.x, 0.0, ww_dim.z - 1.001), a = floor(f); first = smoothstep(0.22, 0.78, 1.0 - abs(2.0 * fract(f / ww_turns) - 1.0));
	return mix(textureLod(ww_ride, vec3(uv, a), 0.0), textureLod(ww_ride, vec3(uv, a + 1.0), 0.0), f - a) * ww_run.y;
}
vec2 ww_turn(vec2 l) { return vec2(l.x * ww_at.z - l.y * ww_at.w, l.x * ww_at.w + l.y * ww_at.z); }
vec3 ww_long(vec2 X) {      // the great waves alone (over some 50 m): what the event rides on
	vec3 D = vec3(0.0); for (int k = 0; k < 4; k++) D += 0.25 * textureLod(sea_disp, vec3((X + (vec2(float(k & 1), float(k >> 1)) - 0.5) * 15.6) / sea_patch.x, 0.0), 4.0).xyz; return D;
}
vec3 ww_vertex(vec2 uv, vec3 cam, float surf, float w_, float nq_, out vec2 still) {
	vec2 sz = ww_dim.xy * ww_run.y, l = (uv - 0.5) * sz; still = ww_at.xy + ww_turn(l);
	// at its rim it reads the waves as coarsely as the sea's own mesh does there: read finer, the two stood up to 2 m apart and a black gap ran round the event
	vec2 gi, odd; float dl, m; sea_grid(still - round(cam.xy / SEA_SNAP) * SEA_SNAP, nq_, gi, odd, dl, m); float de = mix(max(dl * (1.0 + m), SEA_D0), max(sz.x / 256.0, SEA_D0), smoothstep(0.03, 0.4, w_));
	vec3 F = sea_disp_at(still, de), r = ww_tap(uv); vec3 all_ = textureLod(sea_disp, vec3(still / sea_patch.x, 0.0), 0.0).xyz;
	vec3 D = mix(F, ww_long(still) + 0.55 * (F - all_) + vec3(ww_turn(vec2(r.x, 0.0)), r.y), w_);
	vec2 er = min(uv, 1.0 - uv); D.z += 0.10 * de * (1.0 - smoothstep(0.006, 0.030, min(er.x, er.y)));      // (its last hand's width lies a little over the sea: lower than the sea's cut edge, one looked in under that edge, a thin black line along the crest)
	vec3 w = vec3(still + D.xy, surf + D.z); vec2 cv = w.xy - cam.xy; w.z -= dot(cv, cv) / (2.0 * SEA_CURVE_M) * sea_bends(cam.z - surf); return w;
}
vec3 ww_normal(out float foam, out float high) {      // of the recorded sheet, island frame; it may look down
	vec2 e = vec2(1.0 / ww_dim.w, 1.0 / ww_run.w), sz = ww_dim.xy * ww_run.y; vec3 c = ww_tap(ww_p), a = ww_tap(ww_p + vec2(e.x, 0.0)), b = ww_tap(ww_p - vec2(e.x, 0.0)), g = ww_tap(ww_p + vec2(0.0, e.y)), h = ww_tap(ww_p - vec2(0.0, e.y));
	vec3 pu = vec3(2.0 * e.x * sz.x + (a.x - b.x), 0.0, a.y - b.y), pv = vec3(g.x - h.x, 2.0 * e.y * sz.y, g.y - h.y), n = normalize(cross(pu, pv)); foam = c.z; high = c.y / ww_run.y;
	return vec3(ww_turn(n.xy), n.z);
}
#endif
#endif
