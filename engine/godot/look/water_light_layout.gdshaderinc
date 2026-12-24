// The table's lay-out, one text for who writes it (water_light_table.gdshader) and who reads it (water_light_read). WL_W x (4 WL_H), four blocks one above the other.
// Every row is a depth: v = z / (z + WL_Z), the first metres finest, no end below. Columns:
//   block 0, 1  the water's own glow along a ray (w_glow) = block 0 + block 1 x the sun's lobe, as a share of what the ray has lost (1 - T; up and level: to the surface or without end).
//               x: the ray's slope, signed root of r.y, finest at the level rays. What cuts sharply (the floor coming in sight, the edge of Snell's window) the reader does itself
//   block 2     the sun's lobe (w_sun_phase), x: root of (1 - cosine) / 2, finest toward the sun
//   block 3     numbers of the depth alone, a column each
#define WL_W 96.0
#define WL_H 96.0
#define WL_Z 16.0
#define WL_FILL0 0.0      // wd_fill at up 0, no veil
#define WL_FILL1 1.0      // at up 1: the sky's light alone
#define WL_VEIL 2.0       // what the veil adds at up 0
#define WL_TD 3.0         // w_Td, all of the sun that comes down
#define WL_SAND 4.0       // the sunlit sand's own light (w_floor_nits_by; the same in every row)
