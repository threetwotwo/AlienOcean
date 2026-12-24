// Wet ground 0.1.0 (sand thread, 14 Dec 2026; Gary 06:10Z "sand can be warmer ... inviting, alive and soft"). The ground paint (world_textures
// BIBLE sand f0e1c0 / sand_d e3cca2) is DRY sand's colour, but the lagoon floor is under water: water in the pores lowers the contrast
// between grain and what surrounds it, so more light goes on into the bed and less comes back. Lekner & Dorf (1988, Applied Optics 27,
// 1278, "Why some things are darker when wet"): A_wet = (1 - a) A / (1 - a A), a = the share of light turned back inside the bed
// (0.48 for water, n 1.33). It darkens a low albedo far more than a high one, so the blue end drops most: the sand goes deeper and
// warmer at the same time, with no paint change and no grade (dry f0e1c0 lin 0.87/0.75/0.53 -> 0.77/0.60/0.36, luminance x0.82).
// Zhang & Voss (2006, Applied Optics, "Bidirectional reflectance study on dry, wet, and submerged particulate layers") measured
// submerged layers darker than dry, as here. k = how wet 0..1 (1 under the water, 0 dry beach) x water_sand_wet (global, WorldRoot: AO_SAND_WET, 1 = on, 0 = dry paint).
// One law, two copies: WorldTextures.wet_albedo (GDScript) uses the same WET_A for the far stand-in floor (water_far_sand).
#include "res://look/shader_numbers.gdshaderinc"
const float WET_A = 0.48;
vec3 wet_albedo(vec3 A, float k) {
	vec3 w = (1.0 - WET_A) * A / (1.0 - WET_A * A);
	return mix(A, w, clamp(k, 0.0, 1.0));
}
