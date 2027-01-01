// The shader numbers of the sea seen from below (1 Jan 2027, speed thread; what they are: look/shader_numbers.gdshaderinc). In a file of their own, for these change when night falls, when she swims from the
// sunny shallows into the deep and with every sky mood: only the sea's underside is built anew then. Until 1 Jan they stood with the others, and nightfall built every program under water a second time; what was
// not worn at that moment was built later, in mid-swim (stops of .3 to 2.8 s in the Mac's night swim of 30 Dec). A number that hangs on the hour, the depth or the mood never goes into the common file.
#ifndef SHADER_NUMBERS_UNDER
#define SHADER_NUMBERS_UNDER
global uniform float water_under_far;
global uniform float water_under_fold;
global uniform float water_under_lp;   // the shortest reach of water the underside reads, m (look/sea_waves sea_slope_j): larger, calmer shapes
global uniform float water_under_facets;
global uniform float water_under_pale;   // how far the window of sky overhead turns pale (a level's "under_pale", an art lever, 0 = true)
global uniform float water_under_foam;   // how much of the sea's foam shows from below (a level's "under_foam"; 1 = all of it, as before)
global uniform float water_under_soft;   // how much of the surface's contrast from below is taken out (a level's "under_soft", an art lever; 0 = true)
global uniform float water_under_patch;  // how far each pale patch overhead gets a firm, uneven edge (a level's "under_patch", an art lever; 0 = as the waves are)
global uniform float water_under_inside; // small ripples inside the wide pale patches (a level's "under_inside", an art lever; 0 = none)
global uniform float water_window_top;   // the brightest the sky and sun seen from below may get on the picture, soft, keeping their colour (a sky mood's "under"."top"; 0 = as it falls)
global uniform float water_under_top;    // how bright a wide patch overhead may get over the level water, x it (a level's "under_top", an art lever; 0 = as it falls)
global uniform float water_under_band;   // the pale, broken band of surface far off (a level's "under_band", an art lever); 0 = none
global uniform float water_under_crisp;  // how far the soft rim of each bright ripple overhead is drawn together to an edge (a level's "under_crisp", an art lever; 0 = true)
global uniform float water_under_long;   // the shortest wave the surface is drawn with from below, m (a level's "under_long"; 0 = all)
global uniform float water_under_hue;   // how far the mirror overhead takes the open water's hue (an art lever, 0 = true)
global uniform float water_under_calm;
global uniform float water_under_sand;   // the lit floor's share in the mirror overhead (an art lever, 1 = true): less of it and the surface keeps the water's own clean blue, as over deeper water (the locked garden key frame: L* 53, not 75)
#endif
