## Blockout sampler 0.2.0 (thread "Build filming and sampling the animals", 29 Dec 2026; 0.1.0 blockout_quick.gd by the puzzle thread): what the company asks of her, tried in grey on a pair of fish ("dwell", mind "couple").
## Gary, 29 Dec: "so no invasive sampling? could be a gameplay feature. but a grey area"; "might also be asked to capture the animal"; can she refuse? "yes."; "ok. lets do both."
##   quick     hold the button for a moment: it always works. The price is the animal's: both bolt, and for the rest of her visit neither lets her near or can be filmed (couple.gd hurt())
##   capture   as long as she holds the button a clear ball is shut round one of them and its mate comes to it. Held to the end it is hers. Let go before that and the ball opens: refusing is letting go
## The line and the ball are STAND-INS for the tools; how they look and where she wears them is open. Haven's tank is not built (Gary: "we will revisit that").
extends Node3D

const REACH := {"quick": 2.3, "capture": 2.4}
const HOLD := {"quick": 0.9, "capture": 5.0}
const SHUTS := 0.09                    # share of the hold after which the ball is round it
const BALL := preload("res://core/m35_lives/couple.gd").BALL
var home = null; var mode := "quick"; var species := ""; var label := ""; var what := ""; var events: Array = []      # [what]
var watch := 0.0      # s she still looks through her own eyes at what she did: with the view behind her head she would not see it
var used := false; var kept := false; var who := -1
var _line: MeshInstance3D; var _ball: MeshInstance3D; var _eye := Vector3.ZERO; var _shown := 0.0; var _open := 0.0; var _was := 0.0; var _look := Vector3.FORWARD

func setup(dwell, mode_: String) -> void: home = dwell; mode = mode_; species = dwell.species; label = dwell.label; what = "sample, cut from it" if mode == "quick" else "the living animal"; name = "Sampler"
func _ready() -> void:
	add_to_group("sample_items"); add_to_group("hand_tools"); add_to_group("sees"); top_level = true; SeaFloorMap.mark_mover(self)
	var c := CylinderMesh.new(); c.top_radius = 0.006; c.bottom_radius = 0.012; c.height = 1.0; c.radial_segments = 6; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.96, 1.0); m.roughness = 0.4; _line = _mesh(c, m)
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 32; s.rings = 16; var g := ShaderMaterial.new(); g.shader = preload("res://blockout/blockout_ball.gdshader"); g.render_priority = 3; _ball = _mesh(s, g)
func _mesh(me: Mesh, ma: Material) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = me; i.material_override = ma; i.visible = false; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); return i

func nearest():
	var best = null
	for f in home.mind.fish: if not home.mind.away(f) and (best == null or f.pos.distance_to(_eye) < best.pos.distance_to(_eye)): best = f
	return best
func sample_target() -> Dictionary:
	var f = home.mind.fish[who] if who >= 0 else null if used or _open > 0.0 else nearest()
	return {"id": "sample:%s" % get_instance_id(), "pos": f.pos if f != null else Vector3(0, -900, 0), "verb": "Let go to set it free" if who >= 0 else {"quick": "Take a sample now", "capture": "Take it along"}[mode], "range": 0.0 if f == null else REACH[mode] * (1.6 if who >= 0 else 1.0), "hold": HOLD[mode]}

## how far she has held the button on this, told by field_kit every step
func held(k: float) -> void:
	if mode != "capture" or kept: _was = k; return
	if who < 0 and k > SHUTS and k > _was:
		var f = nearest(); if f != null: who = f.i; home.mind.hold(who); events.append("shut")
	elif who >= 0 and k < _was: home.mind.open(); _open = 0.5; who = -1; watch = 3.2; events.append("set free")
	_was = k

## field_kit takes what is in this group and lets it go: here the tool does its work instead
func take(eye: Vector3) -> void:
	used = true; remove_from_group("sample_items")
	if mode == "capture": kept = true; watch = 3.0; events.append("kept"); return
	var f = nearest(); var a := eye + Vector3.DOWN * 0.35; var d: Vector3 = f.pos - a; _line.visible = true; _shown = 0.45; watch = 3.2; events.append("cut")
	var y := d.normalized(); var x := y.cross(Vector3.UP).normalized(); _line.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), a + d * 0.5); home.mind.hurt(f.i)

## The one left behind, once, when she has gone on with its mate and hangs still: it stands where it lost it.
var _alone := 7.0      # s of it
func see_at() -> Vector3:
	if not kept or _alone <= 0.0 or not home.mind.left(): return Vector3.INF
	var p: Vector3 = home.mind.fish[1 - who].pos; if _look.dot((p - _eye).normalized()) < 0.64: return Vector3.INF
	_alone -= 1.0 / 60.0; return p
func plug_tick(dt: float, services) -> void:
	var g = home._game; _eye = g.girl.eye_point() if g != null else services.actors.player().pos
	if g != null and g.cam != null: _look = -g.cam.global_transform.basis.z
	if _shown > 0.0: _shown -= dt; if _shown <= 0.0: _line.visible = false
	_open = maxf(_open - dt, 0.0); watch = maxf(watch - dt, 0.0)
	if who >= 0:      # it is drawn slowly to her; once it is hers it rides at her side
		var l := Vector3(_look.x, 0, _look.z).normalized(); var side := l.cross(Vector3.UP); home.mind.held_at = _eye + l * 1.15 + Vector3.DOWN * 0.05 if not kept else _eye + l * 0.75 + side * 0.62 + Vector3.DOWN * 0.22
func _process(_d: float) -> void:
	_ball.visible = who >= 0 or _open > 0.0
	if not _ball.visible: return
	if who >= 0: _ball.global_position = home.mind.fish[who].pos
	_ball.scale = Vector3.ONE * BALL * (lerpf(1.0, 2.2, 1.0 - _open / 0.5) if who < 0 else 1.0); (_ball.material_override as ShaderMaterial).set_shader_parameter("k", _open / 0.5 if who < 0 else 1.0)
