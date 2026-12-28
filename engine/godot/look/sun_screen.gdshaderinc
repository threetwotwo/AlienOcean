// The sun under water, once for the whole picture 0.4.0 (60 fps thread, 24 Dec 2026). The light net (12 to 24 texture reads), the level's bright places
// and the movers' shadows (10 to 30 reads) depend only on where a point lies, but every lit material worked them out in its own light(), for every
// triangle a pixel touches: 8 of 68 ms on the lagoon's sand alone (Mac, key view). Unreal draws them once a pixel (a light function in a deferred
// renderer). adapters/godot/sun_screen_effect.gd does the same after the depth pre-pass: r = caustic_net, g = sun_places, b = mover_shade,
// a = the eye's distance to the point it was taken at, m. The maths is pasted from look/caustics.gdshaderinc and look/mover_shade.gdshaderinc: one copy.
// A material asks with SUN_SCREEN(wpos) in its light() and gets a = 1 only where that point is its own: another camera's picture (the
// maps), a see-through thing in front: a = 0, and it reads the net once, plainly, with no mover's
// shade (caustic_net_plain). The full maths is in the programs only with SUN_OWN (look/sun_own.gdshaderinc): tanks, and SunScreenEffect.ON off.
// The distance alone does not tell a thing that is drawn elsewhere than it lies (port_view): the pass finds the true place of what the sea bends (sea_true),
// and is off while a tank has a window (WaterVolume.ports). A new material that draws a thing elsewhere must tell the pass, or not ask it.
#include "res://look/shader_numbers.gdshaderinc"
global uniform sampler2D sun_screen_tex : filter_nearest, repeat_disable;
global uniform vec4 sun_screen_k;   // xy = its size, pixels; z = 1: drawn this frame (lever "sun_once", AO_SUN_ONCE=0 = off); w = the size of the water's mirror, 4096 x + y, if the pass serves it this frame
vec4 sun_screen_at(vec2 frag, vec2 viewport, float dist) {
	if (sun_screen_k.z < 0.5 || (abs(viewport.x - sun_screen_k.x) + abs(viewport.y - sun_screen_k.y) > 0.5 && abs(viewport.x * 4096.0 + viewport.y - sun_screen_k.w) > 0.5)) return vec4(1.0, 1.0, 1.0, 0.0);
	vec4 s = texelFetch(sun_screen_tex, ivec2(frag), 0);
	return vec4(s.rgb, abs(s.a - dist) < 0.01 * dist + 0.005 ? 1.0 : 0.0);
}
// 0.5.0 (26 Dec 2026): a level's "net_hue" parts red and blue at the edges of the net's lines. The pass's b then holds two numbers: the movers' shade (0 to 1) as the digits of a half float, and
// how much more red than blue there is, (r - b) / (r + b), as its power of two and its sign, in steps of a fortieth. No second picture, no wider one.
float sun_seen_shade(float b) {
	if (water_net_hue <= 0.0) return b;
	b = abs(b); return clamp((b * exp2(-floor(log2(b))) - 1.005) / 0.99, 0.0, 1.0);
}
float sun_seen_hue(float b) { return water_net_hue <= 0.0 ? 0.0 : sign(b) * (floor(log2(abs(b))) + 14.0) * 0.025; }
#define SUN_SCREEN(wpos) sun_screen_at(FRAGCOORD.xy, VIEWPORT_SIZE, length((wpos) - INV_VIEW_MATRIX[3].xyz))
#include "res://look/kept_shade.gdshaderinc"   // SUN_ATT(wpos): the sun's shadow, kept or Godot's
