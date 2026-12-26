// The deep light net 0.1.0 (water and light thread, 24 Dec 2026), pass 1 of 2: the sea's surface folded onto the floor. A fine grid lies on the still surface; every corner
// goes where its sunlight lands, x + h g(x) (h = BEND x depth, g = the waves' slope), and a triangle's light is the ground it left over the ground it covers. Triangles that
// land on each other add up, so lines cross and close as real ones do; the shallow map (look/caustics_focus) follows one ray back and knows only one sheet.
// WHY A SECOND NET: the shallow map reads waves under 2.56 m, the lagoon's. Eight metres down the light is gathered by waves of 1 to 3 m, and in a breeze nine tenths of the
// slope is theirs (garden sea: .0115 of slope variance against .0013). Without them the sand lay in soft wide bands of a third of the true swing.
// Its tile is the sea's own second patch (21.4 m), so it repeats no sooner than the waves overhead do, and each line lies under the wave that casts it.
// Three meshes, one a depth, each in its own colour channel. Drawn by adapters/godot/caustics_map.gd.
shader_type canvas_item;
render_mode blend_add, unshaded;
global uniform sampler2DArray sea_deriv : filter_linear_mipmap, repeat_enable;   // rg = the height's slope
global uniform vec4 sea_patch;
uniform float depth = 8.0;
uniform float px = 1024.0;                    // the map's size
uniform float cell_m = 0.08;                  // the grid's step: finer waves are left to the blur
uniform float long_m = 0.0;                   // a level's "net_long": only waves longer than this gather the light, and as much more strongly as they are fewer (ART: long, whole lines round large calm cells
                                              // that the eye can follow from picture to picture; with every wave a line lives a tenth of a second). 0 = all waves, as they are
uniform vec3 channel = vec3(1.0, 0.0, 0.0);
const float BEND = 0.24981;                   // 1 - 1/1.333
const float CAP = 60.0;                       // a fold's edge is endlessly bright and endlessly thin
varying vec2 from;
void vertex() {
	vec2 x = VERTEX;                          // m, where the ray enters
	float fine_m = sea_patch.y / round(sea_patch.y / sea_patch.z);      // the short waves' patch, a hair off its size so that it closes at the tile's edge
	vec2 g = textureLod(sea_deriv, vec3(x / sea_patch.y, 1.0), 0.0).rg + textureLod(sea_deriv, vec3(x / fine_m, 2.0), max(log2(cell_m * 256.0 / fine_m), 0.0)).rg;
	float gather = 1.0;
	if (long_m > 0.0) { g = textureLod(sea_deriv, vec3(x / sea_patch.y, 1.0), max(log2(long_m * 128.0 / sea_patch.y), 0.0)).rg; gather = max(long_m / 0.47, 1.0); }
	from = x * px / sea_patch.y;
	VERTEX = (x + BEND * gather * depth * g) * px / sea_patch.y;
}
void fragment() {
	vec2 a = dFdx(from), b = dFdy(from);
	COLOR = vec4(channel * min(abs(a.x * b.y - a.y * b.x), CAP), 1.0);
}
