## The enclosed-water switch (look/water_box.gdshaderinc; 60 fps thread, 22 Dec 2026): the lagoon's shaders compile without
## the aquarium's code, and the first tank turns it on in shaders that are already loaded and drawn.
## A quad paints w_box_level's answer at a point 0.5 m under a tank's surface: green = inside a tank, red = no tank.
##   WB1  no tank yet: red, and the box code is not in the shader (AO_WATER_BOX undefined)
##   WB2  a WaterVolume enters: the same material, not touched, turns green within 10 frames
##   WB3  the tank leaves: red again (the code stays, its slot is empty)
## Needs a drawing renderer: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_water_box.gd
extends SceneTree

var bad := 0
func _check(id: String, ok: bool, what: String) -> void:
	print("%s %s %s" % ["PASS" if ok else "FAIL", id, what])
	if not ok: bad += 1

func _colour() -> Color:
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_pixel(root.size.x / 2, root.size.y / 2)

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	root.size = Vector2i(160, 90)
	WorldRoot.declare_globals()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
void fragment() {
	float def = 0.0;
#ifdef AO_WATER_BOX
	def = 1.0;
#endif
	ALBEDO = w_box_level(vec3(0.0, 100.0, 0.0)) > 0.0 ? vec3(0.0, 1.0, def) : vec3(1.0, 0.0, def);
}"""
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(4, 4); mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = sh; mi.material_override = m
	root.add_child(mi)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 0, 1); cam.make_current()
	var c := await _colour()
	_check("WB1", c.r > 0.5 and c.g < 0.5 and c.b < 0.5, "no tank: outside, box code left out %s" % c)
	var w := WaterVolume.new(); w.size = Vector3(4, 2, 4); w.position = Vector3(0, 99.5, 0)   # surface at y 100.5
	root.add_child(w)
	c = await _colour()
	_check("WB2", c.g > 0.5 and c.r < 0.5 and c.b > 0.5, "a tank enters: the loaded shader sees it %s" % c)
	w.queue_free()
	c = await _colour()
	_check("WB3", c.r > 0.5 and c.g < 0.5, "the tank leaves: outside again %s" % c)
	print("WATER_BOX %s" % ("green" if bad == 0 else "RED %d" % bad))
	quit(1 if bad else 0)
