// Style light (12 Dec, lagoon surfaces; plans/look/STYLE_AB.md H6): one law for every dress/ground material, set per style by its owner
// (DressCell, WorldTextures, GrassField read AO_STYLE). Defaults = today (plain Lambert, full texture).
//   wrap_k: soft diffuse wrap (A nemo 0.25, H6 <= 0.3).
//   band_k: B abzu - the sun's diffuse in two soft bands (shade band 0.32 of the lit band; cast shadows kept).
//   flat_k: B abzu - surface texture flattened toward flat colour fields (the material's own use).
uniform float wrap_k = 0.0;
uniform float band_k = 0.0;
uniform float flat_k = 0.0;
float style_nl(float nl) {
	float w = clamp((nl + wrap_k) / (1.0 + wrap_k), 0.0, 1.0);
	float b = mix(0.32, 1.0, smoothstep(0.08, 0.26, nl));
	return mix(w, b, band_k);
}
