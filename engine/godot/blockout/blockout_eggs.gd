## Blockout eggs 0.1.0 (ecosystem thread, 2 Jan 2027), in grey: a triggerfish's eggs in the middle of her dish: a spongy lump (as big as a fist by the book, ours as two: at a fist's size nobody saw that the dish holds anything), thousands of beads stuck together, weighted with bits of old coral. The beads are small balls on a lump; the rubble a few worn sticks and crumbs.
extends Node3D
var seed_ := 1; var size := 0.21      # m, half across

func _ready() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_ * 77 + 5; var bead := SphereMesh.new(); bead.radius = 0.0100; bead.height = 0.020; bead.radial_segments = 8; bead.rings = 4
	var at: Array = []; var n := 1100
	for i in n:
		var y := 1.0 - 1.75 * (i + 0.5) / n; var a := i * 2.39996; var o := Vector3(sqrt(1.0 - y * y) * cos(a), y, sqrt(1.0 - y * y) * sin(a))
		var lump := 1.0 + 0.16 * sin(o.x * 5.0 + 1.0) * cos(o.z * 4.0) + 0.10 * sin(o.y * 9.0 + o.x * 7.0); var hole := clampf(sin(o.x * 17.0) * sin(o.y * 15.0 + 1.0) * sin(o.z * 16.0 + 2.0) * 3.0, 0.0, 1.0)      # (its pores)
		at.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(o.x * 1.15, maxf(o.y * 0.72 + 0.35, -0.1), o.z) * size * lump * (1.0 - 0.22 * hole)))
	var core := SphereMesh.new(); core.radius = size * 0.80; core.height = size * 1.25; core.radial_segments = 16; core.rings = 10; _many(core, [Transform3D(Basis().scaled(Vector3(1.15, 1, 1)), Vector3.UP * size * 0.30)], Color(0.62, 0.28, 0.17), 0.6)      # (between the beads one sees more beads, not the sand)
	_many(bead, at, Color(0.98, 0.56, 0.32), 0.3, true)
	var stick := CapsuleMesh.new(); stick.radius = 0.011; stick.height = 0.085; stick.radial_segments = 8; stick.rings = 3; var crumb := SphereMesh.new(); crumb.radius = 0.02; crumb.height = 0.032; crumb.radial_segments = 8; crumb.rings = 5; var s: Array = []; var c: Array = []
	for i in 22:
		var a := rng.randf() * TAU; var r := size * 1.15 + absf(rng.randfn(0.0, 0.16)); var k := rng.randf_range(0.55, 1.35); var q := Vector3(cos(a) * r, 0.004 + 0.10 * r * r, sin(a) * r)
		if i % 3 == 0: c.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), a, 0)).scaled(Vector3(k, k * 0.8, k * 1.3)), q))
		else: s.append(Transform3D(Basis.from_euler(Vector3(PI / 2 + rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)).scaled(Vector3.ONE * k), q))
	_many(stick, s, Color(0.72, 0.68, 0.60), 0.9); _many(crumb, c, Color(0.66, 0.62, 0.56), 0.9)
func _many(mesh: Mesh, at: Array, paint: Color, rough: float, clear := false) -> void:      # clear: wet beads, light comes through those on top and the low ones and the pores stay deep
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = clear; m.mesh = mesh; m.instance_count = at.size()
	for i in at.size():
		m.set_instance_transform(i, at[i])
		if clear: var o: Vector3 = at[i].origin; var up := clampf(o.y / size / 1.2, 0.0, 1.0); m.set_instance_color(i, Color(0.62, 0.36, 0.34).lerp(Color(1.12, 1.18, 1.30), up * (0.8 + 0.35 * sin(i * 7.7))))
	var mat := StandardMaterial3D.new(); mat.albedo_color = paint; mat.roughness = rough; mat.vertex_color_use_as_albedo = clear; var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.visibility_range_end = 16.0; add_child(mi)
