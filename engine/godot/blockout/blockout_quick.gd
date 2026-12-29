## Blockout quick sampler 0.1.0 (puzzle thread, 29 Dec 2026): the company's tool, tried in grey. Gary, 29 Dec: "so no invasive sampling? could be a gameplay feature. but a grey area"; "ok. lets do both."
## In reach of an animal of a "dwell" group that keeps to one place, the prompt offers a sample at once. It always works; the price is the animal's: it bolts, its mate with it, and from then on
## neither lets her near (couple.gd hurt()). One use. The thin line is a STAND-IN for the tool itself; what the tool looks like and where she wears it is open.
extends Node3D

const REACH := 2.3
var home = null; var species := ""; var label := ""; var what := "sample, taken"; var _line: MeshInstance3D; var _eye := Vector3.ZERO; var _shown := 0.0; var used := false

func setup(dwell) -> void: home = dwell; species = dwell.species; label = dwell.label; name = "Quick"
func _ready() -> void:
	add_to_group("sample_items"); top_level = true; _line = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.006; c.bottom_radius = 0.012; c.height = 1.0; c.radial_segments = 6; _line.mesh = c
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.96, 1.0); m.roughness = 0.4; _line.material_override = m; _line.visible = false; add_child(_line); SeaFloorMap.mark_mover(self)
func nearest():
	var best = null
	for f in home.mind.fish: if best == null or f.pos.distance_to(_eye) < best.pos.distance_to(_eye): best = f
	return best
func sample_target() -> Dictionary:
	var f = nearest(); return {"id": "sample:%s" % get_instance_id(), "pos": f.pos if f != null else Vector3(0, -900, 0), "verb": "Take a sample now", "range": 0.0 if used else REACH, "hold": 0.35}
## field_kit takes what is in this group and lets it go: here the tool fires instead, and goes when its line has been seen.
func take(eye: Vector3) -> void:
	used = true; remove_from_group("sample_items"); var f = nearest(); var a := eye + Vector3.DOWN * 0.35; var d: Vector3 = f.pos - a; _line.visible = true; _shown = 0.22
	var y := d.normalized(); var x := y.cross(Vector3.UP).normalized(); _line.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), a + d * 0.5); home.mind.hurt(f.i)
func plug_tick(dt: float, services) -> void:
	var g = home._game; _eye = g.girl.eye_point() if g != null else services.actors.player().pos
	if _shown > 0.0: _shown -= dt; if _shown <= 0.0: _line.visible = false
