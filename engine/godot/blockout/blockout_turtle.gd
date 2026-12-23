## Blockout turtle 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): the drawn turtle of blockout_rider.gd: one smooth
## shell with a flat belly, a head, tapered flippers. (Sixteen overlapping balls read as a grub when lit from the side.)
## Only what is seen: the shell follows the same radius the rider's surface() answers with, each flipper stays inside its
## contact plate, so riding, holding and the collision body are as they were.
extends RefCounted

const Species := preload("res://blockout/blockout_species.gd")

## wide, flat: the rider's half width and half height over radius(); belly: how deep the underside is against the top
static func shell(prof: Dictionary, len: float, wide: float, flat: float, belly := 0.55) -> ArrayMesh:
	var rows := []
	for i in 29:
		var u := 0.5 - 0.5 * cos(PI * i / 28.0); var r := Species.radius(prof, u) * len * (1.0 if i in range(1, 28) else 0.0); var row := []
		for j in 24:
			var a := TAU * j / 24.0; var y := sin(a)
			row.append(Vector3(cos(a) * r * wide, y * r * flat * (1.0 if y > 0.0 else belly), (u - 0.5) * len))
		rows.append(row)
	return _skin(rows)

## a flipper along x (side +1 / -1), root a fifth of its length inside the shell: broad at the root, swept back, narrow at the tip; size = its contact plate
static func flipper(size: Vector3, side: float) -> ArrayMesh:
	var rows := []
	for i in 11:
		var k := i / 10.0; var c := size.z * 0.5 * (1.0 - 0.72 * k * k) * (1.0 if k < 1.0 else 0.0); var back := size.z * 0.5 * (0.72 * k * k); var row := []
		for j in 12:
			var a := TAU * j / 12.0
			row.append(Vector3(side * size.x * (1.2 * k - 0.2), sin(a) * size.y * 0.5 * (1.0 - 0.6 * k), back + cos(a) * c))
		rows.append(row)
	return _skin(rows)

## closes rings of points into one smooth skin, facing outward whichever way the rings run (its volume tells)
static func _skin(rows: Array) -> ArrayMesh:
	var tris := []; var vol := 0.0; var m: int = rows[0].size()
	for i in rows.size() - 1:
		for j in m:
			var a: Vector3 = rows[i][j]; var b: Vector3 = rows[i][(j + 1) % m]; var c: Vector3 = rows[i + 1][j]; var d: Vector3 = rows[i + 1][(j + 1) % m]
			for t in [[a, b, c], [b, d, c]]: tris.append(t); vol += t[0].dot(t[1].cross(t[2]))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for t in tris:
		for k in ([0, 1, 2] if vol < 0.0 else [0, 2, 1]): st.add_vertex(t[k])      # Godot's front faces run clockwise
	st.index(); st.generate_normals()
	return st.commit()
