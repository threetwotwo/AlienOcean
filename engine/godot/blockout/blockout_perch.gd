## Blockout perch 0.1.0 (blockout kit, crustacean thread, 29 Dec 2026): a small animal that lives on a soft one: the porcelain crab on the clownfish family's anemone (adapters/godot/soft_perch.gd). A GameRoot plug, and a thing she can film.
## Gary, 29 Dec: "Wait for an anemone home". Record "perch": [{"animal": "porcelain_crab", "round", "rise": degrees round (0 = +z) and up from level, where on the anemone it sits, "turned": how far it looks away from straight out, "seed", "species", "label"}], after "family": it sits on that anemone.
## What it does: fishes the water with its fans, cleans itself, shuffles a finger's width on its seat, shows its claws when she looks at it from close by, and draws down flat when she comes in a rush or the anemone folds in. It never leaves its seat.
extends Node3D

const ANIMALS := {"porcelain_crab": "res://fish/porcelain_crab.gd"}
const FAR := 9.0           # m from her eye: under ten pixels there: not drawn, and it waits (as blockout_shells.gd)
const HALF := 5.0
const ROAM := 0.010        # m it shuffles on its seat: its feet keep to the arms they have pressed down
const DUCK := 0.28         # units it lets itself down when frightened, its feet still on the arms
var rec: Array = []; var host: Node = null; var ones: Array = []; var tick_ms := 0.0; var ticks := 0; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var who := ""

func setup(rec_: Array, host_: Node, who_ := "") -> void: rec = rec_; host = host_; who = who_; name = "Perch"
func _ready() -> void:
	add_to_group("observe_subjects")
	if host == null or host.get("soft") == null: return
	for q: Dictionary in rec:
		var b: ShellAnimal = load(ANIMALS[q.animal]).new(); add_child(b); b.top_level = true; b.eye_at = func() -> Vector3: return _eye
		if not b.dress(who, int(q.get("seed", 1)), float(q.get("size", 1.0))): push_warning("Perch: no body for " + String(q.animal)); b.queue_free(); continue
		var p := SoftPerch.new()
		if not p.seat(host.soft, int(q.get("which", 0)), b, float(q.round), float(q.rise), float(q.get("turned", 0.0))): push_warning("Perch: no seat there"); b.queue_free(); continue
		var o := {"d": q, "body": b, "seat": p, "mind": null, "owed": 0.0}; ones.append(o)
		if ShellWays.in_levels and b.move_as(q.animal, int(q.get("seed", 1)), q.animal):
			var m := ShellMind.new(b, int(q.get("seed", 1))); m.roam = ROAM; m.leash = ROAM; m.floor_at = p.floor_at; m.up_at = func(_p: Vector3) -> Vector3: return p.up
			m.says = m.says.duplicate(true); if m.says.has("fright"): m.says.fright["act"] = "flat"      # (on the sand it claps itself away with its tail; here it has its home under it)
			m.start(p.at, p.look); o.mind = m

func plug_tick(dt: float, services) -> void:
	var t0 := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos
	for i in ones.size():
		var o: Dictionary = ones[i]; var b: ShellAnimal = o.body; var off := _eye.distance_to(o.seat.at); b.visible = off < FAR
		if b.visible: live(o, dt, a.pace if a != null else 0.0, off > HALF and (ticks + i) % 2 == 1)
	tick_ms += (Time.get_ticks_usec() - t0) / 1000.0; ticks += 1

func live(o: Dictionary, dt: float, speed: float, skip := false) -> void:
	var by: Vector3 = o.seat.ride(); o.owed += dt
	if o.mind == null: o.seat.pose(dt); return
	var m: ShellMind = o.mind; m.pos += by; m.home += by
	if skip: return
	m.her = _eye; m.her_v = speed; if o.seat.folding(): m.her = o.seat.at + (_eye - o.seat.at).limit_length(1.0); m.her_v = 9.0      # (the anemone draws in under it: that frightens it as much as a rush, wherever she is)
	var down: bool = m._why == "fright"; o.seat.duck = lerpf(o.seat.duck, DUCK * o.body.unit * o.body.size if down else 0.0, 1.0 - exp(-o.owed * (14.0 if down else 1.6)))      # it lets itself down between the arms, and they close in round it
	m.step(o.owed); m.pose(o.owed); o.owed = 0.0; o.body.feel("fright" if m._why == "fright" else "her" if m._why == "her" else "calm", 1.0, _eye)

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best = null; var k := -1.0
	for o in ones:
		var at: Vector3 = o.body.global_position; if at.distance_to(eye) > 4.0: continue
		var c := fwd.dot((at - eye).normalized()); if c > k: k = c; best = o
	if best == null: return {}
	var act: String = best.mind.act if best.mind != null else "fish"
	return {"id": "perch_%d" % ones.find(best), "species": String(best.d.get("species", best.d.animal)), "name": best.d.get("label", "Porcelain crab"), "pos": best.body.global_position, "radius": 0.06, "calm": 0.1 if act == "flat" else 1.0, "doing": DOING.get(act, "sits on its anemone")}
const DOING := {"fish": "fishes the water with its fans", "groom": "cleans itself", "wipe": "cleans its face", "warn": "shows its claws", "flat": "has drawn down", "shuffle": "shuffles on its anemone"}
