// Kelp she can touch: look/kelp.gdshader with each leaf's edge cut to its teeth. Its own program, so what is farther off never pays for the cut.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#define NEAR
#include "res://look/kelp_body.gdshaderinc"
