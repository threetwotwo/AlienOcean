## Blockout family 0.2.0 (blockout kit, ecosystem thread, 24 Dec 2026): core/m35_lives/family.gd with the game's own clownfish (FishSchool: r7 bodies, faces and fins of fish/acting.gd) in the game's own anemone (SoftLife). The first story whose
## animals are not stand-ins. A GameRoot plug, and a thing she can film.
## Record "family": {at: [x, y] the anemone's stone, stone: m from the ground to its top (or z: the top over the sea's level, where the stone is not part of the ground), eggs_out, eggs_down: m from the anemone's middle out and down to the eggs (.36, .20), grown: true = the anemone stands there already, grown with the tree (then at, z and size say where it is and how large), eggs_on: res:// file of a wall they lie on instead (tools/blockout/home_place.gd "clutch"), eggs_up: how far their stone faces up (.55 a steep side, 2.5 nearly flat), eggs_deg: compass side of the eggs, flow_deg: where the water comes from, seed, size: the anemone's, eggs_days: how old the eggs are (they hatch on the eighth night; under 0 = none), params,
## heir: "sees" = that she saw their eggs hatch is kept in user://clown_family.json; "lives" = each visit finds them some days after the mother is gone (core/m37_days/heir.gd). Tests and films keep nothing; --gone <days> sets the day.}
extends Node3D

const Drawn := preload("res://blockout/drawn_skin.gd")
const Family := preload("res://core/m35_lives/family.gd")
const FamilySim := preload("res://blockout/family_sim.gd")
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const Heir := preload("res://core/m37_days/heir.gd")
const Hatch := preload("res://blockout/blockout_hatch.gd")
const WHO := ["Clownfish, the mother", "Clownfish, the father", "Clownfish, the third", "Clownfish, the smallest"]
const HEIRS := ["Clownfish, once the father", "Clownfish, once the third", "Clownfish, once the smallest", "Clownfish, the newcomer"]
const DARK := 60.0                      # lux on the sea: above this no eye would see the stirred light (as blockout_shift.gd)
const NEAR_PX := 14.0                   # DEFAULT: four small fish may wear their finest bodies and faces from this length on screen (a school: 450)
const WALL := 0.05                      # m of water between the middle of one of them and the wood
var family = Family.new(); var rec := {}; var school: FishSchool; var clutch; var _top := 0.0; var soft: SoftLife; var movers = LeafMovers.new()
var stir = preload("res://blockout/blockout_stir.gd").new()      # the light they and she stir up by night, as in every night of this place
var heir = null; var keep := ""; var _saved := 0.0
var asked := {}; var took := {}         # feelings near her, and those the faces had room for
var draw_ms := 0.0; var drawn := 0; var tick_ms := 0.0; var ticks := 0      # what it costs
var _wall = null; var _at := Vector3.ZERO; var _k := 1.1; var _game: Node = null; var _eye := Vector3(0, 1e6, 0); var _box := AABB()

func setup(rec_: Dictionary, surface_y: float, height: Callable) -> void:
	rec = rec_.duplicate(true); _top = surface_y; _heir(); family.age = float(rec.get("eggs_days", 3.0)); _k = float(rec.get("size", 1.1)); _at = Vector3(float(rec.at[0]), 0, -float(rec.at[1])); _at.y = _top + float(rec.z) if rec.has("z") else float(height.call(_at.x, _at.z)) + float(rec.stone); var a := deg_to_rad(float(rec.get("eggs_deg", 90.0))); var w := deg_to_rad(float(rec.get("flow_deg", 90.0)))
	var eggs := _at + Vector3(sin(a), 0, -cos(a)) * float(rec.get("eggs_out", 0.36)) - Vector3.UP * float(rec.get("eggs_down", 0.20))
	if rec.has("eggs_on"): _wall = Drawn.Relief.new(JSON.parse_string(FileAccess.get_file_as_string(rec.eggs_on)).relief); eggs = _wall.p; family.face = _wall.up
	var mid := _at + Vector3.UP * 0.17 * _k; family.setup(mid, 0.27 * _k, eggs, -Vector3(sin(w), 0, -cos(w)), int(rec.get("seed", 1)), rec.get("params", {})); if rec.get("walls", false): family.room = _clear_of
	_box = AABB(mid - Vector3.ONE * 1.2, Vector3.ONE * 2.4)

## What she has seen of them, and so how long the mother has been gone today.
func _heir() -> void:
	var how := String(rec.get("heir", "")); var a := OS.get_cmdline_user_args()
	if how == "": return
	heir = Heir.new(); keep = "user://clown_family.json"
	if DisplayServer.get_name() == "headless" or not a.is_empty(): keep = ""
	if keep != "" and FileAccess.file_exists(keep):
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(keep)) == OK: heir.load_from(j.data)
	if how != "lives": return
	heir.seen = true; heir.arrive()          # this level is the story after that night, whoever opens it
	var days: float = float(a[a.find("--gone") + 1]) if a.has("--gone") else heir.gone(); var q: Dictionary = rec.get("params", {}); q["gone_days"] = days; rec["params"] = q
	if days >= Family.LAID_FROM: rec["eggs_days"] = fposmod(days - Family.LAID_FROM, 8.0)
	else: rec["eggs_days"] = -1.0
func save() -> void:
	if keep == "" or heir == null: return
	var f := FileAccess.open(keep, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(heir.save())); f.close()
func _exit_tree() -> void: save()

func _ready() -> void:
	name = "Family"; add_to_group("observe_subjects")
	if not rec.get("grown", false) and SoftLife.available("anemone_magnifica"): soft = SoftLife.new(); add_child(soft); soft.add("anemone_magnifica", Transform3D(Basis.from_scale(Vector3.ONE * _k), _at - Vector3.UP * 0.02), float(rec.get("tone", 0.0))); soft.movers = movers; soft.touch_fn = _limbs
	school = FishSchool.new(); school.species_id = "clownfish"; school.count = family.fish.size(); school.seed_ = int(rec.get("seed", 1)); school.home = family.mid; school.threaded = false; school.thinks = FamilySim; school.notices = false; school.near_px = NEAR_PX; school.process_mode = Node.PROCESS_MODE_DISABLED
	for i in family.fish.size(): if family.p.get("named", {}).has(str(i)): school.by_hand[i] = family.p.named[str(i)]
	add_child(stir); add_child(school); var s = school.sim; s.brain = family
	for i in family.fish.size(): s.L[i] = family.fish[i].len / (s.bl * school._p_size[i]); s.x[i] = (family.fish[i].pos - s.origin) / s.bl
	movers.schools = [school]
	clutch = Hatch.new(); add_child(clutch); clutch.setup(family.eggs, family.faces(), family.flow, int(family.p.eggs_n), _top, float(rec.get("eggs_up", 0.55)), _wall); clutch.ripen(family.age); clutch.visible = family.age >= 0.0
## The firm foot of their own anemone: no wall to them, they live among its arms.
func own_bodies() -> Array[RID]:
	var out: Array[RID] = []
	for s in [soft] if soft != null else get_tree().root.find_children("*", "SoftLife", true, false):
		for b in s.find_children("*", "CollisionObject3D", true, false):
			if Vector2(b.global_position.x - _at.x, b.global_position.z - _at.z).length() < 0.15 * _k: out.append(b.get_rid())
	return out
## In a cup of wood (record "walls"): how a ball round one of them must move to be clear of it.
var _fit: PhysicsShapeQueryParameters3D
func _clear_of(p: Vector3) -> Vector3:
	if _fit == null: _fit = PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = WALL; _fit.shape = b; _fit.collision_mask = 1; _fit.exclude = own_bodies()
	_fit.transform.origin = p; var h := get_world_3d().direct_space_state.get_rest_info(_fit); if h.is_empty(): return Vector3.ZERO
	var d: Vector3 = p - h.point; var l := d.length(); return d / l * (WALL - l) if l > 1e-4 else h.normal * WALL
func _find() -> void:                   # the game, once she is in it (her eyes and limbs are asked of her)
	var n := get_parent()
	while n != null and n.get("girl") == null: n = n.get_parent()
	_game = n
	if soft == null and _game != null and _game.grass != null: _game.grass.movers.schools.append(school)      # its arms feel them too
func _limbs() -> Array: return _game.girl.parts() if _game != null and _game.girl != null else []

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player(); var s = school.sim
	if _game == null: _find()
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = (a.vel as Vector3).length(); school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
	if ticks % 15 == 0: family.night = smoothstep(3.2, -0.3, log(maxf(float(services.world_root.state.get("total", 1e4)), 1e-3)) / log(10.0))      # from the sky's light: 0 while the sun is up, 1 when it is dark
	school.advance(dt, false); clutch.tick(dt, family.let_go, _eye)
	if heir != null:
		heir.step(dt, family.hatch == 1 and _eye.distance_to(_at) < 6.0); _saved += dt
		if _saved > 20.0: _saved = 0.0; save()
	for q in s.felt: _show(q)
	s.felt.clear()
	_stir(dt, float(services.world_root.state.get("total", 1e4)), a)
	if soft != null and _eye.distance_to(_at) < 12.0: movers.parts_fn["girl"] = _limbs; movers.tick(); soft.tick(dt)
	tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1
func _stir(dt: float, lux: float, a) -> void:
	stir.tick(dt)
	if lux > DARK or _eye.distance_to(_at) > 25.0: return
	for f in family.fish:                   # its tail stirs more than its way through the water, most when it fans the eggs
		var beat: bool = f.state == Family.State.FAN and (f.again if f.i == 1 else fmod(family.t + 2.0, Family.BEAT_S)) < 2.6
		stir.stir(f.pos - f.face * f.len * 0.45, f.vel * 1.5 - f.face * (0.75 if beat else 0.0), f.len * 0.2, dt)
	if a != null: for k in 5: stir.stir(a.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, a.vel, 0.22, dt)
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
	clutch.frame(fr)
	draw_ms += (Time.get_ticks_usec() - u) / 1000.0; drawn += 1

## The one nearest to where she looks; those gone in the tentacles are not to be had.
## where Atlas looks at their home from close by (adapters/godot/atlas_plug.gd)
func study_spot() -> Dictionary: return {"pos": family.mid + Vector3.UP * 0.05, "r": family.r_crown}
func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if eye.distance_to(_at) > 9.0: return {}
	var best = null; var most := -2.0
	for f in family.fish:
		if f.state in [Family.State.HIDE, Family.State.NEST]: continue
		var c: float = fwd.dot((f.pos - eye).normalized()) + 0.02 * (3 - f.i)
		if c > most: most = c; best = f
	if best == null: return {}
	return {"id": "family_%d" % best.i, "species": "clownfish", "name": (WHO if family.gone < 0.0 else HEIRS)[best.i], "pos": best.pos, "radius": best.len * 0.6, "calm": 1.0, "doing": Family.DOING[best.state]}
