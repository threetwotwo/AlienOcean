## Shell bed view 0.2.0 (14 Dec, sand thread: `hold` = no tile is laid before the dressing is seated; 0.1.0 laid every tile on the
## first physics frame, on the bare floor, so the seated sand skirts and banks later buried them or let them poke through, e.g. the
## two bright specks on the gate sill in A35). 0.1.0 (Audit lagoon slice gaps thread, 29 Nov 2026): draws core/world/shell_beds.gd round the eye with the Debris
## Maker's own shell meshes (their colours, four stages), one MultiMesh per kind|stage|variant (16 draws).
## Streams 4 m tiles within `radius` of the camera; a tile is built once (ray down per shell: it lies only where the first thing below
## is the sand floor, so none under rocks, corals or in the reef) and kept while near. Shells sink into the sand over the last 20 % of
## the radius (seabed_surface fade_r), so tiles coming in never pop (no-jitter rule). Instanced at the "tiny" detail (~200 tris).
## is_sand(collider) decides what counts as sand: default = a collider whose node or a parent's name holds "floor" or "skirt".
class_name ShellBedView
extends Node3D

const TILE := 4.0
var radius := 12.0
var detail := "tiny"
var beds := ShellBeds.new()
var is_sand: Callable = _default_sand
var material: ShaderMaterial
var hold := false            # 0.2.0: true while the ground under the shells is still being built (GameRoot: until seat_dress); release() lays them
var ray_top := 6.0            # rays start this far above the camera's tile centre floor guess (m)

var _mm := {}                 # key -> MultiMeshInstance3D
var _tiles := {}              # Vector2i -> {key: PackedFloat32Array transforms (12 floats each)}
var _cam_tile := Vector2i(1 << 30, 0)
var _dirty := false

func _ready() -> void:
	if material == null:
		material = ShaderMaterial.new(); material.shader = load("res://look/seabed_surface.gdshader")
	material.set_shader_parameter("fade_r", radius)
	for kind in ShellBeds.BEDS:
		for st in ShellBeds.STAGES:
			for v in 2:
				var key := "%s|%s|%d|%s" % [kind, st, v, detail]
				var e := ShellBeds.mesh(key)
				if e.is_empty(): continue
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = e.mesh
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = material; mi.name = key.replace("|", "_")
				mi.layers = 1 << (SeaMirror.SUN_LAYER - 1)      # every camera but the water's mirror, whose pixels are larger than a shell from 4 m on
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # 2-6 cm pieces: the sun cascades are coarser than they are and darkened them all past ~4 m (self-shadow); screen AO grounds them
				add_child(mi); _mm[key] = mi

static func _default_sand(c: Object) -> bool:
	return Substrate.is_soft(c)   # the shared rule (adapters/godot/substrate.gd)

## the ground is final (the dressing seated, its skirts laid): lay the tiles from now on. AO_SHELL_HOLD=0 = 0.1.0 (laid at once), for pairs
## The next physics frame lays them, so the space has stepped once with the moved and laid bodies.
func release() -> void:
	if not hold: return
	hold = false; _cam_tile = Vector2i(1 << 30, 0)

func _physics_process(_dt: float) -> void:
	if hold: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.global_position
	var ct := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	if ct != _cam_tile:
		_cam_tile = ct
		var r := int(ceil(radius / TILE)) + 1
		var want := {}
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := ct + Vector2i(dx, dz)
				var cx := (t.x + 0.5) * TILE - p.x; var cz := (t.y + 0.5) * TILE - p.z
				if sqrt(cx * cx + cz * cz) - TILE * 0.71 <= radius: want[t] = true
		for t in _tiles.keys():
			if not want.has(t): _tiles.erase(t); _dirty = true
		var space := get_world_3d().direct_space_state
		for t in want:
			if not _tiles.has(t): _tiles[t] = _build_tile(t, space, p.y); _dirty = true
	if _dirty: _upload(); _dirty = false

func build_now() -> void:
	## for scripted shots: build the tiles round the current camera this frame
	_cam_tile = Vector2i(1 << 30, 0); _physics_process(0.0)

func _build_tile(t: Vector2i, space: PhysicsDirectSpaceState3D, eye_y: float) -> Dictionary:
	var out := {}
	var q := PhysicsRayQueryParameters3D.new()
	var x0 := int(t.x * TILE); var z0 := int(t.y * TILE)
	for iz in range(z0, z0 + int(TILE)):
		for ix in range(x0, x0 + int(TILE)):
			for s in beds.cell_shells(ix, iz):
				q.from = Vector3(s.x, eye_y + ray_top, s.z); q.to = Vector3(s.x, eye_y - 40.0, s.z)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or hit.normal.y < 0.8 or not is_sand.call(hit.collider): continue
				var key := "%s|%s|%d|%s" % [s.kind, s.stage, s.variant, detail]
				if not _mm.has(key): continue
				var e := ShellBeds.mesh(key)
				var k: float = s.b / max(float(e.b), 1e-4)
				var up: Vector3 = hit.normal
				var tilt := Basis(Quaternion(Vector3.UP, up))   # rest on the local slope
				var basis := (tilt * Basis(Vector3.UP, float(s.yaw))).scaled(Vector3(k, k, k))
				var o: Vector3 = hit.position - up * (float(s.sink) * float(e.h) * k)
				if not out.has(key): out[key] = PackedFloat32Array()
				var a: PackedFloat32Array = out[key]
				a.append_array([basis.x.x, basis.y.x, basis.z.x, o.x, basis.x.y, basis.y.y, basis.z.y, o.y, basis.x.z, basis.y.z, basis.z.z, o.z])
				out[key] = a
	return out

func _upload() -> void:
	for key in _mm:
		var buf := PackedFloat32Array()
		for t in _tiles:
			if _tiles[t].has(key): buf.append_array(_tiles[t][key])
		var mm: MultiMesh = _mm[key].multimesh
		StillRows.hand(mm, buf, buf.size() / 12); mm.custom_aabb = StillRows.box(buf, 12, 0.3)

func count() -> int:
	var n := 0
	for key in _mm: n += _mm[key].multimesh.visible_instance_count
	return n
