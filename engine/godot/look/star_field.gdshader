// The stars of a sky mood (sky thread, 29 Dec 2026): every star is its own small light, so its size, its colour and its twinkle are its own, and only the pixels it stands on cost anything
// (look/sky_stars.gdshaderinc, the stars until now, asked every pixel of the sky for every star near it). Built by adapters/godot/star_field.gd: stars, the sea animals' figures (told by their stars alone: Gary, 29 Dec, "no lines please. that looks so artificial"), a
// falling star now and then. They hang at infinity behind everything, thin out in the low air, stand behind clouds and moons, and go when the eye goes under.
// (blend_premul_alpha with ALPHA 0 = plain adding that leaves the picture's alpha alone: adapters/godot/plankton.gd Haze marks there what stands before the sky)
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://look/star_field.gdshaderinc"
