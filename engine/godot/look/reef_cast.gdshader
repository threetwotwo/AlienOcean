// Reef cast 0.1.0 (60 fps thread, 26 Dec 2026; Gary: "Seeing a lot of artifacts? Shadow"): the sun shadow of a colony, thrown by its light copy (world_dress/reef_cell.gd _light_copy).
// The copy is a coarser level, whose facets stand up to 1 cm out of the arm the eye sees (3 cm two levels down): they shaded that arm in dark slits with torn edges. Here the copy throws from its far side
// alone, which lies behind the lit skin whatever the facets do, and is drawn in by a share of the colony's reach (cast_in), so that what stands proud on the far side does not reach round the edge.
// The vertex is look/seabed_surface.gdshader's own for a colony: its shape, its window, its sway. Nothing is painted, so the shadow's pictures need no pixel program.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, shadows_disabled;
#include "res://look/reef_window.gdshaderinc"
#include "res://look/coral_own.gdshaderinc"
#include "res://look/water_sway.gdshaderinc"
instance uniform float sway_h = 1.0;
uniform vec3 morph_eye = vec3(0.0);
uniform vec2 morph_band = vec2(0.0);
uniform float cast_in = 0.005;      // share of the reach (tests/test_reef_cast.gd --pull=: 0 leaves .05 % of the lit skin shaded, .005 .01 %; more only thins the shadow)
void vertex() {
	float r = INSTANCE_CUSTOM.x;
	if (own_k > 0.0) coral_own(VERTEX, NORMAL, MODEL_MATRIX, r);
	VERTEX -= normalize(NORMAL) * cast_in * r / length(MODEL_MATRIX[1].xyz);
	VERTEX = reef_window(VERTEX, MODEL_MATRIX, INSTANCE_CUSTOM, morph_eye, morph_band);
	if (sway_tau > 0.0) VERTEX += inverse(mat3(MODEL_MATRIX)) * colony_sway((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MODEL_MATRIX[3].xyz, sway_h, sway_tau, sway_ago(TIME));
}
