## Blockout hover 0.1.0 (caves + Canyons thread, 2 Jan 2027): the small fish that hang over a coral and dive into it (blockout_colony.gd, kind "fish"), in the game's own finished fish (told_sim.gd). The mind, the numbers and what she can film are the colony's; only the drawing is another.
## Record: as a colony of kind "fish", with "body": a school species (core/m31_school/school_species.json) instead of a file, and "fish": {"long": m}.
extends "res://blockout/blockout_colony.gd"

const Told := preload("res://blockout/told_sim.gd")
const SEEN := 32.0                       # m from its edge: farther off a hand-long fish is not drawn at all
const CLOSE := 5.0                       # m from its edge: farther off, while none of them hides (they only rock, once in 9 s), they live at half the beat, and at a quarter from three times that, and glide on between
const DIVE := 0.40                       # DEFAULT (s, half-life): with the plain shapes' .07 they were in the coral at 10 m/s; a real damselfish bolts at some 20 lengths a second, 3 to 4 m/s
var school: FishSchool; var awake := true; var _wears := ""; var _was := PackedVector3Array(); var _acc := 0.0; var _pos := PackedVector3Array(); var _vel := PackedVector3Array(); var _faces := PackedVector3Array(); var _flees := PackedByteArray()
var _beat := 0.0

func setup(k: String, homes: PackedVector3Array, covers: PackedVector3Array, seed_: int, opts := {}) -> void:
	super(k, homes, covers, seed_, opts); _wears = String(opts.body); _long = float(fish.get("long", 0.13))
	if not opts.get("params", {}).has("hide_hl"): sim.p.hide_hl = DIVE
	for a in [_pos, _vel, _faces, _flees]: a.resize(sim.n)

func _ready() -> void:
	name = "Colony_" + species; add_to_group("observe_subjects"); SeaFloorMap.mark_mover(self)
	school = Told.school(_wears, sim.n, 1, sim.middle); add_child(school)

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); var off: float = a.pos.distance_to(sim.middle) - sim.spread if a != null else 0.0
	awake = off < SEEN and not abed; school.visible = awake; _acc += dt
	if _beat == 0.0 and school.sim != null: _beat = school._beat_s
	if school.sim != null: school._beat_s = _beat * (1.0 if not sim._rest or off < CLOSE else 2.0 if off < 3.0 * CLOSE else 4.0)
	super(dt, services)

## At the school's own beat, which glides between two poses (_process).
func _draw_all() -> void:
	if school.sim == null or not awake or _acc < school._beat_s - 1e-4 and not _was.is_empty(): return
	var dt := _acc; _acc = 0.0; var s = school.sim; var first := _was.is_empty() or dt > 0.5
	if _was.is_empty():
		_was.resize(sim.n)
		for i in sim.n: s.L[i] = _long * (0.85 + 0.3 * fmod(_ph[i] * 7.0, 1.0)) / (s.bl * school._p_size[i])      # no two the same size
	for i in sim.n:
		var q := _hangs_at(i); var p := Vector3(q.x, q.y, q.z)
		_vel[i] = Vector3.ZERO if first else (p - _was[i]) / dt; _was[i] = p; _pos[i] = p; _faces[i] = Vector3(-sin(q.w), 0.16 * sin(_ph[i] * 5.0 + _t * 0.3), -cos(q.w)); _flees[i] = 1 if sim._in[i] == 1 and sim.out[i] > 0.05 else 0
	s.hangs = 0.3; s.pos = _pos; s.vel = _vel; s.faces = _faces; s.flees = _flees; school.advance(dt if not first else _beat, false)
func _process(d: float) -> void: if awake and school.sim != null and not _was.is_empty(): school.draw_now(_acc + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)

func atlas_one(id: String, near: Vector3) -> Dictionary: return preload("res://blockout/blockout_hang.gd").one_of(self, school.sim if school.sim != null else self, species, label, id, near)
