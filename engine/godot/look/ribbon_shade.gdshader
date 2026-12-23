// Ribbon shade 0.1.0 (thread "Rebuild the seagrass", 22 Dec 2026): the seagrass as the sun sees it. Drawn only into the soft shade map
// (adapters/godot/mover_shade.gd: two lobes of light, softer and lighter the higher the caster), so a clump stands in its own pool of
// shade and moves in it. The drawn leaves neither cast into the engine's map nor read this one: what a leaf has above it is worked out
// from the canopy (look/ribbon_grass.gdshader), which is smooth and cannot flicker.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://look/water_sway.gdshaderinc"
#include "res://look/ribbon_leaf.gdshaderinc"
uniform float scatter_up = 0.3;   // m: a leaf is thin and passes on part of the light every which way, so its shade is as wide and soft as that of a
								  // solid thing this much nearer the sun. Slid along the beam: where the shade falls does not change, only its rim.

instance uniform float share = 1.0;   // of its leaves, how many this square still draws (adapters/godot/meadow_beds.gd): each stands for more

void vertex() {
	mat4 mm = MODEL_MATRIX; mm[0].x *= pow(share, -0.75);
	if ((CAMERA_VISIBLE_LAYERS & 1u) != 0u) { VERTEX = MODEL_MATRIX[3].xyz; }   // a camera of the world (floor map, mirror): not for it, as the map's own pass
	else VERTEX = ribbon_leaf(mm, COLOR, INSTANCE_CUSTOM.x, ribbon_h(MODEL_MATRIX, UV, UV2), UV.x * 2.0 - 1.0, UV2.x, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE.y, TIME, false).p + INV_VIEW_MATRIX[2].xyz * scatter_up;
}
void fragment() { ALBEDO = vec3(0.0); }
