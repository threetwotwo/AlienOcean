// The sway table's lay-out, one text for who writes it (water_sway_table.gdshader) and who reads it (water_sway.gdshaderinc): SWAY_L squares of SWAY_N x SWAY_N texels one above the
// other, a texel every SWAY_M metres, a square for each softness from SWAY_T0 to SWAY_T1 seconds, evenly spread in its logarithm. The waves are 14 to 80 m long: read in between, a
// leaf is under 1 mm from its place (tests/test_sway_table.gd).
#ifndef SWAY_N
#define SWAY_N 96.0
#define SWAY_L 12.0
#define SWAY_M 1.0
#define SWAY_T0 0.4
#define SWAY_T1 8.0
float sway_tau_of(float layer) { return SWAY_T0 * pow(SWAY_T1 / SWAY_T0, layer / (SWAY_L - 1.0)); }
#endif
