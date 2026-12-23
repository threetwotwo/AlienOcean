## The lagoon's ground as the game stands it (reef life, 22 Dec 2026): level sand tiles, the built floor pack and the dress with every rock and
## coral seated by DressCell.seat, in TestLevel's own order, without the game round it (headless, ~10 s). Used by tools/reef/reef_skin_dress.gd
## (the ground the reef grows on) and tests/test_lagoon_reef.gd (does the locked reef still stand on it), so the two can't differ.
class_name ReefGameGround
extends RefCounted

const TILES := "res://assets/world/lagoon_base"
const DRAWN := 1 << 21      # physics layer of solid(): the drawn triangles, clear of the game's own collision hulls
const SAND := 1 << 18       # the sand and what lies on it, without the rocks (buried)
var lagoon: Node3D
var dress: DressCell
var floor_: LayeredFloor
var y0 := {}                # dress item index -> its height before seating

## null when the assets are missing or the floor pack was built for another layout.
static func build(tree: SceneTree, manifest: String, pieces: String, pack := "") -> ReefGameGround:
	if not DirAccess.dir_exists_absolute(TILES): push_error("no lagoon pieces (tools/fetch_assets.py)"); return null
	ShadowCopy.on = false   # the drawn rock only: a shadow copy is no ground
	var g := ReefGameGround.new(); g.dress = DressCell.new(); g.dress.setup(manifest, pieces)
	if g.dress.manifest.is_empty(): push_error("no manifest " + manifest); return null
	g.lagoon = Node3D.new(); tree.root.add_child(g.lagoon)
	for f in DirAccess.get_files_at(TILES):
		if not f.begins_with("LG_floor") or not f.ends_with(".glb"): continue
		var sc := GlbLoader.load_scene(TILES.path_join(f)); g.lagoon.add_child(sc)
		for mi in sc.find_children("*", "MeshInstance3D", true, false): mi.create_trimesh_collision()
	g.floor_ = LayeredFloor.lay(pack if pack != "" else LayeredFloor.DEFAULT_DIR, g.lagoon, g.dress, null)
	if g.floor_ == null: push_error("the floor pack does not fit this layout"); return null
	g.lagoon.add_child(g.dress); g.dress.build()
	for i in g.dress.items.size(): g.y0[i] = (g.dress.items[i].node as Node3D).global_position.y
	await tree.physics_frame; await tree.physics_frame
	g.dress.seat(tree.root.get_world_3d().direct_space_state); g.floor_.release()
	await tree.physics_frame; await tree.physics_frame
	return g

static func is_rock(e: Dictionary) -> bool:
	var p := String(e.p)
	return not p.ends_with("_skirt") if p.begins_with("v8_") else String(e.kind) == "rock"

## Everything a coral may stand on (sand, plates, rubble, seated rocks), as drawn, on the DRAWN layer. Hand-placed corals are not ground.
func solid(tree: SceneTree) -> void:
	var faces := PackedVector3Array()
	var from: Array[Node] = []
	for n in lagoon.get_children():
		if n != dress: from.append(n)
	for e in dress.items:
		if is_rock(e): from.append(e.node)
	for n in from:
		for mi in n.find_children("*", "MeshInstance3D", true, false): faces.append_array((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).mesh.get_faces())
	var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(faces)
	var b := StaticBody3D.new(); b.collision_layer = DRAWN; b.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs); lagoon.add_child(b)
	var loose := PackedVector3Array()
	for n in from:
		if n.get_parent() == lagoon:
			for mi in n.find_children("*", "MeshInstance3D", true, false): loose.append_array((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).mesh.get_faces())
	var sh2 := ConcavePolygonShape3D.new(); sh2.backface_collision = true; sh2.set_faces(loose)
	var b2 := StaticBody3D.new(); b2.collision_layer = SAND; b2.collision_mask = 0; var cs2 := CollisionShape3D.new(); cs2.shape = sh2; b2.add_child(cs2); lagoon.add_child(b2)
	await tree.physics_frame; await tree.physics_frame

## Metres of sand over a point (0 or less = it stands clear), also under an overhang, where the first thing above it is rock.
func buried(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 30.0, p.z), p, SAND))
	return 0.0 if h.is_empty() else h.position.y - p.y

## WHOLE FOOT (22 Dec): the worst of 25 points of a foot (middle, 12 at half its radius, 12 at its rim): how far the drawn ground lies under it along the seat normal; INF = nothing there.
func foot_gap(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, foot: float) -> float:
	var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t); var worst := -INF
	for q in 25:
		var o := p if q == 0 else p + (t * cos(q * TAU / 12.0) + u * sin(q * TAU / 12.0)) * foot * (0.5 if q < 13 else 1.0)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + n * (foot + 0.05), o - n * (foot + 0.1), DRAWN))
		if h.is_empty(): return INF
		worst = maxf(worst, (o - h.position).dot(n))
	return worst

## How far a foot at p (normal n, drawn radius r) stands over the drawn ground: the least of 7 rays along its seat normal (build_cells
## _seat_gap: the centre and 6 at 0.3 r). Negative = sunk in; INF = no ground within 0.6 m under it.
func gap(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, r: float) -> float:
	var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t); var best := INF
	for q in 7:
		var o := p if q == 0 else p + (t * cos(q * TAU / 6.0) + u * sin(q * TAU / 6.0)) * 0.3 * r
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + n * 0.35, o - n * 0.6, DRAWN))
		if not h.is_empty(): best = minf(best, (o + n * 0.35).distance_to(h.position) - 0.35)
	return best
