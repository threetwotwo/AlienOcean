## Fish lamp falloff check (fish thread, 18 Dec 2026; fault found by the aquarium thread).
## look/creature_light.gdshaderinc light() softened every light's ATTENUATION by cl_shadow (styles 0.25), but for an omni / spot
## light ATTENUATION is also the distance falloff and the cone, so a lamp near the end of its range lit fish almost at full strength.
## The fish shader (cl_shadow 0.25) on a sphere: frame A with no local light, frame B with an omni 7.6 m away (range 8, energy 0.5).
## Mean green change A -> B: old code 0.0063, root fix 0.0009. PASS: mean change <= 0.002.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_fish_lamp_falloff.gd  (needs a GPU path, not --headless)
extends SceneTree

const PASS_MEAN := 0.002
var n := 0
var o: OmniLight3D
var a: Image

func _initialize() -> void:
	var r := Node3D.new(); root.add_child(r)
	var m := MeshInstance3D.new(); m.mesh = SphereMesh.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://fish/creature_school.gdshader"); sm.set_shader_parameter("cl_shadow", 0.25)
	m.material_override = sm; r.add_child(m)
	var c := Camera3D.new(); c.position = Vector3(0, 0, 3); r.add_child(c)
	o = OmniLight3D.new(); o.position = Vector3(7.6, 0, 0); o.omni_range = 8.0; o.light_energy = 0.5; o.visible = false; r.add_child(o)

func _process(_d: float) -> bool:
	n += 1
	if n == 8:
		a = root.get_texture().get_image(); o.visible = true
	if n == 16:
		var b := root.get_texture().get_image(); var s := 0.0; var cnt := 0
		for y in range(0, a.get_height(), 4):
			for x in range(0, a.get_width(), 4):
				s += abs(a.get_pixel(x, y).g - b.get_pixel(x, y).g); cnt += 1
		var mean := s / cnt
		print("FISH_LAMP_FALLOFF mean change %.5f (pass <= %.3f): %s" % [mean, PASS_MEAN, "PASS" if mean <= PASS_MEAN else "FAIL"])
		quit(0 if mean <= PASS_MEAN else 1)
	return false
