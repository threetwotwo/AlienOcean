// Giant flora 0.1.0 (giant tree thread, 27 Dec 2026): the plants that live on a giant coral: turtleweed, coin algae, the damselfish's lawn (tools/reef/kit/giants/flora.py, adapters/godot/giant_flora.gd).
// COLOR.rgb = the plant's own paint (square root of linear), dark at its foot, fresh at its ends. The light is the giant's own, so they sit on her as one thing.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled;
#define FLORA
#include "res://look/giant_coral.gdshaderinc"
