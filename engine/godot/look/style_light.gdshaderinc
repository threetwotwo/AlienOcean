// Style light (12 Dec, lagoon surfaces; plans/look/STYLE_AB.md H6, Gary's pick A = nemo): one diffuse law for every dress/ground
// material, set by its owner (DressCell, WorldTextures read AO_STYLE). Default = today (plain Lambert).
//   wrap_k: soft diffuse wrap (nemo 0.25, H6 <= 0.3).
uniform float wrap_k = 0.0;
float style_nl(float nl) {
	return clamp((nl + wrap_k) / (1.0 + wrap_k), 0.0, 1.0);
}
