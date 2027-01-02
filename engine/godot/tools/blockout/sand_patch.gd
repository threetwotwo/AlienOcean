## Sand patch (2 Jan 2027, ecosystem thread): the height of a place's sand as bodies meet it, so that something can be laid on it (tools/blockout/nest_dish.py).
## Run: godot --headless --path . --script res://tools/blockout/sand_patch.gd -- RECORD x y half step OUT.json     level metres; heights in metres over the sea, rows from south to north
extends SceneTree
var g: GameRoot; var m: KitPlay; var n := 0; var u := OS.get_cmdline_user_args()
func _initialize() -> void: m = KitPlay.new(); m.g = KitPlay.make_game(u[0]); g = m.g; root.add_child.call_deferred(m)
func _physics_process(_d: float) -> bool:
	if not g.ready_done: return false
	n += 1
	if n < 10: return false
	var x := float(u[1]); var y := float(u[2]); var half := float(u[3]); var step := float(u[4]); var k := int(round(2.0 * half / step)) + 1; var h := []; var other := {}; var sp := root.get_world_3d().direct_space_state; var y0: float = LagoonWaterField.SURFACE_Y
	for j in k:
		for i in k:
			var a := Vector3(x - half + i * step, y0 - 1.0, -(y - half + j * step)); var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 40.0, 1)); h.append(snappedf(hit.position.y - y0, 0.001) if hit else null)
			if hit: var who := String(hit.collider.get_parent().name) + "/" + String(hit.collider.name); other[who] = other.get(who, 0) + 1
	FileAccess.open(u[5], FileAccess.WRITE).store_string(JSON.stringify({"x": x, "y": y, "half": half, "step": step, "k": k, "h": h})); print("SAND PATCH ", k, " x ", k, " lies on ", other); return true
