#ifndef SEA_TOUCH_INC
#define SEA_TOUCH_INC
// Reading the touched water (adapters/godot/touch_pool.gd; bubble and splash thread, 28 Dec 2026): the dents, rings, wakes and white that bodies leave on the sea.
// Only in the programs with SEA_TOUCH written in, which the sea wears while something touches it (adapters/godot/sea_touch.gd wear()); asleep there is nothing of this in it.
// look/sea_waves takes it in; its white is look/sea_touch_white.gdshaderinc. Frames: island x, y (north), z up.
global uniform sampler2DArray sea_touch_top : filter_linear_mipmap, repeat_enable;      // height m, slope x, slope y, air under the surface 0..1
global uniform sampler2DArray sea_touch_white : filter_linear, repeat_enable;           // cover, 1 = fresh, how far it was carried x, y m
global uniform vec4 sea_touch_at;        // the middles of the 5 m and the 20 m square, island x, y
global uniform vec4 sea_touch_at2;       // of the 72 m square; how many times larger all three are now (a big ship's: TouchPool.scale); 1 = there is something
global uniform vec4 sea_touch_rest;      // how far the waves have pushed the water near the body, island m; z: 1 = the pool lies where the water rests (a storm), 0 = it lies in the world
vec2 touch_xy(vec2 world_, vec2 still_) { return sea_touch_rest.z > 0.5 ? still_ : world_; }
const float TOUCH_L0[3] = float[](5.0, 20.0, 72.0);
float touch_l(int l) { return TOUCH_L0[l] * max(sea_touch_at2.z, 1.0); }
vec2 touch_mid(int l) { return l == 0 ? sea_touch_at.xy : (l == 1 ? sea_touch_at.zw : sea_touch_at2.xy); }
float touch_in(vec2 x, int l) { vec2 d = abs(x - touch_mid(l)) / touch_l(l); return 1.0 - smoothstep(0.40, 0.48, max(d.x, d.y)); }      // (the picture is wrapped: past its edge it would come again)
// height and slope at a spot; fp = m a pixel (or the mesh) covers there
vec4 touch_all(vec2 x, float fp) {      // (the waves of the three squares add up, each holds its own lengths; the air is the same in all: the finest that has it says)
	vec4 s = vec4(0.0); if (sea_touch_at2.w < 0.5) return s; float left = 1.0;
	for (int l = 0; l < 3; l++) { float w = touch_in(x, l); if (w > 0.0) { vec4 q = textureLod(sea_touch_top, vec3(x / touch_l(l), float(l)), max(log2(max(fp, 1e-5) * 256.0 / touch_l(l)), 0.0)); s += w * vec4(q.xyz, q.w * left); left *= 1.0 - w; } }
	return s;
}
vec3 touch_top(vec2 x, float fp) { return touch_all(x, fp).xyz; }
float touch_lift(vec2 x, vec2 still_, vec3 cam, float de) {      // for the mesh; at the lens itself the sea keeps its own height, the one the waterline on the lens is drawn by (look/waterline_post.glsl)
	return touch_top(touch_xy(x, still_), de).x * smoothstep(0.35, 1.1, length(x - cam.xy));
}
// the water that climbs a rock in the surf and runs back (adapters/godot/rock_wash.gd): how much higher than the sea's own waves m, depth of the water there m, white 0..1, the height the net has there m over the still sea
global uniform sampler2D wash_top : filter_linear, repeat_disable;
global uniform vec4 wash_at;             // the middle, island x, y, its size m, 1 = there is one
float wash_in(vec2 x) { vec2 d = abs(x - wash_at.xy) / max(wash_at.z, 1.0); return wash_at.w < 0.5 ? 0.0 : 1.0 - smoothstep(0.47, 0.495, max(d.x, d.y)); }
// how much of the pool's own white is still to be drawn straight: where the foam map lies it has the white (look/sea_touch_wake.glsl), here stays only the thin sheet on the stone
float wash_own(vec2 x, float deep) { return 1.0 - touch_in(x, 2) * smoothstep(0.10, 0.60, deep); }
vec4 wash_read(vec2 x) { return textureLod(wash_top, (x - wash_at.xy) / wash_at.z + 0.5, 0.0); }
// the sea's net there, z = its height by the waves it carries: the pool's own height, and toward the rim only what the pool adds. (Added all the way in, every wave too short for the net but not for the pool stood on the ledge as a tower of water)
float wash_z(vec2 x, float z) { float w = wash_in(x); if (w <= 0.0) return z; vec4 q = wash_read(x); vec2 d = abs(x - wash_at.xy) / wash_at.z; float e = wash_at.z / 100.0, n = 0.2 * (q.w + wash_read(x + vec2(e, 0.0)).w + wash_read(x - vec2(e, 0.0)).w + wash_read(x + vec2(0.0, e)).w + wash_read(x - vec2(0.0, e)).w);      // (rounded over two hands: a surge's brow was a sharp edge, like ice)
	return mix(z + w * q.x, n, 1.0 - smoothstep(0.34, 0.46, max(d.x, d.y))); }
vec2 wash_slope(vec2 x, float fp) {      // (only where there is water enough to be a sea: where the sheet goes under the stone its steps lit up as folds)
	float w = wash_in(x); if (w <= 0.0) return vec2(0.0); float e = max(wash_at.z / 100.0, fp); vec4 a = wash_read(x + vec2(e, 0.0)), b = wash_read(x - vec2(e, 0.0)), c = wash_read(x + vec2(0.0, e)), d = wash_read(x - vec2(0.0, e));
	w *= smoothstep(0.10, 0.45, min(min(a.y, b.y), min(c.y, d.y))); vec2 s = vec2(a.x - b.x, c.x - d.x) / (2.0 * e); return w * s / max(1.0, length(s) / 0.7);
}
// a ship's wake (adapters/godot/wake_water.gd): foam, air under the water, how hard it boils, how fresh; and how far the boil lifts the water, how it runs
global uniform sampler2D wake_top : filter_linear_mipmap, repeat_disable;
global uniform sampler2D wake_form : filter_linear, repeat_disable;
global uniform vec4 wake_at;             // the middle, island x, y, its size m, 1 = there is one
vec2 wake_uv(vec2 still_) { return (still_ - wake_at.xy) / wake_at.z + 0.5; }
float wake_in(vec2 still_) { vec2 d = abs(still_ - wake_at.xy) / max(wake_at.z, 1.0); return wake_at.w < 0.5 ? 0.0 : 1.0 - smoothstep(0.42, 0.495, max(d.x, d.y)); }
float wake_lift(vec2 still_, float de) { float w = wake_in(still_) * (1.0 - smoothstep(1.0, 3.5, de * 254.0 / max(wake_at.z, 1.0))); return w > 0.0 ? w * textureLod(wake_form, wake_uv(still_), 0.0).r : 0.0; }
vec2 wake_slope(vec2 still_, float fp) {
	float w = wake_in(still_); if (w <= 0.0) return vec2(0.0); float e = max(wake_at.z / 512.0, fp);
	return w * vec2(textureLod(wake_form, wake_uv(still_ + vec2(e, 0.0)), 0.0).r - textureLod(wake_form, wake_uv(still_ - vec2(e, 0.0)), 0.0).r, textureLod(wake_form, wake_uv(still_ + vec2(0.0, e)), 0.0).r - textureLod(wake_form, wake_uv(still_ - vec2(0.0, e)), 0.0).r) / (2.0 * e);
}
vec4 touch_white(vec2 x) {
	vec4 o = vec4(0.0); if (sea_touch_at2.w < 0.5) return o; float left = 1.0;
	for (int l = 0; l < 3; l++) { float w = touch_in(x, l) * left; if (w > 0.0) { o += w * textureLod(sea_touch_white, vec3(x / touch_l(l), float(l)), 0.0); left -= w; } }
	return o;
}
#endif
