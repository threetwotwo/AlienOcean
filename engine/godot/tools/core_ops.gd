## Part of tools/core_ops.py: has Godot read each changed script and says what it finds wrong in it (the probes' types).
extends SceneTree

class Log extends Logger:
	func _log_error(_function: String, _file: String, line: int, code: String, _why: String, _editor: bool, _type: int, _back: Array) -> void: print("LOG ", line, " ", code)

func _initialize() -> void:
	OS.add_logger(Log.new()); for k in ["inference_on_variant", "shadowed_variable", "unused_variable"]: ProjectSettings.set_setting("debug/gdscript/warnings/" + k, 0)
	for p in JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])):
		print("FILE ", p[0]); var s := GDScript.new(); s.source_code = FileAccess.get_file_as_string(p[1]); s.reload()
	quit()
