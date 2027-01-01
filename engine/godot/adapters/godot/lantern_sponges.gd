## Lantern sponges 0.1.0 (dark hallway key frame, 23 Dec): the lamps of the cave. A grove shines by itself and lights what stands round it.
## Three grown shapes (creatures/cave/cave_life.py), three detail levels each; one material for all, so a whole grove is a handful of draw calls.
## They carry the day's light down their glass: `lit` follows `daylight` (0 night .. 1 noon) slowly, stays a while after dusk and never goes out all the way.
## A lamp for every grove, not for every sponge: call grove() once per group.
## Use: var l := LanternSponges.new(); add_child(l); l.add(Transform3D(...)); ...; l.grove(middle, reach); each game tick l.tick(dt)
class_name LanternSponges
extends Node3D

const DIR := "res://assets/creatures/lantern_sponge/"
const SHAPES := ["a", "b", "c"]
const LOD_M := [2.6, 9.0]            # m at size 1 where each finer level hands over
const FAR := 45.0
const LAMP := Color(1.0, 0.68, 0.30)
const LUMENS := 2.8                  # what one grown sponge gives, in exposed units as its glow is: pi x its brightness x its lit side (0.27 m2). Its brightness is
                                     # 3.3: a lamp that lights the sand a step away as the dark hallway key frame shows. Its body is drawn at half of that
                                     # (glow 1.7 in the shader), since the picture's curve would turn it from gold to white
                                     # Divided by the exposure of the moment, so the body and the light it throws keep together, by day and in the dark
const STORE_S := 900.0               # s its stored light lasts: it glows on long after dusk
const LEAST := 0.22                  # and this much is left at the end of the night

var daylight := 1.0
var lit := 1.0
var count := 0
var skin: ShaderMaterial
var _lamps: Array = []               # [the lamp, lumens when full]
var _waiting := 0.0
var _exposed := 0.0
static var _meshes := {}
static var _hulls := {}

static func available() -> bool: return ResourceLoader.exists(DIR + "a.glb")

static func _load(shape: String) -> void:
	if _meshes.has(shape): return
	var m := []
	for i in 3:
		var scene: Node = (load(DIR + shape + ("" if i == 0 else "_LOD%d" % i) + ".glb") as PackedScene).instantiate(); var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]; m.append(src.mesh)
		if i == 0: _hulls[shape] = src.get_meta("extras").alien_ocean.hulls
		scene.free()
	_meshes[shape] = m

func _init() -> void:
	skin = ShaderMaterial.new(); skin.shader = preload("res://look/lantern_sponge.gdshader")

## Stands one up. at: its foot; its scale = its size (0.5 to 1.5 of 60 cm). shape -1 = by turns.
func add(at: Transform3D, shape := -1) -> void:
	var s: String = SHAPES[(count if shape < 0 else shape) % 3]; _load(s); var k := at.basis.get_scale().y; count += 1; _waiting += k * k
	for i in 3:
		var mi := MeshInstance3D.new(); mi.mesh = _meshes[s][i]; mi.material_override = skin; mi.transform = at; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # a lamp throws no shadow of its own glass
		if i > 0: mi.visibility_range_begin = LOD_M[i - 1] * k
		mi.visibility_range_end = (LOD_M[i] if i < 2 else FAR) * k
		add_child(mi)
	var b := StaticBody3D.new(); b.collision_layer = 1; b.transform = at.orthonormalized(); add_child(b)
	for h in _hulls[s]:
		var pts := PackedVector3Array()
		for p in h.points: pts.append(Vector3(p[0], p[1], p[2]) * k)
		var sh := ConvexPolygonShape3D.new(); sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs)

## The lamp for all sponges added since the last call: at their middle, reaching `reach` metres.
func grove(middle: Vector3, reach := 3.5, shadows := false) -> Node3D:
	var o: Node3D = OmniLight3D.new() if shadows else RoundLamp.new(); o.position = middle; o.light_color = LAMP; o.omni_range = reach; o.omni_attenuation = 1.6; if shadows: o.shadow_enabled = true
	o.light_specular = 0.2; o.light_size = 0.12
	_lamps.append([o, LUMENS * _waiting]); _waiting = 0.0; add_child(o); _shine(); return o

func tick(dt: float) -> void:
	var aim := lerpf(LEAST, 1.0, clampf(daylight, 0.0, 1.0)); var was := lit
	lit = lit + (aim - lit) * (1.0 - exp(-dt / (STORE_S if aim < lit else STORE_S * 0.25)))      # fills in the morning faster than it runs out
	if absf(lit - was) > 1e-6 or absf(WorldRoot.live_exposure - _exposed) > 0.01 * _exposed: _shine()

func _shine() -> void:
	skin.set_shader_parameter("lit", lit); _exposed = maxf(WorldRoot.live_exposure, 1e-12)
	for l in _lamps: l[0].light_intensity_lumens = l[1] * lit / _exposed
