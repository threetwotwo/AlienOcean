## What is left of a body test's jumps once she is drawn: runs core/m04_body/calm_limbs.gd over rows dumped with BS_SKEL_DUMP and writes them again.
## godot --headless --path . --script res://tools/girl_calm_rows.gd -- OUT_DIR LAND(0|1) a.skel.json ...     then: tools/girl_light/joints.py --rank 20 OUT_DIR/*.skel.json
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args(); DirAccess.make_dir_recursive_absolute(a[0])
	for f in a.slice(2):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f)); var calm = preload("res://core/m04_body/calm_limbs.gd").new(); var names: Array = d.bones; var first := true
		for r in d.rows:
			var B := {}
			for i in names.size():
				var v := func(k: int) -> Vector3: var o := 1 + 12 * i + 3 * k; return Vector3(r[o], r[o + 1], r[o + 2])
				B[names[i]] = Transform3D(Basis(v.call(1), v.call(2), v.call(3)).orthonormalized(), v.call(0))
			var C: Dictionary = calm.step(B, float(a[1]), 0.0 if first else float(d.dt)); first = false
			for i in names.size():
				var x: Transform3D = C[names[i]]; var o := 1 + 12 * i
				for k in 4: var w: Vector3 = x.origin if k == 0 else x.basis[k - 1]; for m in 3: r[o + 3 * k + m] = w[m]
		var g := FileAccess.open(a[0].path_join(f.get_file()), FileAccess.WRITE); g.store_string(JSON.stringify(d)); g.close(); print(f.get_file(), " taken over ", calm.caught)
	quit()
