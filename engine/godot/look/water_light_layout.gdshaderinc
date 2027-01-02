// The table's lay-out, one text for who writes it (water_light_table.gdshader) and who reads it (water_light_map, water_light_read, water_fill_read). WL_W x (WL_BLOCKS WL_H), seven blocks one above the other.
// Every row is a depth: v = z / (z + WL_Z), the first metres finest, no end below. Columns:
//   block 0, 1  the water's own glow along a ray (w_glow) = block 0 + block 1 x the sun's lobe, as a share of what the ray has lost (1 - T; up and level: to the surface or without end).
//               x: the ray's slope, signed root of r.y, finest at the level rays. What cuts sharply (the floor coming in sight, the edge of Snell's window) the reader does itself
//   block 2     the sun's lobe (w_sun_phase), x: root of (1 - cosine) / 2, finest toward the sun
//   block 3     numbers of the depth alone, a column each
//   block 4     what the albedo of a lit surface carries (w_fill_ratio), x: how far it faces up, 0 to 1
//   block 5     block 0 as it is where the ground has fallen away all round: the open sea's light from below in place of the lagoon's
//   block 6     the water and the floor below as the surface's underside mirrors them along a ray up, x and y: the ray's level part / root of (1 + r.y), the zenith in the middle, level rays on the rim (no depth here)
//   (a in block 1: how much of blocks 0 and 1 is the open sea's water already)
//   (a in blocks 0 and 5: the share of that light that is the sky's, which a low sun makes brighter on its own side, w_sky_side)
#ifndef WL_W
#define WL_W 96.0
#define WL_H 96.0
#define WL_BLOCKS 7.0
#define WL_Z 16.0
#define WL_FILL0 0.0      // wd_fill at up 0, no veil
#define WL_FILL1 1.0      // at up 1: the sky's light alone
#define WL_VEIL 2.0       // what the veil adds at up 0
#define WL_TD 3.0         // w_Td, all of the sun that comes down
#define WL_SAND 4.0       // the sunlit sand's own light (wd_sand_drawn, as deep as the seabed under the eye lies; the same in every row)
#define WL_DOWN 5.0       // w_fill at up 0: what comes from below
#define WL_UP 6.0         // w_fill at up 1: the sky
#define WL_BOUNCE 7.0     // style A's own sand bounce (w_bounce_deep): what a face looking down gets
#define WL_SUN 8.0        // w_Td over w_Td(water_zref): the sun at this depth, as a share of what the sun lamp gives
#define WL_ONCE 9.0       // the same in every row: the sun's glow in the open sea over that in the lagoon; a: 1 / the metres over which the water's glow forms
#endif
