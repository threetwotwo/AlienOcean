## Blockout meeting 0.1.0 (blockout kit, ecosystem thread, 24 Dec 2026): core/m35_lives/meeting.gd with the game's own snappers (FishSchool: bodies, faces and fins of fish/acting.gd): a loose group that hangs over one place, and the one that comes
## to look at her. A GameRoot plug, and a thing she can film.
## Record "meeting": {at: [x, y, z] the middle of the group (z over the sea's level), count: 7, heading_deg: compass side they face (into the current), seed, species: "snapper", label, forms: {"0": {"form": "old", "label": ..}} who wears another body (FishSchool.forms), keep_off: [[x, y, z, m], ...] where it does not go (a clownfish family's anemone), params: {named: {"3": {"temper": {"bold": .9}}}, sees_m, leash_m, ...}}
extends Node3D

const Meeting := preload("res://core/m35_lives/meeting.gd")
const Mind := preload("res://blockout/family_sim.gd")
const UNSEEN_M := 45.0                  # farther off they are not drawn
const NEAR_PX := 45.0                   # DEFAULT: a fish this long on screen (drawn pixels; the one that comes, inside about 2 m) wears its finest body and face (a school: 450)
const UP_M := 0.6; const DOWN_M := 2.5 # its floor is the first stone under a point this far over it
var meeting = Meeting.new(); var rec := {}; var school: FishSchool; var tick_ms := 0.0; var ticks := 0; var asked := {}; var took := {}      # what it costs; feelings asked for, and those the faces had room for
var _set := false
var _y0 := 0.0; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _ray := PhysicsRayQueryParameters3D.new(); var _height: Callable

func setup(rec_: Dictionary, surface_y: float, height: Callable) -> void:
	rec = rec_.duplicate(true); _y0 = surface_y; _height = height; _ray.collision_mask = 1; var a := deg_to_rad(float(rec.get("heading_deg", 90.0)))
	meeting.setup(Vector3(float(rec.at[0]), float(rec.at[2]) + surface_y, -float(rec.at[1])), int(rec.get("count", 7)), Vector3(sin(a), 0, -cos(a)), int(rec.get("seed", 1)), rec.get("params", {}))
	for k in rec.get("keep_off", []): meeting.keep_off.append([Vector3(float(k[0]), float(k[2]) + surface_y, -float(k[1])), float(k[3])])
	meeting.floor_y = _floor; meeting.clear = _clear

func _ready() -> void:
	name = "Meeting"; add_to_group("observe_subjects"); var n: int = meeting.fish.size()
	school = FishSchool.new(); school.species_id = String(rec.get("species", "snapper")); school.count = n; school.forms = rec.get("forms", {}); school.seed_ = int(rec.get("seed", 1)); school.home = meeting.home; school.threaded = false; school.thinks = Mind; school.notices = false; school.near_px = NEAR_PX; school.bank_gain = 0.35; school.process_mode = Node.PROCESS_MODE_DISABLED
	for i in n: if meeting.p.get("named", {}).has(str(i)): school.by_hand[i] = meeting.p.named[str(i)]
	add_child(school); var s = school.sim; s.brain = meeting
	for i in n: s.L[i] = meeting.fish[i].len / (s.bl * school._p_size[i]); s.x[i] = (meeting.fish[i].pos - s.origin) / s.bl

func _hit(a: Vector3, b: Vector3) -> Dictionary: _ray.from = a; _ray.to = b; return get_world_3d().direct_space_state.intersect_ray(_ray)
func _floor(x: float, z: float) -> float:
	var g := float(_height.call(x, z)); var y: float = maxf(_from_y, g + 0.2); var h := _hit(Vector3(x, y + UP_M, z), Vector3(x, y - DOWN_M, z)); return maxf(g, h.position.y) if h else g
var _from_y := 0.0
func _clear(a: Vector3, b: Vector3) -> bool: return a.distance_to(b) > 60.0 or _hit(a, b).is_empty()

## Nobody's place is in a stone: one that lies too low is lifted over what stands there.
func _settle() -> void:
	for f in meeting.fish:
		var p: Vector3 = meeting.home + f.at; _from_y = p.y + 1.0; var y := _floor(p.x, p.z) + 0.28
		if p.y < y: f.at.y += y - p.y; f.body.place(meeting.home + f.at, meeting.heading); f.pos = f.body.pos; f.glide.place(f.pos, meeting.heading)

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); dt = school.due(dt, _eye.distance_to(meeting.home) > UNSEEN_M); if dt == 0.0: ticks += 1; return
	var a = services.actors.player(); var s = school.sim
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if a != null:
		_eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = a.pace; school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
		if _game != null: var m = _game.girl.body.motor.swimmer; meeting.look = m.forward(m.att_yaw, 0.0)      # where her body is turned, not where the camera looks
	if not _set: _set = true; _settle()
	_from_y = meeting.fish[meeting.who].pos.y; school.advance(dt, false)
	for q in s.felt: _show(q)
	s.felt.clear(); tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1

func _show(q: Array) -> void:
	if school.head == null: return
	var i: int = q[0]; asked[q[1]] = asked.get(q[1], 0) + 1
	if school.head.show(i, q[1], q[2], Vector3.ZERO if q[3] == Vector3.ZERO else FishSchool.fish_basis(school.drawn_heading(i), school._bank[i]).inverse() * ((q[3] as Vector3) - meeting.fish[i].pos)): took[q[1]] = took.get(q[1], 0) + 1

func _process(d: float) -> void:
	if _eye.distance_to(meeting.home) < UNSEEN_M: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)

## Atlas scans one of them (atlas_plug.gd): it holds still and turns its side to her. id "" = over.
func study(id: String) -> void: meeting.study(int(id.get_slice("_", 1)) if id != "" else -1)
func broadside(id: String) -> Vector3: return meeting.broadside(int(id.get_slice("_", 1)))

## The one that comes, else the nearest to where she looks.
func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best = null; var most := 0.0
	for f in meeting.fish:
		if f.pos.distance_to(eye) > 12.0: continue
		var c: float = fwd.dot((f.pos - eye).normalized()) + (0.05 if f.i == meeting.who else 0.0)
		if c > most: most = c; best = f
	if best == null: return {}
	return {"id": "meeting_%d" % best.i, "species": "snapper", "name": school.called(best.i, rec.get("label", "Bluestripe snapper")), "pos": best.pos, "head": best.face, "long": school.grown(best.i, best.len), "radius": school.grown(best.i, best.len) * 0.6, "calm": 0.1 if best.state == Meeting.State.HIDE else 1.0, "doing": Meeting.DOING[best.state]}
