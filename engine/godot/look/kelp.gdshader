// Kelp 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): giant kelp, stem, air bulbs and leaves. One instance is a stretch of SEG metres of one stem, so a stem of any length is
// made of the same few pieces and each piece has its own distance. No corner knows a place: it knows how far along the stem it is, on which leaf, how far out on it.
// - stem: the curve through the K points the rope solver keeps (look/kelp_rope.glsl).
// - leaf: a ribbon on its own air bulb. It leaves the stem up and out, then hangs over the way the water runs past it (the solver's lean, which has a memory), a slow wave running out along it.
// - what she touches: near her a leaf slides round her body, never through it.
// - light: the ribbon grass's (look/ribbon_grass.gdshader): brown olive where the light falls on it, amber and gold where it comes through. What the canopy keeps is `shade`.
// Mesh: UV = across -1..1, along 0..1; UV2 = which leaf of the stretch (its place 0..1 on it), its own number 0..1; COLOR.r = part: 0 stem, .5 bulb, 1 leaf; COLOR.g = half width there; COLOR.b = angle round (stem, bulb).
// INSTANCE_CUSTOM = which stem, where the stretch begins (m), its own number, how open the forest is over it (0..1).
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

#include "res://look/kelp_body.gdshaderinc"
