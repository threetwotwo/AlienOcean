// The ground in the right display: where each of its points lies (28 Dec 2026, thread "Design and build the ships"). Shared by the picture (look/small_sea.gdshader) and the pass before it that only says how near the ground is
// (look/small_sea_front.gdshader), so that of the see-through light one sees the front and not every hill behind it.
global uniform sampler2D water_floor_height : filter_linear;
global uniform sampler2D water_floor_albedo : filter_linear;
global uniform vec4 water_floor_org;
uniform sampler2D heights : repeat_enable, filter_nearest;      // what the ship felt: world y, one cell a texel, wrapped round the world
uniform float span = 80.0;
uniform vec3 at;      // where the ship is
uniform float turned = 0.0;      // its heading, rad
uniform float range = 14.0;      // m from the ship to where the ground ends
uniform float wide = 0.24;      // m from the small ship to where the ground ends
uniform float cells = 96.0;
uniform mat4 pane; uniform vec3 stage = vec3(0.205, 0.114, 0.122);      // the world seen in the display's own axes (right, up, to her eye); half as wide, half as high, how deep
uniform vec4 say = vec4(0.12, 0.07, 0.07, 0.03); uniform float said = 0.0;      // where the metres stand on the stage (middle, half its size) and whether they do: the ground leaves them free
uniform float sonar = -1.0;      // m its ring has gone
uniform float glow = 0.0; uniform float open = 1.0;
varying vec3 small_; varying vec3 up_; varying vec3 w_; varying vec3 tone;
// how much of the light stands here: all of it on the stage, nothing beyond its edges, a hand's breadth out of it toward her
float on_stage(vec3 w) { vec3 q = (pane * vec4(w, 1.0)).xyz; vec2 e = abs(q.xy) - stage.xy + 0.052; float d = length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0) - 0.052; float free = 1.0 - said * (1.0 - smoothstep(0.0, 0.026, length(max(abs(q.xy - say.xy) - say.zw, vec2(0.0))))); return free * clamp((-0.003 - d) / 0.026, 0.0, 1.0) * smoothstep(0.055, 0.010, q.z) * smoothstep(0.003, 0.022, q.z + stage.z); }
float felt(vec2 p) {      // the highest of the four cells round p: only where all of them lie low is there room under a roof
	vec2 u = p / span * 64.0 - 0.5; ivec2 i = ivec2(floor(u)); float h = -1000.0;
	for (int k = 0; k < 4; k++) h = max(h, texelFetch(heights, ivec2(mod(vec2(i + ivec2(k & 1, k >> 1)), 64.0)), 0).r); return h;
}
float top(vec2 p, float e) {
	float low = felt(p); if (water_floor_org.w < 0.5) return low;
	vec2 uv = (p - water_floor_org.xy) / water_floor_org.z + 0.5; float s = 0.0, n = 0.0;
	for (int k = 0; k < 4; k++) { vec4 h = textureLod(water_floor_height, uv + (vec2(float(k & 1), float(k >> 1)) - 0.5) * e / water_floor_org.z, 0.0); if (h.a > 0.5) { s += h.r / max(h.g, 1e-4); n += 1.0; } }
	if (n < 0.5 || any(greaterThan(abs(uv - 0.5), vec2(0.5)))) return low;
	float h = s / n; return h > at.y + 2.5 && low > -900.0 && low < h - 2.5 ? low : h;
}
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec2 g = UV * cells; float cell = 2.0 * range / cells; vec2 p = (floor(at.xz / cell) + g - cells * 0.5) * cell;      // its points stay on the ground while the ship goes over it, or the ground would shimmer
	float h = max(top(p, cell), at.y - 80.0); float hx = top(p + vec2(cell, 0.0), cell), hz = top(p + vec2(0.0, cell), cell);
	up_ = normalize(vec3(h - hx, cell, h - hz)); w_ = vec3(p.x, h, p.y); small_ = (w_ - at) / range; VERTEX = c + small_ * wide;
	vec4 a = textureLod(water_floor_albedo, (p - water_floor_org.xy) / water_floor_org.z + 0.5, 0.0); tone = a.a > 0.5 && water_floor_org.w > 0.5 ? a.rgb / max(max(a.r, max(a.g, a.b)), 1e-5) : vec3(1.0);
}
