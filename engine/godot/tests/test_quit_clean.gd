## Does the game close while background work still waits in line? (adapters/godot/quit_clean.gd; speed thread, 29 Dec 2026). Leaves 40 short pieces of low-priority work behind and quits; the shell looks at the clock.
## tests/run_quit_clean.sh: QC1 it is gone within ten seconds, three times; QC2 with AO_QUIT_CLEAN=0 (the planted fault) it is not. Headless, half a minute.
extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	for i in 40: WorkerThreadPool.add_group_task(_work, 1, 1, false, "left behind")      # (groups clear up after themselves, as the engine's own pieces do; a single piece nobody asks after crashes at quit)
	print("QUIT now"); quit()
static func _work(_i: int) -> void: OS.delay_msec(20)
