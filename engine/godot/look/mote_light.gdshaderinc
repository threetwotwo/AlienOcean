// THE LIGHT ON WHAT DRIFTS, near and far (2 Jan 2027, thread "Make the water's motes 10/10"). Needs water_physics, caustics, place_glow and sun_speck included first.
// Until now a speck was painted with the water's own colour: blue dust in blue water, seen by nobody. A speck is a small pale thing: it sends back the light that falls on it, the sun's where a beam or
// a line of the net passes, the sky's in between. So it is gold at the golden hour, silver under the moon, lilac at the blue hour, with no colour set by hand.
// HOW BRIGHT is style: a multiple of the water seen behind it, or specks would burn by night and drown by day (a true speck vanished: Unreal v15, and 28 Nov).
// wp: where it is, zd m under the surface; dir, d: from the eye; net: the sun's light there over its mean
float mote_lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float mote_toward_sun(float ct) {      // brighter looking toward the light (forward scattering), never more than 2.4 times
	const float g = 0.72; return min(0.45 + 0.55 * (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * ct, 1e-4), 1.5), 2.4);
}
const float MOTE_HIDES = 0.8;      // a speck stands before the water behind it and hides most of it: only added to blue, gold light came out pink
const float MOTE_BRIGHT = 4.5;      // (6 was snow: in the films a speck is found at the second look)
const float MOTE_WHITE = 0.035;   // but never dimmer than a pale thing lit there: a share of the light that falls on it. Before the dark water over pale sand by night and in a storm the specks went out (the eye looks at the sand)
const float MOTE_ROSE = 0.95;      // never redder than this beside its green: a low sun made salmon dots of them, and gold is red AND green (a place's or a mood's own tint may ask for more)
uniform float snow_k = 1.0;     // how bright, x MOTE_BRIGHT x the water behind them
uniform float glint = 1.0;      // how much a passing beam or line of the net does to it (0 = nothing)
uniform vec3 tint = vec3(1.0);  // what it is made of: white, or a little of the sand or the kelp it comes from
vec4 mote_lit(vec3 cam, vec3 wp, float zd, vec3 dir, float d, float pixel_m, float t) {
	float z0 = max(water_y - cam.y, 0.0), net = mix(1.0, caustic_net(wp, zd, water_sun_w, pixel_m, t) * sun_speck(wp, zd, water_sun_w), glint);
	vec3 sun = water_es0 * water_sun_in * w_Td(zd) / max(water_sun_w.y, 0.2), sky = water_ek0 * water_sky_hue * w_Tu(zd), both = sun + sky;
	vec3 hue = (sun * net * mote_toward_sun(dot(water_sun_w, dir)) + sky) / max(mote_lum(both), 1e-9);
	vec3 water = w_glow(normalize(dir * vec3(1.0, 0.5, 1.0) + vec3(1e-4, 0.0, 0.0)), z0, 30.0); float behind = max(mote_lum(water), MOTE_WHITE * mote_lum(both));
	vec3 lit_k = MOTE_BRIGHT * snow_k * hue * tint * exp(-w_c_eye() * d); lit_k.r = min(lit_k.r, MOTE_ROSE * lit_k.g * max(tint.r / max(tint.g, 0.01), 1.0));
	float k = mote_lum(lit_k); lit_k = mix(lit_k, water * k / max(mote_lum(water), 1e-9), mix(0.1, 0.6, smoothstep(0.7, 5.0, d)));      // the water between takes it in: the farther, the more it is the water's own colour
	return vec4(lit_k * place_body(wp) * behind * water_exposure, smoothstep(0.9, 2.2, k));      // a: one that is no brighter than the water is not seen, or the shade would be full of brown dots
}
// THE WATER THAT CARRIES IT. Neighbours move together, in slow rolls; churn 1 = calm water, a storm's is many times that. s: seconds of the water's own turning (it runs faster in a storm; motes.gd)
vec3 mote_roll(vec3 p, float s, float churn) {
	vec3 big = vec3(sin(dot(p, vec3(1.9, -0.7, 1.1)) + 0.31 * s), 0.7 * sin(dot(p, vec3(0.8, 1.6, -1.3)) + 0.27 * s + 2.1), sin(dot(p, vec3(-1.2, 0.9, 1.7)) + 0.23 * s + 1.3));
	vec3 small = vec3(sin(dot(p, vec3(9.1, -2.2, 4.3)) + 0.55 * s), 0.7 * sin(dot(p, vec3(2.9, 7.7, -5.1)) + 0.61 * s + 2.1), sin(dot(p, vec3(-3.7, 3.1, 8.6)) + 0.43 * s + 1.3));
	return churn * (0.045 * big + 0.013 * small);
}
// Thicker here, thinner there, in loose clouds 2 to 6 m wide with nearly empty water between them (an even carpet of specks is snow, or dust on the lens); 0.25 to 2.6, mean about 1
float mote_veil(vec3 p, float s) {
	float n = sin(dot(p, vec3(0.9, 1.7, 0.31)) + 0.11 * s) + sin(dot(p, vec3(-1.3, 0.6, 1.5)) - 0.09 * s) + 0.6 * sin(dot(p, vec3(2.3, 0.8, -1.9)) + 0.07 * s);
	n += 1.1 * sin(dot(p, vec3(0.43, 0.38, -0.57)) + 0.05 * s + 0.8);
	float c = clamp(0.8 + 0.5 * n, 0.0, 1.7); return max(0.9 * c * c, 0.25);
}
