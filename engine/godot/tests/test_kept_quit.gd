## Closing the game while pictures are still being pressed small (adapters/godot/kept.gd packed: the minutes after a very first start) is a clean end, not a crash. 2 Jan 2027, speed thread. Started by tests/run_quit_clean.sh QC3.
## Until then the engine aborted each time (the work was a lambda, freed with its script while it ran). The pictures are noise, made new each time; what a run before kept of them goes first. AO_FRAMES: how long it plays first
extends SceneTree
func _initialize() -> void:
	Kept.PACK = "later"
	for k in 6:
		var img := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, Crypto.new().generate_random_bytes(1024 * 1024 * 4)); img.generate_mipmaps()
		var path := "res://kept_quit_%d.png" % k; DirAccess.remove_absolute(Kept.file_of(path + "|bc7") + ".map"); Kept.packed(ImageTexture.create_from_image(img), path)
	for k in int(OS.get_environment("AO_FRAMES")) if OS.get_environment("AO_FRAMES") != "" else 3: await process_frame
	print("QC waiting ", Kept._todo.size(), " busy ", Kept._busy); quit()
