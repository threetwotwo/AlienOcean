## Blockout days 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): ties the four lives of core/m37_days to a grey level. The hour of the world runs their
## days; the ones that are at home in this level swim here with their near brains (core/m35_lives), which are told what the day is for (day.gd) and tell back what
## came of it: a catch, a no, her help, a fright. The others go on living elsewhere. A visit starts where the last one stopped, a day later (keep).
## Record (a level's "days"): {seed, day: how many days they have lived when she first comes, keep: file name in user:// or "", holes: [[x, y, up, face_deg, safe], ...] the first is the
## grouper's, the second the moray's, food: [[x, y]], shade: [[x, y, up, face_deg]] beside a big table coral, door: [x, y, up, face_deg] where she comes in, her, house: for tests, far: {trees, bed, heap, far, air: [x, y, z]}}
extends Node3D

const Days := preload("res://core/m37_days/days.gd")
const NearDay := preload("res://core/m35_lives/day.gd")

var species := "days"
var days = Days.new()
var near = NearDay.new()
var L = null                            # the Lives core
var here := ["grouper", "moray"]
var face := {}                          # place id: which way one looks there
var keep := ""
var away: Array = []                    # what is worth telling of the time she was away
var _seen := 0
var _calm := 0.0
var _saved := 0.0
var _clock0 := 0.0                      # the hour of the day at which she comes
var _from := NAN
var _say_l: Label

func setup(rec: Dictionary, level: Dictionary, lives_node, surface_y: float, height: Callable) -> void:
	L = lives_node.lives; var P := {}
	var on := func(q: Array, up: float) -> Vector3: return Vector3(float(q[0]), height.call(float(q[0]), -float(q[1])) + up, -float(q[1]))
	var dir := func(deg: float) -> Vector3: return Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
	var mid := Vector3.ZERO
	for i in rec.holes.size():
		var q: Array = rec.holes[i]; var id := "hole_%d" % (i + 1); P[id] = {"kind": "hole", "pos": on.call(q, float(q[2])), "safe": float(q[4])}; face[id] = dir.call(float(q[3]))
		P[id + "_door"] = {"kind": "door_of", "pos": P[id].pos + face[id] * 0.8}; mid += P[id].pos / rec.holes.size()
	P["reef"] = {"kind": "middle", "pos": mid}
	for i in rec.food.size(): P["food_%d" % (i + 1)] = {"kind": "food", "pos": on.call(rec.food[i], 2.7)}      # over the coral, not in it
	var sun: Vector3 = WaterOptics.refract_sun(preload("res://adapters/godot/world_root.gd").to_godot(SkyClock.sky_state(12.0).sun.dir))
	for i in rec.shade.size():              # under the big table coral next to the place named: where its shadow falls at noon, clear of its foot
		var q: Array = rec.shade[i]; var at: Vector3 = on.call(q, float(q[2])); var best := INF
		for t in L.solids:
			var d := Vector2(t.c.x - at.x, t.c.z - at.z).length()
			if float(t.lo) <= 0.0 or d > best or d > 4.0: continue
			best = d; var off := -Vector3(sun.x, 0, sun.z) / maxf(sun.y, 0.2) * (float(t.h) - float(q[2])); var far := clampf(off.length(), 1.0, float(t.r) * 0.6)
			var c: Vector3 = t.c + off.normalized() * far; at = Vector3(c.x, height.call(c.x, c.z) + float(q[2]), c.z)
		P["shade_%d" % (i + 1)] = {"kind": "shade", "pos": at}; face["shade_%d" % (i + 1)] = dir.call(float(q[3]))
	P["door"] = {"kind": "door", "pos": on.call(rec.door, float(rec.door[2]))}; face["door"] = dir.call(float(rec.door[3]))
	P["station"] = {"kind": "cleaner", "pos": L.station}; P["queue"] = {"kind": "queue", "pos": L.station + Vector3(3, 0, 0)}
	for k in rec.far: P[k] = {"kind": k.split("_")[0], "pos": Vector3(float(rec.far[k][0]), float(rec.far[k][2]) + surface_y, -float(rec.far[k][1]))}
	var place := {"places": P, "who": [{"id": "grouper", "sp": "grouper", "home": "hole_1"}, {"id": "moray", "sp": "moray", "home": "hole_2"}, {"id": "turtle", "sp": "turtle", "home": "bed"}, {"id": "shark", "sp": "shark", "home": "heap"}]}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m37_days/days.json"))
	_clock0 = float(level.get("hour", 8.0)); keep = "user://" + String(rec.keep) if String(rec.get("keep", "")) != "" else ""
	var then := float(rec.get("day", 0)) * 24.0
	if keep != "" and FileAccess.file_exists(keep):      # she was here before: they have lived on, to the next morning
		days.load_from(JSON.parse_string(FileAccess.get_file_as_string(keep)), data, place); then = days.t
		var want := (floorf(then / 24.0) + 1.0) * 24.0 + fposmod(_clock0, 24.0); days.run_to(want)
	else:
		days.setup(data, place, int(rec.get("seed", 1)), 6.0); var g: Dictionary = days.who.grouper
		if rec.has("house"): days.run_to(float(rec.get("day", 0)) * 24.0 - 6.0); g.holes[g.home] = float(rec.house); g.moved = -99.0; then = days.t      # and how safe its hole felt last night
		days.run_to(float(rec.get("day", 0)) * 24.0 + _clock0)
		if rec.has("her"): g.her = float(rec.her); g.waited = -1.0; g.until = days.t      # to try a day that follows from what was: what it thinks of her
	away = days.tale(then)
	near.setup(L); L.day = near
	for id in here: _bring(id)
	_seen = L.events.size()

func _an(id: String): return L.get_animal(id)

## It is in this level now: where its day has got to, with what it wants and what it thinks of her.
func _bring(id: String) -> void:
	var d: Dictionary = days.take_over(id); var a = _an(id); _house(id)
	a.body.place(days.where(id), face.get(d.at, a.home_face)); a.trust = clampf((float(d.her) - 0.2) / 0.65, 0.0, 1.0)
	L._go(a, "roam" if a.sp == "grouper" else "rest" if d.at == d.home else "prowl"); _plan(id)

func _house(id: String) -> void:       # its hole may be another one than yesterday
	var a = _an(id); var h: String = days.who[id].home; var p: Vector3 = days.places[h].pos
	if p.distance_to(a.home) < 0.05: return
	a.home = p; a.home_face = face[h]; a.home_solid = null
	for s in L.solids:
		if Vector2(s.c.x - p.x, s.c.z - p.z).length() < float(s.r) + 0.1: a.home_solid = s

func _plan(id: String) -> void:
	var d: Dictionary = days.who[id]; var to: String = d.to if d.to != "" else d.at
	near.plan(_an(id), d.act, days.places[to].pos, face.get(to, Vector3.ZERO))

func _ready() -> void:
	name = "Days"
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has("--bare"): return
	var c := CanvasLayer.new(); add_child(c); _say_l = Label.new(); c.add_child(_say_l); _say_l.position = Vector2(28, 24); _say_l.add_theme_font_size_override("font_size", 20); _say_l.add_theme_constant_override("outline_size", 6); _say_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_say_l.text = "Day %d\n%s" % [days.day(), told(away)]

## For the grey test only: in the game she finds these things out by looking.
static func told(list: Array) -> String:
	var o := PackedStringArray()
	for e in list.slice(-4): o.append("day %d: the %s %s%s" % [int(e[0] / 24.0), e[1], e[2], "" if e[3] == "" or String(e[3]).begins_with("hole") else " the " + e[3] if e[3] != "her" else " you"])
	return "\n".join(o)

func plug_tick(dt: float, services) -> void:
	if is_nan(_from): _from = days.t - services.clock.hours      # the world counts its own days
	days.run_to(services.clock.hours + _from); near.yes_p = days.yes_p(); near.dark = days.light() == "dark"
	if not near.met:
		for id in here: _house(id); _plan(id)
	var gr = _an("grouper")
	while _seen < L.events.size():
		var e: Array = L.events[_seen]; _seen += 1
		match [e[1], e[2]]:
			["grouper", "eats"], ["moray", "eats"]:
				days.report("eats", e[1])
				if _together: days.report("good_hunt", "grouper"); _together = false
			["moray", "comes out for"]: _together = true
			["moray", "stays in"]: days.report("refused", "grouper")
			["grouper", "leaves"]: days.report("cleaned", "grouper")
			["grouper", "is helped by"]: days.report("helped", "grouper")
			["grouper", "flees"], ["moray", "flees"]: days.report("rushed", e[1])
			["moray", "is home"]:
				if _together: days.report("bad_hunt", "grouper"); _together = false
	if near.met: near.met = false; days.report("met", "grouper")
	if gr.mind.aware("her") and not gr.spooked and gr.body.pos.distance_to(L.her) < 9.0: _calm += dt
	if _calm > 45.0: _calm = 0.0; days.report("watched", "grouper")
	if _say_l != null: _say_l.modulate.a = clampf(14.0 - services.clock.t, 0.0, 1.0)
	_saved += dt
	if _saved > 20.0: _saved = 0.0; save()
var _together := false

func save() -> void:
	if keep == "": return
	var f := FileAccess.open(keep, FileAccess.WRITE); f.store_string(JSON.stringify(days.save(), "", false, true))
func _exit_tree() -> void: save()
