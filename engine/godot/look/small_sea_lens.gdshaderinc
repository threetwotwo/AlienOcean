// THE RIGHT DISPLAY IS A WINDOW (28 Dec 2026, thread "Design and build the ships"): the small sea reaches further back than its case is deep. Every point is drawn nearer along the line to her eye, so that it stands where it stood and yet fits
// into the case: she sees twice as far ahead of the ship as the case alone would show, and looking round it still has depth.
uniform mat4 pane;      // the world seen in the display's own axes (right, up, to her eye); 0 = the pane of glass
uniform float rich = 1.0;      // how much stronger its colours are made: at dusk the whole picture loses colour (world_root.gd night_desat), a light one looks straight into does not
vec3 own_colour(vec3 c) { return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, rich), vec3(0.0)); }
uniform vec2 stage = vec2(0.205, 0.114);      // half as wide, half as high
const float DEEP = 0.075;      // m behind the glass where the furthest ends
vec3 into_case(vec3 w, vec3 eye) {
	vec3 q = (pane * vec4(w, 1.0)).xyz, e = (pane * vec4(eye, 1.0)).xyz; if (e.z < 0.02) return transpose(mat3(pane)) * (vec3(0.0, 0.0, -0.03) - pane[3].xyz);      // from behind the glass, or along it, there is nothing to see: every point in one place, so nothing is drawn
	float z = q.z < 0.0 ? q.z * DEEP / (DEEP - q.z) : q.z; q = e + (q - e) * ((z - e.z) / min(q.z - e.z, -1e-3)); return transpose(mat3(pane)) * (q - pane[3].xyz);
}
vec2 on_pane(vec3 w, vec3 eye) { vec3 q = (pane * vec4(w, 1.0)).xyz, e = (pane * vec4(eye, 1.0)).xyz; return e.xy + (q.xy - e.xy) * (e.z / max(e.z - q.z, 1e-3)); }      // where she sees it on the glass
float pane_edge(vec2 p, float r) { vec2 e = abs(p) - stage + r; return length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0) - r; }      // m from the glass's edge, below 0 inside
// is it seen through the glass at all? What is moved into the case along the line to her eye slides out at its side when the eye is far to the side: from outside the ship the small ship stood beside the dashboard (Gary's picture, 29 Dec 2026)
bool through(vec3 w, vec3 eye) { return (pane * vec4(eye, 1.0)).z >= 0.02 && pane_edge(on_pane(w, eye), 0.03) < -0.002; }
