// Plain light 0.1.0 (speed thread, 28 Dec 2026): Godot's own light() for a shader that has none of its own (its diffuse_burley and specular_schlick_ggx, same numbers), so that the sun's shade can be asked of
// SUN_ATT: with the kept sun shade (adapters/godot/kept_shade.gd) Godot's shadow map is off, and what Godot lights by itself would stand in the sun under every rock.
// Before the include: varying vec3 pl_pos (world, set in vertex()).
#include "res://look/sun_screen.gdshaderinc"
void light() {
	float att = SUN_ATT(pl_pos), nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 1e-4), a = ROUGHNESS * ROUGHNESS;
	vec3 H = normalize(VIEW + LIGHT); float nh = clamp(dot(NORMAL, H), 0.0, 1.0), lh = clamp(dot(LIGHT, H), 0.0, 1.0);
	float f90 = 2.0 * lh * lh * ROUGHNESS - 0.5, ql = 1.0 - nl, qv = 1.0 - nv; ql *= ql * ql * ql * ql; qv *= qv * qv * qv * qv;
	DIFFUSE_LIGHT += LIGHT_COLOR * att * nl / PI * (1.0 + f90 * qv) * (1.0 + f90 * ql) * (1.0 - METALLIC);
	float k = nh * a, d = a / max(1.0 - nh * nh + k * k, 1e-7), D = d * d / PI, G = 0.5 / mix(2.0 * nl * nv, nl + nv, a), q = 1.0 - lh; q *= q * q * q * q;
	vec3 f0 = mix(vec3(0.08 * SPECULAR_AMOUNT), ALBEDO, METALLIC); SPECULAR_LIGHT += LIGHT_COLOR * att * nl * D * G * (f0 + (clamp(50.0 * f0.g, METALLIC, 1.0) - f0) * q);
}
