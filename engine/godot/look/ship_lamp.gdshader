// THE SHIP'S LAMP, LOOKED INTO (29 Dec 2026, ship's cabin and lamps thread; Gary: "Ship flashlight can use an upgrade. Now they are flat circles"). Before (26 to 28 Dec): seven discs painted on one flat pane.
// Now a thick domed glass, and behind it a dark plate with seven deep cups of bright metal, each pressed in facets like a real reflector, with a small round light at its bottom. The model has the glass and its rings (tools/small_sub/gear.py front);
// what lies behind the glass is found by following each line of sight in: plate, cup, light, and where the metal throws it on to. So the cups are truly hollow: their near walls hide their bottoms from the side, and the sky, the sand and the light stand in the facets
// where they would. It costs no triangles, has true edges at any distance, and only the few dots of the glass pay for it.
// Off: metal and glass in the sea's own light, a small yellow light at the bottom. On: the light burns, and its picture fills the facets warm. They start orange and go out orange, and the lights slide in their cups (core/m09_vessel/ship_lamps.gd heat, focus).
// Unshaded = in the camera's units.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_fill_read.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
uniform float lit = 0.0; uniform float heat = 0.0; uniform float focus = 0.4;
const float R = 0.1672; const float FRONT = -0.341; const float AXLE = 1.80; const float AXLE_Y = -0.30;      // m: the glass, where its rim stands before the axle; where the axle stands in the ship (far off the lamps are one piece with the hull)
const float PLATE = 0.020; const float RING = 0.0985; const float CUP = 0.0430; const float DEEP = 0.050; const float BULB = 0.0095; const float LIP = 0.0036;      // m: how far the plate lies behind the glass's rim, where the six stand, how wide and deep a cup, its light, its bright lip
const float PETALS = 14.0;      // facets round a cup
varying vec3 at; varying vec3 eye;
void vertex() { vec3 o = abs(VERTEX.x) > 1.0 ? vec3(sign(VERTEX.x) * AXLE, AXLE_Y, 0.0) : vec3(0.0); at = VERTEX - o - vec3(0.0, 0.0, FRONT); eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - o - vec3(0.0, 0.0, FRONT); vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(w); }      // (the sea bends it as it bends the hull: seen from the air the lamp hung loose below its engine)
// the sea as polished metal mirrors it: the bright round window overhead, blue level water, pale sand below
vec3 sea(vec3 r, float z, float rough) {
	float win = smoothstep(0.66 - rough, 0.66 + rough, r.y), lo = smoothstep(0.05, 0.6, -r.y);
	return w_fill_at(z, 0.5 + 0.5 * r.y) * water_exposure * (0.6 + 4.5 * win) * mix(mix(vec3(0.42, 0.80, 0.95), vec3(1.0), win), vec3(0.80, 0.72, 0.58), lo);
}
void fragment() {
	mat3 out_ = mat3(MODEL_MATRIX); vec3 v = normalize(at - eye); float px = length(at - eye) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(v.z, 0.25);      // m a dot of the picture covers here
	float z = max(water_y - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y, 0.0);
	vec3 n = normalize(transpose(out_) * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); float nv = clamp(-dot(n, v), 0.0, 1.0);
	vec3 warm = mix(vec3(1.0, 0.30, 0.03), vec3(1.0, 0.66, 0.32), smoothstep(0.3, 1.0, heat)); float glow = max(lit, 0.10 * smoothstep(0.05, 0.45, heat));      // a wire glows before it lights anything
	vec3 soft = w_fill_at(z, 0.75) * water_exposure;
	// through the glass: it bends the way in a little toward its middle. In here -z is out of the lamp, +z into it
	vec3 d = normalize(mix(v, -n, 0.22)); d.z = max(d.z, 0.12); d = normalize(d); vec3 p = at + d * max((PLATE - at.z) / d.z, 0.0); float r = length(p.xy);
	float a = atan(p.y, p.x), six = round(a / (TAU / 6.0)) * (TAU / 6.0); vec2 mid = RING * vec2(cos(six), sin(six)); if (r < length(p.xy - mid)) mid = vec2(0.0);
	vec2 q = p.xy - mid; float c = length(q);
	// the plate: dark, satin, lit a little by what the cups spill; darker toward the glass's rim, where the housing shades it
	float open = 0.35 + 0.65 * smoothstep(0.0, 0.05, R - r);
	vec3 col = soft * vec3(0.050, 0.060, 0.068) * open * (0.8 + 0.5 * p.y / R) + warm * glow * 0.10 * exp(-max(c - CUP, 0.0) / 0.012) * open;
	// the housing's wall between glass and plate
	col = mix(col, soft * vec3(0.022, 0.028, 0.034) * (1.0 - 0.6 * p.y / R), smoothstep(-px, px, r - R * 0.985));
	// each cup's bright lip, turned round: it leans out of the cup inside and over the plate outside
	vec2 o = q / max(c, 1e-4); float lean = clamp((c - CUP - LIP * 0.5) / (LIP * 0.5), -1.0, 1.0); vec3 ln = normalize(vec3(o * lean * 0.9, -1.0)); float lip = smoothstep(-px, px, c - CUP) * smoothstep(-px, px, CUP + LIP - c);
	col = mix(col, sea(normalize(out_ * reflect(d, ln)), z, 0.35) * vec3(0.52, 0.56, 0.58) * open + warm * glow * 0.45 * smoothstep(0.4, -1.0, lean), lip);
	if (c < CUP + px) {
		// the cup: depth = DEEP (1 - (c / CUP)^2). Where the line of sight meets it
		float k = DEEP / (CUP * CUP), A = k * dot(d.xy, d.xy), B = 2.0 * k * dot(q, d.xy) + d.z, C = k * dot(q, q) - DEEP; float t = A < 1e-5 ? -C / B : (-B + sqrt(max(B * B - 4.0 * A * C, 0.0))) / (2.0 * A);
		vec3 h = vec3(q + d.xy * t, d.z * t); float hc = length(h.xy), deep = h.z / DEEP;
		// its facets: petals round it, in three rows; each is a small pillow
		float turn = hc / CUP > 0.68 ? 0.0 : hc / CUP > 0.40 ? 0.5 : 0.0; float row = hc / CUP > 0.68 ? 0.84 : hc / CUP > 0.40 ? 0.54 : 0.26; float u = atan(h.y, h.x) / TAU * PETALS + turn; float seen = clamp(0.006 / max(px, 1e-5) - 0.5, 0.0, 1.0);
		float ang = (floor(u) + 0.5 - turn) / PETALS * TAU, off = fract(u) - 0.5; ang = mix(atan(h.y, h.x), ang + off * TAU / PETALS * 1.9, seen); float rc = mix(hc, row * CUP + (hc - row * CUP) * 1.7, seen);
		vec3 fn = normalize(vec3(-2.0 * k * rc * vec2(cos(ang), sin(ang)), -1.0)); vec3 m = reflect(d, fn);
		vec3 bulb = vec3(0.0, 0.0, DEEP * mix(0.74, 0.60, focus)); vec3 w = bulb - h; float near = max(dot(w, m), 0.0), miss = length(w - m * near); float hot = exp(-pow(miss / 0.0105, 2.0)) * step(0.0005, near), haze = exp(-miss / 0.020);
		float groove = seen * (1.0 - smoothstep(0.0, 0.09, 0.5 - abs(off))) * 0.35;
		vec3 world = normalize(out_ * m); float free = smoothstep(0.35, -0.55, m.z);      // metal that looks deeper into the cup sees metal
		vec3 cup = sea(world, z, 0.30) * vec3(0.60, 0.63, 0.64) * mix(0.22, 1.0, free) * mix(1.0, 0.42, deep) * (1.0 - groove);
		cup += (vec3(0.80, 0.62, 0.20) * soft * 0.35 + warm * glow * 5.0) * hot + warm * glow * (0.60 * haze + 0.07 + 0.20 * deep) * (1.0 - groove);
		// the light itself, a small clear dome at the bottom
		vec3 e = vec3(q, 0.0) - bulb; float b = dot(e, d), dis = b * b - dot(e, e) + BULB * BULB; float miss_b = sqrt(max(dot(e, e) - b * b, 0.0)); float on_ = smoothstep(px, -px, miss_b - max(BULB, 0.9 * px));      // from afar never less than a dot or two: the points of light are what tells a lamp from a pale disc
		vec3 bn = normalize(e + d * (-b - sqrt(max(dis, 0.0))) + vec3(0.0, 0.0, -1e-4)); vec3 die = soft * vec3(0.95, 0.72, 0.20) * (0.35 + 0.65 * clamp(-dot(bn, d), 0.0, 1.0)) + sea(normalize(out_ * reflect(d, bn)), z, 0.12) * 0.10;
		cup = mix(cup, die + mix(vec3(1.0, 0.34, 0.05), vec3(1.0, 0.74, 0.44), smoothstep(0.35, 1.0, heat)) * 8.0 * glow, on_);
		col = mix(col, cup, smoothstep(px, -px, c - CUP));
	}
	// the glass itself: a breath of sea green, thicker toward its edge; it mirrors the sea weakly, and a thin line of light stands where it is clamped
	float g = length(at.xy) / R, edge = smoothstep(0.90, 1.0, g); col *= mix(vec3(1.0), vec3(0.80, 0.95, 0.92), 0.4 + 0.6 * edge);
	float fres = 0.030 + 0.55 * pow(1.0 - nv, 4.0); vec3 back = normalize(out_ * reflect(v, n)); col = col * (1.0 - fres) + sea(back, z, 0.10) * fres * vec3(0.9, 1.0, 1.0);
	col += soft * vec3(0.45, 0.75, 0.72) * 0.35 * smoothstep(0.045, 0.0, abs(g - 0.955)) + warm * glow * 0.25 * edge;
	ALBEDO = col;
}
