// Port view 0.1.0 (sandbox thread, 18 Dec 2026): what an eye in air sees of a thing under water through a flat window
// (an aquarium's acrylic, later Haven's windows, a sub's flat port), built the way the light really goes. The light from a point
// P in the water bends twice (water -> pane -> air) on its way to the eye; the eye sees P along the AIR ray it arrives on.
// So we move the drawn vertex onto that air ray (the per-vertex apparent position) instead of looking up a screen drawn with
// straight rays: the screen-space search it replaces could only approximate a bent ray and broke into sheets, doubled fish
// edges and mirrored blobs (aquarium rounds 2-6; advisor review 18 Dec, R4 "the method is the root").
// Exact for the direction (screen position) of every vertex; the vertex is placed along the air ray at the straight entry
// distance + the TRUE water path z / cos(theta_w), so the depth buffer holds the real water path for the water volume's fog
// (look/water_volume.gdshader with port on skips its own refraction search). Lighting, shadows, caustics and every
// world-position read stay at the true position: only POSITION (clip) moves. Off in the shadow pass (IN_SHADOW_PASS) and
// whenever the eye is not in air in front of the window.
// Needs water_physics.gdshaderinc first (water_box globals). Each enclosed water i: water_box{i}_port = (pane thickness m,
// pane index, on, 0); the window is the box's +z face (adapters/godot/water_volume.gd windows "+z").
// Use at the END of vertex(): PORT_VIEW(world position of VERTEX);
// 0.2.0 (water and light thread, 22 Dec 2026): THE OPEN SEA SEEN FROM THE AIR, the same way. The surface (look/sea_top) marched the bent ray through a screen
// drawn with straight rays. Looking down, that ray lands nearer than the straight one, often below the picture's edge, where the screen holds nothing; the
// straight view stood in there, so a coral head near the lens showed twice, once bent and once straight, with a line across the water between. Now every
// vertex under the sea is drawn on the air ray its light arrives on (a level sea at water_y; the ripples' share is look/sea_top's), nothing is missing.
// Eye a m over the water, point z m under it, R m away: the ray crosses the surface at x, where x + z tan(water angle) = R. Newton from x = R a / (a + z / n):
// 6 steps, under 0.001 degrees for eyes 3 cm to 30 m up, depths to 16 m, R to 3 km (tests/test_sea_view.gd).
// Only for a perspective eye in the air (the sun map's, floor map's and shadow cameras look straight or orthographic: unbent), and WorldRoot's sea_view 1.
// 0.3.0 (29 Dec 2026) THE WATER'S OWN HEIGHT ROUND WHAT FLOATS. The bend was worked out at the still level everywhere. A buoy in a trough stands with its dry side under that level: the side was
// bent as if it lay in the water and drawn too high, a blue gap under it, and its true foot shone through as a red ring. Whatever floats tells how high and how tilted the sea stands round it
// (adapters/godot/sea_touch.gd, the one nearest the eye): there the light bends at that plane, half a body's width on it goes over to the still level, as it does deep under it. Nothing afloat: all as before
global uniform vec4 sea_here;        // x, z of the body's middle, how far its plane reaches (m, 0 = none), how high the sea stands there (m, world)
global uniform vec4 sea_here_tilt;   // xy = how much it rises a metre along x, z; z = 1, less as the body leaves the surface
float sea_level_at(vec3 p) {
	if (sea_here.z <= 0.0) return water_y;
	vec2 d = p.xz - sea_here.xy; float f = sea_here_tilt.z * (1.0 - smoothstep(1.0, 2.0, length(d) / sea_here.z)); if (f <= 0.0) return water_y;
	float up = sea_here.w + dot(sea_here_tilt.xy, d) - water_y;
	return water_y + up * f * (1.0 - smoothstep(sea_here.z, 3.0 * sea_here.z, water_y + up - p.y));
}
global uniform float sea_view;       // 1 = as above, 0 = drawn straight (the eye under water, or no open sea; WorldRoot, AO_SEA_VIEW)
const float SEA_VIEW_EASE = 0.12;    // m: the bend comes in over the eye's first hand's breadth above the water, where the lens is half in a wave
// The water's index of refraction for an eye a m over the level: 1 (no bend) at the water, 1.333 from a hand's breadth up. One number for everything that bends
// here, so the things under water and the surface over them always agree (the bend used to be mixed in for the things alone: 2 cm over the water the surface
// looked up the fully bent place, far below the picture, and drew the picture's last row as streaks).
float sea_n(float a) { return mix(1.0, 1.333, smoothstep(0.0, SEA_VIEW_EASE, a)); }
// how far the far floor goes down with the curved sea (sea_waves SEA_CURVE_M), and a hair more past 30 m (0.09 degrees at most): drawn right at the level sea's
// edge, sand showed as a thin line on the horizon wherever a trough lay there (tests/test_sea_view.gd V4)
// 23 Dec: so near the water the bend squeezes a whole reef top some metres off into one line right under the level horizon, and in a trough that line stood over the
// drawn sea in bright coral colours: it goes down by as much as the lagoon's troughs do (6 cm), less near by, none from 25 cm up
float sea_seen_sink(float R, float over) {   // over = the eye over the level, m (sea_waves sea_bends)
	return R * R / 4.0e5 * smoothstep(0.0, 1.0, over) + 0.0015 * max(R - 30.0, 0.0) + min(0.006 * R, 0.06) * (1.0 - smoothstep(0.1, 0.25, over));
}
vec3 sea_seen(vec3 p, vec3 e) {
	float lv = sea_level_at(p), a = e.y - lv; float z = lv - p.y;
	if (sea_view < 0.5 || a <= 0.0 || z <= 0.0) return p;
	vec2 lat = p.xz - e.xz; float R = length(lat);
	float n = sea_n(a); float nn = n * n;
	float x = R * a / (a + z / n);
	for (int i = 0; i < 6; i++) {
		float h2 = x * x + a * a; float s2 = x * x / h2; float q = max(nn - s2, 1e-9);
		float f = x + z * sqrt(s2 / q) - R;
		x = clamp(x - f / (1.0 + z * nn * a * a / (q * sqrt(q) * h2 * sqrt(h2))), 0.0, R);
	}
	float h = sqrt(x * x + a * a); float cw = sqrt(max(1.0 - x * x / (h * h * nn), 1e-9));
	vec2 u = R > 1e-5 ? lat / R : vec2(0.0);
	vec3 ap = e + vec3(u.x * x, -a, u.y * x) / h * (h + z / cw);   // on the air ray, at the water path's true length: the depth holds the way through the water
	ap.y -= sea_seen_sink(R, a);
	return ap;
}
// ... and back: the true place of what is drawn at ap (60 fps thread, 24 Dec 2026, for a pass that knows a thing only by its depth: look/sun_screen.glsl).
// Along the air ray down to the level, then along the bent ray for the rest of the way. The sink asks for the true R: 4 rounds, under 0.1 mm to 30 m, 5 cm to 100 m
vec3 sea_true(vec3 ap, vec3 e) {
	float lv = sea_level_at(ap), a = e.y - lv;
	if (sea_view < 0.5 || a <= 0.0 || ap.y >= lv) return ap;
	vec2 lat = ap.xz - e.xz; float X = length(lat), n = sea_n(a), R = X, z = 0.0;
	for (int i = 0; i < 4; i++) {
		float y = e.y - ap.y - sea_seen_sink(R, a), l = sqrt(X * X + y * y), s = X / l, h = a * l / max(y, 1e-5), w = max(l - h, 0.0);
		R = s * h + s / n * w; z = w * sqrt(1.0 - s * s / (n * n));
	}
	vec2 p = e.xz + (X > 1e-5 ? lat / X * R : vec2(0.0));
	return vec3(p.x, lv - z, p.y);
}
#ifdef AO_WATER_BOX   // look/water_box.gdshaderinc, by water_physics
global uniform vec4 water_box0_port;
global uniform vec4 water_box1_port;
global uniform vec4 water_box2_port;

// 1-D Newton for s = sin(air angle): a s / sqrt(1 - s^2) + t s / sqrt(ng^2 - s^2) + z s / sqrt(nw^2 - s^2) = R.
// f is increasing and convex in s, so Newton from a start with f > 0 (all the lateral run taken in air) closes in from above
// without overshoot.
float port_sin_air(float a, float t, float z, float R, float ng) {
	const float NW = 1.333;
	if (R < 1e-5) return 0.0;
	float s = clamp(R / sqrt(R * R + a * a), 0.0, 0.9995);
	for (int i = 0; i < 8; i++) {   // 8: exact to < 1 um over eye 0.3-8 m, depth 0-25 m, offset 0-20 m (offline Snell trace, 20,000 cases; 6 left 3.5 mm misses near grazing)
		float s2 = s * s;
		float qa = max(1.0 - s2, 1e-6); float qg = max(ng * ng - s2, 1e-6); float qw = max(NW * NW - s2, 1e-6);
		float f = a * s * inversesqrt(qa) + t * s * inversesqrt(qg) + z * s * inversesqrt(qw) - R;
		float df = a / (qa * sqrt(qa)) + t * ng * ng / (qg * sqrt(qg)) + z * NW * NW / (qw * sqrt(qw));
		s = clamp(s - f / max(df, 1e-6), 0.0, 0.9995);
	}
	return s;
}

// in the box or its own walls, PORT_MARGIN m outside every face: a tank's walls and floor stand ON the box bounds, and a strict
// test left their inner vertices half in, half out, so one triangle mixed bent and straight corners and smeared black wedges
// across the window (first render, 18 Dec). Up to the box top, not the water level (walls rise past the surface); a blade tip
// leaning through the window face is drawn on the face (z clamps to 0), not torn across the gallery. The air above the surface
// is seen from a gallery only through the water, so bending it too costs nothing visible.
const float PORT_MARGIN = 1.0;   // 0.6 still tore one long seagrass blade leaning past a display tank's side (18 Dec)
bool port_in(vec3 p, vec4 mn, vec4 mx) {
	return p.x >= mn.x - PORT_MARGIN && p.x <= mx.x + PORT_MARGIN && p.y >= mn.y - PORT_MARGIN && p.z >= mn.z - PORT_MARGIN && p.z <= mx.z + PORT_MARGIN && p.y <= mx.y + PORT_MARGIN;
}
// the apparent world position of p for an eye at e, or false (p not in a windowed water, or the eye not in air before the pane)
bool port_apparent(vec3 p, vec3 e, out vec3 ap) {
	ap = p;
	vec4 mn; vec4 mx; vec4 po;
	if (water_box0_port.z > 0.5 && water_box0_min.w > 0.5 && port_in(p, water_box0_min, water_box0_max)) { mn = water_box0_min; mx = water_box0_max; po = water_box0_port; }
	else if (water_box1_port.z > 0.5 && water_box1_min.w > 0.5 && port_in(p, water_box1_min, water_box1_max)) { mn = water_box1_min; mx = water_box1_max; po = water_box1_port; }
	else if (water_box2_port.z > 0.5 && water_box2_min.w > 0.5 && port_in(p, water_box2_min, water_box2_max)) { mn = water_box2_min; mx = water_box2_max; po = water_box2_port; }
	else return false;
	float zw = mx.z; float t = po.x;
	float a = e.z - (zw + t);                     // eye to the pane's outer face
	if (a <= 0.01) return false;                  // eye inside the pane, the water or behind it: no port
	float z = max(zw - p.z, 0.0);                 // depth behind the water face
	vec2 lat = p.xy - e.xy; float R = length(lat);
	float s = port_sin_air(a, t, z, R, po.y);
	float ca = sqrt(max(1.0 - s * s, 1e-6));
	float sw = s / 1.333; float cw = sqrt(max(1.0 - sw * sw, 1e-6));
	vec2 u = R > 1e-5 ? lat / R : vec2(0.0);
	vec3 dir = vec3(u * s, -ca);                  // the air ray from the eye
	ap = e + dir * ((a + t) / ca + z / cw);       // straight entry distance to the water face + the true water path
	return true;
}
// POSITION is written on EVERY vertex, not only bent ones: a shader that writes POSITION on some paths leaves it unset on
// the others (Godot does not fall back to its own transform), and those vertices collapse (18 Dec: every object outside a
// windowed tank, and all of them with AO_PORT_GEOM=0 or the eye in the tunnel, vanished). wp must be the FINAL world vertex.
// In the shadow pass the plain transform is right for spot, directional and cube omni shadows (Godot 4 applies normal bias at
// lookup); an omni light in DUAL PARABOLOID shadow mode would get wrong casters (none in the project: omni default is cube).
// The sea mirror's camera (layer 20, adapters/godot/sea_mirror.gd) stands over the level but looks along rays that never leave the water: nothing bends for it, and what
// rises out of the water, between that eye and the level, is laid flat on the level: the water it stands in never shows that spot. Since 24 Dec 2026 (60 fps thread); before,
// every pixel of every material asked for its height and was thrown away above the level (`discard`), which keeps a tile GPU from skipping hidden pixels: 1 to 2 ms on the M1 Pro.
#define PORT_SEEN(wp) vec3 _pv_ap = (wp); if ((CAMERA_VISIBLE_LAYERS & (1u << 19u)) != 0u) { if (water_mirror_on > 0.5) _pv_ap.y = min(_pv_ap.y, water_y + 0.02); } else if (!IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] < 0.5 && !port_apparent((wp), CAMERA_POSITION_WORLD, _pv_ap)) _pv_ap = sea_seen((wp), CAMERA_POSITION_WORLD);
#else   // no tanks: the open sea alone
#define PORT_SEEN(wp) vec3 _pv_ap = (wp); if ((CAMERA_VISIBLE_LAYERS & (1u << 19u)) != 0u) { if (water_mirror_on > 0.5) _pv_ap.y = min(_pv_ap.y, water_y + 0.02); } else if (!IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] < 0.5) _pv_ap = sea_seen((wp), CAMERA_POSITION_WORLD);
#endif
#define PORT_VIEW(wp) { PORT_SEEN(wp) POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(_pv_ap, 1.0)); }
// The same for a thing thinner than a world place can tell apart (25 Dec 2026, close fish thread). A world place 600 m from the origin is known to 0.06 mm, each vertex rounded by itself; a
// fin's two faces lie 0.03 to 0.1 mm apart, so they came through each other in small bricks. Here the vertex goes to the eye in one step, from its own body, and only the bend's move is added.
// VERTEX must be final, wp = MODEL_MATRIX * VERTEX.
#define PORT_VIEW_THIN(wp) { PORT_SEEN(wp) POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + VIEW_MATRIX * vec4(_pv_ap - (wp), 0.0)); }
