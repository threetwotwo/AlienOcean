## Blockout colony 0.1.0 (blockout kit, 22 Dec 2026): stand-ins for small animals that hide, in plain shapes.
##   "eel"   garden eels: standing ribbons out of the sand that sink into it          (doing: feeding)
##   "fish"  damselfish over a coral: they hang above it and dive into its branches  (doing: feeding)
##   "roof"  sweepers hanging under a ledge: a cloud that parts as she comes through  (doing: hanging in the shade)
##           opts for these: fish {long: m, tall: x, thin: x, colour: [r, g, b], spots: m between them, turn: how far each looks about (rad), sway: [m, x speed], roll: rad it lies over to one side until it knows her}
##   "rest"  sharks asleep on the sand: they swim off along `away` when rushed        (doing: asleep on the sand)
##           opts for these: body = a mesh with its own paint (1 m long, nose to -Z, belly at 0; the plain shape where the file is missing), beds = [[heading, degrees from east against the clock, length in m], ...]
##   "glow"  points of living light on a roof: a rush puts them out, hanging still near them lets them all come up
## Each colony shows her a second thing once it knows her (trust over BOND): what `second` names (eels: neighbours rise higher and
## face each other; damselfish: some drop to one branch and fan the eggs there). That is what staying is for.
## The behaviour is core/m08_wary/wary_colony.gd; this only places and draws it. A GameRoot plug (plug_tick), and a thing she can
## film: group "observe_subjects", observe_subject(eye, fwd).
extends Node3D

const Colony := preload("res://core/m08_wary/wary_colony.gd")
const Kd := preload("res://blockout/blockout_shift.gd")

var sim = Colony.new()
var kind := "eel"
var species := "garden_eel"
var label := "Garden eels"
var size := 0.7                          # m: how far an eel stands out of the sand / how high the fish hang over their coral
var cover := PackedVector3Array()        # where each one hides (fish: a point inside the coral)
var doing := "feeding"
var body: Mesh; var beds := []            # its real form (1 unit long, nose to -Z); rest: how each one lies
var _long := 0.2                         # fish, roof with a body: how long it is, m ("fish": {"long": ...})
var tint := []                           # glow: [r, g, b] of all its points, so that one door is told from another (0.05 at most: brighter reads white); [] = blue with some green
var second := ""                         # what it does once it knows her; "" = nothing more to see
const BOND := 0.6
const DRAW_FULL := 22.0                  # m from its edge: beyond this it is drawn 15 times a second
const DRAW_HALF := 10.0                  # beyond this 30 times
var _n := 0
var _late := 0.0
var guest := Vector3.INF                 # cleaners: where the animal is that they clean now, INF = nobody (core/m35_lives)
var guest_here := false
var _busy := 0.0
var fish := {}                           # roof: what kind of fish they are, see the head
var _turn := 0.7; var _sway := 0.16; var _haste := 1.0; var _roll := 0.0
var abed := false                        # all in for the night
var bond := 0.0                          # 0..1, eased
var flow := Vector3(-1, 0, 0)            # they face into the water
var _mm: MultiMesh
var _t := 0.0
var _placed := false
var dim := 0.06                          # glow: how bright a point is before it knows her
var late := 0.0                          # glow: trust at which the first point comes up (0 = at once)
var throw := 0.0                         # glow: light it throws on things (0 = none), against the eye's exposure in the dark
var _lamp: RoundLamp
var known := 0.0                         # glow: trust, eased
var _ph := PackedFloat32Array()

func setup(k: String, homes: PackedVector3Array, covers: PackedVector3Array, seed_: int, opts := {}) -> void:
	kind = k; cover = covers
	species = opts.get("species", species); label = opts.get("label", label); size = float(opts.get("size", size))
	tint = opts.get("tint", tint); flow = opts.get("flow", flow); doing = opts.get("doing", doing); second = opts.get("second", second)
	dim = float(opts.get("dim", dim)); late = float(opts.get("late", late)); throw = float(opts.get("throw", throw))
	beds = opts.get("beds", beds); var bf := String(opts.get("body", "")); if bf != "" and ResourceLoader.exists(bf): body = load(bf)
	fish = opts.get("fish", fish); _turn = float(fish.get("turn", _turn)); var sw: Array = fish.get("sway", [_sway, 1.0]); _sway = float(sw[0]); _haste = float(sw[1]); _roll = float(fish.get("roll", 0.0))
	_long = float(fish.get("long", 0.2)); sim.setup(homes, seed_, opts.get("params", {}))
	var r := RandomNumberGenerator.new(); r.seed = seed_ + 7
	for i in homes.size(): _ph.append(r.randf() * TAU)

func _ready() -> void:
	name = "Colony_" + species
	add_to_group("observe_subjects")
	SeaFloorMap.mark_mover(self)
	var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader")
	mat.set_shader_parameter("base", Color(0.16, 0.17, 0.19) if kind == "eel" else Color(0.86, 0.86, 0.84) if kind == "fish" else Color(0.70, 0.60, 0.46))
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _eel_mesh() if kind == "eel" else (body if body != null else _shark_mesh()) if kind == "rest" else _dot_mesh() if kind == "glow" else body if body != null else _fish_mesh()
	if kind == "glow": mat.shader = preload("res://blockout/blockout_glow.gdshader"); _mm.use_custom_data = true
	if fish.has("colour"): mat.shader = preload("res://blockout/blockout_animal.gdshader"); mat.set_shader_parameter("base", Color(fish.colour[0], fish.colour[1], fish.colour[2])); mat.set_shader_parameter("spots", float(fish.get("spots", 0.0))); mat.set_shader_parameter("tail_z", 0.36 * float(fish.get("long", 0.19)))
	if tint.size() == 3: mat.set_shader_parameter("cool", Color(tint[0], tint[1], tint[2])); mat.set_shader_parameter("warm", Color(tint[0], tint[1], tint[2]))
	if body != null and kind in ["fish", "roof"]: mat.shader = preload("res://blockout/blockout_animal.gdshader"); mat.set_shader_parameter("base", Color.WHITE); mat.set_shader_parameter("beat", 0.09)      # its own paint, and a tail that beats
	elif body != null: mat.shader = preload("res://look/seabed_surface.gdshader"); mat.set_shader_parameter("roughness_base", 0.7)
	_mm.instance_count = sim.n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.material_override = mat; mi.top_level = true
	var box := AABB(sim.home[0], Vector3.ZERO)
	for h in sim.home: box = box.expand(h)
	mi.custom_aabb = box.grow(2.0)
	add_child(mi)
	if kind == "glow" and throw > 0.0:
		_lamp = RoundLamp.new(); _lamp.light_color = Color(0.45, 0.90, 1.0); _lamp.omni_range = 9.0; _lamp.light_specular = 0.2; _lamp.light_intensity_lumens = 0.0; _lamp.top_level = true; add_child(_lamp); _lamp.global_position = sim.middle + Vector3.UP * 0.3
	_draw_all()

func plug_tick(dt: float, services) -> void:
	_t += dt
	_n += 1
	if kind == "glow":                                   # hundreds of points that change slowly: 15 times a second is enough, 10 once nothing happens
		_late += dt
		if _n % (6 if sim._rest else 4) != 0: return
		dt = _late; _late = 0.0
	if abed:                                             # all of them are in for the night: nothing to see or decide but the light, twice a second
		_late += dt
		if (_n + get_index()) % 30 != 0: return
		dt = _late; _late = 0.0
	var a = services.actors.player()
	if not sim.bed.is_empty() and services.world_root != null:      # the light on their eyes: the sky's, through the water over them
		sim.lux = float(services.world_root.state.get("total", 1e4)) * exp(-Kd.kd_look() * maxf(0.0, services.world_root.water.level - sim.middle.y))
		if _n == 1:                                       # a level that starts at night: they are in already
			for i in sim.n: sim.out[i] = sim._day(i)
	if a != null: sim.step(dt, a.pos, a.pace)
	if not sim.bed.is_empty() and (_n + get_index()) % 30 == 0:
		abed = kind != "glow" and sim._day_max() <= 0.0
		for i in sim.n: if sim.out[i] > 0.001: abed = false; break
	if kind == "glow": settle(dt)
	if _lamp != null: _lamp.light_intensity_lumens = throw * shine() / maxf(WorldRoot.live_exposure, 1e-9); _lamp.visible = shine() > 0.01
	bond = lerpf(bond, 1.0 if second != "" and sim.trust > BOND else 0.0, 1.0 - exp(-0.9 * dt))
	_busy = lerpf(_busy, 1.0 if guest_here else 0.0, 1.0 - exp(-1.2 * dt))
	var off: float = a.pos.distance_to(sim.middle) - sim.spread if a != null else 0.0
	var every := 4 if off > DRAW_FULL else 2 if off > DRAW_HALF else 1      # from afar a 15 Hz sway is not seen, nor 30 Hz from ten metres
	if (_n + get_index()) % every == 0: _draw_all()      # not all of them on the same tick

## glow: how much of it is alight, 0..1
func shine() -> float: return sim.out_share() * smoothstep(late, late + (1.0 - late) * 0.9, known)
## its light follows what it makes of her within a second, not in one step
func settle(dt: float) -> void: known = move_toward(known, sim.trust, 1.1 * dt)

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if eye.distance_to(sim.middle) > sim.spread + 32.0: return {}
	var f: Dictionary = sim.focus(eye, fwd)
	if f.is_empty(): return {}
	f.pos += Vector3.UP * size * (0.45 if kind == "eel" else 0.0)
	f.merge({"id": name, "species": species, "name": label, "doing": second if bond > 0.5 else doing})
	return f

## One fish of it, for Atlas's scan (adapters/godot/atlas_plug.gd): observe_subject() tells of a dozen together, and their middle is empty water.
## id = "" : the one out in the open nearest to `near`; else that very one. {} = none (only "fish" and "roof" can be scanned; eels and sharks keep the line of text).
var _seen := -1; var _seen_tr := Transform3D()
func atlas_one(id: String, near: Vector3) -> Dictionary:
	if kind not in ["fish", "roof"]: return {}
	if id == "":
		var far := INF; var i := -1
		for q in sim.n:
			if sim.out[q] < 0.9 or sim.away[q] != 0 or q % 4 == 0: continue      # (every fourth may go down to the eggs)
			var d: float = sim.home[q].distance_squared_to(near)
			if d < far: far = d; i = q
		if i < 0: return {}
		if i != _seen: _seen = i; _draw_all()
	elif id != "%s_%d" % [name, _seen]: return {}
	if sim.away[_seen] != 0: return {}
	var long := _seen_tr.basis.z.length() * (1.0 if body != null else float(fish.get("long", 0.19)))
	return {"id": "%s_%d" % [name, _seen], "species": species, "name": label, "pos": _seen_tr.origin, "head": -_seen_tr.basis.z.normalized(), "long": long, "radius": long * 0.6, "calm": sim.out[_seen], "doing": doing}
## Its form for the light: the mesh, and how it turns into one 1 long with its nose to +X
func atlas_body() -> Dictionary: return {"mesh": _mm.mesh, "turn": Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE / (1.0 if body != null else float(fish.get("long", 0.19)))), Vector3.ZERO)}

func _draw_all() -> void:
	var yaw := atan2(-flow.x, -flow.z)
	var half: bool = kind == "glow" and _placed and sim._rest      # all lit and nothing happens: their slow shimmer is worked out for every other one in turn
	for i in range((_n / 6) & 1 if half else 0, sim.n, 2 if half else 1):
		var o: float = sim.out[i]
		var h: Vector3 = sim.home[i]
		var ph: float = _ph[i]
		if kind == "eel":     # sways with the water, leans into it, slides down its own burrow; two that know her rise and face each other
			var turn := PI * 0.5 * (1.0 if i % 2 == 0 else -1.0) * bond
			var b := Basis(Vector3.UP, yaw + 0.5 * sin(ph * 3.0) * (1.0 - bond) + turn) * Basis(Vector3.RIGHT, (0.10 * sin(_t * 1.1 + ph) + 0.10 * bond * sin(_t * 2.3 + ph)) * o)
			_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.8 + 0.4 * fmod(ph, 1.0))), h + Vector3(0, (0.30 * bond * o - (1.0 - o) * 1.25) * size, 0)))
		elif kind == "glow":  # a dim point; as she stays they come up one after another, and ripple
			var up := clampf(maxf(0.0, known - late) / (1.0 - late) * 1.6 - 0.6 * fmod(ph, 1.0), 0.0, 1.0)
			if not _placed: _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size * (0.7 + 0.6 * fmod(ph * 3.0, 1.0))), h))      # they never move
			_mm.set_instance_custom_data(i, Color(o * (dim + (1.0 - dim) * up) * (0.8 + 0.2 * sin(_t * 0.8 + h.x * 0.35 + h.z * 0.25)), fmod(ph, 1.0), 0, 0))
		elif kind == "rest":  # nose to the current on the sand; it lifts its head as it wakes, then goes
			var go: Vector3 = cover[i] - h; var ya := yaw + 0.5 * sin(ph * 3.0) if i >= beds.size() else deg_to_rad(float(beds[i][0]) - 90.0); var long := size * (0.85 + 0.3 * fmod(ph, 1.0)) if i >= beds.size() else float(beds[i][1])
			if o < 0.98: ya = lerp_angle(ya, atan2(-go.x, -go.z), smoothstep(0.0, 0.35, 1.0 - o))
			var arc := Vector3.UP * 2.4 * sin(PI * clampf(o, 0.0, 1.0)) * 0.5
			var bs := Basis(Vector3.UP, ya + 0.10 * sin(_t * 5.0) * smoothstep(0.0, 0.2, 1.0 - o)) * Basis(Vector3.RIGHT, (0.10 * bond + 0.05 * sin(_t * 1.3 + ph)) * (1.0 if body == null else 0.2 + 0.8 * (1.0 - o)))      # (a real body lies on the sand and only breathes)
			_mm.set_instance_transform(i, Transform3D(bs.scaled(Vector3.ONE * long), cover[i].lerp(h, o) + arc))
		else:                 # hangs picking at the water; its cover is a branch (or the dark under the ledge)
			var q := _hangs_at(i); var p := Vector3(q.x, q.y, q.z); var y2 := q.w; var th := _t * _haste
			var bf := Basis(Vector3.UP, y2) * Basis(Vector3.RIGHT, 0.9 * (1.0 - o) * o * 4.0)
			if _roll != 0.0: bf = bf * Basis(Vector3.BACK, (_roll + 0.5 * sin(th * 0.8 + ph * 3.0)) * (1.0 - bond) * o)      # a leaf that turns over in the water, until it is a fish
			if guest != Vector3.INF and i % 3 != 2: p = p.lerp(guest + Vector3(sin(ph * 7.0 + _t * 0.6) * 0.34, 0.24 * sin(ph * 11.0 + _t * 0.8), cos(ph * 5.0 + _t * 0.5) * 0.34), _busy * o); y2 = lerp_angle(y2, atan2(p.x - guest.x, p.z - guest.z), _busy)      # cleaners go to work on whoever hangs there
			if body != null: bf = (bf * Basis(Vector3.UP, 0.55 * sin(ph * 3.0)) * Basis(Vector3.RIGHT, 0.16 * sin(ph * 5.0 + th * 0.3))).scaled(Vector3.ONE * _long * (0.85 + 0.3 * fmod(ph * 7.0, 1.0)))      # real ones hang loosely, no two the same size
			if i == _seen: _seen_tr = Transform3D(bf, p)
			_mm.set_instance_transform(i, Transform3D(bf if sim.away[i] == 0 else Basis.from_scale(Vector3.ONE * 1e-4), p))
	_placed = true

## fish, roof: where the i-th one is now, and its heading (w, rad)
func _hangs_at(i: int) -> Vector4:
	var o: float = sim.out[i]; var ph: float = _ph[i]; var th := _t * _haste
	var p: Vector3 = cover[i].lerp(sim.home[i], o) + Vector3(sin(th * 0.7 + ph), 0.5 * sin(th * 0.9 + ph * 2.0), cos(th * 0.6 + ph * 1.7)) * _sway * o
	var y2 := atan2(-flow.x, -flow.z) + _turn * sin(th * 0.5 + ph)
	if i % 4 == 0 and bond > 0.0 and kind == "fish":      # the ones that guard the eggs: down on one branch, fanning
		var nest := cover[0] + Vector3(0.45 * sin(ph * 5.0), 0.75 + 0.12 * sin(ph * 9.0), 0.45 * cos(ph * 5.0))
		p = p.lerp(nest + Vector3(0, 0.03 * sin(_t * 9.0 + ph), 0), bond * o); y2 = lerp_angle(y2, atan2(p.x - cover[0].x, p.z - cover[0].z), bond)
	return Vector4(p.x, p.y, p.z, y2)

## A ribbon standing in a slow curve, head bent over into the water (-Z), its foot at the origin.
func _eel_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 9; var m := 6; var rings: Array = []
	for i in n + 1:
		var u := float(i) / n
		var y := size * (-0.35 + 1.35 * (u - 0.06 * u * u))
		var z := -size * 0.30 * pow(maxf(u - 0.35, 0.0) / 0.65, 2.0)
		var r := 0.028 * (1.0 - 0.25 * u) * (1.0 if i < n else 0.35)
		var ring: Array = []
		for k in m: ring.append(Vector3(cos(TAU * k / m) * r, y, z + sin(TAU * k / m) * r))
		rings.append(ring)
	for i in n:
		for k in m:
			var a: Vector3 = rings[i][k]; var b: Vector3 = rings[i][(k + 1) % m]; var c: Vector3 = rings[i + 1][k]; var d: Vector3 = rings[i + 1][(k + 1) % m]
			for v in [a, b, c, b, d, c]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _shark_mesh() -> Mesh:          # 1 m long, belly at y 0, nose to -Z
	var st := SurfaceTool.new()
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 12; s.rings = 8
	st.append_from(s, 0, Transform3D(Basis.from_scale(Vector3(0.075, 0.07, 0.42)), Vector3(0, 0.07, -0.06)))
	var f := PrismMesh.new()
	f.size = Vector3(0.14, 0.12, 0.012); st.append_from(f, 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.18, -0.02)))
	f.size = Vector3(0.10, 0.24, 0.012); st.append_from(f, 0, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, -0.5), Vector3(0, 0.15, 0.42)))
	for sx in [-1.0, 1.0]:
		f.size = Vector3(0.12, 0.20, 0.012); st.append_from(f, 0, Transform3D(Basis(Vector3.BACK, -sx * 1.75) * Basis(Vector3.UP, PI * 0.5), Vector3(sx * 0.13, 0.03, -0.16)))
	return st.commit()

func _dot_mesh() -> Mesh:
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 6; s.rings = 3
	return s

func _fish_mesh() -> Mesh:
	var st := SurfaceTool.new()
	var l := float(fish.get("long", 0.19)) / 0.19; var k := Basis.from_scale(Vector3(float(fish.get("thin", 1.0)), float(fish.get("tall", 1.0)), 1.0) * l)
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 8; s.rings = 5
	st.append_from(s, 0, Transform3D(k * Basis.from_scale(Vector3(0.018, 0.045, 0.075)), Vector3.ZERO))
	var t := PrismMesh.new(); t.size = Vector3(0.07, 0.05, 0.008)
	st.append_from(t, 0, Transform3D(k * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0, 0.09 * l)))
	return st.commit()
