## Atlas's dock as drawn 0.1.0 (companions thread, 27 Dec 2026): the model of tools/atlas_dock/build.py, moved by core/m39_companion/atlas_dock.gd. One of three weights is drawn, by distance.
## Use (a ship with a dock): var d := AtlasDockRig.new(); d.ship = self; body.add_child(d); d.position = dish. By itself it follows the Atlas whose `ship` this is; with none it rests, arms folded.
extends Node3D
const Dock := preload("res://core/m39_companion/atlas_dock.gd")
const FILES := "res://assets/atlas/dock_%d.glb"
const FAR := [0.0, 5.0, 12.0]; const FADE := 1.15      # m, as Atlas's own
const PIN_LOW := 0.034;
const BRIGHT := 2.6             # out in the sun a light needs this much, as the ship's own outside lights (vessel_rig.gd, pulse)
var beat := 0.0; var _rest := Dock.new()
var ship: Node = null; var dock: Dock = null      # dock: set by hand for pictures and tests
var lods: Array = []; var on := 0; var glow := ShaderMaterial.new(); var paint := ShaderMaterial.new()
static func there() -> bool: return ResourceLoader.exists(FILES % 0)

func _init() -> void: name = "AtlasDock"; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; process_priority = 11      # after him

func _ready() -> void:
	paint.shader = load("res://look/painted_shell.gdshader"); glow.shader = load("res://look/sub_line.gdshader"); glow.set_shader_parameter("whole", 1.0)
	for q in {"turn_k": 1.0, "window_k": 1.0, "sun_k": 3.0, "shade_k": 0.35, "dust_k": 0.35}: paint.set_shader_parameter(q, {"turn_k": 1.0, "window_k": 1.0, "sun_k": 3.0, "shade_k": 0.35, "dust_k": 0.35}[q])
	for i in 3:
		var n: Node3D = (load(FILES % i) as PackedScene).instantiate(); add_child(n); n.visible = i == 0; var parts := {}
		for c: Node3D in n.find_children("*", "Node3D", true, false): parts[String(c.name)] = [c, c.position]
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, glow if String(mi.mesh.surface_get_material(s).resource_name) == "light" else paint)
		lods.append([n, parts])
	show_pose(_rest.pose())

func _process(_dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c != null:
		var d := c.global_position.distance_to(global_position) * tan(deg_to_rad(c.fov * 0.5)) / 0.466; var to := 0
		for i in 3: if d > FAR[i] * (1.0 if i > on else 1.0 / FADE): to = i
		if to != on: lods[on][0].visible = false; lods[to][0].visible = true; on = to
	var k: Dock = dock
	if k == null and is_instance_valid(ship) and is_instance_valid(ship.get("atlas")) and ship.atlas.get("ship") == ship: k = ship.atlas.seat_.dock
	beat = 0.5 * float(ship.mind.beat) if is_instance_valid(ship) and ship.get("mind") != null and ship.mind.get("beat") != null else 0.0
	if k == null: k = _rest      # nobody comes: folded, and the ring carries the ship's heartbeat, seen from afar
	var part := Engine.get_physics_interpolation_fraction(); var a: Array = k.was; var b := k.pose(); var p := []
	for i in b.size(): p.append(lerpf(a[i], b[i], part))
	show_pose(p)

func show_pose(p: Array) -> void:
	glow.set_shader_parameter("glow", BRIGHT * maxf(p[9], beat))
	_put("dock_ring", Vector3.ZERO, Basis(Vector3.UP, p[0])); _put("dock_wheel", Vector3.ZERO, Basis(Vector3.UP, p[1])); _put("dock_rails", Vector3(0, -p[4], 0)); _put("dock_pin", Vector3(0, -PIN_LOW * (1.0 - p[8]), 0))
	for i in 2:
		var s := "_l" if i == 0 else "_r"
		_put("dock_arm" + s, Vector3.ZERO, Basis(Vector3.BACK, p[6 + i] * (1.0 if i == 0 else -1.0))); _put("dock_mid" + s, Vector3(0, maxf(p[5], 0.0) * 0.5, 0)); _put("dock_slide" + s, Vector3(0, p[5], 0)); _put("dock_hub" + s, Vector3.ZERO, Basis(Vector3.RIGHT, p[2]))

func _put(n: String, by: Vector3, turn := Basis.IDENTITY) -> void:
	var q = lods[on][1].get(n); if q != null: (q[0] as Node3D).transform = Transform3D(turn, q[1] + by)
