// Reef cast 0.1.0 (60 fps thread, 26 Dec 2026; Gary: "Seeing a lot of artifacts? Shadow"): the sun shadow of a colony, thrown by its light copy (world_dress/reef_cell.gd _light_copy).
// The copy is a coarser level, whose facets stand up to 1 cm out of the arm the eye sees (3 cm two levels down): they shaded that arm in dark slits with torn edges. Here the copy throws from its far side
// alone, which lies behind the lit skin whatever the facets do, and is drawn in by a share of the colony's reach (cast_in), so that what stands proud on the far side does not reach round the edge.
// The vertex is look/seabed_surface.gdshader's own for a colony: its shape, its window, its sway. Nothing is painted, so the shadow's pictures need no pixel program.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, shadows_disabled;
#include "res://look/reef_cast.gdshaderinc"
