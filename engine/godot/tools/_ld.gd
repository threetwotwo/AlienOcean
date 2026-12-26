extends SceneTree
func _initialize(): _go.call_deferred()
func _go():
	for b in [true, false, true, false]:
		ReefCell.behind = b; var pl := ScenePlace.new(); root.add_child(pl); pl.setup("res://sandboxes/calm_garden/scene.json", [], 0.0); print("LOAD behind ", b, " ", pl.stats.get("ms", -1)); pl.free()
	quit()
