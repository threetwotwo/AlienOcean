## Aquarium sandbox: the room and the tank, composed from profile.json (no behaviour here: water, glass, fish and the
## girl are the shared WaterVolume, GlassPane, FishSchool and GameRoot). Built like a public aquarium gallery: a dark
## viewing room, a concrete tank with one acrylic window, lamps over the open water.
extends Node3D

var prof: Dictionary
var water: WaterVolume
var window: GlassPane
var floor_y := 0.0
var walls_on := true            # false = the tank's walls have no collision (the test's planted fault: fish must escape)

func build(p: Dictionary) -> void:
	prof = p; floor_y = float(p.floor_y); name = "AquariumRoom"
	var rm: Dictionary = p.room; var w := float(rm.wall)
	var a := _v(rm.min); var b := _v(rm.max)
	var dark := _mat(Color(0.09, 0.1, 0.12), 0.85)
	_box(Vector3((a.x + b.x) / 2, a.y - w / 2, (a.z + b.z) / 2), Vector3(b.x - a.x, w, b.z - a.z), _mat(Color(0.16, 0.15, 0.14), 0.9), true)   # floor
	_box(Vector3((a.x + b.x) / 2, b.y + w / 2, (a.z + b.z) / 2), Vector3(b.x - a.x, w, b.z - a.z), dark, true)                                 # ceiling
	_box(Vector3(a.x - w / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), Vector3(w, b.y - a.y, b.z - a.z), dark, true)
	_box(Vector3(b.x + w / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), Vector3(w, b.y - a.y, b.z - a.z), dark, true)
	_box(Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, a.z - w / 2), Vector3(b.x - a.x, b.y - a.y, w), dark, true)
	_box(Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, b.z + w / 2), Vector3(b.x - a.x, b.y - a.y, w), dark, true)
	# the tank: inside box, concrete walls round it except the window face, which is the acrylic pane
	var t: Dictionary = p.tank; var c := _v(t.centre); var s := _v(t.size, false); var tw := float(t.wall)
	var conc := _mat(Color(0.32, 0.36, 0.38), 0.95)
	var sand := _mat(Color(0.62, 0.57, 0.48), 1.0)
	_box(c + Vector3(0, -s.y / 2 - tw / 2, 0), Vector3(s.x + 2 * tw, tw, s.z + 2 * tw), sand, walls_on)           # tank floor (sand)
	_box(c + Vector3(-s.x / 2 - tw / 2, 0, 0), Vector3(tw, s.y, s.z), conc, walls_on)
	_box(c + Vector3(s.x / 2 + tw / 2, 0, 0), Vector3(tw, s.y, s.z), conc, walls_on)
	_box(c + Vector3(0, 0, -s.z / 2 - tw / 2), Vector3(s.x, s.y, tw), conc, walls_on)
	# the wall the window sits in, above and below the pane (the gallery side), and the pane
	var th := float(t.window_thick)
	window = GlassPane.new(Vector3(s.x, s.y, th), String(t.window_kind))
	window.position = c + Vector3(0, 0, s.z / 2 + th / 2)
	if not walls_on: window.collision_layer = 0
	add_child(window)
	_box(c + Vector3(0, -s.y / 2 - tw / 2 - (c.y - s.y / 2 - tw) / 2, s.z / 2 + tw / 2), Vector3(s.x + 2 * tw, maxf(c.y - s.y / 2 - tw, 0.01), tw), conc, true)   # plinth under the window
	water = WaterVolume.new()
	water.size = s; water.fill = float(t.fill); water.windows = [String(t.window)]
	water.window_kind = String(t.window_kind); water.window_thick = th; water.clarity = float(t.clarity)
	water.top_light = _v(t.top_light_nits, false)
	water.position = c
	add_child(water)
	for l in p.lamps:
		var sp := SpotLight3D.new(); sp.position = _v(l.pos); sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.light_intensity_lumens = float(l.lm); sp.spot_range = 14.0; sp.spot_angle = 50.0; sp.shadow_enabled = true
		sp.light_color = Color(1.0, 0.97, 0.9); add_child(sp)
	var gl: Dictionary = p.gallery_lamp
	var om := OmniLight3D.new(); om.position = _v(gl.pos); om.light_intensity_lumens = float(gl.lm); om.omni_range = 12.0
	om.light_color = Color(0.75, 0.85, 1.0); add_child(om)

func _v(arr, on_floor := true) -> Vector3:
	return Vector3(float(arr[0]), float(arr[1]) + (floor_y if on_floor else 0.0), float(arr[2]))

func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; return m

func _box(c: Vector3, size: Vector3, mat: Material, collide: bool) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
	if collide:
		var sb := StaticBody3D.new(); sb.position = c; add_child(sb); sb.add_child(mi)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; sb.add_child(cs)
	else:
		mi.position = c; add_child(mi)

## Every school's water: the tank's (WaterQuery shape).
func water_y_callable() -> Callable: return water.water_y
