// Screen AO 0.2.0 (ao thread, 28 Nov 2026; own_shade: seagrass thread, 23 Dec; 0.2.0 only for the eye's own picture: water and light thread, 23 Dec): the CORTAO result (adapters/godot/cortao_effect.gd) for the lit materials.
// Godot applies its own SSAO as ao = min(ao, ssao) on the ambient / GI only; with CORTAO on, Godot's SSAO is off and each lit
// material does the same with this: AO = min(AO, screen_ao(SCREEN_UV)); so the fill is occluded and the sun / light net are not.
// cortao_ao: r = occlusion (1 = open), gba = view-space bent normal * 0.5 + 0.5. cortao_on 0 = off (returns 1).
global uniform sampler2D cortao_ao;
global uniform float cortao_on;
// The result is the EYE's picture. Any other camera that draws the same materials (the water's mirror, the floor map) has something else standing at that place of its
// screen: there is no answer for it, so it gets 1 (its reef light and own AO stay). A camera is known by its picture's size: suv runs from 0 to 1 over it, so its
// slope is one over the size. (Not a macro with CAMERA_VISIBLE_LAYERS as MIRROR_CLIP: Godot can't read a file that is named as a macro in it.)
bool eye_picture(vec2 suv) { vec2 r = vec2(dFdx(suv.x), dFdy(suv.y)) * vec2(textureSize(cortao_ao, 0)); return all(lessThan(abs(abs(r) - 1.0), vec2(0.01))); }
float screen_ao(vec2 suv) {
	return cortao_on > 0.5 && eye_picture(suv) ? texture(cortao_ao, suv).r : 1.0;
}
// What a material says instead when it knows itself how much of the water's light is left at a point (a leaf counts the leaves over it): AO = own_shade(open);
// The screen's shade sees the same neighbours, so on top of that it would count them twice (seagrass 22 Dec: the inside of a bed went black, L 22 for 33).
// It changes nothing in the picture; tests/test_screen_ao_gate.gd takes it as the answer, but not with a fixed number in it.
float own_shade(float open) { return open; }
vec3 screen_bent_normal(vec2 suv, vec3 view_normal) {
	return cortao_on > 0.5 && eye_picture(suv) ? normalize(texture(cortao_ao, suv).gba * 2.0 - 1.0) : view_normal;
}
