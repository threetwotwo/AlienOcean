// Coral tones 0.1.0 (reef thread, 22 Dec 2026). WRITTEN by tools/reef/kit/coral_kit.py tones_inc(); change the colours there, never here.
// A kit coral's vertex alpha is its place on a paint ramp (0 foot and heart, .5 living skin, 1 growing rim); INSTANCE_CUSTOM.z of a grown colony is 10 + the tone it wears (less than 10 = the paint in its file: cells from before 0.6 carry their seat normal there),
// INSTANCE_CUSTOM.w how light it is (1 = as painted). 1 cream, 2 teal, 3 orange, 4 lilac, 5 sage, 6 ochre, 7 rose, 8 moss, 9 sea, 10 wine
const vec3 CORAL_TONES[30] = {
	vec3(0.3712, 0.2542, 0.2384),
	vec3(0.7913, 0.6105, 0.3467),
	vec3(0.9647, 0.8714, 0.6724),
	vec3(0.0723, 0.2623, 0.3140),
	vec3(0.1590, 0.5711, 0.4793),
	vec3(0.5841, 0.8963, 0.7454),
	vec3(0.4508, 0.0685, 0.0452),
	vec3(0.8550, 0.2542, 0.0595),
	vec3(1.0000, 0.6240, 0.2747),
	vec3(0.1946, 0.0976, 0.4233),
	vec3(0.4621, 0.2582, 0.7454),
	vec3(0.8550, 0.6867, 0.9647),
	vec3(0.1144, 0.2623, 0.1070),
	vec3(0.3613, 0.5776, 0.1329),
	vec3(0.7605, 0.8714, 0.3712),
	vec3(0.4179, 0.1441, 0.0648),
	vec3(0.8228, 0.4397, 0.0762),
	vec3(1.0000, 0.7835, 0.3325),
	vec3(0.4342, 0.0685, 0.1878),
	vec3(0.8550, 0.2232, 0.3515),
	vec3(1.0000, 0.5906, 0.6308),
	vec3(0.1500, 0.2232, 0.1812),
	vec3(0.4233, 0.5210, 0.2789),
	vec3(0.7758, 0.8308, 0.5647),
	vec3(0.0284, 0.1746, 0.2462),
	vec3(0.0908, 0.4508, 0.4179),
	vec3(0.4564, 0.8070, 0.7011),
	vec3(0.3325, 0.0296, 0.1384),
	vec3(0.7157, 0.1144, 0.2623),
	vec3(0.9301, 0.4678, 0.5520)};
vec3 coral_tone(vec3 own, float v, float tone, float light) {
	if (tone < 10.5) return own;
	int i = clamp(int(tone + 0.5) - 11, 0, 9) * 3; v = clamp(v, 0.0, 1.0) * 2.0;
	return light * (v < 1.0 ? mix(CORAL_TONES[i], CORAL_TONES[i + 1], v) : mix(CORAL_TONES[i + 1], CORAL_TONES[i + 2], v - 1.0));
}
