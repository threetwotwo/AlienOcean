## Blockout night 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/night.gd in plain shapes: the sleepers, the bubble
## each of them spins from its mouth to its tail, and the light that the eel, a fleeing fish and she stir up in the dark water.
extends Node3D

const LivesNode := preload("res://blockout/blockout_lives.gd")
const DARK := 60.0                       # lux on the sea: above this no eye would see the stirred light (as blockout_shift.gd)
var L
var stir = preload("res://blockout/blockout_stir.gd").new()
var skins := {}
var bubbles := {}

func setup(lives, _owner) -> void: L = lives

func _ready() -> void:
	name = "Night"; add_child(stir)
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 20; ball.rings = 10
	for a in L.night.sleepers:
		var s := LivesNode.LifeSkin.new(); var look: Dictionary = LivesNode.LOOK.parrotfish
		s.setup(a, look if not L.night.bare(a) else {"base": Color(0.42, 0.34, 0.30), "pale": Color(0.42, 0.34, 0.30)}); add_child(s); s.name = "Life_" + a.id; skins[a] = s
		if L.night.bare(a): continue
		var m := MeshInstance3D.new(); m.mesh = ball; m.top_level = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_bubble_bed.gdshader"); mat.render_priority = 2; m.material_override = mat; add_child(m); bubbles[a] = m

func tick(dt: float, services) -> void:
	stir.tick(dt)
	if float(services.world_root.state.get("total", 1e4)) > DARK: return
	for a in L.animals:
		if a.sp == "moray" and a.state != "rest": for k in 4: stir.stir(a.body.back(0.4 * k), a.body.vel, 0.07, dt)
	for a in L.night.sleepers:
		if a.state == "flee": stir.stir(a.body.pos, a.body.vel, 0.09, dt)
	var g = services.actors.player()
	if g != null: for k in 5: stir.stir(g.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, g.vel, 0.22, dt)

func _process(dt: float) -> void:
	var eye: Vector3 = L.stage.eye
	for a in skins:
		if a.state == "flee" or (Engine.get_process_frames() + skins[a].get_index()) % 4 == 0 and a.body.pos.distance_to(eye) < 22.0: skins[a].draw(dt * (1.0 if a.state == "flee" else 4.0))      # a sleeper hardly moves
		if bubbles.has(a):
			var m: MeshInstance3D = bubbles[a]; var c: float = L.night.cocoon(a); m.visible = c > 0.02 and a.state == "sleep"
			if m.visible:
				m.global_transform = Transform3D(Basis.looking_at(a.body.fwd(), Vector3.UP).scaled_local(Vector3(0.27, 0.29, 0.62) * (1.0 + 0.015 * sin(L.t * 1.1 + a.wait))), a.body.pos - a.body.fwd() * a.p.len_m * 0.12)
				(m.material_override as ShaderMaterial).set_shader_parameter("done", c)
