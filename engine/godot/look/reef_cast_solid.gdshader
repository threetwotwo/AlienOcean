// Reef cast, solid corals 0.1.0 (60 fps thread, 27 Dec 2026): domes, brains and cushions. From the far side alone (look/reef_cast.gdshader) their shade began behind the rim, for the far side of a dome
// ends in the rock it sits on: a pale line of sun ran along the foot. A body this thick throws from both sides: the lit one is sunk straight away from the sun, deeper than the copy's facets stand proud,
// so it still shades no lit skin, and its outline does not move, so nothing is drawn in. A branching coral can't have this: its arms are thinner than the sinking.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#define CAST_SOLID
#include "res://look/reef_cast.gdshaderinc"
