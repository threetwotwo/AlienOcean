#ifndef SEA_TOUCH_INC
#define SEA_TOUCH_INC
// Reading the touched water (adapters/godot/touch_pool.gd; bubble and splash thread, 28 Dec 2026): the dents, rings, wakes and white that bodies leave on the sea.
// Only in the programs with SEA_TOUCH written in, which the sea wears while something touches it (adapters/godot/sea_touch.gd wear()); asleep there is nothing of this in it.
// look/sea_waves takes it in; its white is look/sea_touch_white.gdshaderinc. Frames: island x, y (north), z up.
global uniform sampler2DArray sea_touch_top : filter_linear_mipmap, repeat_enable;      // height m, slope x, slope y
global uniform sampler2DArray sea_touch_white : filter_linear, repeat_enable;           // cover, 1 = fresh, how far it was carried x, y m
global uniform vec4 sea_touch_at;        // the middles of the 5 m and the 20 m square, island x, y
global uniform vec4 sea_touch_at2;       // of the 72 m square; how many times larger all three are now (a big ship's: TouchPool.scale); 1 = there is something
const float TOUCH_L0[3] = float[](5.0, 20.0, 72.0);
float touch_l(int l) { return TOUCH_L0[l] * max(sea_touch_at2.z, 1.0); }
vec2 touch_mid(int l) { return l == 0 ? sea_touch_at.xy : (l == 1 ? sea_touch_at.zw : sea_touch_at2.xy); }
float touch_in(vec2 x, int l) { vec2 d = abs(x - touch_mid(l)) / touch_l(l); return 1.0 - smoothstep(0.40, 0.48, max(d.x, d.y)); }      // (the picture is wrapped: past its edge it would come again)
// height and slope at a spot; fp = m a pixel (or the mesh) covers there
vec3 touch_top(vec2 x, float fp) {
	vec3 s = vec3(0.0); if (sea_touch_at2.w < 0.5) return s;
	for (int l = 0; l < 3; l++) { float w = touch_in(x, l); if (w > 0.0) s += w * textureLod(sea_touch_top, vec3(x / touch_l(l), float(l)), max(log2(max(fp, 1e-5) * 256.0 / touch_l(l)), 0.0)).xyz; }
	return s;
}
float touch_lift(vec2 x, vec3 cam, float de) {      // for the mesh; at the lens itself the sea keeps its own height, the one the waterline on the lens is drawn by (look/waterline_post.glsl)
	return touch_top(x, de).x * smoothstep(0.35, 1.1, length(x - cam.xy));
}
vec4 touch_white(vec2 x) {
	vec4 o = vec4(0.0); if (sea_touch_at2.w < 0.5) return o; float left = 1.0;
	for (int l = 0; l < 3; l++) { float w = touch_in(x, l) * left; if (w > 0.0) { o += w * textureLod(sea_touch_white, vec3(x / touch_l(l), float(l)), 0.0); left -= w; } }
	return o;
}
#endif
