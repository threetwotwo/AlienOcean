## Blockout colony 0.1.0 (blockout kit, 22 Dec 2026): stand-ins for small animals that hide, in plain shapes.
##   "eel"   garden eels: standing ribbons out of the sand that sink into it          (doing: feeding)
##   "fish"  damselfish over a coral: they hang above it and dive into its branches  (doing: feeding)
##   "roof"  sweepers hanging under a ledge: a cloud that parts as she comes through  (doing: hanging in the shade)
## Each colony shows her a second thing once it knows her (trust over BOND): what `second` names (eels: neighbours rise higher and
## face each other; damselfish: some drop to one branch and fan the eggs there). That is what staying is for.
## The behaviour is core/m08_wary/wary_colony.gd; this only places and draws it. A GameRoot plug (plug_tick), and a thing she can
## film: group "observe_subjects", observe_subject(eye, fwd).
extends Node3D

const Colony := preload("res://core/m08_wary/wary_colony.gd")

var sim = Colony.new()
var kind := "eel"
var species := "garden_eel"
var label := "Garden eels"
var size := 0.7                          # m: how far an eel stands out of the sand / how high the fish hang over their coral
var cover := PackedVector3Array()        # where each one hides (fish: a point inside the coral)
var doing := "feeding"
var second := ""                         # what it does once it knows her; "" = nothing more to see
const BOND := 0.6
const DRAW_FULL := 22.0                  # m
var _far := false
var _n := 0
var bond := 0.0                          # 0..1, eased
var flow := Vector3(-1, 0, 0)            # they face into the water
var _mm: MultiMesh
var _t := 0.0
var _ph := PackedFloat32Array()

func setup(k: String, homes: PackedVector3Array, covers: PackedVector3Array, seed_: int, opts := {}) -> void:
	kind = k; cover = covers
	species = opts.get("species", species); label = opts.get("label", label); size = float(opts.get("size", size))
	flow = opts.get("flow", flow); doing = opts.get("doing", doing); second = opts.get("second", second)
	sim.setup(homes, seed_, opts.get("params", {}))
	var r := RandomNumberGenerator.new(); r.seed = seed_ + 7
	for i in homes.size(): _ph.append(r.randf() * TAU)

func _ready() -> void:
	name = "Colony_" + species
	add_to_group("observe_subjects")
	SeaFloorMap.mark_mover(self)
	var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader")
	mat.set_shader_parameter("base", Color(0.16, 0.17, 0.19) if kind == "eel" else Color(0.86, 0.86, 0.84) if kind == "fish" else Color(0.70, 0.60, 0.46))
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _eel_mesh() if kind == "eel" else _fish_mesh()
	_mm.instance_count = sim.n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.material_override = mat; mi.top_level = true
	var box := AABB(sim.home[0], Vector3.ZERO)
	for h in sim.home: box = box.expand(h)
	mi.custom_aabb = box.grow(2.0)
	add_child(mi)
	_draw_all()

func plug_tick(dt: float, services) -> void:
	_t += dt
	var a = services.actors.player()
	if a != null: sim.step(dt, a.pos, (a.vel as Vector3).length())
	bond = lerpf(bond, 1.0 if second != "" and sim.trust > BOND else 0.0, 1.0 - exp(-0.9 * dt))
	_far = a != null and a.pos.distance_to(sim.middle) > sim.spread + DRAW_FULL
	_n += 1
	if not _far or _n % 4 == 0: _draw_all()              # from afar a 15 Hz sway is not seen

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if eye.distance_to(sim.middle) > sim.spread + 32.0: return {}
	var f: Dictionary = sim.focus(eye, fwd)
	if f.is_empty(): return {}
	f.pos += Vector3.UP * size * (0.45 if kind == "eel" else 0.0)
	f.merge({"id": name, "species": species, "name": label, "doing": second if bond > 0.5 else doing})
	return f

func _draw_all() -> void:
	var yaw := atan2(-flow.x, -flow.z)
	for i in sim.n:
		var o: float = sim.out[i]
		var h: Vector3 = sim.home[i]
		var ph: float = _ph[i]
		if kind == "eel":     # sways with the water, leans into it, slides down its own burrow; two that know her rise and face each other
			var turn := PI * 0.5 * (1.0 if i % 2 == 0 else -1.0) * bond
			var b := Basis(Vector3.UP, yaw + 0.5 * sin(ph * 3.0) * (1.0 - bond) + turn) * Basis(Vector3.RIGHT, (0.10 * sin(_t * 1.1 + ph) + 0.10 * bond * sin(_t * 2.3 + ph)) * o)
			_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.8 + 0.4 * fmod(ph, 1.0))), h + Vector3(0, (0.30 * bond * o - (1.0 - o) * 1.25) * size, 0)))
		else:                 # hangs picking at the water; its cover is a branch (or the dark under the ledge)
			var w := Vector3(sin(_t * 0.7 + ph), 0.5 * sin(_t * 0.9 + ph * 2.0), cos(_t * 0.6 + ph * 1.7)) * 0.16 * o
			var p: Vector3 = cover[i].lerp(h, o) + w
			var y2 := yaw + 0.7 * sin(_t * 0.5 + ph)
			if i % 4 == 0 and bond > 0.0:      # the ones that guard the eggs: down on one branch, fanning
				var nest := cover[0] + Vector3(0.45 * sin(ph * 5.0), 0.75 + 0.12 * sin(ph * 9.0), 0.45 * cos(ph * 5.0))
				p = p.lerp(nest + Vector3(0, 0.03 * sin(_t * 9.0 + ph), 0), bond * o); y2 = lerp_angle(y2, atan2(p.x - cover[0].x, p.z - cover[0].z), bond)
			var bf := Basis(Vector3.UP, y2) * Basis(Vector3.RIGHT, 0.9 * (1.0 - o) * o * 4.0)
			_mm.set_instance_transform(i, Transform3D(bf, p))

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

func _fish_mesh() -> Mesh:
	var st := SurfaceTool.new()
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 8; s.rings = 5
	st.append_from(s, 0, Transform3D(Basis.from_scale(Vector3(0.018, 0.045, 0.075)), Vector3.ZERO))
	var t := PrismMesh.new(); t.size = Vector3(0.07, 0.05, 0.008)
	st.append_from(t, 0, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0, 0.09)))
	return st.commit()
