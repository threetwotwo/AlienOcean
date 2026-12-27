// THE GLASS OF A SHIP'S LAMP (26 Dec 2026, thread "Design and build the ships"; 27 Dec: seen from near it was a flat disc): behind thick glass lies a bowl of dark metal with seven lights in it, one in the middle and six round it,
// each in a small bright cup. Off: pale yellow dots under dark glass. On: they burn white and fill the bowl, so that anyone sees at once which. The bowl is drawn by looking through the glass (no triangles of its own).
// Unshaded = in the camera's units.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float lit = 0.0;
const float R = 0.162; const float DEEP = 0.042; const float RING = 0.094; const float CUP = 0.040;      // m: the glass, how deep the bowl lies behind it, where the six stand, their cups
varying vec3 at; varying vec3 eye;
void vertex() { at = VERTEX; eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(eye - at); float into = max(-d.z, 0.25);
	vec2 p = at.xy - d.xy / into * DEEP * 0.72; float r = length(p); float w = fwidth(at.x) + fwidth(at.y);      // bent towards the middle by the glass
	float a = atan(p.y, p.x); float six = round(a / (TAU / 6.0)) * (TAU / 6.0); vec2 q = p - RING * vec2(cos(six), sin(six)); float c = min(r, length(q));      // to the nearest light
	float cup = 1.0 - smoothstep(CUP - w, CUP + w, c), core = 1.0 - smoothstep(0.013 - w, 0.013 + w, c), lip = smoothstep(CUP - 0.006, CUP - 0.001, c) * cup, bowl = 1.0 - smoothstep(0.150, 0.166, r);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0), slant = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	vec3 off = mix(vec3(0.006, 0.011, 0.014), vec3(0.045, 0.060, 0.066), bowl * (0.35 + 0.65 * smoothstep(0.06, 0.15, r)));
	off = mix(off, vec3(0.16, 0.18, 0.18) * (0.35 + 0.9 * smoothstep(0.012, CUP, c)), cup); off += vec3(0.10) * lip; off = mix(off, vec3(0.62, 0.50, 0.16), core);
	vec3 warm = vec3(1.0, 0.80, 0.50); vec3 on = warm * (0.34 * bowl + 0.95 * cup * exp(-pow(c / 0.022, 2.0)) + 0.35 * cup) + vec3(1.0, 0.93, 0.80) * 5.0 * core;
	ALBEDO = off + on * lit + vec3(0.10, 0.17, 0.19) * (0.8 * slant + 0.20 * up * up);
}
