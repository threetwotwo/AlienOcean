// Giant corals 0.1.0 (giant tree thread, 27 Dec 2026): the living skin of the giants grown by tools/reef/kit/giants. The forest's other trees keep look/coral_tree.gdshader until they are regrown.
// COLOR.rgb = the coral's own paint, strand by strand (square root of linear), its hollows already deep; COLOR.a = how much still grows there: pale by day, alight by night.
// UV.x = how many polyps stand open there (backs and growing ends many, hollows none), UV.y = how deep the place lies between the strands (0 a free back, 1 buried).
// Built as the real one is (Paragorgia, the bubblegum coral): a dark, rich, velvety flesh; on it warts, the closed houses; and in crowds the open polyps, pale flowers with eight arms. From afar the crowds are what
// makes one back paler than the next, so near and far tell the same story: a polyp too small to see gives its place its mean colour.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;
#include "res://look/giant_coral.gdshaderinc"
