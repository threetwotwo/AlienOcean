#[compute]
#version 450
// Reef shape 0.1.0 (water and light thread, 22 Dec 2026): where the column over each spot of the lagoon is rock and where it is water, for the
// reef light (look/reef_light.glsl). A map from above knows one top a column, one from below one underside: a hollow between two shelves was
// rock to it, and a rock with a plate coral over it was water (a hollow got 3.5 times its light; tests/test_reef_light_world.gd "stack").
// adapters/godot/reef_shape.gd takes a look up and a look down from every layer of light points; each look adds one real face a column
// (mode 0). Then (mode 1) every top gets the nearest underside below it: the solid stretches of the column, highest first.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D look;                 // mode 0: the look (y = r / g, a 0 = nothing there; u mirrored when it looks up); mode 1: the floor map's tops
layout(set = 0, binding = 1, r32f) uniform image2DArray faces;       // layers 0 .. n - 1 the looks up, n .. the looks down
layout(set = 0, binding = 2, rgba16f) uniform writeonly image2DArray solid;   // two layers of (bottom y, top y, bottom, top)
layout(push_constant) uniform P { ivec4 mode; };   // mode, layer to write, looks up, looks down
const float NONE = 1e4, SHEET = 0.008;   // m: a face seen from above and from below at one height is a leaf, not a body
void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy), sz = imageSize(faces).xy; if (any(greaterThanEqual(id, sz))) return;
	if (mode.x == 0) {
		bool up = mode.y < mode.z; vec4 h = texelFetch(look, ivec2(up ? sz.x - 1 - id.x : id.x, id.y), 0);
		imageStore(faces, ivec3(id, mode.y), vec4(h.a > 0.5 ? h.r / max(h.g, 1e-4) : up ? NONE : -NONE)); return;
	}
	vec4 h = texelFetch(look, id, 0); float top = h.a > 0.5 ? h.r / max(h.g, 1e-4) : -NONE;
	vec2 s[4]; float lim = NONE; int n = 0;
	for (int k = 0; k < 4; k++) s[k] = vec2(NONE, -NONE);
	for (int k = 0; k < 12 && n < 4; k++) {
		float t = top < lim - 0.02 ? top : -NONE, b = -NONE; bool sheet = false;
		for (int i = 0; i < mode.w; i++) { float y = imageLoad(faces, ivec3(id, mode.z + i)).r; if (y < lim - 0.02) t = max(t, y); }
		if (t <= -NONE) break;
		for (int i = 0; i < mode.z; i++) { float y = imageLoad(faces, ivec3(id, i)).r; if (y >= NONE) continue; if (abs(y - t) < SHEET) sheet = true; else if (y < t) b = max(b, y); }
		if (!sheet) s[n++] = vec2(b, t);
		lim = t;
	}
	imageStore(solid, ivec3(id, 0), vec4(s[0], s[1])); imageStore(solid, ivec3(id, 1), vec4(s[2], s[3]));
}
