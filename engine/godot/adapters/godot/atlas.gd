## Atlas in the game 0.2.0 (companions thread, 26 Dec 2026): his drawn body, moved by core/m39_companion (flight and mind). One of three weights is drawn, by distance.
## Placed by adapters/godot/atlas_plug.gd. Use: var a := Atlas.new(); add_child(a); a.start(her); then once a physics tick a.tick(dt, her, world, water_top, now, finds)
extends Node3D
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
const Perch := preload("res://core/m39_companion/atlas_perch.gd")
const Feed := preload("res://core/m39_companion/atlas_feed.gd")
const Meets := preload("res://core/m39_companion/atlas_meets.gd")
const Rig := preload("res://adapters/godot/atlas_rig.gd")
const FILES := "res://assets/atlas/atlas_%d.glb"
const LUGS := "res://assets/atlas/atlas_lugs.glb"; var lugs: Node3D = null
const FAR := [0.0, 5.0, 14.0]      # m from which the lighter ones are drawn
const SHINE := {"lamp_k": 1.0, "turn_k": 1.0, "window_k": 1.0, "sun_k": 5.0, "shade_k": 0.35, "room_k": 1.0}      # as in tools/companion_look.gd, where his look was chosen
const FADE := 1.15                 # and back only when 15 % nearer, so it doesn't flicker

var flight := Flight.new(); var mind := Mind.new(); var seat_ := Perch.new(); var meets := Meets.new()
var ship: Node = null              # whose lid he uses: it answers pad_drawn()
var perch: String:                 # away, down, sits, up
	get: return seat_.state
var lods: Array = []               # [root, rig]
var on := 0; var props := 0.0; var t := 0.0
var was := Transform3D.IDENTITY; var now_ := Transform3D.IDENTITY

func _init() -> void: name = "Atlas"; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; process_priority = 10

func _ready() -> void:
	var wet_ := []
	for i in 3:
		var m := paint((FILES % i).get_basename()); wet_.append(m)
		var n: Node3D = (load(FILES % i) as PackedScene).instantiate(); add_child(n); n.visible = i == 0
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.material_override = m
		lods.append([n, Rig.new(n)])
	WetBody.of(lods[0][0], wet_, 0.025, lods[2][0].find_children("*", "MeshInstance3D", true, false)).drops(50, 10)      # rain and sea water on him over the sea
	if ResourceLoader.exists(LUGS):      # the sockets in his flanks that the dock's arms take him by (tools/atlas_dock)
		lugs = (load(LUGS) as PackedScene).instantiate(); add_child(lugs); var m := paint(LUGS)
		for mi: MeshInstance3D in lugs.find_children("*", "MeshInstance3D", true, false): mi.material_override = m
	_as_mover(); add_to_group("jets")

## what leaves his two ducts (adapters/godot/craft_air.gd): he pushes ahead or brakes; on his way beside her that is clear water, and air only when he hurries
func jets_now() -> Dictionary:
	if perch == "sits" or not visible: return {}
	var b: Basis = now_.basis; var ahead: float = -flight.push.dot(b.z) / 9.0; var way := b.z * (1.0 if ahead >= 0.0 else -1.0); var out := []; var hard := clampf(absf(ahead), 0.0, 1.0)
	for s in ["prop_l", "prop_r"]: out.append([now_ * ((lods[0][1].rest[s] as Transform3D).origin + Vector3(0, 0, DUCT_END if ahead >= 0.0 else -DUCT_END)), way])
	return {"who": "atlas", "jets": out, "wide": 0.036, "throw": 3.6, "vel": flight.vel, "push": hard, "air": 0.6 * smoothstep(0.45, 0.9, hard)}
const DUCT_END := 0.05

## He moves, so he is kept out of the maps of the sea floor and of the rock's shade (they hold still for a while, and he stood in them where he had been), and his shadow is the movers' soft one like hers and the ship's.
## His lightest body throws it and stands in the mirror; the finer ones are for eyes. Until 27 Dec 2026 his finest was drawn again into each cascade of the sun's shadow map: 136,000 triangles a frame beside the ship.
const MAPS := 1 << (SeaMirror.MIRROR_LAYER - 1) | 1 << (MoverShade.SHADE_LAYER - 1)
const OWN := 1 << (SeaFloorMap.HERS_LAYER - 1)      # her eye's alone, never his own camera's: at few pictures a second he has flown on before his picture is drawn, and it showed him from within (28 Dec 2026, ship's cockpit)
var stand: Array = []              # [root, rig] of the body the maps see
func _as_mover() -> void:
	if MoverShade.ON and MOVER: stand = [lods[-1][0].duplicate()]; add_child(stand[0]); stand[0].visible = true; stand.append(Rig.new(stand[0])); layered(true)
	SeaFloorMap.mark_mover(self)

static var MOVER := OS.get_environment("AO_ATLAS_MOVER") != "0"      # 0 = his drawn body throws his shadow itself
func layered(yes: bool) -> void:
	stand[0].visible = yes
	for q in lods + ([[lugs, null]] if lugs != null else []) + [stand]:
		for mi: MeshInstance3D in q[0].find_children("*", "MeshInstance3D", true, false): mi.layers = MAPS if q == stand else OWN if yes else 1 << (SeaFloorMap.MOVER_LAYER - 1); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## his paint: the shared painted shell, and on the two nearer bodies the skin made from the fine one (tools/atlas/skin.py)
static func paint(p: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/painted_shell.gdshader")
	for q: String in SHINE: m.set_shader_parameter(q, SHINE[q])
	if not ResourceLoader.exists(p + "_n.png"): return m
	for q in [["tex_skin", "_n.png"], ["tex_mark", "_m.png"]]: m.set_shader_parameter(q[0], Kept.shell(p + q[1], q[0] == "tex_mark"))
	m.set_shader_parameter("baked", 1.0); return m

## She calls the ship, he passes it on: turns to it and winks twice. For the ship's side of the call (core/m09_vessel): wake it about 1.4 s later.
func pass_on(p: Vector3) -> void: mind.pass_on(p)

var quiet := 0.0                  # 1 = the water's small play in his ears is held back while he scans
func start(her: Dictionary) -> void: flight.place(flight.seat(her, 1.0), her.yaw); now_ = Transform3D(flight.basis(), flight.pos); was = now_

## All that is drawn of him, as two steps left it. The game steps 60 times a second and draws when it can (22 to 50 pictures on the Mac), so everything is drawn between them, as his place is; until
## 28 Dec 2026 his ears, eye and hands were drawn as the last step left them: at uneven pictures they went on by one step here and by three there, and shook against his body.
var pose0 := {}; var pose1 := {}; var smooth := true
func _keep() -> void:
	pose0 = pose1; pose1 = {"blade": [mind.blade[0], mind.blade[1]], "live": [mind.ears.live[0] * (1.0 - 0.8 * quiet), mind.ears.live[1] * (1.0 - 0.8 * quiet)], "bend": [mind.bend[0], mind.bend[1]], "lids": mind.lids, "eye": mind.eye, "arms": mind.arms, "work": mind.work, "show_": mind.show_, "tuck": mind.laid * (1.0 - mind.ears.breath), "glad": mind.show_ if meets.find != null else 0.0}
	if pose0.is_empty(): pose0 = pose1
func now_all() -> Dictionary: var o := pose1.duplicate(); o.at = now_; return o
## f: 0 = the last step but one, 1 = the last one
func between(f: float) -> Dictionary:
	if pose1.is_empty(): _keep()
	var o := {"at": was.interpolate_with(now_, f)}; if not smooth: f = 1.0
	for k: String in pose1:
		if pose1[k] is Array: o[k] = [lerp(pose0[k][0], pose1[k][0], f), lerp(pose0[k][1], pose1[k][1], f)]
		else: o[k] = lerp(pose0[k], pose1[k], f)
	return o

func tick(dt: float, her: Dictionary, world = null, water_top := INF, now := Vector3.ZERO, finds: Array = [], pad := {}, fish := {}) -> void:
	mind.now = now
	if meets.step(dt, flight, mind, her, fish, world):      # a new species: until he has shown it to her nothing else flies him
		mind.ears.step(dt, flight, now, 1.0, 0.0); quiet = minf(1.0, quiet + dt / 0.25); was = now_; now_ = meets.find.xform; _keep(); return
	quiet = maxf(0.0, quiet - dt / 0.6); mind.step(dt, flight, her, finds, world)
	if not pad.is_empty() and is_instance_valid(ship): pad.lean = ship.pad_drawn().basis.orthonormalized()
	if seat_.step(dt, flight, mind, pad, world, water_top):
		flight.lost = false
		if not seat_.own: flight.face(dt, her, pad.vel, seat_.share())
	else: flight.step(dt, her, world, water_top, now)
	if flight.lost: start(her)
	was = now_; now_ = Transform3D(flight.basis(), flight.pos); _keep()

func _process(dt: float) -> void:
	t += dt; props = fposmod(props + mind.spin * dt, TAU); var part := Engine.get_physics_interpolation_fraction(); var k := between(part); var at: Transform3D = k.at
	global_transform = seat_.drawn(at, ship.pad_drawn(), part) if seat_.held and is_instance_valid(ship) else at
	var c := get_viewport().get_camera_3d()
	if c != null:
		var d := c.global_position.distance_to(global_position) * tan(deg_to_rad(c.fov * 0.5)) / 0.466; var to := 0
		for i in 3: if d > FAR[i] * (1.0 if i > on else 1.0 / FADE): to = i
		if to != on: lods[on][0].visible = false; lods[to][0].visible = true; on = to
		if lugs != null: lugs.visible = on < 2
	pose(lods[on][1], k)
	if not stand.is_empty(): pose(stand[1], k)

## His lens as drawn, -z = where it looks: what a screen on a ship shows starts here.
func eye_drawn() -> Transform3D: return (lods[on][0].find_child("eye", true, false) as Node3D).global_transform.orthonormalized()

## What his camera shows on the ship's display for it (core/m39_companion/atlas_feed.gd): once a tick; aboard = she sits before it.
var feed_ := Feed.new()
func feed(dt: float, aboard: bool) -> Dictionary: return feed_.step(dt, eye_drawn(), mind, aboard)

## the numbers of the mind on one body
func pose(r: Rig, k := {}) -> void:
	if k.is_empty(): _keep(); k = between(1.0)
	for i in 2: var e: Vector3 = k.live[i]; var b: Vector2 = k.blade[i]; r.blade("l" if i == 0 else "r", maxf(b.x + e.x, -1.5), b.y + e.y, maxf(k.bend[i] + e.z, lerpf(-2.0, -34.0, smoothstep(5.0, 20.0, b.x + e.x))), k.tuck)      # (the tips only turn in once the wing is up, clear of his cheeks)
	r.lids(k.lids.x, k.lids.y); var glad: float = k.glad      # a new species: his hands can't rest
	var l := {}; var h := {}
	for q: String in Rig.READY:
		l[q] = lerpf(Rig.READY[q], Rig.REACH_OUT[q], k.work); h[q] = lerpf(Rig.READY[q], Rig.HOLD_UP[q], maxf(k.show_, k.work * 0.6))
	l.turn += 16.0 * k.work * sin(t * 1.7); l.nod += 5.0 * k.work * sin(t * 1.1); l.open += 7.0 * k.work * sin(t * 2.3); h.turn += 10.0 * k.show_ * sin(t * 1.9); h.nod += 6.0 * glad * sin(t * 2.6); h.open += 9.0 * glad * maxf(0.0, sin(t * 3.1))      # careful hands, never quite still
	r.arms(k.arms, l, h)
	r.turn("eye", Basis(Vector3.UP, k.eye.x) * Basis(Vector3.RIGHT, k.eye.y)); r.turn("prop_l", Basis(Vector3.BACK, props)); r.turn("prop_r", Basis(Vector3.BACK, -props))
