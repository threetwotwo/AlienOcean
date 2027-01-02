#version 450
// THE WATER ON A THING'S SKIN 0.2.0 (1 Jan 2027, rain thread; Gary: "We need wet surfaces sim. For water/rain."). adapters/godot/wet_body.gd runs it, look/wet.gdshaderinc draws it.
// A thing stands in a small box of cells (its own axes, so the water goes with it). Cells its skin runs through hold water. Each step:
//   rain falls on what looks into it and has nothing over it; what is under the sea is soaked; a skin holds only a thin film (HOLD), what is more runs along the skin the way a drop would, down the thing as it lies now;
//   at an edge with nothing below it drips off; and the film dries, quickly in wind and where it is thin.
// 0.2.0 (2 Jan, Gary: "half submerged objects should have a dynamic wet film when waves/water touches them"): what the sea has just let go of wears a whole sheet of water. A sheet on a wall runs the faster the thicker it is
//   (Jeffreys 1930: flux = g h^3 / 3 nu), so its top thins first and its edge creeps down after the wave, slower and slower, until the next wave draws it up again.
// Cell: r held water 0..1, g running water, b that sheet, 1 = as the sea leaves it (about half a millimetre), a 1 = skin (so that the smooth read between cells can leave out the empty ones).
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0, rgba16f) uniform readonly image3D was;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image3D now;
layout(set = 0, binding = 2) uniform sampler3D skin;      // rgb = the way the skin looks (0 .. 1), a = skin 0/1
layout(set = 1, binding = 0) uniform sampler2D climb;      // 0.3.0: water that runs over the thing above the sea's own level, out of a real pool (adapters/godot/rock_wash.gd): g = how deep it stands there (m), a = the height of the sea's waves there (m over the still sea)
layout(set = 1, binding = 1) uniform sampler2D hangs;      // r = how high the run-off still hangs on the stone (m over the still sea)
layout(push_constant) uniform Step { vec4 down; vec4 rain; vec4 level; float dt; float dry; float cell; float start; vec4 cu; vec4 cv; vec4 ch; } k;
// cu, cv, ch: from a place in cells to the place in those pictures and to the height over the still sea (m); all nought = there is none
// down: gravity in the box's axes, w = how steady it lies; rain: the way it falls, w = how much (cells' film a second); level: the sea's plane in cells: dot(level.xyz, cell) < level.w is under it
const float SHEET = 0.42;    // m/s, a whole sheet on an upright wall (its flux over its thickness)
const float RUN = 0.22;      // m/s, how fast a sheet of water a few tenths of a millimetre thick runs down an upright wall
void main() {
	ivec3 i = ivec3(gl_GlobalInvocationID), n = imageSize(now); if (any(greaterThanEqual(i, n))) return;
	vec4 s = texelFetch(skin, i, 0); if (s.a < 0.5) { imageStore(now, i, vec4(0.0)); return; }
	vec3 nn = s.rgb * 2.0 - 1.0; float nl = length(nn); nn = nl > 0.05 ? nn / nl : vec3(0.0); vec4 w = k.start > 1.5 ? vec4(1.0, 1.2, 1.0, 1.0) : k.start > 0.5 ? vec4(0.0, 0.0, 0.0, 1.0) : imageLoad(was, i);
	float face = max(-dot(nn, k.rain.xyz), 0.0), open_ = 1.0; vec3 p = vec3(i) + 0.5 + nn * 1.2;
	if (face > 0.0 && k.rain.w > 0.0) for (int j = 1; j < 40; j++) { ivec3 q = ivec3(floor(p - k.rain.xyz * float(j))); if (any(lessThan(q, ivec3(0))) || any(greaterThanEqual(q, n))) break; if (texelFetch(skin, q, 0).a > 0.5 && dot(vec3(q) - vec3(i), nn) > 1.1) { open_ = 0.03; break; } }
	float in_ = k.rain.w * (0.015 + face * open_), under = clamp(k.level.w - dot(k.level.xyz, vec3(i) + 0.5) + 0.5, 0.0, 1.0);
	if (k.ch.y != 0.0 || k.ch.x != 0.0 || k.ch.z != 0.0) {      // a wave has climbed it. The rule is look/rock_sheet.gdshaderinc's own: on a ledge what the pool has there, on a face what comes over its edge and what still hangs from the last wave, sinking
		vec4 q = vec4(vec3(i) + 0.5, 1.0); vec2 uv = vec2(dot(k.cu, q), dot(k.cv, q)), d = abs(uv - 0.5); float in_2 = 1.0 - smoothstep(0.46, 0.49, max(d.x, d.y));
		if (in_2 > 0.0) {
			float y = dot(k.ch, q), ny = -dot(nn, k.down.xyz), flat_ = smoothstep(0.62, 0.90, ny); vec2 o = vec2(dot(k.cu.xyz, nn), dot(k.cv.xyz, nn)); o = o / max(length(o), 1e-7) * (1.0 - flat_) / 256.0;
			vec4 c = textureLod(climb, uv + o * 1.3, 0.0), c1 = textureLod(climb, uv - o, 0.0); float hang = textureLod(hangs, uv + o * 1.3, 0.0).r, roof = 1.0;
			if (flat_ > 0.0) for (int j = 2; j < 40; j++) { ivec3 a = ivec3(floor(vec3(i) + 0.5 - k.down.xyz * float(j))); if (any(lessThan(a, ivec3(0))) || any(greaterThanEqual(a, n))) break; if (texelFetch(skin, a, 0).a > 0.5) { roof = 0.0; break; } }      // (the pool sees the stone from above: what lies under a ledge has none of its water)
			under = max(under, in_2 * max(mix(max(smoothstep(0.006, 0.05, c1.g), smoothstep(-0.05, 0.35, hang - y)), smoothstep(0.004, 0.035, c.g) * roof, flat_), smoothstep(0.5 * k.cell, -0.5 * k.cell, y - c.a)));
		}
	}
	// (start: 1 = it was dry, 2 = it has just come up, wet all over)
	// what runs in from above: along the skin, from where the water here would have come
	vec3 way = k.down.xyz - nn * dot(k.down.xyz, nn); float steep = length(way); float come = 0.0, all = 0.0, comes = 0.0;
	for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) for (int z = -1; z < 2; z++) {
		ivec3 o = ivec3(x, y, z), q = i + o; if ((x | y | z) == 0 || any(lessThan(q, ivec3(0))) || any(greaterThanEqual(q, n))) continue; vec4 t = texelFetch(skin, q, 0); if (t.a < 0.5) continue;
		vec3 tn = t.rgb * 2.0 - 1.0; float tl = length(tn); tn = tl > 0.05 ? tn / tl : vec3(0.0); vec3 tw = k.down.xyz - tn * dot(k.down.xyz, tn); float a = max(dot(normalize(vec3(-o)), tw) - 0.45, 0.0); if (a > 0.0) { vec4 u = imageLoad(was, q); come += u.g * a * length(tw); comes += u.b * u.b * u.b * a * length(tw); all += a; }
	}
	float go = clamp(RUN * steep * k.dt / k.cell, 0.0, 0.9), g = w.g * (1.0 - go) + (all > 0.0 && k.start < 0.5 ? come / max(all, 0.55) * clamp(RUN * k.dt / k.cell, 0.0, 0.9) : 0.0);
	float r = w.r + in_ * k.dt; float over = max(r - 1.0, 0.0); r -= over; g += over; float soak = min(1.0 - r, g); r += soak * clamp(2.0 * k.dt, 0.0, 1.0); g -= soak * clamp(2.0 * k.dt, 0.0, 1.0) * 0.5;
	g *= exp(-k.dt * (0.10 + 0.25 * steep)); r -= k.dt * k.dry * (0.35 + 0.65 * clamp(nn.y * 0.5 + 0.7, 0.0, 1.0)) / (0.4 + r);      // (a hollow or an underside dries last)
	float fast = SHEET * k.dt / k.cell, b = w.b - min(w.b * w.b * w.b * steep * fast, 0.8 * w.b) + (all > 0.0 && k.start < 0.5 ? comes / max(all, 0.55) * min(fast, 0.8) : 0.0); b *= exp(-k.dt * 0.05); b = max(min(b, 1.0), under);
	if (under > 0.5) { r = 1.0; g = 1.3; }
	imageStore(now, i, vec4(clamp(max(r, b), 0.0, 1.0), clamp(g, 0.0, 2.0), b, 1.0));
}
