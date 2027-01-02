## Blockout tempter 0.1.0 (thread "Grow a forest of kelp", 2 Jan 2027): core/m35_lives/tempter.gd in the game's own fish. A GameRoot plug.
## Record "tempter": {"species": "batfish", "long": m from nose to tail, "way": [[x, y, z], ...] record coordinates from the parting to its garden, "from": [x, y] which way she comes from, "params": {..}, "look": {..} what its skin is told}
extends Node3D
const Mind := preload("res://core/m35_lives/tempter.gd")
const Told := preload("res://blockout/told_sim.gd")
const FAR := 30.0                       # m: farther off the water hides it: not drawn
var mind := Mind.new(); var rec := {}; var school: FishSchool; var _y0 := 0.0; var _eye := Vector3(0, 1e6, 0); var _told := false
func setup(r: Dictionary, surface_y: float) -> void: rec = r; _y0 = surface_y; name = "Tempter"
func _w(q: Array) -> Vector3: return Vector3(q[0], q[2] + _y0, -q[1])
func _ready() -> void:
	var w := PackedVector3Array(); for q in rec.way: w.append(_w(q))
	var f: Array = rec.get("from", [0, -1]); mind.setup(w, Vector3(f[0], 0, -f[1]), rec.get("params", {}))
	school = Told.school(String(rec.get("species", "batfish")), 1, int(rec.get("seed", 3)), w[0]); school.near_px = 260.0; school.look = rec.get("look", {}); school.bank_gain = 0.2; add_child(school)
## what soft things make way for: kelp brushed by it
func parts() -> Array: var h := 0.3 * float(rec.get("long", 0.45)); return [[mind.pos + mind.face * h, mind.pos - mind.face * h, 0.13]]
func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); if a != null: _eye = a.pos
	if school == null or school.sim == null: return
	if not _told:
		_told = true; school.sim.L[0] = float(rec.get("long", 0.45)) / (school.sim.bl * school._p_size[0]); var k = get_parent().get_node_or_null("Kelp"); if k != null and k.movers != null: k.movers.parts_fn["tempter"] = parts
	mind.step(dt, _eye, a.pace if a != null else 0.0)
	if mind.pos.distance_to(_eye) > FAR + 2.0: return
	var s = school.sim; s.pos = PackedVector3Array([mind.pos]); s.vel = PackedVector3Array([mind.face * maxf(mind.vel.dot(mind.face), 0.06)]); s.faces = PackedVector3Array([mind.face]); s.flees = PackedByteArray([1 if mind.bolts else 0]); school.advance(dt, false)
func _process(d: float) -> void:
	if not _told: return
	var near := mind.pos.distance_to(_eye) < FAR; school.visible = near
	if near: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)
