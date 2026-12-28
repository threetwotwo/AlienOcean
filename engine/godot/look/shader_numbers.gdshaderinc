// Shader numbers 1.0.0 (24 Dec 2026, 60 fps thread): the settings of the look that stand still while the game is played, all in one place. As uniforms every
// program carried them, and with them all that a setting switches off: the haze a third heavier than it need be, the sea from below a fifth, rock a tenth
// (tools/m1_weight). In the game adapters/godot/shader_numbers.gd writes them into the programs as numbers (`const float water_style = 1.0;`) before
// these are built; tools and tests read them as the uniforms that stand here. A new setting belongs here if a level sets it once, not if it moves with the
// eye, the hour or the weather; WorldRoot sets it with ShaderNumbers.put.
#ifndef SHADER_NUMBERS
#define SHADER_NUMBERS
// from the start of the game (their values: WorldRoot.declare_globals)
global uniform float water_fog_spectral;   // v8 lever (AO_FOG_SPECTRAL): extra per-channel loss on the eye's path toward the far water, 0 = off, 1 = brief
global uniform float water_glow_de;
global uniform float water_glow_exact;
global uniform float water_glow_floor;   // 1 = the haze's sand bounce from the drawn floor (default); AO_GLOW_FLOOR=0 = the model floor (old)
global uniform float water_mirror_fe;   // the floor mirror at its true energy (look thread 21 Dec, blind gfe399): style A default (WorldRoot.MIRROR_FLOOR_E); AO_MIRROR_FLOOR_E=0 = the old dimmed, hue-pulled mirror
global uniform float water_ripple_off;   // test lever (AO_RIPPLE_OFF=1): the sand's ripples off (world_surface G.noRipple); 0 = today
global uniform vec2 water_snell;   // v8 lever (AO_SNELL_K, AO_SUN_DISC_K): x = Snell's window sky gain, y = the sun's disc through it; (1, 1) = physical
global uniform float water_under_far;
global uniform float water_under_fold;
global uniform float water_under_lp;   // the shortest reach of water the underside reads, m (look/sea_waves sea_slope_j): larger, calmer shapes
global uniform float water_unified;   // 1 = the unified water test (WorldRoot.WATER_UNIFIED)
global uniform float water_style;   // style candidate (Gary 12 Dec two-style comparison, plans/look/STYLE_AB.md): 0 today, 1 nemo (style A)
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
global uniform float water_sand_slope;   // sand round 3a (Fable method, plans/sand/r2d/FABLE_METHOD.md): sun slope gain on the MESH normal (1 = physical, off), AO_SAND_SLOPE
global uniform float water_sand_warm;   // warm sand (Gary 14 Dec; won blind as A27, default k = 1, AO_SAND_WARM=0 = before): sun under water cream-gold (WorldRoot.shade_tint), style A near cool tint eased off by k
global uniform float water_sand_wet;
global uniform float water_sand_wet_fill;   // 1 = the fill light's sand paint is wet too (22 Dec), 0 = dry as before (AO_SAND_WET_FILL)
global uniform float reef_ao_share;
global uniform float hot_probe;
// from the level (WorldRoot._push_water, _take_level_water, _depth_map)
global uniform float water_ripple;   // the slope (rms, one way) of ripples too fine to be drawn, which make the mirror soft: a slick keeps about .05 to .08 of them, a breeze .1 and more. 0 = only the waves this pixel can't show, below 0 = read point by point as before 24 Dec, which gives grain and trembles (tests)
global uniform vec3 water_rrs_deep;   // the open ocean's Rrs (WaterOptics.OCEAN), past the reef (sea_top blends by floor depth 20-120 m)
global uniform float water_ocean_depth;
global uniform float water_floor_y;
global uniform float water_neutral_z;
global uniform float water_fill_ao;   // 1 = the water's fill goes through Godot's ambient path (SSAO, SSIL, AO occlude it), 0 = emission
global uniform float water_glow_ms;   // 1 = forward scattering kept on the ray (similarity relation), 0 = all scattering lost (as ported)
global uniform float water_sand_pale;   // the share of the floor's own colour taken out of its paint (a level's "sand_pale"); 0 = as painted
global uniform float water_sand_red;    // x the red of the floor's own paint (a level's "sand_red"); 1 = as painted
global uniform float water_sand_far;    // how fast the floor's red goes with the way to the eye, /m past 10 m (a level's "sand_far"); 0 = with everything else
global uniform float water_red_to;      // how far off things still have the red that the eye gives them back, m (a level's "red_to"); 0 = all the way
global uniform float water_sand_deep;    // the floor's paint x k where it lies deep (a level's "sand_deep"; 0 = "sand" everywhere)
global uniform float water_sand_deep_pale; // and how pale it is there (a level's "sand_deep_pale")
global uniform float water_sand_deep_red; // x the red of its paint there (a level's "sand_deep_red"; the deep green light is graded back to white and leaves cream sand rosy)
global uniform float water_sand_deep_m;  // from this many metres down, whole 2 m further (a level's "sand_deep_m")
global uniform float water_sand_deep_shade;  // x the soft light on it there (a level's "sand_deep_shade", an art lever); 1 = true
global uniform float water_net_knots;   // ripples of light: how far their weak lines step back behind the bright knots where lines meet (a level's "net_knots", an art lever); 0 = as the waves gather it
global uniform float water_net_dark;    // x how dark the ground between the lines goes (a level's "net_dark", an art lever); 1 = as much light as the lines took from it
global uniform float water_net_hue;     // how far red and blue part at a line's edges (a level's "net_hue"): 1 = as water bends them, 0 = white light
global uniform float water_sand_cool;   // how far the floor's shade leans to blue-grey (a level's "sand_cool", an art lever); 0 = true
global uniform float water_sand_seam;   // how dark the sand goes where something stands on it, in the sun too (a level's "sand_seam"); 0 = only its shade does
global uniform float reef_gap_dark;   // the same between and under corals and in the rock's cracks (a level's "gap_dark")
global uniform float water_sand_k;   // v8 lever (AO_SAND_K): the floor's paint x this outside the caustic pools; 1 = today
global uniform float water_clear;
global uniform float water_zref;
global uniform float reef_ao_own;   // the share of it: 0 = none, 1 = true
global uniform float water_floor_sun;   // the share of the floor round a thing that lies in the sun and sends its light back up (a level's "floor_sun"); 1 = all of it
global uniform float reef_fill_form;   // how far the water's soft light comes from the sun's side rather than from straight up (a level's "fill_form"); 0 = from straight up
global uniform float reef_shade_water;   // how much of the water's own light a cast shadow still gets, however closed in (a level's "shade_water"); 0 = none on top
global uniform float reef_coral_lit;   // how far a coral takes light as any round thing does (a level's "coral_lit"; look/coral_life); 0 = its coat glows along every outline
global uniform float reef_coral_grain;   // its skin up close as fine even bumps in place of soft dents and ringed cups (a level's "coral_grain"); 0 = the skin of 26 Dec
global uniform float reef_shade_white;
global uniform float reef_shade_lift;
global uniform float reef_fish_shade;   // 1 = rock and coral shade the fish (look/creature_light CREATURE_PLACE), 0 = none of it is read (AO_FISH_SHADE, to time it)
global uniform float reef_shade_open;   // the share of the sun left in a cast shadow (a level's "shade_open", as the sun lamp's shadow_opacity), for what reads the rock's shade itself (look/creature_light creature_rock)
global uniform float reef_shade_deep;   // how much faster than its openness the water's light falls off in a closed-in spot (look/reef_light ao_own); 0 = true
global uniform vec4 water_bathy;
global uniform vec4 water_depth_rect;
#endif
