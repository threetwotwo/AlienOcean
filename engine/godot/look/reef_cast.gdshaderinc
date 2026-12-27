// The body of look/reef_cast.gdshader and look/reef_cast_solid.gdshader.
#include "res://look/reef_window.gdshaderinc"
#include "res://look/coral_own.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"
instance uniform float sway_h = 1.0;
uniform vec3 morph_eye = vec3(0.0);
uniform vec2 morph_band = vec2(0.0);
uniform float cast_in = 0.005;      // share of the reach (tests/test_reef_cast.gd --pull=: 0 leaves .05 % of the lit skin shaded, .005 .01 %; more only thins the shadow)
#ifdef CAST_SOLID
uniform float sink = 0.03;          // share of the reach the lit side lies deeper, straight away from the sun
#endif
void vertex() {
	float r = INSTANCE_CUSTOM.x;
	if (own_k > 0.0) coral_own(VERTEX, NORMAL, MODEL_MATRIX, r);
	VERTEX -= normalize(NORMAL) * cast_in * r / length(MODEL_MATRIX[1].xyz);
#ifdef CAST_SOLID
	vec3 sun = INV_VIEW_MATRIX[2].xyz;      // (the camera of a shadow's picture looks from the sun)
	VERTEX -= inverse(mat3(MODEL_MATRIX)) * sun * (sink * r * smoothstep(0.0, 0.2, dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), sun)));
#endif
	VERTEX = reef_window(VERTEX, MODEL_MATRIX, INSTANCE_CUSTOM, morph_eye, morph_band);
	if (sway_tau > 0.0) VERTEX += inverse(mat3(MODEL_MATRIX)) * colony_sway((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MODEL_MATRIX[3].xyz, sway_h, sway_tau, sway_ago(TIME));
}
