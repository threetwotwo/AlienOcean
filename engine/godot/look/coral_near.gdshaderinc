// Coral near bodies 0.1.0 (hero corals thread, 22 Dec 2026): the tubes a staghorn's side polyps sit in, real shapes inside about 1.3 m.
// They are a second mesh of the piece (tools/reef/kit/hero_export.py, <piece>_near.glb). Farther out each one has sunk back into the arm it grew from and
// the mesh is not drawn (world_dress/dress_cell.gd, NEAR_END); there the same tubes are shading only (look/coral_macro.gdshaderinc), so nothing pops.
// Only on an instance that says so (seabed_surface near_k = 1). Per vertex: UV.x = -(how far it stands out of the arm, m), UV2 = the arm's outward direction there (octahedral).
const vec2 CORAL_NEAR_M = vec2(1.3, 2.1);   // fully out, fully sunk (m from the eye); dress_cell NEAR_END is the second one

vec3 coral_near(vec3 v, vec2 uv, vec2 oct, float dist) {
	vec3 o = vec3(oct, 1.0 - abs(oct.x) - abs(oct.y)); float t = max(-o.z, 0.0);
	o.xy += vec2(o.x >= 0.0 ? -t : t, o.y >= 0.0 ? -t : t);
	return v + normalize(o) * uv.x * smoothstep(CORAL_NEAR_M.x, CORAL_NEAR_M.y, dist);
}
