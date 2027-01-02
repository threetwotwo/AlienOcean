// One look into the water's light table (look/water_light_layout: what stands where; look/water_light_table.gdshader draws it, adapters/godot/water_light_table.gd keeps it).
#ifndef WL_MAP
#define WL_MAP
#include "res://look/water_light_layout.gdshaderinc"
global uniform sampler2D water_light_map : filter_linear, repeat_disable;
vec4 wl_at4(float u, float v, float block) {      // (texel centres: a block never bleeds into the next)
	return textureLod(water_light_map, vec2((u * (WL_W - 1.0) + 0.5) / WL_W, (block * WL_H + v * (WL_H - 1.0) + 0.5) / (WL_BLOCKS * WL_H)), 0.0);
}
vec3 wl_at(float u, float v, float block) { return wl_at4(u, v, block).rgb; }
float wl_v(float z) { return z / (z + WL_Z); }
vec3 wl_col(float k, float v) { return wl_at(k / (WL_W - 1.0), v, 3.0); }
#endif
