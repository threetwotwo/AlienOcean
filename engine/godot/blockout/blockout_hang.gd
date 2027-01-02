## Blockout hang 0.1.0 (ecosystem thread, 28 Dec 2026): a cloud of small fish that hangs under a roof (core/m35_lives/hang.gd), with the game's own fish (told_sim.gd). A GameRoot plug, and a thing she can film.
## Record "hang": [{seed, species: its name in her book (default: body), body: a school species (core/m31_school/school_species.json), label, long: m from nose to tail, at: [x, y, z] the middle, wide: [x, y, z] half widths, m, looks: degrees from east against the clock, mixed: how unlike in size they are (.3 = 30 % from the least to the longest), params}]
extends Node3D

const Hang := preload("res://core/m35_lives/hang.gd")
const Told := preload("res://blockout/told_sim.gd")
const SEEN := 32.0                       # m from its edge: farther off a cloud of finger-long fish is not drawn at all
const NEAR := 10.0                       # m from its edge: farther off, or while nobody in it has her to mind (they only rock, once in 13 s), it lives at half the beat, and glides on between
var _beat := 0.0
var _held := 0.0                         # s since it last thought: the school takes a new pose from it at its own beat only and glides between two (school_node.gd _beat_s), so it thinks no oftener
var mind = Hang.new(); var sim = mind; var species := ""; var rec := {}; var school: FishSchool; var awake := true; var tick_ms := 0.0; var ticks := 0

func setup(rec_: Dictionary, surface_y: float) -> void:
	rec = rec_; species = rec.get("species", rec.body); var a: Array = rec.at; var w: Array = rec.wide; var f := deg_to_rad(float(rec.get("looks", 0.0)))
	mind.setup(Vector3(float(a[0]), float(a[2]) + surface_y, -float(a[1])), Vector3(float(w[0]), float(w[2]), float(w[1])), Vector3(cos(f), 0, -sin(f)), int(rec.get("seed", 1)), rec.get("params", {}))
func _ready() -> void:
	name = "Hang_" + String(rec.body); add_to_group("observe_subjects"); school = Told.school(String(rec.body), mind.n, int(rec.get("seed", 1)), mind.mid); add_child(school)

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); var off: float = 0.0 if a == null else a.pos.distance_to(mind.mid) - maxf(mind.wide.x, mind.wide.z); awake = off < SEEN; school.visible = awake
	if not awake or school.sim == null: return
	if _beat == 0.0: _beat = school._beat_s
	school._beat_s = _beat * (2.0 if off > NEAR or not mind.busy else 1.0)
	_held += dt; if _held < school._beat_s - 1e-4 and not school.sim.pos.is_empty(): return
	dt = _held; _held = 0.0
	var u := Time.get_ticks_usec(); mind.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), a.pace if a != null else 0.0)
	var s = school.sim
	if s.pos.is_empty(): for i in mind.n: s.L[i] = float(rec.get("long", 0.08)) * (1.0 + float(rec.get("mixed", 0.3)) * (fmod(i * 0.618, 1.0) - 0.5)) / (s.bl * school._p_size[i])
	s.hangs = 0.4; s.pos = mind.pos; s.vel = mind.vel; s.faces = mind.faces; s.flees = mind.flees; school.advance(dt, false); tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1
func _process(d: float) -> void: if awake and school.sim != null and not school.sim.pos.is_empty(): school.draw_now(_held + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if eye.distance_to(mind.mid) > maxf(mind.wide.x, mind.wide.z) + 20.0: return {}
	var f: Dictionary = mind.focus(eye, fwd); if f.is_empty(): return {}
	f.merge({"id": name, "species": species, "name": rec.get("label", "Glassy sweepers")}); return f
