// Screen AO 0.1.0 (ao thread, 28 Nov 2026): the CORTAO result (adapters/godot/cortao_effect.gd) for the lit materials.
// Godot applies its own SSAO as ao = min(ao, ssao) on the ambient / GI only; with CORTAO on, Godot's SSAO is off and each lit
// material does the same with this: AO = min(AO, screen_ao(SCREEN_UV)); so the fill is occluded and the sun / light net are not.
// cortao_ao: r = occlusion (1 = open), gba = view-space bent normal * 0.5 + 0.5. cortao_on 0 = off (returns 1).
global uniform sampler2D cortao_ao;
global uniform float cortao_on;
float screen_ao(vec2 suv) {
	return cortao_on > 0.5 ? texture(cortao_ao, suv).r : 1.0;
}
// The light that bounces INSIDE a hollow (water and light thread, 22 Dec: near-black shade under ledges close to the eye). Occlusion counts every
// near surface as black, but sand and rock send on half of what reaches them, so a hollow fills with its own bounced light. The fit of
// Jimenez et al. 2016 (Practical Realtime Strategies for Accurate Indirect Occlusion): what is left open, given the surface's own paint
// (its luminance here: AO is one number). Open places stay as they are; the darkest hollows gain about 2x. 1 = on, 0 = off (WorldRoot.AO_BOUNCE)
global uniform float ao_bounce_k;
float ao_open(float ao, vec3 paint) {
	float r = clamp(dot(paint, vec3(0.2126, 0.7152, 0.0722)), 0.0, 0.9);
	float o = ((ao * (2.0404 * r - 0.3324) + 0.6417 - 4.7951 * r) * ao + 2.7552 * r + 0.6903) * ao;
	return mix(ao, max(ao, o), ao_bounce_k);
}
vec3 screen_bent_normal(vec2 suv, vec3 view_normal) {
	return cortao_on > 0.5 ? normalize(texture(cortao_ao, suv).gba * 2.0 - 1.0) : view_normal;
}
