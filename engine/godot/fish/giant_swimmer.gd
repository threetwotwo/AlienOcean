## Giant swimmer 0.1.0 (dream key frames, 22 Dec): the humpback and the manta with a real skin, on the blockout rider's own loop.
## Everything that worked in the stand-in stays: the path, the speed, the swim law, the grab slots and markers. New: the grey blocks
## are hidden, the skin (creatures/giants/giants.py, three detail levels) is bent by the same law on the GPU (fish/giant.gdshader),
## and the one capsule becomes closed hulls that ride the wave, so what you see is what you touch.
## Meant for 8 m and further: 13-19 thousand triangles near, about 900 far.
## Use: var g := GiantSwimmer.new(); g.species = "humpback"; g.scale_k = 1.0; g.origin = ...; add_child(g). A species without a skin stays grey.
class_name GiantSwimmer
extends "res://blockout/blockout_rider.gd"

const DIR := "res://assets/creatures/%s/"
const FILES := ["giant.glb", "giant_LOD1.glb", "giant_LOD2.glb"]
const FIN_U := 0.30          # a flipper rides the body where it is rooted
const FIN_AMP := 0.055       # and its tip strokes slowly, in body lengths, at half the tail's beat
const FIN_SPAN := 0.30       # root to tip, body lengths
const PAINT := Vector3(0.73, 0.81, 0.731)      # its white belly a little cooler than bare chalk, as the locked giant ray picture has it
const THROUGH := 0.12      # what thin wings let through of the sun over them: seen from below against it they are pale, not black (0.34, tuned while a mirrored floor that was not there lit the belly too, burnt white under the canyon's sun)
const LOD_M := {"humpback": [30.0, 75.0], "manta": [18.0, 45.0], "dolphin": [12.0, 30.0]}      # where each finer level hands over: metres at scale 1

var skin: ShaderMaterial
var _hulls: Array = []       # [CollisionShape3D, the hull's record from the mesh file: u along the body, ax across a wing, out along a fluke, part, side, pivot]

static func available(sp: String) -> bool:
	return sp != "" and ResourceLoader.exists(DIR % sp + FILES[0])

func _ready() -> void:
	super._ready()
	if not available(species): return
	for n in find_children("*", "MeshInstance3D", true, false): n.visible = false      # kept: surface() still reads the grey plates for a rider
	var old_shape := find_children("*", "CollisionShape3D", true, false)
	skin = ShaderMaterial.new(); skin.shader = preload("res://fish/giant.gdshader")
	var wing: bool = prof.mode == "flap"
	var values := {"mode": int(wing), "len_m": prof.length, "half_span": float(prof.get("span", 6.0)) * 0.5, "amp": prof.amp, "wave_k": prof.k,
		"env_u": Vector2(prof.env[0], prof.env[1]), "fin_u": FIN_U, "fin_amp": FIN_AMP, "cl_own_fill": 1.0, "cl_veil_bounce": 1.0, "cl_shadow": 0.6}
	if wing: values["cl_backlight"] = 1.0; values["through"] = THROUGH; values["paint"] = PAINT
	for k in values: skin.set_shader_parameter(k, values[k])
	for i in FILES.size():
		var scene: Node = (load(DIR % species + FILES[i]) as PackedScene).instantiate()
		var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mi := MeshInstance3D.new(); mi.name = "skin%d" % i; mi.mesh = src.mesh; mi.material_override = skin; mi.scale = Vector3.ONE * scale_k
		mi.extra_cull_margin = float(prof.amp) * LENGTH * 2.0      # the wave lifts tail and wing tips past the still mesh's box
		if i > 0: mi.visibility_range_begin = LOD_M[species][i - 1] * scale_k
		if i < FILES.size() - 1: mi.visibility_range_end = LOD_M[species][i] * scale_k
		add_child(mi)
		if i == 0:
			var m := src.mesh.surface_get_material(0) as BaseMaterial3D
			skin.set_shader_parameter("albedo_tex", m.albedo_texture)
			if m.normal_texture != null: skin.set_shader_parameter("normal_tex", m.normal_texture); skin.set_shader_parameter("normal_scale", 1.0)
			_build_hulls(src.get_meta("extras").alien_ocean.hulls)
		scene.free()
	for s in old_shape: s.free()      # the hulls are in: the one capsule goes
	_swim(t)

func _build_hulls(list: Array) -> void:
	for h in list:
		var pts := PackedVector3Array()
		for p in h.points: pts.append(Vector3(p[0], p[1], p[2]) * scale_k)
		var sh := ConvexPolygonShape3D.new(); sh.points = pts
		var cs := CollisionShape3D.new(); cs.shape = sh; add_child(cs)
		_hulls.append([cs, h])

## What of it stirs the water (blockout_rider.gd), measured on the skin's own hulls: the grey blocks are fatter than the animal, and what it stirs would stand off its skin.
func wet_parts() -> Array:
	if _hulls.is_empty() or prof.mode == "flap": return super.wet_parts()      # (a wing's strips fit it)
	if _wet.is_empty():
		for h in _hulls:
			var pts: PackedVector3Array = h[0].shape.points; var box := AABB(pts[0], Vector3.ZERO); for p in pts: box = box.expand(p)
			var c := box.get_center(); var a := c; var b := c; var r: float
			if h[1].part in ["pec", "fluke"]:      # from its root to its tip
				r = clampf(box.size.z * 0.12, 0.008 * LENGTH, 0.03 * LENGTH)
				var near := box.position.x if box.end.x > -box.position.x else box.end.x; var far := box.end.x if near == box.position.x else box.position.x
				a = _mean(pts, near, 0.25 * box.size.x); b = _mean(pts, far, 0.25 * box.size.x)
			else:
				r = 0.25 * (box.size.x + box.size.y) * (0.8 if h[1].u < 0.15 else 1.0); a.z = box.position.z + (0.9 * r if h[1].u < 0.15 else 0.0); b.z = box.end.z
			_wet.append([a, b, r])
	var f := global_transform; var o := []
	for i in _hulls.size(): var g: Transform3D = f * (_hulls[i][0] as Node3D).transform; o.append([g * (_wet[i][0] as Vector3), g * (_wet[i][1] as Vector3), _wet[i][2]])
	return o if _hulls.any(func(h): return h[1].part == "pec") else o + _wet_boxes()
var _wet := []
static func _mean(pts: PackedVector3Array, x: float, within: float) -> Vector3:
	var o := Vector3.ZERO; var n := 0
	for p in pts:
		if absf(p.x - x) <= within: o += p; n += 1
	return o / maxf(n, 1)

## The swim pose at time tt: phase to the skin, the same law to the hulls; the markers ride it as before (blockout_rider.gd).
func _swim(tt: float) -> void:
	super._swim(tt)
	if skin == null: return
	var ph := omega * tt
	skin.set_shader_parameter("phase", fposmod(ph, 2.0 * TAU))
	for h in _hulls:
		var d: Dictionary = h[1]; var u: float = d.u; var y: float; var pivot := Vector3.ZERO; var turn := Vector3.ZERO
		if d.part == "wing":
			var half := float(prof.span) * 0.5 * scale_k; var ax := absf(d.ax)
			y = Species.wing_disp(prof, ax, u, ph, half)
			pivot.x = float(d.ax) * half; turn.z = signf(d.ax) * atan((Species.wing_disp(prof, minf(1.0, ax + 0.05), u, ph, half) - y) / (0.05 * half))
		elif d.part == "pec":
			y = Species.body_disp(prof, FIN_U, ph, LENGTH).y
			pivot = Vector3(d.pivot[0], d.pivot[1], 0) * scale_k; turn.z = float(d.side) * atan(FIN_AMP / FIN_SPAN * sin(0.5 * ph - 1.2))
		else:
			var lag := 0.5 * pow(float(d.get("out", 0.0)), 2.0)      # the fluke tips trail their root (fish/giant.gdshader)
			y = Species.body_disp(prof, u, ph - lag, LENGTH).y
			pivot.z = (u - 0.5) * LENGTH; turn.x = -atan((Species.body_disp(prof, u + 0.02, ph - lag, LENGTH).y - y) / (0.02 * LENGTH))
		var b := Basis.from_euler(turn)
		h[0].transform = Transform3D(b, pivot + Vector3(0, y, 0) - b * pivot)
