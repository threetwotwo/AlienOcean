## Blockout family 0.1.0 (blockout kit, ecosystem thread, 24 Dec 2026): core/m35_lives/family.gd with the game's own clownfish (FishSchool: r7 bodies, faces and fins of fish/acting.gd) in the game's own anemone (SoftLife). The first story whose
## animals are not stand-ins. A GameRoot plug, and a thing she can film.
## Record "family": {at: [x, y] the anemone's stone, stone: m from the ground to its top, eggs_deg: compass side of the eggs, flow_deg: where the water comes from, seed, size: the anemone's, params}
extends Node3D

const Family := preload("res://core/m35_lives/family.gd")
const FamilySim := preload("res://blockout/family_sim.gd")
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const WHO := ["Clownfish, the mother", "Clownfish, the father", "Clownfish, the third", "Clownfish, the smallest"]
const NEAR_PX := 14.0                   # DEFAULT: four small fish may wear their finest bodies and faces from this length on screen (a school: 450)
var family = Family.new(); var rec := {}; var school: FishSchool; var soft: SoftLife; var movers = LeafMovers.new()
var asked := {}; var took := {}         # feelings near her, and those the faces had room for
var draw_ms := 0.0; var drawn := 0; var tick_ms := 0.0; var ticks := 0      # what it costs
var _at := Vector3.ZERO; var _k := 1.1; var _game: Node = null; var _eye := Vector3(0, 1e6, 0); var _box := AABB()

func setup(rec_: Dictionary, surface_y: float, height: Callable) -> void:
	rec = rec_; _k = float(rec.get("size", 1.1)); _at = Vector3(float(rec.at[0]), 0, -float(rec.at[1])); _at.y = float(height.call(_at.x, _at.z)) + float(rec.stone); var a := deg_to_rad(float(rec.get("eggs_deg", 90.0))); var w := deg_to_rad(float(rec.get("flow_deg", 90.0)))
	var mid := _at + Vector3.UP * 0.17 * _k; family.setup(mid, 0.27 * _k, _at + Vector3(sin(a), 0, -cos(a)) * 0.36 - Vector3.UP * 0.20, -Vector3(sin(w), 0, -cos(w)), int(rec.get("seed", 1)), rec.get("params", {})); _box = AABB(mid - Vector3.ONE * 1.2, Vector3.ONE * 2.4)

func _ready() -> void:
	name = "Family"; add_to_group("observe_subjects")
	if SoftLife.available("anemone_magnifica"): soft = SoftLife.new(); add_child(soft); soft.add("anemone_magnifica", Transform3D(Basis.from_scale(Vector3.ONE * _k), _at - Vector3.UP * 0.02)); soft.movers = movers; soft.touch_fn = _limbs
	school = FishSchool.new(); school.species_id = "clownfish"; school.count = 4; school.seed_ = int(rec.get("seed", 1)); school.home = family.mid; school.threaded = false; school.thinks = FamilySim; school.notices = false; school.near_px = NEAR_PX; school.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 4: if family.p.get("named", {}).has(str(i)): school.by_hand[i] = family.p.named[str(i)]
	add_child(school); var s = school.sim; s.brain = family
	if school.suction != null: school.suction.on = false      # the water of a bite in the open: at this size its specks read as tufts of cotton (told the faces thread, 24 Dec)
	for i in 4: s.L[i] = Family.SIZE[i] / (s.bl * school._p_size[i]); s.x[i] = (family.fish[i].pos - s.origin) / s.bl
	movers.schools = [school]; add_child(_clutch())
func _find() -> void:                   # the game, once she is in it (her eyes and limbs are asked of her)
	var n := get_parent()
	while n != null and n.get("girl") == null: n = n.get_parent()
	_game = n
func _limbs() -> Array: return _game.girl.parts() if _game != null and _game.girl != null else []

## The eggs: a palm-sized patch of small orange beads on the stone.
func _clutch() -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = 5; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var b := SphereMesh.new(); b.radius = 0.0022; b.height = 0.006; b.radial_segments = 6; b.rings = 3; mm.mesh = b; mm.instance_count = 420
	var out := family._flat(family.eggs - family.mid) as Vector3; var up := (out + Vector3.UP * 0.55).normalized(); var side := up.cross(Vector3.UP).normalized(); var down := side.cross(up)
	for i in mm.instance_count: var q := sqrt((i + 0.5) / mm.instance_count) * 0.055; var a := 2.39996 * i; mm.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)), family.eggs + side * cos(a) * q * 1.25 + down * sin(a) * q + side * r.randfn() * 0.0006 + up * (0.004 - q * q * 1.2)))
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.top_level = true; var c := StandardMaterial3D.new(); c.albedo_color = Color(0.62, 0.22, 0.07); c.roughness = 0.35; m.material_override = c; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return m

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player(); var s = school.sim
	if _game == null: _find()
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = (a.vel as Vector3).length(); school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
	school.advance(dt, false)
	for q in s.felt: _show(q)
	s.felt.clear()
	if soft != null and _eye.distance_to(_at) < 12.0: movers.parts_fn["girl"] = _limbs; movers.tick(); soft.tick(dt)
	tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1
func _show(q: Array) -> void:
	var i: int = q[0]
	if school.head == null: return
	if q[1] == "": school.head.calm(i); return
	var pos: Vector3 = family.fish[i].pos; var near := pos.distance_to(_eye) < (3.0 if q[1] == "fright" else 1.0)
	if near: asked[q[1]] = asked.get(q[1], 0) + 1
	if school.head.show(i, q[1], q[2], Vector3.ZERO if q[3] == Vector3.ZERO else FishSchool.fish_basis(school.drawn_heading(i), school._bank[i]).inverse() * ((q[3] as Vector3) - pos)) and near: took[q[1]] = took.get(q[1], 0) + 1
func _process(d: float) -> void:
	if _eye.distance_to(_at) > 40.0: return
	var u := Time.get_ticks_usec(); var fr := Engine.get_physics_interpolation_fraction(); school.draw_now(fr / Engine.physics_ticks_per_second, d)
	if _eye.distance_to(_at) < 12.0: movers.frame(d, fr, _eye, [_box], _box)
	draw_ms += (Time.get_ticks_usec() - u) / 1000.0; drawn += 1

## The one nearest to where she looks; those gone in the tentacles are not to be had.
func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if eye.distance_to(_at) > 9.0: return {}
	var best = null; var most := -2.0
	for f in family.fish:
		if f.state in [Family.State.HIDE, Family.State.NEST]: continue
		var c: float = fwd.dot((f.pos - eye).normalized()) + 0.02 * (3 - f.i)
		if c > most: most = c; best = f
	if best == null: return {}
	return {"id": "family_%d" % best.i, "species": "clownfish", "name": WHO[best.i], "pos": best.pos, "radius": best.len * 0.6, "calm": 1.0, "doing": Family.DOING[best.state]}
