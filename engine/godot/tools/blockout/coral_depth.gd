## The shade between a coral's own balls, ribs and arms, traced once and laid into its paint (25 Dec 2026). A screen shadow is too coarse for gaps of a few millimetres and the place's light grid
## knows whole colonies only, so a soft coral read as melted wax and a sea fan as a flat sheet beside the Blender picture, which traces every gap. From each corner RAYS go out over its open side;
## those that meet the coral itself within REACH of its size are lost light. What light is left in a gap has met the pigment more than once: it goes deeper in the coral's OWN hue, never to grey.
## What stands most open is where a coral grows: it wears the pale tip living corals have (`pale`), and the whole paint loses a little of its strength (`dust`), or pinks glow like plastic in deep blue water.
## Used by coral_trees_bake.gd. By hand: godot --headless --path . --script res://tools/blockout/coral_depth.gd -- <life.res> <out.res> [strength 1.0] [pale 0.25] [dust 0.12]
extends SceneTree
const RAYS := 28
const REACH := 0.22      # x the coral's size: farther off is the place's own shade
const OPEN := 0.85       # the share of corners that stay darker than the paint as it was: the outermost keep it whole
const DARK := 0.5        # how fast a gap loses the paint's strongest colour, and how much faster the others: gold deepens to orange, rose to crimson. At 1.0 and 0.6 they went brown and black, and looked dirty (blind judges)
const RICH := 1.3

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var r: Resource = load(u[0]); var kit: Dictionary = r.get_meta("kit"); var t := Time.get_ticks_msec()
	deepen(kit, float(u[2]) if u.size() > 2 else 1.0, float(u[3]) if u.size() > 3 else 0.25, float(u[4]) if u.size() > 4 else 0.12); r.set_meta("kit", kit)
	print("DEPTH ", (Time.get_ticks_msec() - t) / 1000, " s ", error_string(ResourceSaver.save(r, u[1], ResourceSaver.FLAG_COMPRESS))); quit()

## Every coral of a picture ("pic_") in the kit gets its depth; "all" = the others too.
static func deepen(kit: Dictionary, k := 1.0, pale := 0.25, dust := 0.12, all := false) -> void:
	var jobs := []      # [meshes, level, size, how much]: the hero corals with arms carry some of their maker's own shade: the whole of ours on top turned gold brown
	for n: String in kit:
		if all or n.begins_with("pic_"):
			for c: int in kit[n].mesh.size(): jobs.append([kit[n].mesh, c, float(kit[n].D), k * (0.5 if "staghorn" in n or "thicket" in n else 1.0)])
	var own: Array[Array] = []; own.resize(jobs.size())
	for i in jobs.size(): own[i] = (jobs[i][0][jobs[i][1]] as Mesh).surface_get_arrays(0)
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void: own[i][Mesh.ARRAY_COLOR] = _painted(own[i], jobs[i][2], jobs[i][3], pale, dust), jobs.size(), -1, true); WorkerThreadPool.wait_for_group_task_completion(id)
	for i in jobs.size(): var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, own[i], [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); jobs[i][0][jobs[i][1]] = m

static func _painted(a: Array, size: float, k: float, pale: float, dust: float) -> PackedColorArray:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var f := PackedVector3Array(); f.resize(ix.size())
	for i in ix.size(): f[i] = v[ix[i]]
	var body := TriangleMesh.new(); body.create_from_faces(f); var far := REACH * size; var ways := PackedVector3Array(); var open := PackedFloat32Array(); open.resize(v.size())
	for j in RAYS: var z := 1.0 - 2.0 * (j + 0.5) / RAYS; var w := j * 2.399963; ways.append(Vector3(cos(w), sin(w), 0.0) * sqrt(1.0 - z * z) + Vector3(0, 0, z))
	for i in v.size():      # normal + a point on the unit ball = a cosine share of the half sky before this corner
		var at := v[i] + n[i] * size * 0.0025; var free := 0.0; var turn := Basis(Vector3(0, 0, 1), fmod(i * 0.754877, 1.0) * TAU)
		for w in ways:
			var hit := body.intersect_ray(at, (n[i] * 1.02 + turn * w).normalized())
			free += 1.0 if hit.is_empty() else clampf(at.distance_to(hit.position) / far, 0.0, 1.0)
		open[i] = free / RAYS
	var rank := open.duplicate(); rank.sort(); var full := maxf(rank[int((rank.size() - 1) * OPEN)], 0.05); var out := c.duplicate()
	for i in c.size():
		var x := clampf(open[i] / full, 0.0, 1.0); var l := c[i].get_luminance(); var p := c[i].lerp(Color(l, l, l, c[i].a), dust); var tip := p / maxf(p.r, maxf(p.g, maxf(p.b, 0.001))) * 0.85; tip = tip.lerp(Color(0.85, 0.85, 0.85), 0.1); tip.a = p.a      # (its own hue, lighter: one pale rose for all bleached the golds)
		p = p.lerp(tip, pale * smoothstep(0.55, 1.0, x)); var top := maxf(p.r, maxf(p.g, maxf(p.b, 0.001)))
		out[i] = Color(p.r * lerpf(1.0, pow(x, DARK + RICH * (1.0 - p.r / top)), k), p.g * lerpf(1.0, pow(x, DARK + RICH * (1.0 - p.g / top)), k), p.b * lerpf(1.0, pow(x, DARK + RICH * (1.0 - p.b / top)), k), p.a)
	return out
