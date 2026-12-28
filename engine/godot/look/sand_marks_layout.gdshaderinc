// Sand marks: the numbers that the step (sand_marks_step.gdshader), the drawing (sand_marks.gdshaderinc) and adapters/godot/sand_marks.gd share
#define SM_ATLAS vec2(2048.0, 1024.0)      // texels: 8 x 4 tiles
#define SM_TILE 256
#define SM_GUTTER 8          // texels round a tile that its neighbour draws: both work out the same sand there
#define SM_CELL 0.0025       // m a texel, so that a finger is nine wide and its neighbour stays another; a drawn tile is 240 of them, 0.6 m
#define SM_REST 32           // texels of the floor map a tile has, SM_REST_M apart
#define SM_REST_M 0.0375
#define REPOSE 0.6249        // tan 32 degrees
#define FALL_S 2.2           // s: sand of 0.25 mm sinks 3 cm a second and a puff stands a hand high
#define HEAL_S 260.0         // s: the current fills a mark to a third in this time (design SP4: half gone in 2 to 5 minutes)
#define SPREAD 2.5e-7        // m2/s: and rounds it, a finger's width in about a minute and a half
#define FRESH_S 80.0
#define SM_RELIEF 2.1        // under water the sun stands high and the light net is strong: slopes are lit as if so much steeper (Journey's way; the garden's sand has 2.5)
#define SM_SLOPE 1.3          // how much more of a mark's slope the sun sees (look/ground_surface.gdshader, "slope gain")
#define SM_SOFT 2.4          // cells to each side over which a slope is read: a crest of loose grains is round, one cell to the next it looked pressed
