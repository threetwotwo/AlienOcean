// The lens held still, 0.1.0 (water and light thread, 23 Dec 2026). TAA moves the lens by a part of a pixel every frame and evens the frames out over time. What is taken out of
// that evening out (the water's surface, adapters/godot/sea_fresh_effect.gd) must be drawn without the move, or it trembles. For vertex(), the point in view space:
//   POSITION = still_lens(PROJECTION_MATRIX, view_point);
global uniform float lens_still;      // 1 = TAA is on and the move is to be left out; 0 = as Godot draws (FSR 2 knows the move and undoes it by itself)
vec4 still_lens(mat4 P, vec3 v) { P[2].xy *= 1.0 - lens_still; return P * vec4(v, 1.0); }
