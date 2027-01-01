// The stars as she sees them from under water (29 Dec; Gary: "Can the stars /sky be seen from underwater looking up"): the same stars, but each one's light is bent where it meets the moving waves (look/star_field.gdshaderinc,
// STARS_BELOW). They stand inside the round window overhead, tremble and smear as the ripples pass, and drown the deeper she is. Drawn after the view under water, which would paint them away.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#define STARS_BELOW
#include "res://look/star_field.gdshaderinc"
