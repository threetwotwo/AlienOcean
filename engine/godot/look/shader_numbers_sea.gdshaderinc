// The sea's own shader numbers (24 Dec 2026, 60 fps thread; what they are: look/shader_numbers.gdshaderinc). In a file of their own, for these change with the
// wind: only the two programs of the sea's surface are built anew then, not every material under water.
#ifndef SHADER_NUMBERS_SEA
#define SHADER_NUMBERS_SEA
global uniform float sea_foam_on;   // 1 = this wind breaks waves (FftSea.set_params, from 4.23 m/s); 0 = no whitecaps, and nothing of them in the program: a third of the surface seen from below
#endif
