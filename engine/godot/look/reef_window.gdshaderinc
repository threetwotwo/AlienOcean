// Reef colony detail window (world_dress/reef_cell.gd): shared by look/seabed_surface.gdshader (the drawn colonies) and
// look/reef_mask.gdshader (coherence_shots mask/depth passes), so a pass that swaps the material still draws exactly the levels
// the game draws. Moved verbatim from seabed_surface 0.5.0 (20 Dec).
uniform int reef_tier = -1;
uniform float reef_end_m = 80.0;   // the live morph band's far edge: no colony draws past it
instance uniform vec3 reef_win = vec3(0.0, 1.0e4, 0.0);   // this MultiMesh's window per metre of colony radius, and 1 = last level
vec3 reef_window(vec3 v, mat4 M, vec4 ic, vec3 eye, vec2 band) {
	vec3 o = M[3].xyz;     // the colony's seat (MultiMesh: MODEL_MATRIX is the instance's)
	float d = distance(o, eye);
	float r = ic.x;
	float e0 = min(reef_win.x * r, reef_end_m), e1 = min(reef_win.y * r, reef_end_m);
	if (d < e0 || d >= e1) { return vec3(0.0); }
	if (reef_win.z > 0.5) v *= 1.0 - smoothstep(0.8 * e1, e1, d);   // the last of the far tier shrinks onto its seat: no pop
	if (band.y > 0.0) {
		float m = clamp((length(o.xz - eye.xz) - band.x) / (band.y - band.x), 0.0, 1.0);
		v += inverse(mat3(M)) * vec3(0.0, m * ic.y, 0.0);
	}
	return v;
}
