## Comb jelly 0.1.0 (dark hallway key frame, 23 Dec): drifts mouth down through the dark, a slow turn that sends the rainbow round its rows. Touch it and it lights up and moves off.
## Shape, detail levels and hull: creatures/cave/cave_life.py. Look: fish/comb_jelly.gdshader. The way it goes is a sum of slow swings, so it is the same at any tick rate.
## Use: var j := CombJelly.new(); j.home = ...; add_child(j); each game tick j.step(dt). touch_fn as SoftLife's: () -> Array of [a: Vector3, b: Vector3, radius].
class_name CombJelly
extends Node3D

const DIR := "res://assets/creatures/comb_jelly/"
const LOD_M := [1.3, 4.0]            # m where each finer level hands over
const FAR := 22.0
const LENGTH := 0.18
const HZ := 5.0                      # waves a second at rest (measured 2 to 28, J Exp Biol 183:149)
const HZ_FLEE := 14.0
const GLOW_S := 1.6                  # s its own light takes to fade to a third
const CALM_S := 3.0
const REACH := 0.05                  # m from its skin at which it feels a hand
static var _meshes: Array = []
static var _hull: PackedVector3Array

var home := Vector3.ZERO
var roam := 0.5                      # m round its home
var seed_ := 0.0
var size := 1.0                      # 1 = 18 cm; they grow from 8 to 25 cm
var touch_fn := Callable()
var paused := false
var age := 0.0
var beat := 0.0
var glow := 0.0
var fear := 0.0                      # 1 = just touched
var away := Vector3.ZERO             # m it has moved off
var _flee := Vector3.ZERO
var body: AnimatableBody3D
var _skins: Array = []

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
static func _load() -> void:
	if not _meshes.is_empty(): return
	for i in 3:
		var scene: Node = (load(DIR + "body" + ("" if i == 0 else "_LOD%d" % i) + ".glb") as PackedScene).instantiate(); var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]; _meshes.append(src.mesh)
		if i == 0:
			for p in src.get_meta("extras").alien_ocean.hulls[0].points: _hull.append(Vector3(p[0], p[1], p[2]))
		scene.free()

func _ready() -> void:
	SeaFloorMap.mark_mover(self)
	_load(); var m := ShaderMaterial.new(); m.shader = preload("res://fish/comb_jelly.gdshader"); m.render_priority = 2      # after the water's own pass
	for i in 3:
		var mi := MeshInstance3D.new(); mi.mesh = _meshes[i]; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.scale = Vector3.ONE * size
		if i > 0: mi.visibility_range_begin = LOD_M[i - 1] * size
		mi.visibility_range_end = (LOD_M[i] if i < 2 else FAR) * size; add_child(mi); _skins.append(mi)
	body = AnimatableBody3D.new(); body.sync_to_physics = false; var sh := ConvexPolygonShape3D.new(); var pts := PackedVector3Array()
	for p in _hull: pts.append(p * size)
	sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; body.add_child(cs); add_child(body); _pose()

func _physics_process(dt: float) -> void:
	if not paused: step(dt)

func _way(at_s: float) -> Vector3:      # where it drifts, round its home: one to two centimetres a second
	var s := seed_ * 7.3; var t := at_s * 0.3; return Vector3(sin(t * 0.071 + s) + 0.4 * sin(t * 0.173 + 2.1 * s), 0.7 * sin(t * 0.053 + 1.7 * s) + 0.3 * sin(t * 0.139 + s), sin(t * 0.061 + 3.1 * s) + 0.4 * sin(t * 0.151 + 0.7 * s)) * roam / 1.4

func touched(from: Vector3) -> void:
	fear = 1.0; glow = 1.0; _flee = (global_position - from).normalized() if global_position.distance_to(from) > 1e-4 else Vector3.UP

func step(dt: float) -> void:
	if touch_fn.is_valid():
		for b in touch_fn.call():
			var near := Geometry3D.get_closest_point_to_segment(global_position, b[0], b[1])
			if near.distance_to(global_position) < b[2] + 0.34 * LENGTH * size + REACH: touched(near); break
	var k := exp(-dt / CALM_S); beat += HZ * dt + (HZ_FLEE - HZ) * fear * CALM_S * (1.0 - k)      # the exact sums over the tick, so the tick rate does not matter
	away += _flee * 0.06 * fear * CALM_S * (1.0 - k); away *= exp(-dt / 40.0); fear *= k; glow *= exp(-dt / GLOW_S); age += dt; _pose()

func _pose() -> void:
	var at := home + _way(age) + away; var v := (_way(age + 0.5) - _way(age - 0.5)) + _flee * 0.04 * fear
	var up := (Vector3.UP * 0.018 - v).normalized(); var side := up.cross(Vector3.FORWARD).normalized(); var turn := age * 0.10 + seed_ * 2.0      # its mouth goes first, and it hangs
	var b := Basis(side, up, side.cross(up)) * Basis(Vector3.UP, turn)
	if is_inside_tree(): global_transform = Transform3D(b, at)
	else: transform = Transform3D(b, at)
	for s in _skins: s.set_instance_shader_parameter("beat", fposmod(beat, 1000.0)); s.set_instance_shader_parameter("glow", glow)
