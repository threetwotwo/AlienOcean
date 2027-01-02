// Sky dome for water shaders 0.2.0 (0.2.0: with the overcast deck) (water surface thread): the clear-air dome's radiance in nits along any direction,
// for the sky seen through Snell's window from below and the sky mirrored on the sea from above.
// dome(): look/sky.gdshader includes this file for its dome (one copy) (Godot's PhysicalSkyMaterial shape; WorldRoot.dome() mirrors it on the
// CPU); WorldRoot pushes the same shape sun and scale the sky uses (water_dome_sun, water_sky_norm), so the sky in
// the water is the sky overhead.
global uniform vec3 water_dome_sun;
global uniform float water_sky_norm;
global uniform float sky_turbidity;   // Preetham turbidity (WorldRoot.turbidity)
global uniform vec3 sky_rayleigh;     // the air's Rayleigh colour (WorldRoot.rayleigh)
// The horizon's light scattered more than once (28 Nov, Gary: "the horizon line is still way too grey"): single
// scattering on the long horizon path saturates to a neutral grey; in real air the light scattered again and again is
// sky-blue, so a clear horizon is pale blue (photos: about sRGB 190, 215, 235). Stand-in for the multiple-scattering
// term of Unreal's SkyAtmosphere (Hillaire 2020): near the horizon the dome's colour is pulled to that pale blue at its
// own luminance, lifted (HZ_LIFT). sky_horizon_k 0 = the single-scatter dome (WorldRoot.horizon_k, AO_HORIZON_K).
global uniform float sky_blue;       // the strength of the clear sky's colour by day (WorldRoot.SKY_BLUE) where it is pale, 1 = the air model's own
global uniform float sky_horizon_k;
vec3 sky_horizon_ms(vec3 L, float vy) {
	const vec3 PALE = vec3(0.785, 1.038, 1.269);        // sRGB (190, 215, 235) linear, luminance 1
	const float HZ_LIFT = 2.5;                          // the horizon brighter than single scattering gives (photos: ~4x the zenith)
	float Y = dot(L, vec3(0.2126, 0.7152, 0.0722));
	float w = sky_horizon_k * exp(-max(vy, 0.0) / 0.12);
	return mix(L, Y * PALE * HZ_LIFT, clamp(w, 0.0, 1.0));
}
// the sky's light l (nits) on something white: foam, mist, a wet film. They give back all colours alike, and by day the eye takes the sky's blue off them: k = how much of it (0 none, 1 they are grey).
// In the dark it takes off some two thirds (truly grey looks beige in a picture that is blue all over), and the light is as strong as the clock says it is on level ground, the very light the water under the foam gets (water_ek0). A sky mood may paint its dome far darker than that: the blue hour's dome gives
// 2 lux of deep violet where the water is lit by 16, so white foam lay on the sea as brown dirt (2 Jan 2027, found by the rain thread)
#ifndef WATER_EK0
#define WATER_EK0
global uniform float water_ek0;
#endif
vec3 sky_on_white_at(vec3 l, float k, float clock_) {      // clock_: how far up to the clock's light. What lies on the water .45; what hangs before the sky only about as bright as that is painted, .35 (at .1 it was black smoke, at 1 a bank of fog)
	float day_ = smoothstep(5.0, 7.5, log2(max(l.g, 1e-3))), Y = max(dot(l, vec3(0.2126, 0.7152, 0.0722)), 1e-6);
	return mix(l, vec3(Y), mix(0.62, k, day_)) * mix(max(clock_ * water_ek0 * 1.344 / (3.14159 * Y), 1.0), 1.0, day_);      // (1.344: what WorldRoot takes off on the way in, FRESNEL_SKY and sky_fill_k)
}
vec3 sky_on_white(vec3 l, float k) { return sky_on_white_at(l, k, 0.45); }
vec3 sky_dome_shape(vec3 v, vec3 s) {
	float zenith_angle = clamp(s.y, -1.0, 1.0);
	float sun_energy = max(0.0, 1.0 - exp(-((PI * 0.5) - acos(zenith_angle))));
	float sun_fade = 1.0 - clamp(1.0 - exp(s.y), 0.0, 1.0);
	vec3 rayleigh_beta = (2.0 - (1.0 - sun_fade)) * sky_rayleigh * 0.0001;
	vec3 mie_beta = sky_turbidity * 0.005 * vec3(0.69, 0.729, 0.812) * 0.000434;
	float zenith = acos(max(0.0, v.y));
	float optical_mass = 1.0 / (cos(zenith) + 0.15 * pow(93.885 - degrees(zenith), -1.253));
	vec3 extinction = exp(-(rayleigh_beta * 8.4e3 * optical_mass + mie_beta * 1.25e3 * optical_mass));
	float cos_theta = dot(v, s);
	float rayleigh_phase = (3.0 / (16.0 * PI)) * (1.0 + pow(cos_theta * 0.5 + 0.5, 2.0));
	float g = 0.8;
	float mie_phase = (1.0 / (4.0 * PI)) * ((1.0 - g * g) / pow(1.0 - 2.0 * g * cos_theta + g * g, 1.5));
	vec3 ratio = (rayleigh_beta * rayleigh_phase + mie_beta * mie_phase) / (rayleigh_beta + mie_beta);
	vec3 Lin = pow(sun_energy * ratio * (1.0 - extinction), vec3(1.5));
	Lin *= mix(vec3(1.0), pow(sun_energy * ratio * extinction, vec3(0.5)), clamp(pow(1.0 - zenith_angle, 5.0), 0.0, 1.0));
	Lin = sky_horizon_ms(Lin, v.y);
	const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
	// each colour's share of the light to a power: bluer, not greener. Whole on the pale sky over the horizon (blue 1.25 times its even share), none where
	// the air is deep blue by itself (2.4 times, overhead away from the sun): there the same power gave a neon blue
	float Y = max(dot(Lin, LW), 1e-9); vec3 h = max(Lin / Y, vec3(1e-4));
	float pale = clamp((2.4 - h.b) / 1.15, 0.0, 1.0);
	h = pow(h, vec3(1.0 + (sky_blue - 1.0) * pale * pale));
	return Y * h / dot(h, LW);
}
#include "res://look/sky_overcast.gdshaderinc"
// nits along v (Godot y-up); below the horizon the dome's horizon value (the sea itself is drawn by the sea)
// 0.2.0 (water artifacts thread, 28 Nov; Gary: the storm sea "not close to GodotOceanWaves"): the cloud deck too
// (sky_overcast_air), so the sea mirrors the sky that is drawn overhead. It mirrored the clear blue dome under a grey storm
// deck, so a force-10 sea read bright blue under a grey sky.
vec3 sky_dome_nits(vec3 v) {
	vec3 w = normalize(vec3(v.x, max(v.y, 0.0), v.z));
	return sky_overcast_air(sky_dome_shape(w, normalize(water_dome_sun)) * water_sky_norm, w);
}
// 0.3.0 (29 Dec): the same sky in a sea with ripples too small to draw: the air along the mean mirrored ray (it is smooth anyway), the clouds smeared up and down round the drawn wave's own ray (sky_clouds_rough). No mood: as before
vec3 sky_dome_rough(vec3 mean_, vec3 ray, float s) {
	if (sky_mood_on <= 0.0 || sky_map_k.x <= 0.0) return sky_dome_nits(mean_);
	vec3 w = normalize(vec3(mean_.x, max(mean_.y, 0.0), mean_.z)); vec4 c = sky_clouds_rough(normalize(vec3(ray.x, max(ray.y, 0.0), ray.z)), s);
	return sky_air_true(sky_dome_shape(w, normalize(water_dome_sun)) * water_sky_norm, w) * c.a + c.rgb;
}
