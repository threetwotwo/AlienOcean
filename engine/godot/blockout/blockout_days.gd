## Blockout days 0.2.0 (blockout kit, ecosystem thread, 23 Dec 2026): ties the four lives of core/m37_days to a grey level. The hour of the world runs their
## days; the ones that are at home in this level swim here with their near brains (core/m35_lives), which are told what the day is for (day.gd) and tell back what
## came of it: a catch, a no, her help, a fright. The others go on living elsewhere. A visit starts where the last one stopped, a day later (keep), if keeping is switched on at all (keeps.gd).
## Record (a level's "days"): {seed, day: how many days they have lived when she first comes, keep: file name in user:// or "", holes: [[x, y, up, face_deg, safe], ...] the first is the
## grouper's, the second the moray's, food: [[x, y]], shade: [[x, y, up, face_deg]] beside a big table coral, door: [x, y, up, face_deg] where she comes in, her, house: for tests, edges: [[x, y, up]] where the big ones come in and go out, big: {turtle: {..}, shark: {..}} (comer.gd params, who, label), feed: [[x, y]] sponges here, far: {trees, bed, heap, far, air: [x, y, z]}}
extends Node3D

const Days := preload("res://core/m37_days/days.gd")
const Comer := preload("res://core/m35_lives/comer.gd")
const NearDay := preload("res://core/m35_lives/day.gd")

var species := "days"
var days = Days.new()
var near = NearDay.new()
var L = null                            # the Lives core
var here := ["grouper", "moray"]
var big := {}                           # id: {node, brain, at, act}: the turtle and the shark, when their day is here
var nodes: Array = []                   # what the level has to run and draw besides
var edges: Array = []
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
	for i in rec.get("feed", []).size(): P["sponge_here_%d" % (i + 1)] = {"kind": "sponge", "pos": on.call(rec.feed[i], 0.5)}
	for q in rec.get("edges", []): edges.append(on.call(q, float(q[2])))
	var place := {"places": P, "who": [{"id": "grouper", "sp": "grouper", "home": "hole_1"}, {"id": "moray", "sp": "moray", "home": "hole_2"}, {"id": "turtle", "sp": "turtle", "home": "bed"}, {"id": "shark", "sp": "shark", "home": "heap"}]}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m37_days/days.json"))
	_clock0 = fposmod(float(level.get("hour", 8.0)), 24.0); keep = preload("res://blockout/keeps.gd").path(String(rec.get("keep", "")))
	var then := float(rec.get("day", 0)) * 24.0
	if keep != "" and FileAccess.file_exists(keep):      # she was here before: they have lived on, to the next morning
		days.load_from(JSON.parse_string(FileAccess.get_file_as_string(keep)), data, place); then = days.t
		var want := (floorf(then / 24.0) + 1.0) * 24.0 + fposmod(_clock0, 24.0); days.run_to(want)
	else:
		days.setup(data, place, int(rec.get("seed", 1)), 6.0); var g: Dictionary = days.who.grouper
		if rec.has("house"): days.run_to(float(rec.get("day", 0)) * 24.0 + (-6.0 if _clock0 < 12.0 else 12.0)); g.holes[g.home] = float(rec.house); g.moved = -99.0; then = days.t      # and how safe its hole felt last night
		days.run_to(float(rec.get("day", 0)) * 24.0 + _clock0)
		if rec.has("her"): g.her = float(rec.her); g.waited = -1.0; g.until = days.t      # to try a day that follows from what was: what it thinks of her
	away = days.tale(then)
	near.setup(L); L.day = near
	for id in here: _bring(id)
	for id in rec.get("big", {}): _bring_big(id, rec.big[id], surface_y, height, lives_node)
	_seen = L.events.size()

func _an(id: String): return L.get_animal(id)

## It is in this level now: where its day has got to, with what it wants and what it thinks of her.
func _bring(id: String) -> void:
	var d: Dictionary = days.take_over(id); var a = _an(id); _house(id)
	a.body.place(days.where(id), face.get(d.at, a.home_face)); a.trust = clampf((float(d.her) - 0.2) / 0.65, 0.0, 1.0)
	L._go(a, "roam" if a.sp == "grouper" else "rest" if d.at == d.home else "prowl"); _plan(id)

## The big ones: only their body is here, and only when their day is (core/m35_lives/comer.gd).
func _bring_big(id: String, r: Dictionary, surface_y: float, height: Callable, lives_node) -> void:
	var n; var b = Comer.new(); var q: Dictionary = r.get("params", {}).duplicate(true)
	if r.has("temper"): q.temper = r.temper
	b.born(q, height, L.solids, surface_y, int(r.get("who", 1))); b.name = r.label; b.trust = clampf((float(days.who[id].her) - 0.2) / 0.65, 0.0, 1.0)
	if id == "turtle":
		n = preload("res://blockout/blockout_visitor.gd").new(); n.species = "turtle"; n.label = r.label; n.scale_k = float(r.get("scale", 1.0)); n.brain = b
		n.ready.connect(func():
			for m in n.find_children("*", "MeshInstance3D", true, false): if m.material_override is ShaderMaterial: m.material_override.set_shader_parameter("base", Color(0.42, 0.52, 0.32)))
	else: n = preload("res://blockout/blockout_comer.gd").new(); n.brain = b; n.look = r; n.height = height; n.label = r.label; n.name = "Comer_" + id
	days.take_over(id, true); big[id] = {"node": n, "brain": b, "at": "", "act": "", "seen": -1, "calm": 0.0}; nodes.append(n); lives_node.comers.append(n)

func _is_here(place: String) -> bool: return days.places[place].kind in ["hole", "food", "cleaner", "queue", "sponge", "air"] and not place in ["sponge_1", "sponge_2"]
func _edge(id: String, place: String) -> Vector3:      # the side its other place lies on, and not under her eyes
	var best: Vector3 = edges[0]; var bs := INF; var o: Vector3 = days.places[place].pos
	for e in edges:
		var s: float = e.distance_to(o) + (500.0 if e.distance_to(L.her) < 45.0 else 0.0)
		if s < bs: bs = s; best = e
	return best

const WAY := {"is cleaned": "on its way to the cleaners", "feeds": "looking for sponges", "breathes": "going up to breathe", "searches": "searching the reef by smell", "goes its round": "on its round"}
const DOES := {"is cleaned": "being cleaned", "feeds": "eating a sponge", "breathes": "taking a breath", "searches": "sucking at a hole", "goes its round": "nosing over the ground"}

func _big(dt: float) -> void:
	for id in big:
		var g: Dictionary = big[id]; var b = g.brain; var d: Dictionary = days.who[id]; var to: String = d.to if d.to != "" else d.at; var in_: bool = _is_here(to) and not (d.act == "breathes" and b.state == 0)      # away, it breathes where it is
		if to != g.at or d.act != g.act:
			var from: String = g.at if g.at != "" else d.home; g.at = to; g.act = d.act;
			var p: Vector3 = days.places[to].pos + (Vector3.UP * 0.35 if to == "station" else Vector3.ZERO) if in_ else Vector3.INF      # its belly clear of the coral
			if d.act == "breathes" and b.state != 0: p = b.pos      # it goes up where it is
			b.go(d.act, p, face.get(to, Vector3(1, 0, 0)), _edge(id, from if in_ else to), L.her, to == "station"); d.coming = in_
			if g.seen < 0:                      # the visit begins: it is where its day has got to, not on its way in
				g.seen = 0
				if in_: b.start(days.where(id))
		if b.state == 0 and in_: b.edge = _edge(id, d.home)
		if d.get("coming", false) and b.there: days.report("there", id)
		while g.seen < b.events.size():
			var e: Array = b.events[g.seen]; g.seen += 1
			if e[1] == "flees": days.report("rushed", id)
			if e[1] == "puts its head in":
				days.report("nosed", id)
				for w in here:
					if days.who[w].home == to and _an(w).body.pos.distance_to(_an(w).home) < 0.9: near.nosed[_an(w)] = {"t": L.t, "from": b.pos}; L.events.append([snappedf(L.t, 0.01), id, "puts its head into the hole of", w, to])
		if b.state != 0 and not b.spooked and b.pos.distance_to(L.her) < 9.0 and L.her_v < 1.2: g.calm += dt
		if g.calm > 45.0: g.calm = 0.0; days.report("watched", id)
		g.node.doing = DOES.get(d.act, "resting"); g.node.on_way = ("frightened" if b.spooked else "looking at you" if b.looking >= 0.0 else WAY.get(d.act, "on its way") if in_ else "on its way to sleep" if d.act == "sleeps" else "going on its way")
		if id == "turtle": g.node.second = "stretching for its cleaners" if d.act == "is cleaned" else ""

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
			["grouper", "makes room for"]: days.report("made_room", "grouper")
			["grouper", "gives up its turn"]: days.report("gave_up", "grouper")
			["grouper", "is helped by"]: days.report("helped", "grouper")
			["grouper", "flees"], ["moray", "flees"]: days.report("rushed", e[1])
			["moray", "is home"]:
				if _together: days.report("bad_hunt", "grouper"); _together = false
	_big(dt)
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
