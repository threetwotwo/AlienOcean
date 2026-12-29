## Blockout kit 0.1.0 (blockout thread, 28 Nov 2026): the ONE set of plain grey test shapes, in metres, for fast iteration
## and stress tests (motion, body, camera, riding, senses, terrain contact). Gary 28 Nov 06:50Z: "blockouts to be used for
## testing/fast iteration". Replaces the inside of tests/harness/test_worlds.gd (kept as a shim: same kinds, same params,
## same Worlds.build(world, kind, p) -> env), so every existing test runs in the kit unchanged.
##
## Use:   var r := BlockoutKit.build(world, "stool", {"h": 0.45})
##        r.env      analytic water (tests/harness/test_env.gd; level -1000 = dry)
##        r.markers  {name: Transform3D} in world space; origin = the point, -Z = the facing direction, +Y = up.
##                   Every kind has "start" (where to put her feet / eye). The same markers exist as Marker3D nodes.
##        r.pois     [Node3D] points of interest (senses kind); BlockoutKit.pois(world) -> [{pos, kind, name, alive}]
##        r.rider    the creature stand-in (ride kind), else null
## Conventions: she starts near the origin and heads toward -Z; dry floors are at y 0, water surfaces at y 0.
## Collision: static boxes / one trimesh (rough) on layer 1; the rider is an AnimatableBody3D on layer 2 (so floor rays and
## the girl's own capsule don't hit the creature she is riding). Every shape also gets a grey mesh with the metre grid.
##
## Kinds (params with defaults; heights for the 1.38 m girl):
##  ground   ramp {angle} . ramp_side {angle=30} . step {h} . stairs {n=8, rise=0.17, tread=0.28} . ledge {h=0.5}
##           drop {h=1.0} . gap {w=0.8} . beam {w=0.2} . rough {seed=7, lo=0.05, hi=0.15} . shore {waves}
##  walls    wall . wall_corner . overhang {h=1.75} . mantle {h=1.0} . ceiling {size=200} . cave / tube {s, size=200}
##  water    pool {depth=20, size=200, waves, current} . lagoon_pool (pool, depth 2.4) . swim_wall (pool, rock wall at x = 1)
##  (reflex) lip {h=0.07, d=0.14}: a low kerb across her path at z = -2, to catch a toe on
##  rest     stool {h=0.45} . bench {h=0.45} . bunk {top=0.5, clear=0.9}
##  reef     heightfield {nx, nz, cell, h: heights row by row, x0, z0, trail = [[x, z, half width], ...]}: real ground on a grid, one
##             mesh + a height map shape; trail = pale moving sand along a line, the way to follow (22 Dec, grey low way)
##           . coral {form = table | thicket | dome | fan | pillar | bommie, r, h, seed}: a plain body of a coral's real size and outline
##             (22 Dec, grey garden: enough to judge room, lines of sight and what hides behind what; nothing about its look)
##  actors   ride {species="" | dolphin | humpback | whale_shark | manta | turtle, scale=1, depth=20, speed=2.5 (generic)}
##           . senses
## The water surface thread owns the reef drop-off / terrain LOOK stress world (core/world/bathymetry.gd); the ledge and
## drop kinds here are body-motion cases only.
class_name BlockoutKit
extends RefCounted

const Env := preload("res://tests/harness/test_env.gd")
const Rider := preload("res://blockout/blockout_rider.gd")
const Poi := preload("res://blockout/blockout_poi.gd")
const Species := preload("res://blockout/blockout_species.gd")
const GREY_SHADER := preload("res://blockout/blockout_grey.gdshader")

const KINDS := ["ramp", "ramp_side", "step", "stairs", "ledge", "drop", "gap", "beam", "rough", "shore", "wall",
	"wall_corner", "overhang", "mantle", "ceiling", "cave", "tube", "pool", "lagoon_pool", "stool", "bench", "bunk",
	"ride", "senses", "swim_wall", "lip", "heightfield", "coral", "rock", "fall"]
const WATER_KINDS := ["shore", "pool", "lagoon_pool", "ceiling", "cave", "tube", "ride", "swim_wall"]

static var _grey: ShaderMaterial = null
## Planted fault for tests/test_blockout.gd: every seat / mattress is built this much too low (must be caught).
static var fault_seat_drop := 0.0

static func grey_material() -> ShaderMaterial:
	if _grey == null:
		_grey = ShaderMaterial.new(); _grey.shader = GREY_SHADER
	return _grey

# ---------------------------------------------------------------- primitives
## A static box. rot_x_deg tilts it about X (a ramp toward -z), rot_z_deg about Z (a slope across).
static func box(parent: Node3D, center: Vector3, size: Vector3, rot_x_deg: float = 0.0, rot_z_deg: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = grey_material()
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var b := Basis(Vector3.RIGHT, deg_to_rad(rot_x_deg))
	if rot_z_deg != 0.0: b = Basis(Vector3.BACK, deg_to_rad(rot_z_deg)) * b
	sb.transform = Transform3D(b, center)
	sb.collision_layer = 1
	parent.add_child(sb)
	return sb

static func ramp(parent: Node3D, top: Vector3, length: float, angle_deg: float, width: float) -> Vector3:
	# a slab going down toward -z from 'top' (top edge), returns the bottom edge point
	var a := deg_to_rad(angle_deg)
	var dir := Vector3(0, -sin(a), -cos(a))
	var mid := top + dir * length * 0.5 + Vector3(0, -0.25 * cos(a), 0.25 * sin(a))
	box(parent, mid, Vector3(width, 0.5, length), -angle_deg)
	return top + dir * length

## A marker: origin at p, facing (-Z) toward 'facing' (horizontal or not), up +Y unless 'up' is given.
static func mark(r: Dictionary, parent: Node3D, mname: String, p: Vector3, facing: Vector3 = Vector3.FORWARD, up: Vector3 = Vector3.UP) -> void:
	var f := facing.normalized()
	var x := up.cross(-f).normalized()       # right = up x back
	var y := (-f).cross(x).normalized()
	var t := Transform3D(Basis(x, y, -f), p)
	var m := Marker3D.new(); m.name = mname; m.transform = t
	parent.add_child(m)
	r.markers[mname] = parent.global_transform * t if parent.is_inside_tree() else t
	r.marker_nodes[mname] = m

static func floor_slab(parent: Node3D, size: float = 40.0, y: float = 0.0) -> void:
	box(parent, Vector3(0, y - 0.25, 0), Vector3(size, 0.5, size))

# ---------------------------------------------------------------- build
## Builds the named kind under 'world'. Returns {env, markers, marker_nodes, pois, rider, kind}.
static func build(world: Node3D, kind: String, p: Dictionary = {}) -> Dictionary:
	var env = Env.new()
	env.level = -1000.0
	var r := {"env": env, "markers": {}, "marker_nodes": {}, "pois": [], "rider": null, "kind": kind}
	var drop := fault_seat_drop
	match kind:
		"ramp":   # flat approach at y=0 for z in [0, 6], ramp rising toward -z, plateau
			box(world, Vector3(0, -0.25, 3), Vector3(10, 0.5, 6), 0)
			var a := deg_to_rad(float(p.angle))
			var L := 6.0
			var top := Vector3(0, L * sin(a), -L * cos(a))
			box(world, Vector3(0, top.y * 0.5 - 0.25 * cos(a), top.z * 0.5 - 0.25 * sin(a)), Vector3(10, 0.5, L), float(p.angle))
			box(world, Vector3(0, top.y - 0.25, top.z - 5), Vector3(10, 0.5, 10), 0)
			mark(r, world, "start", Vector3(0, 0, 4))
		"ramp_side":   # walk along -z ACROSS a slope that rises toward -x; the line x = 0 is at y 0
			var a: float = float(p.get("angle", 30.0))
			var ar := deg_to_rad(a)
			box(world, Vector3(0, -0.25, 3), Vector3(12, 0.5, 6), 0)
			box(world, Vector3(0, -0.25 / cos(ar), -7), Vector3(12, 0.5, 14), 0, -a)
			box(world, Vector3(0, -0.25, -19), Vector3(12, 0.5, 10), 0)
			mark(r, world, "start", Vector3(0, 0, 4))
		"step":   # (long: how long the floor is, for whoever sprints on it)
			var lng: float = p.get("long", 20.0)
			box(world, Vector3(0, -0.25, (lng - 20.0) * 0.5), Vector3(10, 0.5, lng), 0)
			box(world, Vector3(0, float(p.h) * 0.5, -8), Vector3(10, float(p.h), 10), 0)
			mark(r, world, "start", Vector3(0, 0, 2))
			mark(r, world, "edge", Vector3(0, float(p.h), -3))
		"mantle":   # a chest-high block to grab and climb (a step with a grab marker on its lip)
			var h: float = float(p.get("h", 1.0))
			box(world, Vector3(0, -0.25, 0), Vector3(10, 0.5, 20), 0)
			box(world, Vector3(0, h * 0.5, -8), Vector3(10, h, 10), 0)
			mark(r, world, "start", Vector3(0, 0, 0))
			mark(r, world, "grab", Vector3(0, h, -3))
		"stairs":   # a flight of n steps (rise r, tread d) going up toward -z from z=0, plateau on top
			box(world, Vector3(0, -0.25, 3), Vector3(10, 0.5, 6), 0)
			var n: int = p.get("n", 8)
			var rs: float = p.get("rise", 0.17)
			var d: float = p.get("tread", 0.28)
			for i in n:
				var h := rs * (i + 1)
				box(world, Vector3(0, h * 0.5, -d * (i + 0.5)), Vector3(10, h, d), 0)
			box(world, Vector3(0, rs * n * 0.5, -d * n - 5), Vector3(10, rs * n, 10), 0)
			mark(r, world, "start", Vector3(0, 0, 3))
		"ledge", "drop":   # start on a platform (top y h), walk off its edge at z = -2 onto the floor at y 0
			var h: float = float(p.get("h", 0.5 if kind == "ledge" else 1.0))
			box(world, Vector3(0, -0.25, -6), Vector3(12, 0.5, 24), 0)
			box(world, Vector3(0, h * 0.5, 2), Vector3(12, h, 8), 0)
			mark(r, world, "start", Vector3(0, h, 4))
			mark(r, world, "edge", Vector3(0, h, -2))
		"gap":   # take-off platform (top y 0) to z = -2, a gap w wide over a 2 m pit, landing platform beyond
			var w: float = float(p.get("w", 0.8))
			box(world, Vector3(0, -1.0, 2), Vector3(10, 2.0, 8), 0)
			box(world, Vector3(0, -1.0, -2 - w - 5), Vector3(10, 2.0, 10), 0)
			box(world, Vector3(0, -2.25, -2 - w * 0.5), Vector3(10, 0.5, w + 2), 0)   # pit floor
			mark(r, world, "start", Vector3(0, 0, 4))
			mark(r, world, "edge", Vector3(0, 0, -2))
			mark(r, world, "land", Vector3(0, 0, -2 - w))
		"beam":   # start pad, a beam w wide and 8 m long (top y 0) over a 1.5 m pit, end pad
			var w: float = float(p.get("w", 0.2))
			box(world, Vector3(0, -0.15, 3), Vector3(4, 0.3, 6), 0)
			box(world, Vector3(0, -0.1, -4), Vector3(w, 0.2, 8), 0)
			box(world, Vector3(0, -0.15, -11), Vector3(4, 0.3, 6), 0)
			box(world, Vector3(0, -1.75, -4), Vector3(8, 0.5, 30), 0)   # pit floor
			mark(r, world, "start", Vector3(0, 0, 3))
			mark(r, world, "beam_end", Vector3(0, 0, -8))
		"rough":   # flat approach z in [2, 6], then a 16 x 16 m field of grown bumps 5-15 cm high
			_rough(world, int(p.get("seed", 7)), float(p.get("lo", 0.05)), float(p.get("hi", 0.15)))
			mark(r, world, "start", Vector3(0, 0, 4))
		"shore":  # dry beach y=+1, 12 deg slope down to -6, flat sea floor; water at 0
			env.level = 0.0
			env.wave_amp = p.get("waves", 0.0)
			box(world, Vector3(0, 0.75, 5), Vector3(40, 0.5, 10), 0)
			var bottom := ramp(world, Vector3(0, 1.0, 0), 7.0 / sin(deg_to_rad(12.0)), 12.0, 40.0)
			box(world, Vector3(0, bottom.y - 0.25, bottom.z - 30), Vector3(40, 0.5, 60), 0)
			mark(r, world, "start", Vector3(0, 1.0, 4))
		"pool", "lagoon_pool":
			env.level = 0.0
			env.wave_amp = p.get("waves", 0.0)
			var depth: float = float(p.get("depth", 2.4 if kind == "lagoon_pool" else 20.0))
			var size: float = float(p.get("size", 200.0))
			box(world, Vector3(0, -depth - 0.25, -size * 0.1), Vector3(size, 0.5, size), 0)
			if p.has("current"):
				env.current_vec = p.current
			mark(r, world, "start", Vector3(0, -minf(1.0, depth * 0.5), 0))
			mark(r, world, "floor", Vector3(0, -depth, -2))
		"cave", "tube":   # wall across the pool at z=-5 with a square tube (inner side s) through it, centre y=-10
			env.level = 0.0
			var size: float = float(p.get("size", 200.0))
			box(world, Vector3(0, -20.25, -size * 0.1), Vector3(size, 0.5, size), 0)
			var s: float = float(p.get("s", 1.0))
			var L := 20.0
			var zc := -5.0 - L * 0.5
			var th := 2.0
			box(world, Vector3(0, -10 + s * 0.5 + th * 0.5, zc), Vector3(s + 2 * th, th, L), 0)   # roof
			box(world, Vector3(0, -10 - s * 0.5 - th * 0.5, zc), Vector3(s + 2 * th, th, L), 0)   # floor
			box(world, Vector3(-s * 0.5 - th * 0.5, -10, zc), Vector3(th, s, L), 0)               # left
			box(world, Vector3(s * 0.5 + th * 0.5, -10, zc), Vector3(th, s, L), 0)                # right
			# the wall plate around the entrance (closes the way around)
			var W := minf(60.0, size * 0.6)
			box(world, Vector3(0, -10 + s * 0.5 + (W * 0.5) * 0.5, -5.0 - th * 0.5), Vector3(W, W * 0.5, th), 0)
			box(world, Vector3(0, -10 - s * 0.5 - (W * 0.5) * 0.5, -5.0 - th * 0.5), Vector3(W, W * 0.5, th), 0)
			box(world, Vector3(-s * 0.5 - W * 0.25, -10, -5.0 - th * 0.5), Vector3(W * 0.5, s, th), 0)
			box(world, Vector3(s * 0.5 + W * 0.25, -10, -5.0 - th * 0.5), Vector3(W * 0.5, s, th), 0)
			mark(r, world, "start", Vector3(0, -10, 2))
			mark(r, world, "mouth", Vector3(0, -10, -5))
		"swim_wall":   # (reflex) deep pool with a rock wall whose face is the plane x = 1.0, from the floor (y -20) to y -2
			env.level = 0.0
			var size: float = float(p.get("size", 200.0))
			box(world, Vector3(0, -20.25, -size * 0.1), Vector3(size, 0.5, size), 0)
			box(world, Vector3(2.0, -11.0, 0), Vector3(2.0, 18.0, 60.0), 0)
			mark(r, world, "start", Vector3(0.4, -8, 6))
		"lip":   # (reflex) open floor with a low kerb (h high, d deep) right across her path at z = -2
			var h: float = minf(float(p.get("h", 0.07)), 0.2)     # a kerb, not a step (the kit test builds every kind with h 0.3)
			var d: float = float(p.get("d", 0.14))
			floor_slab(world, 40.0)
			box(world, Vector3(0, h * 0.5, -2.0), Vector3(10.0, h, d))
			mark(r, world, "start", Vector3(0, 0, 2))
			mark(r, world, "lip", Vector3(0, h, -2.0 + d * 0.5))
		"wall":   # open floor with a long wall along x = 1.0 (walk along it, touching it)
			var lng: float = p.get("long", 40.0)
			box(world, Vector3(0, -0.25, 0), Vector3(40, 0.5, lng), 0)
			box(world, Vector3(1.0 + 0.5, 2.0, 0), Vector3(1.0, 4.0, lng), 0)
			mark(r, world, "start", Vector3(0.6, 0, 8))
		"wall_corner":   # the wall along x = 1.0 meets a wall across at z = -6: an inside corner at (1, -6)
			box(world, Vector3(0, -0.25, 0), Vector3(40, 0.5, 40), 0)
			box(world, Vector3(1.5, 2.0, 7), Vector3(1.0, 4.0, 26), 0)
			box(world, Vector3(-9.0, 2.0, -6.5), Vector3(22.0, 4.0, 1.0), 0)
			mark(r, world, "start", Vector3(0.6, 0, 6))
			mark(r, world, "corner", Vector3(1.0, 0, -6), Vector3(1, 0, -1))
		"ceiling":   # pool with a 10 x 10 m slab at y = -5 (its underside), to swim up into
			env.level = 0.0
			var size: float = float(p.get("size", 200.0))
			box(world, Vector3(0, -20.25, -size * 0.1), Vector3(size, 0.5, size), 0)
			box(world, Vector3(0, -4.75, 0), Vector3(10, 0.5, 10), 0)
			mark(r, world, "start", Vector3(0, -8, 0))
			mark(r, world, "underside", Vector3(0, -5, 0), Vector3.FORWARD)
		"overhang":   # low ceiling (underside at h) over a 6 x 6 m patch, open floor around it
			var h: float = float(p.get("h", 1.75))
			box(world, Vector3(0, -0.25, 0), Vector3(40, 0.5, 40), 0)
			box(world, Vector3(0, h + 0.25, 0), Vector3(6, 0.5, 6), 0)
			mark(r, world, "start", Vector3(0, 0, 6))
		"stool":   # a 35 x 35 cm stool, seat top at h, 1.5 m ahead; sit facing back toward the start (+z)
			var h: float = float(p.get("h", 0.45)) - drop
			floor_slab(world, 20.0)
			box(world, Vector3(0, h * 0.5, -1.5), Vector3(0.35, h, 0.35))
			mark(r, world, "start", Vector3(0, 0, 2))
			mark(r, world, "seat", Vector3(0, h, -1.5), Vector3.BACK)
			mark(r, world, "approach", Vector3(0, 0, -0.95), Vector3.FORWARD)
		"bench":   # 1.6 m bench (seat 0.42 deep, top at h) with a 0.45 m back, against nothing; sit facing +z
			var h: float = float(p.get("h", 0.45)) - drop
			floor_slab(world, 20.0)
			var zc := -2.0
			box(world, Vector3(0, h - 0.03, zc), Vector3(1.6, 0.06, 0.42))                 # seat board
			box(world, Vector3(-0.75, (h - 0.06) * 0.5, zc), Vector3(0.08, h - 0.06, 0.38))   # legs (end frames)
			box(world, Vector3(0.75, (h - 0.06) * 0.5, zc), Vector3(0.08, h - 0.06, 0.38))
			box(world, Vector3(0, h + 0.225, zc - 0.21 - 0.03), Vector3(1.6, 0.45, 0.06))     # back
			mark(r, world, "start", Vector3(0, 0, 2))
			for i in 3:
				mark(r, world, ["seat_l", "seat_c", "seat_r"][i], Vector3(-0.5 + 0.5 * i, h, zc + 0.02), Vector3.BACK)
			mark(r, world, "back", Vector3(0, h + 0.25, zc - 0.21), Vector3.BACK)
		"bunk":   # lower bunk: 2.0 x 0.9 m mattress, top at 'top' (0.5), pillow at +x, upper bunk underside 'clear' above
			var top: float = float(p.get("top", 0.5)) - drop
			var clear: float = float(p.get("clear", 0.9))
			floor_slab(world, 20.0)
			var zc := -2.0
			box(world, Vector3(0, top * 0.5, zc), Vector3(2.0, top, 0.9))                       # frame + mattress
			box(world, Vector3(0, 1.1, zc - 0.5), Vector3(2.2, 2.2, 0.1))                       # wall behind
			box(world, Vector3(1.05, (top + clear + 0.1) * 0.5, zc), Vector3(0.1, top + clear + 0.1, 0.9))   # head board
			box(world, Vector3(-1.05, (top + clear + 0.1) * 0.5, zc), Vector3(0.1, top + clear + 0.1, 0.9))  # foot board
			box(world, Vector3(0, top + clear + 0.05, zc), Vector3(2.0, 0.1, 0.9))              # upper bunk (underside top+clear)
			box(world, Vector3(0.8, top + 0.06, zc), Vector3(0.32, 0.12, 0.55))                  # pillow
			mark(r, world, "start", Vector3(0, 0, 1))
			# lie: centre of the mattress, -Z (forward) toward the pillow end, +Y up out of the mattress (face up)
			mark(r, world, "lie", Vector3(0, top, zc), Vector3.RIGHT)
			mark(r, world, "pillow", Vector3(0.8, top + 0.12, zc), Vector3.RIGHT)
			mark(r, world, "sit", Vector3(0, top, zc + 0.3), Vector3.BACK)
		"ride":   # deep pool and the creature stand-in on its scripted loop
			env.level = 0.0
			var depth: float = float(p.get("depth", 20.0))
			var size: float = float(p.get("size", 200.0))
			box(world, Vector3(0, -depth - 0.25, -size * 0.1), Vector3(size, 0.5, size), 0)
			var rd = Rider.new()
			rd.name = "Rider"
			rd.species = String(p.get("species", ""))
			rd.scale_k = float(p.get("scale", 1.0))
			rd.speed = float(p.get("speed", 2.5))
			var down := 4.0
			if rd.species != "":   # keep the whole loop under water: climb height + body + 2 m
				var pr: Dictionary = Species.PROFILES[rd.species]
				down = float(pr.path.H) + float(pr.r) * float(pr.length) * rd.scale_k + 2.0
			rd.origin = p.get("origin", Vector3(0, -down, -6))
			world.add_child(rd)
			r.rider = rd
			mark(r, world, "start", Vector3(0, -2, 2))
		"senses":   # open floor; a fixed object ahead, a creature circling, an object behind her, a sound source
			floor_slab(world, 40.0)
			r.pois.append(_poi(world, "ahead", "object", Vector3(0, 1.0, -8)))
			var m = _poi(world, "circler", "creature", Vector3(4, 1.0, -6))
			m.circle_radius = 3.0; m.circle_speed = 1.0
			r.pois.append(m)
			r.pois.append(_poi(world, "behind", "object", Vector3(0, 1.0, 6)))
			var s = _poi(world, "knock", "sound", Vector3(-6, 0.5, -4))
			s.sound_period = 3.0; s.sound_len = 0.5
			r.pois.append(s)
			mark(r, world, "start", Vector3(0, 0, 0))
		"heightfield":
			_heightfield(world, p)
			mark(r, world, "start", Vector3(0, field_height(p, 0.0, 0.0), 0) if p.has("h") else Vector3.ZERO)
		"coral":
			_coral(world, String(p.get("form", "dome")), float(p.get("r", 1.0)), float(p.get("h", p.get("r", 1.0))), int(p.get("seed", 1)))
			mark(r, world, "start", Vector3(0, 0, float(p.get("r", 1.0)) + 1.5))
		"rock":
			_rock(world, p)
			mark(r, world, "start", Vector3(0, 0, 3))
		"fall":
			_fall(world, float(p.get("wide", 4.0)), float(p.get("deep", 1.0)), float(p.get("drop", 8.0)), int(p.get("n", 200)), int(p.get("seed", 1)))
			mark(r, world, "start", Vector3(0, 0, 3))
		_:
			push_error("BlockoutKit: unknown kind '%s' (known: %s)" % [kind, ", ".join(KINDS)])
	return r

static func _poi(world: Node3D, pname: String, kind: String, at: Vector3) -> Node3D:
	var n = Poi.new()
	n.name = "Poi_" + pname
	n.poi_name = pname
	n.kind = kind
	n.position = at
	n.home = at
	world.add_child(n)
	return n

## Every point of interest under 'root' as plain data: [{pos, kind, name, alive}] (read each tick).
static func pois(root: Node) -> Array:
	var out: Array = []
	if not root.is_inside_tree(): return out
	for n in root.get_tree().get_nodes_in_group(Poi.GROUP):
		if root.is_ancestor_of(n):
			out.append(n.as_dict())
	return out

## Rough field: bumps 'grown' by seeded scattering (random radius 0.3-0.8 m, height lo..hi, max-combined so peaks keep
## their height), sampled on a 12.5 cm grid into one trimesh collision and one mesh. Flat for z > 2 (the approach).
static func _rough(world: Node3D, seed_: int, lo: float, hi: float) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var bumps: Array = []
	for i in 260:
		bumps.append([Vector2(rng.randf_range(-8, 8), rng.randf_range(-14, 1.5)), rng.randf_range(0.3, 0.8), rng.randf_range(lo, hi)])
	var step := 0.125
	var nx := int(16.0 / step) + 1
	var nz := int(20.0 / step) + 1
	var hts := PackedFloat32Array(); hts.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := -8.0 + i * step
			var z := 6.0 - j * step
			var h := 0.0
			for b in bumps:
				var d: float = (Vector2(x, z) - b[0]).length() / b[1]
				if d < 1.0:
					h = maxf(h, b[2] * (0.5 + 0.5 * cos(PI * d)))   # raised-cosine dome, exact peak b[2]
			if z > 2.0: h = 0.0
			hts[j * nx + i] = h
	var verts := PackedVector3Array()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := func(i: int, j: int) -> Vector3: return Vector3(-8.0 + i * step, hts[j * nx + i], 6.0 - j * step)
	for j in nz - 1:
		for i in nx - 1:
			var a: Vector3 = P.call(i, j); var b: Vector3 = P.call(i + 1, j)
			var c: Vector3 = P.call(i, j + 1); var d: Vector3 = P.call(i + 1, j + 1)
			for v in [a, c, b, b, c, d]:   # clockwise seen from above (Godot's front face)
				verts.append(v); st.add_vertex(v)
	st.generate_normals()
	var sb := StaticBody3D.new(); sb.name = "Rough"
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = grey_material()
	sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(verts); cs.shape = sh
	sb.add_child(cs)
	sb.collision_layer = 1
	world.add_child(sb)
	box(world, Vector3(0, -0.75, -4), Vector3(16, 1.0, 20))   # solid under the skin (nothing falls through a seam)

# ---------------------------------------------------------------- reef (22 Dec 2026)
## Height of a heightfield's ground at x, z (its own frame), bilinear.
static func field_height(p: Dictionary, x: float, z: float) -> float:
	var nx: int = p.nx; var nz: int = p.nz; var c: float = p.get("cell", 1.0)
	var u := clampf((x - float(p.x0)) / c, 0.0, nx - 1.001); var v := clampf((z - float(p.z0)) / c, 0.0, nz - 1.001)
	var i := int(u); var j := int(v); var h: PackedFloat32Array = p.h
	return lerpf(lerpf(h[j * nx + i], h[j * nx + i + 1], u - i), lerpf(h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], u - i), v - j)

static func _heightfield(world: Node3D, p: Dictionary) -> void:
	if not (p.get("h") is PackedFloat32Array): p = {"nx": 21, "nz": 21, "cell": 1.0, "x0": -10.0, "z0": -10.0, "h": _wavy(21, 21)}   # the kit test builds every kind bare
	var nx: int = p.nx; var nz: int = p.nz; var c: float = p.get("cell", 1.0); var h: PackedFloat32Array = p.h
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var ix := PackedInt32Array()
	vs.resize(nx * nz); ns.resize(nx * nz)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			vs[k] = Vector3(float(p.x0) + i * c, h[k], float(p.z0) + j * c)
			var dx := (h[j * nx + mini(i + 1, nx - 1)] - h[j * nx + maxi(i - 1, 0)]) / (2.0 * c)
			var dz := (h[mini(j + 1, nz - 1) * nx + i] - h[maxi(j - 1, 0) * nx + i]) / (2.0 * c)
			ns[k] = Vector3(-dx, 1.0, -dz).normalized() if is_finite(dx + dz) else Vector3.UP
			if is_nan(h[k]): vs[k].y = 0.0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			if is_nan(h[a] + h[a + 1] + h[a + nx] + h[a + nx + 1]): continue      # a hole (a cave mouth): no ground, and Jolt leaves it open too
			ix.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	# the sea floor goes on past the level's edge, falling away: without it the end of the ground is a bright slit on the horizon (to look at, not to swim to)
	var rim := []; for i in nx: rim.append(Vector2i(i, 0))
	for j in range(1, nz): rim.append(Vector2i(nx - 1, j))
	for i in range(nx - 2, -1, -1): rim.append(Vector2i(i, nz - 1))
	for j in range(nz - 2, 0, -1): rim.append(Vector2i(0, j))
	var far: float = p.get("beyond", 300.0); var base := vs.size()
	for q: Vector2i in rim:
		var out := Vector3(float(q.x == nx - 1) - float(q.x == 0), -0.13, float(q.y == nz - 1) - float(q.y == 0))
		vs.append(vs[q.y * nx + q.x] + out * far); ns.append(Vector3.UP)
	for k in rim.size():
		var k2 := (k + 1) % rim.size(); var a := int(rim[k].y) * nx + int(rim[k].x); var b := int(rim[k2].y) * nx + int(rim[k2].x)
		if far > 0.0 and not is_nan(h[a] + h[b]): ix.append_array([a, base + k, b, b, base + k, base + k2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, vs)
	var mat := grey_material()
	if p.has("trail"): arr[Mesh.ARRAY_COLOR] = _trail(vs, p.trail); mat = mat.duplicate(); mat.set_shader_parameter("sand", 1.0)
	if p.has("tone"): mat = mat.duplicate(); mat.set_shader_parameter("base", Color(p.tone[0], p.tone[1], p.tone[2]))
	if p.get("skin", "") == "sand": mat = _skin("sand"); arr[Mesh.ARRAY_COLOR] = null
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sb := StaticBody3D.new(); sb.name = "Ground"; sb.collision_layer = 1
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; sb.add_child(mi)
	# Godot's height map shape is centred on its body with 1 m cells: scaled to the cell, moved to the grid's middle
	var hm := HeightMapShape3D.new(); hm.map_width = nx; hm.map_depth = nz; hm.map_data = h if c == 1.0 else _scaled(h, 1.0 / c)
	var cs := CollisionShape3D.new(); cs.shape = hm; cs.scale = Vector3.ONE * c
	cs.position = Vector3(float(p.x0) + (nx - 1) * c * 0.5, 0, float(p.z0) + (nz - 1) * c * 0.5)
	sb.add_child(cs); world.add_child(sb)

## Pale moving sand along a line [[x, z, half width], ...]: how much of it lies at each point of the ground (red).
static func _trail(vs: PackedVector3Array, line: Array) -> PackedColorArray:
	var o := PackedColorArray(); o.resize(vs.size()); o.fill(Color.BLACK)
	for k in vs.size():
		var v := Vector2(vs[k].x, vs[k].z)
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1]); var b := Vector2(line[i + 1][0], line[i + 1][1])
			if absf(v.x - a.x) > 12.0 or absf(v.y - a.y) > 12.0: continue
			o[k].r = maxf(o[k].r, smoothstep(float(line[i][2]) + 1.0, float(line[i][2]) - 1.0, v.distance_to(Geometry2D.get_closest_point_to_segment(v, a, b))))
	return o

## A kit piece in the game's own material (a level that is finished, no longer grey): sand (WorldTextures), rock (the dress rocks'), tree (dead coral wood).
static func _skin(kind: String) -> ShaderMaterial:
	if kind == "sand": return WorldTextures.make_material("res://assets/world/worldtex")
	if kind == "tree": var t := ShaderMaterial.new(); t.shader = load("res://look/coral_tree.gdshader"); t.set_shader_parameter("age_k", 0.3); t.set_shader_parameter("fluor_k", 2.5); return t
	var c := DressCell.new(); c.tex_dir = "res://assets/world/worldtex"; var m := c.rock_material(); c.free(); return m

## ... and its paint: reef rock, warm grey-brown under, paler and greener where light lies on it, in broad patches; dead coral wood in deep rose.
static func _paint(vs: PackedVector3Array, ns: PackedVector3Array, kind: String) -> PackedColorArray:
	var o := PackedColorArray(); o.resize(vs.size()); var f := FastNoiseLite.new(); f.seed = 7; f.frequency = 0.16
	for k in vs.size():
		if kind == "tree": o[k] = Color(0.50, 0.25, 0.33, 0.0); continue
		var a := 0.5 + 0.5 * f.get_noise_3dv(vs[k]); var up := smoothstep(-0.2, 0.9, ns[k].y)
		o[k] = Color(0.17, 0.12, 0.10).lerp(Color(0.34, 0.29, 0.20), up).lerp(Color(0.33, 0.15, 0.21), 0.6 * smoothstep(0.52, 0.72, a))
	return o

## Real rock as a grey shape: a mesh file written by tools/blockout/cave_level.py (gzip in base64: nv, nt as int32, then nv x 3
## int16 cm, nv x 3 int8 normals, nt x 3 uint16; x east, y north, z up), solid from both sides; pale = a bank of sand. Without a file: a small arch of boxes.
static func _rock(world: Node3D, p: Dictionary) -> void:
	if not p.has("file"):
		box(world, Vector3(-1.5, 1.0, 0), Vector3(0.8, 2.0, 0.8)); box(world, Vector3(1.5, 1.0, 0), Vector3(0.8, 2.0, 0.8)); box(world, Vector3(0, 2.3, 0), Vector3(3.8, 0.6, 0.8)); return
	var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string(p.file).strip_edges()).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var nv := raw.decode_s32(0); var nt := raw.decode_s32(4)
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var ix := PackedInt32Array(); var fs := PackedVector3Array()
	vs.resize(nv); ns.resize(nv); ix.resize(nt * 3); fs.resize(nt * 3)
	var o := 8; var q := 8 + nv * 6; var w := q + nv * 3
	for k in nv:
		vs[k] = Vector3(raw.decode_s16(o + k * 6) * 0.01, raw.decode_s16(o + k * 6 + 4) * 0.01, -raw.decode_s16(o + k * 6 + 2) * 0.01)
		ns[k] = Vector3(raw.decode_s8(q + k * 3), raw.decode_s8(q + k * 3 + 2), -raw.decode_s8(q + k * 3 + 1)) / 127.0
	for k in nt:                                  # Godot's front faces run clockwise
		for j in 3:
			var i := raw.decode_u16(w + (k * 3 + [0, 2, 1][j]) * 2); ix[k * 3 + j] = i; fs[k * 3 + j] = vs[i]
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_INDEX] = CornerOrder.of(ix, vs)
	var skin: String = p.get("skin", "")
	if skin != "": arr[Mesh.ARRAY_COLOR] = _paint(vs, ns, skin)
	if p.get("sandy", false): var red := PackedColorArray(); red.resize(nv); red.fill(Color(1, 0, 0)); arr[Mesh.ARRAY_COLOR] = red      # sand lies wherever it is level enough
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sb := StaticBody3D.new(); sb.name = "Rock"; sb.collision_layer = 1
	var mat := grey_material() if skin == "" else _skin(skin)
	if p.get("pale", false): mat = mat.duplicate(); mat.set_shader_parameter("base", Color(0.90, 0.88, 0.80))      # a bank of sand
	if p.get("sandy", false): mat = mat.duplicate(); mat.set_shader_parameter("sand", 1.0)
	if p.has("tone"): mat = mat.duplicate(); mat.set_shader_parameter("base", Color(p.tone[0], p.tone[1], p.tone[2]))      # its own grey, so that sand, rock and coral can be told apart
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; sb.add_child(mi)
	var cp := ConcavePolygonShape3D.new(); cp.backface_collision = true; cp.set_faces(fs)
	var cs := CollisionShape3D.new(); cs.shape = cp; sb.add_child(cs); world.add_child(sb)

## sand that pours over an edge: `wide` along x, `deep` along z, falling `drop` metres from the origin. To be seen and swum through, not touched.
static func _fall(world: Node3D, wide: float, deep: float, drop: float, n: int, seed_: int) -> void:
	var q := QuadMesh.new(); q.size = Vector2(0.10, 2.2)
	var mat := ShaderMaterial.new(); mat.shader = load("res://blockout/blockout_fall.gdshader"); mat.set_shader_parameter("drop", drop); q.material = mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = n
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	for k in n:
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(clampf(rng.randfn(0.0, 0.25), -0.5, 0.5) * wide, 0.0, rng.randf_range(-0.5, 0.5) * deep)))
		mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new(); mi.name = "Fall"; mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-wide, -drop - 2.0, -wide), Vector3(wide * 2.0, drop + 4.0, wide * 2.0)); world.add_child(mi)

static func _scaled(h: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var o := h.duplicate()
	for i in o.size(): o[i] *= k
	return o

static func _wavy(nx: int, nz: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for j in nz:
		for i in nx: o.append(0.4 * sin(i * 0.6) * cos(j * 0.5))
	return o

## One plain coral, foot at the origin. All its parts are one mesh; collision is a few simple solids (a thicket stops her at
## its outline: she cannot swim into the branches).
static func _coral(world: Node3D, form: String, r: float, h: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var sb := StaticBody3D.new(); sb.name = "Coral_" + form; sb.collision_layer = 1
	var st := SurfaceTool.new()
	var add := func(m: PrimitiveMesh, xf: Transform3D) -> void: st.append_from(m, 0, xf)
	var cyl := func(top: float, bot: float, hh: float, seg := 14) -> CylinderMesh:
		var m := CylinderMesh.new(); m.top_radius = top; m.bottom_radius = bot; m.height = hh; m.radial_segments = seg; m.rings = 1; return m
	var ball := func(seg := 18) -> SphereMesh:
		var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0; m.radial_segments = seg; m.rings = seg / 2; return m
	var solid := func(shape: Shape3D, xf: Transform3D) -> void:
		var cs := CollisionShape3D.new(); cs.shape = shape; cs.transform = xf; sb.add_child(cs)
	var csh := func(rr: float, hh: float) -> CylinderShape3D:
		var c := CylinderShape3D.new(); c.radius = rr; c.height = hh; return c
	var I := Basis.IDENTITY
	match form:
		"table":      # a trunk and one or two flat plates, tilted a little
			add.call(cyl.call(r * 0.22, r * 0.30, h, 10), Transform3D(I, Vector3(0, h * 0.5 - 0.2, 0)))
			solid.call(csh.call(r * 0.26, h), Transform3D(I, Vector3(0, h * 0.5 - 0.2, 0)))
			for k in 2 if r > 1.0 else 1:
				var q := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), rng.randf() * TAU, rng.randf_range(-0.10, 0.10))), Vector3(rng.randf_range(-0.3, 0.3) * r * k, h - 0.1 - 0.42 * h * k, rng.randf_range(-0.3, 0.3) * r * k))
				var rr := r * (1.0 if k == 0 else 0.62)
				add.call(cyl.call(rr, rr * 0.90, 0.16, 26), q); solid.call(csh.call(rr, 0.16), q)
		"thicket":    # staghorn: rods fanning out of one foot
			for i in int(clampf(r * r * 26.0, 14, 130)):
				var a := rng.randf() * TAU; var q := sqrt(rng.randf()) * r * 0.82
				var lean := Vector3(cos(a), 0, sin(a)) * (0.25 + 0.55 * q / r) + Vector3(rng.randf_range(-0.2, 0.2), 1, rng.randf_range(-0.2, 0.2))
				var y := lean.normalized(); var x := y.cross(Vector3(0.3, 0.1, 1)).normalized()
				var L := h * rng.randf_range(0.65, 1.0) * (1.0 - 0.35 * q / r)
				add.call(cyl.call(0.025, 0.05, L, 5), Transform3D(Basis(x, y, x.cross(y)), Vector3(cos(a) * q, 0, sin(a) * q) + y * L * 0.5))
			solid.call(csh.call(r * 0.85, h * 0.75), Transform3D(I, Vector3(0, h * 0.375, 0)))
		"fan":        # a flat fan across the current on a short stem
			add.call(cyl.call(0.04, 0.07, h * 0.3, 6), Transform3D(I, Vector3(0, h * 0.15, 0)))
			add.call(ball.call(20), Transform3D(Basis.from_scale(Vector3(r, h * 0.42, 0.035)), Vector3(0, h * 0.60, 0)))
			var bs := BoxShape3D.new(); bs.size = Vector3(r * 1.5, h * 0.8, 0.08); solid.call(bs, Transform3D(I, Vector3(0, h * 0.58, 0)))
		"pillar":     # rounded columns from one foot
			for i in 3 + rng.randi() % 4:
				var a := i * 2.4 + rng.randf(); var q := r * 0.55 * (0.0 if i == 0 else 1.0); var hh := h * (1.0 if i == 0 else rng.randf_range(0.45, 0.85)); var rr := r * rng.randf_range(0.26, 0.36)
				var m := CapsuleMesh.new(); m.radius = rr; m.height = maxf(hh + rr, rr * 2.1); m.radial_segments = 12; m.rings = 4
				var at := Transform3D(I, Vector3(cos(a) * q, (hh - rr) * 0.5, sin(a) * q)); add.call(m, at)
				var c := CapsuleShape3D.new(); c.radius = rr; c.height = m.height; solid.call(c, at)
		"bommie":     # an old coral head as big as a car: stacked, wider at the shoulder than at the foot, a flat top
			for q in [[0.78, 0.00, 0.52, 0.0], [1.0, 0.48, 0.34, 0.12], [0.80, 0.80, 0.22, -0.10]]:
				var hh: float = h * q[2]; var at := Vector3(r * q[3], h * q[1] + hh * 0.35, r * q[3] * 0.6)
				add.call(ball.call(26), Transform3D(Basis.from_scale(Vector3(r * q[0], hh, r * q[0] * 0.92)), at))
				solid.call(csh.call(r * float(q[0]) * 0.86, hh * 1.5), Transform3D(I, at))
		_:            # dome: a boulder coral
			add.call(ball.call(22), Transform3D(Basis.from_scale(Vector3(r, h, r)), Vector3(0, h * 0.12, 0)))
			solid.call(csh.call(r * 0.9, h * 1.5), Transform3D(I, Vector3(0, h * 0.2, 0)))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = grey_material(); sb.add_child(mi)
	world.add_child(sb)
