// Needs look/caustics.gdshaderinc included first (the sun map).
// a speck adrift in the water at p, z m down, against one in the level's plain sun: bright where a beam passes, a quarter of it (the sky's light) between the beams
// (squared: an art gain, so a beam reads by its specks). look/mote_light.gdshaderinc reads it for both layers of motes
float sun_speck(vec3 p, float z, vec3 sun_w) {
	if (water_sun_org.w <= 0.0) return 1.0;
	float s = sun_places(p.xz + sun_w.xz * (max(z, 0.0) / max(sun_w.y, 0.2))) / water_sun_org.w;
	return min(0.25 + 0.75 * s * s, 4.0);
}
