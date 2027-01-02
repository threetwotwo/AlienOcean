## Sea net 0.1.0 (1 Jan 2027, white water thread; the Mac's run 13: a storm seen from 12 m down took 61 ms, the calm sea 16): a storm's net of triangles, laid in blocks, and only those the eye can see.
## A storm's net is four times as fine as the calm one (WhiteWater.net), 1.3 million triangles, and it was drawn whole, behind the eye and beside the picture too: four fifths of it were thrown away after their corners had been worked out.
## The same net here, corner on corner (SeaSurface.ring_mesh): every ring is twelve blocks of one small mesh, the innermost sixteen, each put in its place by a MultiMesh. Before each picture the blocks whose water can reach it are picked and laid from the near to the
## far, so what a near wave hides is not worked out first. The shader asks for the net's own places alone (VERTEX = where the corner lies in the net; sea_grid), so it knows nothing of the blocks.
class_name SeaNet extends MultiMeshInstance3D
const PUSH := 14.0      # m: no wave pushes the water further sideways than this (and the net moves with the eye in steps of SEA_SNAP)
const CURVE := 2.0e5    # m, look/sea_waves SEA_CURVE_M: far water sinks away behind the bend
static var _made := {}
var mid := PackedVector2Array(); var half := PackedFloat32Array(); var at := PackedFloat32Array(); var shown := PackedInt32Array(); var tris := 0

static func block(n: int) -> ArrayMesh:      # n x n squares of 1 m, its diagonals in turn as in ring_mesh
	if _made.has(n): return _made[n]
	var v := PackedVector3Array(); var idx := PackedInt32Array()
	for j in n + 1: for i in n + 1: v.append(Vector3(i, 0.0, -j))
	for j in n: for i in n:
		var a := j * (n + 1) + i; var b := a + 1; var e := a + n + 1; var c := e + 1
		if (i + j) & 1: idx.append_array([a, c, b, a, e, c])
		else: idx.append_array([a, e, b, b, e, c])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = CornerOrder.of(idx, v); var up := PackedVector3Array(); up.resize(v.size()); up.fill(Vector3.UP); arr[Mesh.ARRAY_NORMAL] = up
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _made[n] = m; return m

func _init(nq: int, levels: int, d0: float) -> void:
	name = "SeaNet"; var n := nq / 2; tris = 2 * n * n; var rows: Array = []
	for l in levels:
		var d := d0 * pow(2.0, l)
		for bj in range(-2, 2): for bi in range(-2, 2):
			if l > 0 and bi >= -1 and bi < 1 and bj >= -1 and bj < 1: continue
			var c := Vector2((bi + 0.5) * n * d, -(bj + 0.5) * n * d); rows.append([c.length(), c, 0.5 * n * d, d, Vector2(bi * n * d, -bj * n * d)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in rows: mid.append(r[1]); half.append(r[2]); at.append_array([r[3], 0, 0, r[4].x, 0, 1, 0, 0, 0, 0, r[3], r[4].y])
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = block(n); multimesh.instance_count = rows.size(); multimesh.buffer = at; multimesh.visible_instance_count = rows.size()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED; custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))

## the blocks that can reach the picture of this eye: still = the level, rise = no wave leaves it by more (m), here = where the waves carry the water that rests under the eye (FftSea.lift_at). Near by the water stands about where that stands: no wave is steeper
## than one in one, none over more than a few metres steeper than .55 (a wave breaks there), and the heights are some pictures old (LATE, m). By the highest wave alone half of the net stayed in: the finest rings lie within that wave's reach on all sides
const LATE := 2.0
func see(cam: Camera3D, still: float, rise: float, here := Vector3.INF) -> void:
	var fr := cam.get_frustum(); var e := cam.global_position; var nx := PackedFloat32Array(); var ny := PackedFloat32Array(); var nz := PackedFloat32Array(); var far_ := PackedFloat32Array()
	for k in range(2, fr.size()): var p := fr[k]; nx.append(p.normal.x); ny.append(p.normal.y); nz.append(p.normal.z); far_.append(p.d - p.normal.dot(Vector3(e.x, still, e.z)))      # (the four sides; the near and the far plane leave all in)
	var got := PackedInt32Array(); var sides := nx.size()
	for i in half.size():
		var c := mid[i]; var reach := c.length() + 1.42 * half[i]; var sink := reach * reach / (2.0 * CURVE); var out := false; var h := half[i] + PUSH; var up := rise; var lift := 0.0
		if here.is_finite():
			var near := minf(reach, 0.55 * reach + 4.0) + LATE
			if near < up: up = near; lift = here.z
			if near < PUSH: h = half[i] + near; c += Vector2(here.x, -here.y)
		for k in sides:
			# (a side's normal looks out of the picture: the block is out when even its innermost corner lies past it)
			if nx[k] * c.x + nz[k] * c.y + ny[k] * lift - absf(nx[k]) * h - absf(nz[k]) * h - absf(ny[k]) * up - maxf(ny[k], 0.0) * sink > far_[k]: out = true; break
		if not out: got.append(i)
	if got == shown: return
	shown = got; var b := PackedFloat32Array(); b.resize(at.size()); var q := 0
	for i in got: for k in 12: b[q] = at[i * 12 + k]; q += 1
	multimesh.buffer = b; multimesh.visible_instance_count = got.size()
