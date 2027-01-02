// THE SHIP'S MAP ON THE LEFT DISPLAY (29 Dec 2026, thread "Design and build the ships"). Gary: "Good to have the older world map / minimap too in the left display, as the primary feed"; "What makes a good minimap ? Refine."; "Minimap tracks positions of other ships and companion."
// One glance answers three questions: what the ground is like where the glass does not show it, where Atlas and the other ships are, which way leads out. Ahead is up; the ship stands low in it, so most of the map is what comes next.
// Blue = she goes over it, paler the nearer it comes to her keel; amber = it stands as high as the ship. White = what is not ground. Dark = nobody has been there. No words, no grid, no way drawn in: the sea is what she looks at.
// Prior work: our own first map (look/sub_sea_map.gdshader of 26 Dec, taken out with this one) and Thalassa v20.19 src/style/cockpit-mfd.js, terrain scan. Kept: ahead is up, warm for what stands as high as the keel with a bright line round it, friends that wait at the rim. Changed: the
// real tops of rock and coral instead of a cell every 1.25 m, a ground that is lit like a relief, and it remembers.
uniform sampler2D known : repeat_enable, filter_linear;      // look/ship_map_keep.gdshader
uniform sampler2D felt : repeat_enable, filter_nearest;      // what the ship felt with rays (cockpit.gd): under a roof the ground itself
uniform vec3 map_at; uniform float map_yaw = 0.0;
uniform float map_scale = 250.0;      // m of sea on a metre of glass
uniform float map_keel = 0.0;      // world y of the lowest part of the hull
uniform float map_ping = -1.0;      // m the sonar's ring has gone
uniform float map_open = 1.0; uniform float map_rich = 1.0;      // (how much stronger its colours are made: at dusk the whole picture loses colour, a light one looks straight into does not)
uniform vec4 map_marks[8];      // on the glass from its middle: x, y (m), which way it looks (rad, 0 = up), what: 1 Atlas, 2 a ship, 3 a way out, 4 something alive the sonar met; 0 none
uniform vec3 map_way[30];      // the way it came and the way it is turning: x, y on the glass, how much of it is seen; behind the ship first
const vec2 MAP_SHIP = vec2(0.0, -0.040);      // m: where the ship stands on the glass
const float MAP_SPAN = 256.0;
vec4 map_read(vec2 p) {      // a soft curve through the dots: r = world y times g, g = how well it is known
	vec2 t = p / MAP_SPAN * 512.0 - 0.5, i = floor(t), f = t - i, a = 1.0 - f; vec2 w0 = a * a * a / 6.0, w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0, w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3, g0 = w0 + w1, g1 = w2 + w3;
	vec2 u0 = (i - 0.5 + w1 / g0) / 512.0, u1 = (i + 1.5 + w3 / g1) / 512.0;
	return g0.y * (g0.x * textureLod(known, u0, 0.0) + g1.x * textureLod(known, vec2(u1.x, u0.y), 0.0)) + g1.y * (g0.x * textureLod(known, vec2(u0.x, u1.y), 0.0) + g1.x * textureLod(known, u1, 0.0));
}
float map_felt(vec2 p) { vec2 u = p / 80.0 * 64.0 - 0.5; ivec2 i = ivec2(floor(u)); float h = -1000.0; for (int k = 0; k < 4; k++) h = max(h, texelFetch(felt, ivec2(mod(vec2(i + ivec2(k & 1, k >> 1)), 64.0)), 0).r); return h; }
varying flat float map_roof;      // 1 = she is under a roof herself: from above one sees only that, so there the map shows the ground the ship felt
float map_under() { vec4 q = map_read(map_at.xz); return q.g > 0.5 && q.r / q.g > map_at.y + 1.6 ? 1.0 : 0.0; }
vec2 map_ground(vec2 p) {      // world y, how well it is known
	vec4 q = map_read(p); float h = q.r / max(q.g, 1e-3);
	if (map_roof > 0.5 && h > map_at.y + 1.6 && all(lessThan(abs(p - map_at.xz), vec2(38.0)))) { float low = map_felt(p); if (low > -900.0 && low < h - 2.5) h = low; }
	return vec2(h, q.g);
}
// the ground beside a place. What nobody has seen has no height: there it counts as level, or the edge of what is known stands there like a cliff with a bright amber line round it (2 Jan 2027)
float map_by(vec2 p, vec2 g) { vec2 o = map_ground(p); return mix(g.x, o.x, smoothstep(0.02, 0.10, o.y)); }
float map_seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float map_tri(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a, e1 = c - b, e2 = a - c, v0 = p - a, v1 = p - b, v2 = p - c; float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 q0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0), q1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0), q2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))), vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x))); return -sqrt(d.x) * sign(d.y);
}
// the signs, each a shape of its own, one unit = its half height; below 0 = inside
float map_arrow(vec2 p) { p.x = abs(p.x); return map_tri(p, vec2(0.0, 0.92), vec2(0.70, -0.80), vec2(-0.05, -0.38)) - 0.08; }
float map_atlas(vec2 p) { p.x = abs(p.x); float eye = max(length(p) - 0.46, 0.20 - length(p)); float wing = min(map_seg(p, vec2(0.60, 0.50), vec2(0.86, 0.06)), map_seg(p, vec2(0.86, 0.06), vec2(0.80, -0.66))) - 0.13; return min(min(eye, wing), length(p) - 0.10); }
float map_ship(vec2 p) { p.x = abs(p.x); float ball = length(p - vec2(0.0, 0.42)) - 0.44, body = map_seg(p, vec2(0.0, 0.20), vec2(0.0, -0.62)) - mix(0.26, 0.12, clamp(0.3 - p.y, 0.0, 1.0)); return min(min(ball, body), min(map_seg(p, vec2(0.58, 0.30), vec2(0.58, -0.18)) - 0.14, map_seg(p, vec2(0.0, -0.66), vec2(0.42, -0.92)) - 0.10)); }
float map_door(vec2 p) { p.y += 0.20; p.x = abs(p.x); float arch = p.y > 0.0 ? abs(length(p) - 0.62) - 0.17 : max(abs(p.x - 0.62) - 0.17, -p.y - 0.62); return arch; }
vec2 map_turn(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
vec3 ship_map(vec2 p) {      // p: m on the glass from its middle, y up. Gives light, linear
	float px = max(fwidth(p.x) + fwidth(p.y), 1e-6) * 0.6, cs = cos(map_yaw), sn = sin(map_yaw); vec2 q = (p - MAP_SHIP) * map_scale, w = map_at.xz + vec2(cs * q.x - sn * q.y, -sn * q.x - cs * q.y);
	const float STEP_ = 1.0; vec2 g = map_ground(w); vec4 b = vec4(map_by(w + vec2(STEP_, 0.0), g), map_by(w - vec2(STEP_, 0.0), g), map_by(w + vec2(0.0, STEP_), g), map_by(w - vec2(0.0, STEP_), g)); float hx = b.x - b.y, hz = b.z - b.w; vec2 up = vec2(cs * hx - sn * hz, -sn * hx - cs * hz) / (2.0 * STEP_);      // how it rises to the right and ahead
	float under = map_keel - g.x, mean = map_keel - 0.2 * (g.x + b.x + b.y + b.z + b.w), lit = dot(normalize(vec3(-up * 1.15, 1.0)), normalize(vec3(-0.55, 0.60, 0.75))), sw = map_scale * px;      // lit from the upper left, as every relief map is
	vec3 sea = mix(vec3(0.090, 0.330, 0.560), vec3(0.006, 0.045, 0.110), pow(clamp(under / 11.0, 0.0, 1.0), 0.60)), rock = mix(vec3(0.560, 0.235, 0.040), vec3(0.900, 0.480, 0.140), clamp(-under / 5.0, 0.0, 1.0));
	float over = smoothstep(0.45, -0.15, mean), slope = max(length(up), 0.35), rim = 1.0 - smoothstep(0.4, 1.5, abs(mean - 0.10) / slope / sw);      // (from the mean of five places: a flat top right at the height of the keel is one piece of amber, not crumbs)
	const vec3 SHORE = vec3(0.60, 0.42, 0.22); vec3 c = (over < 0.5 ? mix(sea, SHORE, over * 2.0) : mix(SHORE, rock, over * 2.0 - 1.0)) * (0.30 + 1.05 * clamp(lit, 0.0, 1.0)); float l = abs(fract(under / 2.0) - 0.5); l = (0.5 - l) * 2.0 / slope / sw; c += vec3(0.030, 0.085, 0.120) * (1.0 - smoothstep(0.4, 1.4, l)) * (1.0 - over) * smoothstep(0.30, 0.6, length(up));
	c = mix(c, vec3(1.0, 0.72, 0.32), rim * smoothstep(0.30, 0.55, length(up)));
	c = mix(vec3(0.0016, 0.0060, 0.0110), c, smoothstep(0.03, 0.92, g.y));      // nobody has been there: it goes dark softly, as a lamp's light ends
	float far = length(q), front = map_open < 1.0 ? map_open * map_open * 90.0 : 1e4; c *= 1.0 - smoothstep(front - 5.0, front, far);      // it opens from the ship outward, behind one bright line
	if (map_open < 1.0) { float s = (far - front + 1.2) / map_scale; c += vec3(0.40, 0.80, 1.00) * (exp(-s * s / 1.6e-6) * 0.95 + 0.16 * exp(s / 0.012) * step(s, 0.0)) * smoothstep(0.0, 0.12, map_open) * (1.0 - smoothstep(0.62, 0.90, map_open)); }
	if (map_ping >= 0.0) { float s = far - map_ping; c += vec3(0.30, 0.85, 0.62) * exp(-s * s / 1.2) * (1.0 - map_ping / 62.0) + vec3(0.02, 0.10, 0.09) * smoothstep(-16.0, 0.0, s) * step(s, 0.0); }
	c = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, map_rich), vec3(0.0)); float dots = 0.0, dark = 0.0; for (int i = 0; i < 30; i++) { if (map_way[i].z == 0.0) continue; float r = map_way[i].z > 0.0 ? 0.0013 : 0.0021, d = length(p - map_way[i].xy) - r; dots = max(dots, abs(map_way[i].z) * (1.0 - smoothstep(-px, px, d))); dark = max(dark, abs(map_way[i].z) * (1.0 - smoothstep(0.0, 0.0020, d))); }
	c = mix(c * (1.0 - 0.5 * dark), vec3(0.90, 0.97, 1.0), dots);
	for (int i = 0; i < 8; i++) {
		int k = int(map_marks[i].w + 0.5); if (k == 0 || length(map_marks[i].xy - MAP_SHIP) * map_scale > front) continue;
		vec2 m = map_turn(p - map_marks[i].xy, map_marks[i].z); float s = k == 4 ? 0.0046 : 0.0145; if (length(m) > s * 2.2) continue; vec2 u = m / s;
		float d = (k == 1 ? map_atlas(u) : k == 2 ? map_ship(u) : k == 3 ? map_door(u) : length(u) - 1.0) * s; c *= mix(1.0, 0.10, 1.0 - smoothstep(0.0, 0.0050, d)); c = mix(c, k == 4 ? vec3(0.42, 1.0, 0.50) : vec3(1.0, 0.98, 0.92), 1.0 - smoothstep(-px, px, d));
	}
	float me = map_arrow((p - MAP_SHIP) / 0.0150) * 0.0150; c *= mix(1.0, 0.10, 1.0 - smoothstep(0.0, 0.0055, me)); return mix(c, vec3(1.0), 1.0 - smoothstep(-px, px, me));
}
