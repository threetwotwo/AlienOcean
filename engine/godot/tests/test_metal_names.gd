## Does a compute program name one of its functions as Apple's Metal names one of its own types? The cloud's driver takes it, the Mac refuses the whole program and the game goes on without it: the storm's spray (look/spray_parcels.glsl, "level") was never
## seen on the Mac from 30 Dec 2026 to 1 Jan 2027 (run 13's log: "reference to 'level' is ambiguous"). Takes a second.
##   godot --headless --path . -s res://tests/test_metal_names.gd
extends SceneTree
const THEIRS := ["level", "bias", "gradient2d", "gradient3d", "gradientcube", "min_lod_clamp", "sampler", "array", "array_ref", "vec", "matrix", "coord", "filter", "mag_filter", "min_filter", "mip_filter", "address", "s_address", "t_address", "r_address", "compare_func", "border_color", "max_anisotropy", "lod_clamp",
	"access", "component", "mem_flags", "memory_order", "thread_scope", "atomic", "mesh", "primitive", "visible_function_table", "interpolant", "interpolation", "uniform", "half", "half2", "half3", "half4", "ushort", "uchar", "size_t", "texture2d", "texture3d", "texture2d_array", "depth2d", "packed_float3",
	"kernel", "device", "constant", "thread", "threadgroup", "stage_in", "simd", "quad", "fast", "precise", "intersector", "ray_data", "command_buffer", "render_command", "patch_control_point", "imageblock", "tensor", "metal", "raytracing"]
func _initialize() -> void:
	var fn := RegEx.create_from_string("(?m)^\\s*(?:[a-zA-Z_]\\w*)\\s+([a-zA-Z_]\\w*)\\s*\\([^;{]*\\)\\s*\\{"); var say := RegEx.create_from_string("//[^\\n]*"); var bad := []; var files := 0; var names := 0
	for dir: String in ["res://look", "res://adapters/godot", "res://tools", "res://tests"]:
		for f: String in _all(dir):
			files += 1; var t := say.sub(FileAccess.get_file_as_string(f), "", true)
			for m in fn.search_all(t): names += 1; if THEIRS.has(m.get_string(1)): bad.append("%s: %s()" % [f, m.get_string(1)])
	var knows := fn.search("float level(vec2 x) { return 0.0; }") != null      # (the check itself is awake)
	print("PASS " if bad.is_empty() and files > 20 and names > 100 and knows else "FAIL ", "MN1 %d compute programs, %d functions, with a name of Metal's own: %s" % [files, names, bad if not bad.is_empty() else "none"]); quit(0 if bad.is_empty() and files > 20 and names > 100 and knows else 1)
func _all(dir: String) -> Array:
	var o := []; var d := DirAccess.open(dir); if d == null: return o
	for f in d.get_files(): if f.ends_with(".glsl"): o.append(dir + "/" + f)
	for s in d.get_directories(): o.append_array(_all(dir + "/" + s))
	return o
