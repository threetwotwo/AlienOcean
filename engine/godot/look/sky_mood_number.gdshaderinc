// 1 = a sky mood is on (adapters/godot/sky_map.gd). It stands in a file of its own so that in the game it is written into the programs as a number
// (adapters/godot/shader_numbers.gd): where no mood is asked for, not one line of the clouds is in the sea's or the sky's program.
#ifndef SKY_MOOD_NUMBER
#define SKY_MOOD_NUMBER
global uniform float sky_mood_on;
#endif
