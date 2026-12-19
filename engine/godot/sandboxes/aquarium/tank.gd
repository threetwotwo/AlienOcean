## Aquarium sandbox: the gallery and its tanks, composed from the profile (no behaviour here: water, glass, fish, ground,
## rock, coral and grass are the shared WaterVolume, GlassPane, FishSchool, ground material and DressCell). Built like a
## public aquarium (Churaumi, Kaiyukan, Lisbon): a dark gallery where the tanks are the only light, each window smaller
## than its tank so no inside corner shows, rockwork and coral dressed by an authored place (a dress manifest), lamps
## over the open water.
extends Node3D

var prof: Dictionary
var tanks: Array = []           # [{water: WaterVolume, window: GlassPane, dress: DressCell, cfg}]
var water: WaterVolume          # the first tank's water (tests)
var floor_y := 0.0
var walls_on := true            # false = the tanks' walls and windows lose collision (the test's planted fault)
var ground: Material = null
## the gallery (floor, walls, ceiling, the wall round each window) is also on render layer 2: the windows' light reaches only it
## (WaterVolume.window_light_mask); the shared creature light ignores a lamp's distance and cone in part (cl_shadow), so a
## light in reach of the tank's fish lit them from behind
const ROOM_LAYER := 2

func build(p: Dictionary) -> void:
	prof = p; floor_y = float(p.floor_y); name = "AquariumRoom"
	var tex := "res://assets/world/worldtex"
	if DirAccess.dir_exists_absolute(tex): ground = WorldTextures.make_material(tex)
	var rm: Dictionary = p.room; var w := float(rm.wall)
	var a := _v(rm.min); var b := _v(rm.max)
	var dark := _mat(Color(0.06, 0.065, 0.075), 0.9)
	_box(Vector3((a.x + b.x) / 2, a.y - w / 2, (a.z + b.z) / 2), Vector3(b.x - a.x, w, b.z - a.z), _floor_mat(rm), true, true)   # floor
	_box(Vector3((a.x + b.x) / 2, b.y + w / 2, (a.z + b.z) / 2), Vector3(b.x - a.x, w, b.z - a.z), dark, true, true)                                  # ceiling
	_box(Vector3(a.x - w / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), Vector3(w, b.y - a.y, b.z - a.z), dark, true, true)
	_box(Vector3(b.x + w / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), Vector3(w, b.y - a.y, b.z - a.z), dark, true, true)
	_box(Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, b.z + w / 2), Vector3(b.x - a.x, b.y - a.y, w), dark, true, true)
	var only := OS.get_environment("AO_AQ_TANKS")   # comma list of tank ids to build (fast single-space renders); "" = all
	for t in p.tanks:
		if only == "" or String(t.id) in only.split(","): tanks.append(_tank(t, dark))
	water = tanks[0].water
	var gl: Dictionary = p.gallery_lamp
	if float(gl.lm) <= 0.0: return   # a room lit only by its tanks (lm 0)
	var om := OmniLight3D.new(); om.position = _v(gl.pos); om.light_intensity_lumens = float(gl.lm); om.omni_range = 16.0
	om.light_color = Color(0.7, 0.8, 1.0); add_child(om)

## One tank: water box, its walls (concrete inside, the gallery wall round the window), the window pane, sand floor in
## the shared ground material, the dressed place, lamps over the water.
func _tank(t: Dictionary, gallery_wall: Material) -> Dictionary:
	var c := _v(t.centre); var s := _v(t.size, false); var tw := float(t.wall)
	# the tank's own walls: dark matte paint, as big show tanks do (Churaumi, Georgia), so the water's own scattered light,
	# drawn by the water volume over the longer path to a wall, is all a far wall shows and no corner reads (AQ9). The
	# seabed material drew its sand texture on the walls as a tile grid and the light net as curtains (rounds 4-5).
	var bc: Array = t.get("back_colour", [0.03, 0.07, 0.10])
	# drawn through the window's port view like the rest of the tank (look/port_wall.gdshader; subdivided faces)
	var back := ShaderMaterial.new(); back.shader = load("res://look/port_wall.gdshader")
	back.set_shader_parameter("albedo", Vector3(float(bc[0]), float(bc[1]), float(bc[2])))
	var lo := c - s / 2; var hi := c + s / 2
	# floor: sand in the ground material over a collider
	var fl := StaticBody3D.new(); fl.position = Vector3(c.x, lo.y - tw / 2, c.z); add_child(fl)
	var fcs := CollisionShape3D.new(); var fbs := BoxShape3D.new(); fbs.size = Vector3(s.x + 2 * tw, tw, s.z + 2 * tw); fcs.shape = fbs; fl.add_child(fcs)
	if not walls_on: fl.collision_layer = 0
	var fm := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(s.x, s.z)
	pm.subdivide_width = int(ceil(s.x / 0.4)); pm.subdivide_depth = int(ceil(s.z / 0.4))   # the port view bends vertices, not faces: edges <= 0.4 m
	fm.mesh = pm; fm.position = Vector3(0, tw / 2 + 0.001, 0)
	fm.material_override = ground if ground else _mat(Color(0.62, 0.57, 0.48), 1.0); fl.add_child(fm)
	_box(Vector3(lo.x - tw / 2, c.y, c.z), Vector3(tw, s.y, s.z), back, walls_on)
	_box(Vector3(hi.x + tw / 2, c.y, c.z), Vector3(tw, s.y, s.z), back, walls_on)
	_box(Vector3(c.x, c.y, lo.z - tw / 2), Vector3(s.x, s.y, tw), back, walls_on)
	# the window in the +z face: a pane in a rectangle of the gallery wall; the wall closes the rest of the face
	var win: Dictionary = t.window
	var th := float(win.thick)
	var wr: Array = win.rect   # [x0, y0, x1, y1] on the face, relative to the floor (y) and the tank centre (x)
	var x0 := c.x + float(wr[0]); var x1 := c.x + float(wr[2]); var y0 := floor_y + float(wr[1]); var y1 := floor_y + float(wr[3])
	var zf := hi.z + th / 2
	var pane: GlassPane = null
	if String(win.kind) != "none":   # "none": an open doorway (a tunnel's mouth), no pane
		pane = GlassPane.new(Vector3(x1 - x0, y1 - y0, th), String(win.kind))
		pane.position = Vector3((x0 + x1) / 2, (y0 + y1) / 2, zf)
		if not walls_on: pane.collision_layer = 0
		add_child(pane)
	var wd := float(t.get("gallery_wall", 0.6)); var zw := hi.z + wd / 2
	var top := maxf(hi.y + 0.5, float(prof.room.max[1]) + floor_y)
	var bot := minf(lo.y - tw, floor_y)
	# the gallery wall runs from the tank's edge or the span the profile gives it (neighbouring tanks meet without gaps)
	var span: Array = t.get("gallery_span", [lo.x - tw, hi.x + tw])
	var gl0 := float(span[0]); var gl1 := float(span[1])
	_box(Vector3((gl0 + x0) / 2, (bot + top) / 2, zw), Vector3(x0 - gl0, top - bot, wd), gallery_wall, walls_on, true)       # left of the window
	_box(Vector3((x1 + gl1) / 2, (bot + top) / 2, zw), Vector3(gl1 - x1, top - bot, wd), gallery_wall, walls_on, true)       # right
	_box(Vector3((x0 + x1) / 2, (y1 + top) / 2, zw), Vector3(x1 - x0, top - y1, wd), gallery_wall, walls_on, true)                       # above
	if y0 > bot + 0.01: _box(Vector3((x0 + x1) / 2, (bot + y0) / 2, zw), Vector3(x1 - x0, y0 - bot, wd), gallery_wall, walls_on, true)  # sill
	var wv := WaterVolume.new(); wv.name = "Water_" + String(t.id)
	wv.size = s; wv.fill = float(t.fill); wv.windows = ["+z"] if pane != null else []
	wv.window_kind = String(win.kind); wv.window_thick = th; wv.clarity = float(t.clarity)
	wv.top_light = _top_light(t, s); wv.position = c
	wv.ripple = float(t.get("ripple", 0.06))
	wv.window_light_k = float(t.get("window_light_k", 0.0)) if pane != null else 0.0   # the window lights the room (WaterVolume)
	wv.window_rect = Vector4(x0, y0, x1, y1)
	wv.window_light_mask = ROOM_LAYER
	wv.window_light_net = float(t.get("window_light_net", 0.0)); wv.window_light_step = float(t.get("window_light_step", 3.0))
	if t.has("tunnel"): wv.tube = _tunnel(t, c, s, lo, hi, wd)
	add_child(wv)
	var dress: DressCell = null
	if t.has("dress"):
		dress = DressCell.new(); dress.setup(String(t.dress), "res://assets/world/lagoon_keyframe")
		dress.anchor_xform.origin = Vector3(c.x, lo.y, c.z)
		dress.ground_material = ground
		add_child(dress); dress.build()
	for l in t.lamps:
		var sp := SpotLight3D.new(); sp.position = c + Vector3(float(l.at[0]), s.y / 2 + float(l.at[1]), float(l.at[2])); sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.light_intensity_lumens = float(l.lm); sp.spot_range = s.y + 6.0; sp.spot_angle_attenuation = float(l.get("atten", 1.0)); sp.spot_angle = float(l.get("angle", 45.0)); sp.shadow_enabled = true
		var lc: Array = t.get("lamp_colour", [1.0, 0.98, 0.94])
		sp.light_color = Color(float(lc[0]), float(lc[1]), float(lc[2])); add_child(sp)
		# the lamp's face (blockout disc), so the surface seen from below shows the lights in its Snell window as in a
		# real tank, not the dark room ceiling. Face luminance from the lumens over a 0.4 m disc: L = lm / (pi x A x pi)
		var hm := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.2; cy.bottom_radius = 0.2; cy.height = 0.08
		hm.mesh = cy; var lm_mat := StandardMaterial3D.new(); lm_mat.albedo_color = Color(0.02, 0.02, 0.02)
		lm_mat.emission_enabled = true; lm_mat.emission = sp.light_color
		lm_mat.emission_intensity = float(l.lm) / (PI * PI * 0.04 * PI)
		hm.material_override = lm_mat; hm.position = sp.position; hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hm)
	for gi in t.get("giants", []):
		_giant(gi, c, lo)
	return {"water": wv, "window": pane, "dress": dress, "cfg": t}

## The light just under the water surface (nits) = what the tank's own lamps put on it: their lumens spread over the water's
## area, as a diffuse radiance E / pi, in the lamp colour. A hand-set top_light_nits (300) against ~63k lm of lamps (39 nits) made
## the water glow 8x brighter than its lamps could light it: the milky veil of every round to 18 Dec (19 Dec, Blender camera pair).
## "top_light": "nits" keeps the authored top_light_nits (a tank with no lamps, e.g. a sky-lit pool).
## Lamp "atten" = the spot's angle attenuation. STAND-IN (HARD_PROBLEMS "HP port-view-lights"): tank lamps use wide cones (80 deg,
## atten 4) because Forward+ picks a pixel's lights by its screen tile and the port view moves the pixel; narrow cones drop out
## on 32 px tile lines behind the glass. Root: lamps over enclosed water evaluated in our shaders. Remove once that lands.
func _top_light(t: Dictionary, s: Vector3) -> Vector3:
	if String(t.get("top_light", "lamps")) == "nits" or t.get("lamps", []).is_empty(): return _v(t.top_light_nits, false)
	var lm := 0.0
	for l in t.lamps: lm += float(l.lm)
	var lc: Array = t.get("lamp_colour", [1.0, 0.98, 0.94])
	return Vector3(float(lc[0]), float(lc[1]), float(lc[2])) * (lm / (s.x * s.z) / PI)

## A large animal for scale, as the shared blockout stand-in (blockout/blockout_rider.gd species, grey: labelled stand-in
## until the creature maker grows the species) swimming its loop sized to the tank, long straights along the window.
func _giant(gi: Dictionary, c: Vector3, lo: Vector3) -> void:
	var rider = load("res://blockout/blockout_rider.gd").new()
	rider.species = String(gi.species); rider.scale_k = float(gi.get("scale", 1.0))
	rider.path_override = gi.get("path", {})
	var pp: Dictionary = gi.get("path", {}); var L := float(pp.get("L", 6.0)); var R := float(pp.get("R", 2.0))
	var pivot := Node3D.new(); pivot.name = "Giant_" + String(gi.species)
	pivot.rotation_degrees = Vector3(0, 90, 0)   # the loop's straights (local z) run along the window (world x)
	pivot.position = Vector3(c.x + float(gi.get("x", 0.0)), lo.y + float(gi.get("y", 3.0)), c.z + float(gi.get("z", 0.0)))
	rider.origin = Vector3(R, 0, L / 2)           # centre the racetrack on the pivot
	rider.t = float(gi.get("t0", 0.0))
	add_child(pivot); pivot.add_child(rider)

## A walk-through tunnel along the tank's z (Georgia, Lisbon, Okinawa): an acrylic tube from the doorway in the gallery
## wall to the back wall, a walkway inside, the tube's skin as a collider both ways (fish turn off it, the walker stays
## in). Returns the WaterVolume's tube (local axis x, y, outer radius, on).
func _tunnel(t: Dictionary, c: Vector3, s: Vector3, lo: Vector3, hi: Vector3, wd: float) -> Vector4:
	var tu: Dictionary = t.tunnel
	var r := float(tu.radius); var th := float(tu.get("thick", 0.1))
	var axis := Vector3(c.x + float(tu.x), floor_y + float(tu.y), 0.0)
	var length := (hi.z + wd) - lo.z
	var zc := (hi.z + wd + lo.z) / 2
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = length; cm.radial_segments = 64; cm.rings = 1
	cm.cap_top = false; cm.cap_bottom = false
	mi.mesh = cm; mi.rotation_degrees = Vector3(90, 0, 0)
	# the tube's own skin: its Fresnel reflection (bright at the grazing edges, clear straight on); the water shader owns
	# the refraction through it
	var gm := ShaderMaterial.new(); gm.shader = load("res://look/tube_glass.gdshader"); gm.render_priority = 1
	mi.material_override = gm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sb := StaticBody3D.new(); sb.position = Vector3(axis.x, axis.y, zc); add_child(sb); sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true
	var faces := cm.get_faces(); var rot := Basis(Vector3.RIGHT, deg_to_rad(90))
	for i in faces.size(): faces[i] = rot * faces[i]
	sh.set_faces(faces); cs.shape = sh; sb.add_child(cs)
	if not walls_on: sb.collision_layer = 0
	# the walkway: a flat floor across the tube's lower part
	var fy := float(tu.get("walk_y", -0.75)) * r
	var half_w := sqrt(maxf(r * r - fy * fy, 0.0)) - 0.05
	_box(Vector3(axis.x, axis.y + fy - 0.05, zc), Vector3(2 * half_w, 0.1, length), _mat(Color(0.09, 0.09, 0.1), 0.8), true)
	# blockout fittings (refine later): the acrylic sections' seams as dark rings, kerbs along the walkway with low floor
	# lights (the only light inside a real tunnel, so the eye stays adapted to the water), a lit exit at the far end
	var metal := _mat(Color(0.05, 0.055, 0.06), 0.5)
	var n_seg := maxi(int(length / 2.5), 1)
	for i in n_seg + 1:
		var tr := MeshInstance3D.new(); var tm := TorusMesh.new()
		tm.inner_radius = r - 0.015; tm.outer_radius = r + th; tm.rings = 48; tm.ring_segments = 6
		tr.mesh = tm; tr.material_override = metal; tr.rotation_degrees = Vector3(90, 0, 0)
		tr.position = Vector3(axis.x, axis.y, lo.z + length * float(i) / float(n_seg)); add_child(tr)
	for side in [-1.0, 1.0]:
		var kx: float = axis.x + side * (half_w - 0.08)
		_box(Vector3(kx, axis.y + fy + 0.08, zc), Vector3(0.16, 0.16, length), _mat(Color(0.14, 0.14, 0.15), 0.7), false)
		var nl := maxi(int(length / 2.0), 1)
		for j in nl:
			var ol := OmniLight3D.new(); ol.light_intensity_lumens = 25.0; ol.omni_range = 1.4
			ol.light_color = Color(1.0, 0.8, 0.55); ol.shadow_enabled = false
			ol.position = Vector3(kx - side * 0.1, axis.y + fy + 0.2, lo.z + length * (float(j) + 0.5) / float(nl)); add_child(ol)
	var ex := MeshInstance3D.new(); var em := QuadMesh.new(); em.size = Vector2(1.0, 2.0); ex.mesh = em
	var exm := StandardMaterial3D.new(); exm.albedo_color = Color(0, 0, 0); exm.emission_enabled = true
	exm.emission = Color(1.0, 0.9, 0.75); exm.emission_intensity = float(tu.get("exit_nits", 120.0))
	ex.material_override = exm; ex.position = Vector3(axis.x, axis.y + fy + 1.0, lo.z + 0.02); add_child(ex)
	return Vector4(axis.x - c.x, axis.y - c.y, r + th, 1.0)

## Seat every dressed place on its tank's sand (needs one physics frame for the colliders).
func seat_dress() -> Array:
	var out := []
	for t in tanks:
		if t.dress: out.append(t.dress.seat(get_world_3d().direct_space_state))
	return out

func _v(arr, on_floor := true) -> Vector3:
	return Vector3(float(arr[0]), float(arr[1]) + (floor_y if on_floor else 0.0), float(arr[2]))

## the gallery floor: the profile's paint (room.floor [r, g, b, roughness]); a low-sheen dark floor catches the window's light
func _floor_mat(rm: Dictionary) -> StandardMaterial3D:
	var f: Array = rm.get("floor", [0.11, 0.105, 0.1, 0.85])
	return _mat(Color(float(f[0]), float(f[1]), float(f[2])), float(f[3]))

func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; return m

func _box(c: Vector3, size: Vector3, mat: Material, collide: bool, room := false) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
	if room: mi.layers = 1 | ROOM_LAYER
	if mat is ShaderMaterial:   # a tank wall seen through the port view: subdivided so its bent image stays smooth
		bm.subdivide_width = int(ceil(size.x / 0.5)); bm.subdivide_height = int(ceil(size.y / 0.5)); bm.subdivide_depth = int(ceil(size.z / 0.5))
	if collide:
		var sb := StaticBody3D.new(); sb.position = c; add_child(sb); sb.add_child(mi)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; sb.add_child(cs)
	else:
		mi.position = c; add_child(mi)

## A tank's water size in metres, by tank id ("" = the first).
func tank_size(id := "") -> Vector3:
	for t in tanks:
		if id == "" or String(t.cfg.id) == id: return t.water.size
	return tanks[0].water.size

## A tank's current (WaterQuery shape), by tank id ("" = the first).
func current_callable(id := "") -> Callable:
	for t in tanks:
		if id == "" or String(t.cfg.id) == id: return t.water.current
	return tanks[0].water.current

## A tank's water (WaterQuery shape), by tank id ("" = the first).
func has_tank(id: String) -> bool:
	for t in tanks:
		if id == "" or String(t.cfg.id) == id: return true
	return false

func water_y_callable(id := "") -> Callable:
	for t in tanks:
		if id == "" or String(t.cfg.id) == id: return t.water.water_y
	return tanks[0].water.water_y
