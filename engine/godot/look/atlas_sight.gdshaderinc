// HOW ATLAS SEES (28 Dec 2026, companions thread): the look of his camera's picture on the ship's display. Called by look/sub_screen.gdshader where it reads `seen`.
// Gary, 28 Dec 14:17Z: "For the camera feed, check thalassa code to make it look different and highlighted. The footage should not look too similar to what’s on the other side of the glass, if not they will fight."
// Prior work: Thalassa v20.19 src/style/shaders.js KORA_FEED_FS. Kept: colours of its own from shade to light, outlines, warm for what matters, easier to read than her own eyes. Changed: the water goes dark instead of light
// (beside bright sand a bright display drowns), no scanlines or cross, and warm means one thing only: this is what he looks at.
// 29 Dec (ships thread; Gary: "Hologram / displays : how to improve readability"): the water is a deep blue and no longer black, for at dusk one saw a dead screen with a few dim shapes in it; what he looks at glows whatever colour it has (an orange fish got a third
// of the light a pink one got), and a thin ring lies round it, for on a phone a fish at 6 m is a dozen dots.
// Red light dies first in water, so what still has red is near: that tells the water from the things in it, without a depth picture.
// seen: his picture, 0 .. 1; px: one dot of it; mark: what he looks at, xy its middle in the picture, z its half width in picture widths, w 0 .. 1 how much (core/m39_companion/atlas_feed.gd mark()). Five reads.
// Takes and gives what a person sees (0 .. 1 as in a picture file), not linear light: sample it without source_color, and make the result linear afterwards.
float s_lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 atlas_sight(sampler2D seen, vec2 uv, vec2 px, vec4 mark) {
	vec3 c = texture(seen, uv).rgb, l = texture(seen, uv - vec2(px.x, 0.0)).rgb, r = texture(seen, uv + vec2(px.x, 0.0)).rgb, u = texture(seen, uv - vec2(0.0, px.y)).rgb, d = texture(seen, uv + vec2(0.0, px.y)).rgb;
	float y = s_lum(c); vec3 gx = r - l, gy = d - u; float top = max(c.r, max(c.g, c.b)) + 0.05;
	float near = smoothstep(0.10, 0.50, c.r / (max(c.g, c.b) + 0.03));
	float edge = clamp(length(vec2(s_lum(gx), s_lum(gy))) * 2.0 + length(vec2(gx.r, gy.r)) * 1.5 - 0.05, 0.0, 1.0);
	float grown = smoothstep(0.02, 0.16, (min(c.r, c.b) - c.g) / top);      // pink and violet: not sand (yellow), not water (green, blue)
	float calm = mix(s_lum(l + r + u + d) * 0.25, y, 0.35);      // the sand's fine ripples and sun lines go quiet, what grows keeps every edge
	float v = smoothstep(0.05, 0.90, mix(calm, y, grown)) * mix(0.62, 1.0, grown);
	vec3 water = mix(vec3(0.070, 0.245, 0.340), vec3(0.150, 0.420, 0.540), smoothstep(0.08, 0.62, y));
	vec3 thing = mix(mix(vec3(0.115, 0.330, 0.390), vec3(0.62, 0.93, 0.89), clamp(v * 1.45, 0.0, 1.0)), vec3(0.90, 1.0, 0.94), smoothstep(0.60, 1.0, v));
	vec3 e = mix(water, thing, near) + vec3(0.40, 0.78, 0.74) * edge * (0.40 + 0.20 * near) * mix(0.7, 1.0, grown) * (1.0 - 0.7 * v);
	vec2 to = (uv - mark.xy) * vec2(1.0, px.x / px.y); float far = length(to), at = smoothstep(1.15, 0.75, far / max(mark.z, 0.001)) * mark.w;
	e *= 1.0 - 0.22 * mark.w * (1.0 - at);      // the rest steps back
	vec3 warm = mix(vec3(0.55, 0.20, 0.03), vec3(1.0, 0.86, 0.52), smoothstep(0.10, 0.70, y)) + vec3(0.30, 0.22, 0.12) * edge; e = mix(e, warm, at * max(near, 0.6 * edge));
	float ring = abs(far - max(mark.z * 1.30, 0.075)) - 0.0034; return clamp(mix(e, vec3(1.0, 0.80, 0.42), (1.0 - smoothstep(-px.x, px.x, ring)) * mark.w * 0.9), 0.0, 1.0);
}
