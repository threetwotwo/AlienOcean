## Floor lab 0.1.0 (lagoon floor thread, 22 Dec 2026): several floor packs from several cameras in ONE load of the game, so a lever on the floor is
## seen in minutes. (The game takes 10-30 min to load on the cloud's software renderer; a picture after that takes under one.)
##   AO_LAB_PACKS  pack folders, comma separated. The game starts on the first (set AO_FLOOR_LAYERS to it), each next one is laid in its place.
##   AO_LAB_CAMS   name:x,y,z,look_x,look_y,look_z[,vfov] in layout metres, semicolon separated; z is height over the ground under the camera.
## Pictures: <out>/<camera>__<pack folder's name>.png, new light and water settled for AO_COH_SETTLE frames. Nothing but the drawn floor is swapped:
## rocks, corals and grass stay seated on the first pack, so use packs that differ in looks, not in where things stand. Otherwise as coherence_shots.gd.
## Quick: AO_COH_SS=1 AO_COH_SETTLE=24 AO_REEF_DIR=off and a layout without seagrass (AO_DRESS).
extends "res://tools/coherence_shots.gd"

var packs := OS.get_environment("AO_LAB_PACKS").split(",", false)
var laid := ""

func _hold() -> void:
	super._hold()
	var made := []
	for p in packs:
		for c in OS.get_environment("AO_LAB_CAMS").split(";", false):
			var n := c.split(":"); var f := n[1].split_floats(",")
			var eye: Vector3 = g._dress.to_world([f[0], f[1], f[2]]); var look: Vector3 = g._dress.to_world([f[3], f[4], f[5]])
			var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye + Vector3.UP * 0.3, eye + Vector3.DOWN * 6.0, DressCell.GROUND_MASK))
			var up: float = (hit.position.y + f[2] - eye.y) if not hit.is_empty() else 0.0
			made.append(["%s__%s" % [n[0], p.get_file()], "fixed", eye + Vector3.UP * up, look + Vector3.UP * up, f[6] if f.size() > 6 else 60.0, p])
	views = made; want_views = PackedStringArray(); laid = packs[0]

func _next_view() -> void:
	if vi + 1 < views.size() and views[vi + 1][5] != laid: _lay(views[vi + 1][5])
	super._next_view()

func _advance() -> void:
	_restore(); _next_view()   # no mask, no depth

func _lay(dir: String) -> void:
	var f: LayeredFloor = root.find_children("LG_floor_layers", "", true, false)[0]
	var ground: Material = f.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0)
	for h in [f, f._hard]:
		for c in h.get_children(): c.free()
	var st: Dictionary = DressCell.load_manifest(dir.path_join("floor.json"))
	ground = ground.duplicate(); (ground as ShaderMaterial).set_shader_parameter("lag_vertex", 0.0); (ground as ShaderMaterial).set_shader_parameter("slope_k", 1.0); ground = LayeredFloor.ground_of(st, ground)   # each pack in its own sand
	for nm in st.sand: f._piece(dir.path_join(nm), f, ground, false)
	for nm in st.hard: f._piece(dir.path_join(nm), f._hard, g._dress.rock_material(), true)
	laid = dir; print("FLOOR LAB laid ", dir)
