## The test level scene's root (scenes/test_level.tscn): a TestLevel plus its debug panel.
extends Node

const BodyLen := preload("res://core/m04_body/body_lengths.gd")

func _ready() -> void:
	BodyLen.choose("girl")      # the finished girl (AO_GIRL_BODY=standin: the grey one)
	var lvl := TestLevel.new(); add_child(lvl)
	while not lvl.ready_done: await get_tree().process_frame
	if DisplayServer.get_name() == "headless": return
	if OS.get_environment("AO_BENCH") == "1":           # run_benchmark.command: measure, save, quit
		await get_tree().create_timer(3.0).timeout
		await lvl.run_bench()
		get_tree().quit()
		return
	var panel = preload("res://adapters/godot/test_level/debug_panel.gd").new()
	panel.level = lvl; add_child(panel)
	lvl.ui.test_tools = func(): panel.set_open(true)        # pause menu (Options) -> Test tools opens this panel
	lvl.ui.report_fn = panel.report
	lvl.ui.graphics_get = func(): return lvl.preset
	lvl.ui.graphics_set = func(n): lvl.set_preset(n)
