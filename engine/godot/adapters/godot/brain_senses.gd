## BrainSenses, Godot adapter 0.1.0 (M04 brain port, 28 Nov 2026): the girl's senses in the running game. Gathers what
## core/m04_body/sense_context.gd needs from the engine side, once per player tick:
##   actors     the ActorRegistry's committed actors near her (last tick's commit: the player phase runs before the
##              actors phase, as Thalassa's fauna sync ran before its brain)
##   schools    each FishSchool node's last snapshot of fish positions (_cur: replaced whole on the main thread when a
##              step is collected, never written in place, so reading it while the worker steps is safe)
##   landmarks  the authored place's rock heads and coral heads (DressCell items, re-read every LANDMARK_REFRESH ticks)
##   camera     the game camera's forward (the brain's focus-intent cue)
##   sight      one Jolt ray per POI through a WorldQuery that ignores her own body (budgeted in the core)
## 0.2.0 (28 Dec 2026, Gary: "we added sense organs and brain in her. Check and refine"). In every place that is read from
## a record (the calm garden, the Canyons, the caves) she saw NOTHING: those places have no FishSchool and no DressCell,
## and nobody told her of anything else. Now every place feeds her by itself, through two groups its nodes are already in
## or join once:
##   "observe_subjects"  every animal of a place answers observe_subject(eye, look) (the film's question): the one of each
##              kind she would see. Asked with where she LOOKS, so a fish of a shoal she watches stays the same fish. One
##              node a tick in turn, the one she watches every tick.
##   "her_sights"        sights() -> [{id, kind, label, pos, r, near?, moves?, want?}]: what else is worth a look: the
##              corals of a reef, the great trees, Atlas. "moves": asked every tick; else asked once.
## HEARING: a ship that sets off; an animal that takes fright (its calm drops) is heard, as the rush of a fleeing shoal is; anything else calls
## the group "her_ears": hear(kind, where, how loud) (actor_rig.gd). For the sound to come: say it there too.
## ActorRig.tick calls sense(eye, look) and hands the result to the body rig.
extends RefCounted

const SenseContext := preload("res://core/m04_body/sense_context.gd")

var core = SenseContext.new()
var actors = null              # ActorRegistry
var self_id := "girl"
var schools: Array = []        # FishSchool nodes
var camera: Camera3D = null
var dress = null               # DressCell
var _landmark_tick := -1
const LANDMARK_REFRESH := 300  # ticks: re-read the place now and then (it is seated a frame after it is built)
var tree: SceneTree = null     # where the two groups are asked; null = only what is handed in above (old levels, tests)
var hears := Callable()        # hear(kind, pos, how loud, how long)
var lives: Array = []          # the animals' nodes, in turn
var live := {}                 # node's id -> [node, {POI's id: POI}, how calm the least calm of them is]
var fixed: Array = []          # POIs that stand still
var movers: Array = []         # nodes of "her_sights" that move
var watched := ""              # the POI she watches (the brain's focus)
var _turn := 0
const EVERY := 120             # ticks between two looks at who is there at all (animals come and go)
const APART := 1.3             # m: of two still things nearer than this only the larger is worth a look of its own
const LEAST := 0.30            # m: smaller corals are carpet
const MOST := 160              # still things kept near her
const NEAR := 30.0             # m: still things farther off are not handed on
var _still: Array = []         # all still things of the place
var _asked := {}               # nodes of "her_sights" already asked
var _from := Vector3.INF       # where `fixed` was picked for
var wq = null:                 # WorldQuery (the rig's, with her body excluded): the line-of-sight rays
	set(v): wq = v; core.world = v

func sense(eye: Vector3, look := Vector3.ZERO) -> Dictionary:
	if dress != null and is_instance_valid(dress) and (_landmark_tick < 0 or core.tick - _landmark_tick >= LANDMARK_REFRESH):
		core.landmarks = landmarks_of(dress)
		_landmark_tick = core.tick
	core.registry = actors; core.self_id = self_id
	var sc: Array = []
	for s in schools:
		if is_instance_valid(s) and s.sim != null:
			sc.append({"id": "%s_%d" % [s.species_id, s.seed_], "label": "Fish School", "positions": s._cur})
	var cf = -camera.global_basis.z.normalized() if camera != null and is_instance_valid(camera) else null
	if tree != null: core.lives = _living(eye, look if look != Vector3.ZERO else (cf if cf != null else Vector3.FORWARD)); core.still = fixed
	if hears.is_valid() and actors != null: _ships(eye)
	return core.build(eye, cf, sc)

## A ship that sets off, or comes, is heard before it is seen.
var _went := {}
func _ships(eye: Vector3) -> void:
	for a in core._actors:
		if a.kind != "vessel": continue
		var goes: bool = a.vel.length() > (0.3 if _went.get(a.id, false) else 0.6)
		if goes and not _went.get(a.id, false) and a.pos.distance_to(eye) > 3.0: hears.call("ship", a.pos, 0.72, 2.0)
		_went[a.id] = goes

## What lives and stands around her in a place read from a record: the two groups above.
func _living(eye: Vector3, look: Vector3) -> Array:
	if core.tick % EVERY == 0: _who()
	if eye.distance_to(_from) > 4.0: _pick(eye)
	if not lives.is_empty():
		_turn = (_turn + 1) % lives.size(); var n = lives[_turn]
		if is_instance_valid(n): _ask(n, eye, look, true)
	var out := []
	for k in live.keys():
		if not is_instance_valid(live[k][0]): live.erase(k); continue
		if live[k][1].has(watched) and live[k][0] != lives[_turn]: _ask(live[k][0], eye, look, false)
		for id in live[k][1]: out.append(live[k][1][id])
	for n in movers: if is_instance_valid(n): for q: Dictionary in n.sights(): out.append(_poi(q))
	return out

const ASIDE := [0.0, 0.35, -0.35]      # rad: a shoal is asked three times, for the one she looks at and one on each side, so her eyes can go from fish to fish
func _ask(n: Node, eye: Vector3, look: Vector3, all: bool) -> void:
	var k := n.get_instance_id(); var was: Array = live.get(k, [n, {}, 1.0]); var got := {} if all else (was[1] as Dictionary); var calm := 1.0; var at := eye
	for a: float in ASIDE if all else [0.0]:
		var s: Dictionary = n.observe_subject(eye, look.rotated(Vector3.UP, a))
		if not s.has("pos"): break
		var r := float(s.get("radius", 0.2)); var id := "%s/%s" % [n.name, s.get("id", "")]
		if calm > float(s.get("calm", 1.0)): calm = float(s.calm); at = s.pos
		# how far off it is still worth a look: a hand-long fish from 9 m, a turtle from 40; what happens right now ("calls") from farther than its size says
		got[id] = {"id": id, "kind": "fauna", "label": String(s.get("name", s.get("species", "an animal"))), "pos": s.pos, "priority": 1.0 if float(s.get("calls", 0.0)) > 0.0 else 0.85,
			"moving": true, "selfRadius": r, "maxRange": maxf(clampf(5.0 + 50.0 * r, 6.0, 44.0), float(s.get("calls", 0.0)))}
	if not was[1].is_empty() and float(was[2]) - calm > 0.5 and hears.is_valid(): hears.call("fright", at, 0.70, 1.2)
	live[k] = [n, got, calm if all else minf(calm, float(was[2]))]

static func _poi(q: Dictionary) -> Dictionary:
	var r := float(q.get("r", 0.3))
	return {"id": q.id, "kind": q.get("kind", "coral"), "label": q.get("label", q.id), "pos": q.pos, "priority": q.get("want", 0.6), "moving": q.get("moves", false), "selfRadius": r, "maxRange": q.get("near", clampf(4.0 + 12.0 * r, 6.0, NEAR))}

## who is there: asked again now and then, for animals come with a new day and places are built in pieces
func _who() -> void:
	lives = tree.get_nodes_in_group("observe_subjects").filter(func(n: Node) -> bool: return n.has_method("observe_subject"))
	movers = []; var new := false
	for n in tree.get_nodes_in_group("her_sights"):
		if n.has_method("sights_move"): movers.append(n); continue
		if _asked.has(n.get_instance_id()): continue
		_asked[n.get_instance_id()] = n; new = true; _still.append_array(n.sights())
	if new: _still = apart(_still); _from = Vector3.INF

func _pick(eye: Vector3) -> void:
	_from = eye; var near := []
	for q: Dictionary in _still: if (q.pos as Vector3).distance_squared_to(eye) < NEAR * NEAR: near.append(q)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.pos as Vector3).distance_squared_to(eye) < (b.pos as Vector3).distance_squared_to(eye))
	fixed = near.slice(0, MOST).map(_poi)

## The larger ones first; what stands nearer than APART to one already taken is part of the same sight.
static func apart(list: Array) -> Array:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.r) > float(b.r))
	var grid := {}; var out := []
	for q: Dictionary in list:
		var c := Vector3i((q.pos / APART).floor()); var free := true
		for x in 3: for y in 3: for z in 3: for o: Vector3 in grid.get(c + Vector3i(x - 1, y - 1, z - 1), []): free = free and o.distance_squared_to(q.pos) > APART * APART
		if free: grid.get_or_add(c, []).append(q.pos); out.append(q)
	return out

## The still things of a list of seats and reaches (m from foot to the farthest tip), as sights.
static func of_seats(name_: String, label: String, seats: PackedVector3Array, reach: PackedFloat32Array, up := PackedVector3Array()) -> Array:
	var out := []
	for i in seats.size():
		if reach[i] < LEAST: continue
		var u := up[i] if i < up.size() else Vector3.UP
		out.append({"id": "%s_%d" % [name_, i], "kind": "coral", "label": label, "pos": seats[i] + u * reach[i] * 0.45, "r": reach[i] * 0.6, "want": clampf(0.45 + 0.25 * reach[i], 0.45, 0.8)})
	return out

## Rock heads and coral heads of an authored place as static POIs (sand skirts, meadow tiles and rubble aprons are
## ground, not things to look at). The focal head with the gate is Thalassa's 'arch'.
static func landmarks_of(d) -> Array:
	var out := []
	for e in d.items:
		var p: String = e.p
		var kind: String = e.kind
		if kind != "rock" and kind != "coral": continue
		if "rubble" in p: continue
		var bb: AABB = d._aabb_world(e.node)
		if bb.size == Vector3.ZERO: continue
		var role := String(e.item.get("role", ""))
		var is_arch := "arch" in role or "gate" in role
		var lk := "arch" if is_arch else ("rock" if kind == "rock" else "coral")
		out.append({"id": "%s_%d" % [p, out.size()], "kind": lk, "label": role.get_slice(",", 0) if role != "" else p,
			"pos": bb.get_center(), "priority": 0.80 if is_arch else (0.70 if kind == "rock" else 0.72), "moving": false,
			"selfRadius": maxf(bb.size.x, bb.size.z) * 0.5, "maxRange": 54.0})
	return out
