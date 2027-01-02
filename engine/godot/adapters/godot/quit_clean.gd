## Quit clean 0.1.0 (speed thread, 29 Dec 2026): the game waits for the engine's background work before it closes. Without it Godot 4.7 can fall asleep for good at quit ("ALL GREEN", then three hours of nothing, nightly of
## 29 Dec): WorkerThreadPool.exit_languages_threads wakes every worker once and waits until each has seen both queues empty; a worker that wakes while low-priority work still waits in line (drawing programs being
## translated) goes back to sleep, and nobody wakes it when the line is empty (core/object/worker_thread_pool.cpp, _handle_runlevel). So a last piece of low-priority work is put at the end of the line and waited for:
## the engine would have waited for the same work anyway. An autoload, so that every way to start (game, tools, tests) has it; its _exit_tree comes after the last picture.
extends Node
func _exit_tree() -> void:
	if OS.get_environment("AO_QUIT_CLEAN") == "0": return
	Kept.stop()      # the picture being packed is finished first
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(_last, false, "last in line"))
static func _last() -> void: pass
