## Whom the sand's bake reaches (adapters/godot/sand_bake.gd), headless. The built floor lies in a COPY of the level's ground material (LayeredFloor.with_lag):
## from PR 501 to 23 Dec 2026 the bake went to the original only, and every fragment of the lagoon's sand hashed its noise itself (12 to 18 ms on the Mac).
##   SB1 grounds() finds the ground material and its copy, each once, and nothing else
##   SB2 after apply() both read the bake, and set_sand_bake's switch reaches both
##   SB3 the lagoon's own floor pack is of the kind that copies (else this test guards nothing)
##   godot --headless --path . --script res://tests/test_sand_bake.gd [-- --fault]      --fault hands it to the original only, as then: SB2 must fail
extends SceneTree

var bad := 0

func _ok(id: String, ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", id, " ", what); if not ok: bad += 1

func _initialize() -> void:
	var lagoon := Node3D.new(); root.add_child(lagoon); var ground := ShaderMaterial.new(); ground.shader = load("res://look/ground_surface.gdshader")
	var copy := LayeredFloor.with_lag(ground); var other := ShaderMaterial.new(); other.shader = load("res://look/seabed_surface.gdshader")
	for m in [ground, copy, copy, other]:
		var mi := MeshInstance3D.new(); mi.mesh = PlaneMesh.new(); mi.set_surface_override_material(0, m); lagoon.add_child(mi)
	var got := SandBake.grounds(lagoon, ground.shader)
	_ok("SB1", got.size() == 2 and ground in got and copy in got, "%d materials of the ground's shader in a floor with a copy" % got.size())
	if "--fault" in OS.get_cmdline_user_args(): got = [ground]
	var b := SandBake.new(); b.box = Vector4(-10, -10, 20, 20); b.px = Vector2(64, 64)
	for m in got: b.apply(m)
	var on: Array = [ground, copy].map(func(m): return m.get_shader_parameter("sand_on")); _ok("SB2", on == [1.0, 1.0], "sand_on: the original %s, the built floor's copy %s" % on)
	var st := DressCell.load_manifest("res://assets/world/lagoon_floor/floor.json"); var made := LayeredFloor.ground_of(st, ground)
	_ok("SB3", made != ground and made.shader == ground.shader, "the lagoon's built floor lies in a copy of the ground's material")
	print("SAND_BAKE ", "ALL GREEN" if bad == 0 else "FAILURES"); quit(1 if bad else 0)
