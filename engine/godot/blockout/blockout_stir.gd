## Blockout stirred light 0.2.0 (blockout kit, ecosystem thread, 22 Dec 2026): in the dark the water glows for a moment where something moves through
## it (plankton; real, research/bioluminescence report No. 21). Whoever moves fast draws a line of light, whoever hangs still is dark: a fish on its
## way out of a cave, and she as well. Give it each mover every tick with stir(); it only writes a flash when one is made, the shader fades it.
## Our guesses: STRENGTH (what a fish's wake gives in all, the single flash is brighter), how many flashes a metre.
extends MultiMeshInstance3D

const MOST := 2400
const STRENGTH := 9.0                # cd/m2
const FADE := 0.30                   # s
const FROM_V := 0.25                 # m/s: slower water does not set them off (0.24 Pa of shear)
const SMALL := 0.07                  # m, half-width
const PER_M := 14.0                  # flashes along one metre of way at full strength
var now := 0.0
## Per slot: when its flash is over. A new one takes the first slot that is free, and only the slots up to the last living one are drawn: all 2,400 (288,000 triangles) went through
## every picture of the calm garden, at noon too, for a few dozen living ones (26 Dec 2026)
var _end := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var made := 0

func _init() -> void:
	name = "StirredLight"; top_level = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rng.seed = 9
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 10; s.rings = 5
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true; multimesh.mesh = s; multimesh.instance_count = MOST; multimesh.visible_instance_count = 0; _end.resize(MOST); _end.fill(-1.0); visible = false
	layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1) | 1 << (SeaMirror.MIRROR_LAYER - 1)      # for the eye and the mirror: a flash is nothing of the sea floor's
	for i in MOST: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-3), Vector3(0, -900, 0))); multimesh.set_instance_custom_data(i, Color(-99, 0, 0.1, 0))
	var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_stir.gdshader"); m.render_priority = 2; material_override = m
	custom_aabb = AABB(Vector3(-500, -200, -500), Vector3(1000, 400, 1000))

func tick(dt: float) -> void:
	if now == 0.0 and multimesh.visible_instance_count == 0: return      # by day nothing glows
	now += dt; (material_override as ShaderMaterial).set_shader_parameter("now", now)
	var n := multimesh.visible_instance_count
	while n > 0 and _end[n - 1] < now: n -= 1
	if n != multimesh.visible_instance_count: multimesh.visible_instance_count = n; visible = n > 0
	if n == 0: now = 0.0      # (the slots keep the moment in half precision: after a quarter of an hour its steps were half a second)

## Something of half-width r passes p at v for dt. What is smaller than SMALL sets off smaller and fainter flashes, or a fish of ten centimetres carries lamps.
## Where the game's own plankton lives (adapters/godot/plankton.gd) it takes the stirring over and no ball is made: these were its stand-in, and beside it, under a star night's wide open eye, they stood round her
## as blunt white eggs (Gary, 30 Dec: "white orbs when she swims")
func stir(p: Vector3, v: Vector3, r: float, dt: float) -> void:
	if Plankton.lives(): Plankton.live.tell(p, v, r); return
	var sp := v.length()
	if sp < FROM_V: return
	var k := clampf((sp - FROM_V) / 1.0, 0.0, 1.6)
	if _rng.randf() > sp * dt * PER_M * (0.4 + k): return
	var few := minf(1.0, r / SMALL); var side := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * r * _rng.randf_range(0.5, 1.1)
	var i := 0; var n := multimesh.visible_instance_count; var fade := FADE * _rng.randf_range(0.7, 1.8)
	while i < n and _end[i] >= now: i += 1
	if i == MOST: return
	if i == n: multimesh.visible_instance_count = n + 1; visible = true
	_end[i] = now + 5.0 * fade      # (blockout_stir.gdshader: spent after 5 x its fading)
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.02, 0.045) * few), p + side - v / sp * r * _rng.randf_range(0.0, 2.0)))
	multimesh.set_instance_custom_data(i, Color(now, STRENGTH * few * (0.35 + k) * _rng.randf_range(0.4, 1.6), fade, _rng.randf()))
	made += 1

## She: five places round her. The game's plankton knows her limbs itself
func stir_her(p: Vector3, v: Vector3, dt: float) -> void:
	if Plankton.lives(): return
	for k in 5: stir(p + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, v, 0.22, dt)
