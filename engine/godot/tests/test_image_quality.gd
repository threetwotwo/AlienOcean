## Image quality check (look thread, 28 Nov 2026). Gary's fullscreen playtest on the Mac showed banded, stair-stepped shadows,
## a dither stipple in the penumbrae, pixelated grass edges and far shimmer. The roots: Godot's low soft-shadow filter on a 4096
## shadow map (PCSS with few taps: banded, noisy penumbrae), and half resolution upscaled by FSR 1, which is spatial (no
## anti-aliasing). This holds the fix: the soft-shadow filter at high or better on an 8192 map, and anti-aliasing behind the Retina
## half-resolution path (FSR 1 + Godot TAA, Gary's pick, or a temporal upscaler), with per-frame noise (god rays) moving only where frames are averaged.
## IQ5: the tone curve Gary picked, Godot AgX with a tight soft glow (no veil, clarity kept).\n## Planted fault --fault: the old settings (filter low, FSR 1 without TAA, wide strong glow); it must be caught.
## Run: godot --headless --path . --script res://tests/test_image_quality.gd [-- --fault]
extends SceneTree
const MADE_ONCE := ["sky_map.glsl"]      # the clouds' map: worked out once, then read for minutes while it drifts (adapters/godot/sky_map.gd); a noise that moved from one map to the next would make the clouds crawl

func _initialize() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args()
	if fault:
		ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2)
		OS.set_environment("AO_UPSCALER", "fsr")
	var ok := true
	var q_dir: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2)
	var q_pos: int = ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality", 2)
	var size: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)
	# 6 Dec: the sun at medium on a 4096 map (Gary's pick, Style choices "sun shadow quality" D: the same-camera crops showed
	# no banding at medium, plans/perf/shadow_options/); low (2) is still the banded, noisy filter
	var iq1 := q_dir >= 3 and q_pos >= 4
	print("IQ1 soft shadow filter sun medium+, local high+ (sun %d, local %d): %s" % [q_dir, q_pos, "PASS" if iq1 else "FAIL"]); ok = ok and iq1
	var iq2 := size >= 4096
	print("IQ2 sun shadow map %d >= 4096: %s" % [size, "PASS" if iq2 else "FAIL"]); ok = ok and iq2
	var m := Graphics.upscaler()
	var temporal_up := m == Viewport.SCALING_3D_MODE_FSR2 or m == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	var taa := Graphics.needs_taa(m) and not fault
	# a temporal upscaler, or TAA with a spatial one; FSR 2 with SMAA behind it (Gary's pick 24 Dec; FSR 1 + TAA was that of 28 Nov)
	var iq3 := (temporal_up or taa) and (m != Viewport.SCALING_3D_MODE_FSR2 or Graphics.needs_smaa(m))
	print("IQ3 half resolution is anti-aliased (mode %d, TAA with it %s): %s" % [m, taa, "PASS" if iq3 else "FAIL"]); ok = ok and iq3
	var vp := SubViewport.new(); root.add_child(vp)
	vp.scaling_3d_mode = m; vp.scaling_3d_scale = 0.5; vp.use_taa = taa
	var t_half := WorldRoot.temporal(vp)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.use_taa = false
	var t_fsr1 := WorldRoot.temporal(vp)
	var iq4 := t_half and not t_fsr1
	print("IQ4 god rays move per frame only under a temporal filter (%s, FSR 1 %s): %s" % [t_half, t_fsr1, "PASS" if iq4 else "FAIL"]); ok = ok and iq4
	# IQ5 the tone curve Gary picked (28 Nov 14:40Z, Style choices "Medium"): Godot AgX by default, its glow tight (no wide
	# levels 4-7: they veiled the whole frame, "too filtered"), on true highlights only (threshold >= 1.5), about half the old 0.3
	var g: Dictionary = WorldRoot.SOFT_GLOW.duplicate()
	if fault: g["glow_levels/5"] = 1.0; g["glow_intensity"] = 0.3; g["glow_hdr_threshold"] = 1.0
	var wide := 0.0
	for k in [4, 5, 6, 7]: wide += float(g["glow_levels/%d" % k])
	var iq5 := WorldRoot.tonemap == "godot" and wide == 0.0 and float(g.glow_hdr_threshold) >= 1.5 and float(g.glow_intensity) <= 0.15
	print("IQ5 default tone curve %s, glow wide levels %.1f, threshold %.2f, intensity %.2f: %s" % [WorldRoot.tonemap, wide,
		g.glow_hdr_threshold, g.glow_intensity, "PASS" if iq5 else "FAIL"]); ok = ok and iq5
	# IQ6 (22 Dec): a shader that thins a surface with screen noise steps that noise on each frame where frames are averaged. The
	# sea fans' skin stood still on the screen, so TAA had nothing to average and each fan was drawn as a sieve of dots.
	# 24 Dec: found by the noise itself (its factor 52.98), whatever the pixel's variable is called, and each frame count that a
	# shader reads must be one that WorldRoot really feeds (a renamed one would stay 0: noise that stands still again).
	# 2 Jan 2027: it had failed since 28 Dec on five programs, two of them rightly. One count for all, WorldRoot.noise_frame (stands still where nothing averages), and the two
	# places where noise belongs that stands still are told apart by what they are: drawn after the averaging (canvas_item: half a step of 8 bits against bands), or a picture made once and kept (MADE_ONCE).
	var still := PackedStringArray(); var stepping := 0
	var feeds := {"sea_god.y": ["world_root", "&\"sea_god\", Vector4(1.0 if god_rays else 0.0, noise_frame(vp)"], "god_frame": ["world_root", "\"god_frame\", f8"], "P.frame8": ["world_root", "lens_fx.frame8 = f8"],
		"P.net.y": ["sun_screen_effect", "Vector4(net_hue, frame8"], "S.full.w": ["plankton", "SMALL, Plankton.frame8"], "+ 5.588 * frame8": ["world_root", "noise_frame(vp)"]}   # in the shader: [whose code, how it is fed there]
	var fed := {}
	for k: String in feeds: fed[k] = FileAccess.get_file_as_string("res://adapters/godot/%s.gd" % feeds[k][0]).contains(feeds[k][1])
	for f in DirAccess.get_files_at("res://look"):
		if not (f.ends_with(".gdshader") or f.ends_with(".gdshaderinc") or f.ends_with(".glsl")) or f in MADE_ONCE: continue
		var code := FileAccess.get_file_as_string("res://look/" + f)
		if code.contains("shader_type canvas_item"): continue
		for line in code.split("\n"):
			var asks := line.contains("kept_free(") and not line.begins_with("float kept_free(")      # (the noise is in look/kept_shade, the count comes from who asks)
			if not line.get_slice("//", 0).contains("52.98") and not asks: continue
			var steps := false
			for k: String in feeds:
				if fault: line = line.replace(k, "0.0")
				if line.contains(k) and fed[k] and not (asks and k != "sea_god.y"): steps = true
			if steps: stepping += 1
			else: still.append(f)
	var iq6 := still.is_empty() and stepping >= 2
	print("IQ6 screen noise steps with the frame (%d places, standing still: %s): %s" % [stepping, ", ".join(still) if not still.is_empty() else "none", "PASS" if iq6 else "FAIL"]); ok = ok and iq6
	# IQ7 (22 Dec): the sun's soft filter looks for casters near the ground it shades. With Godot's 20 m run-up it searched over a metre
	# wide, missed thin branches and dotted the shade under corals with sun (proof: the lagoon's key view, plans/look/dots_dec22/)
	var pan := 20.0 if fault else WorldRoot.SUN_PANCAKE_M
	var iq7 := pan > 0.0 and pan <= 2.0
	print("IQ7 the sun shadow's run-up %.1f m (over 0, at most 2): %s" % [pan, "PASS" if iq7 else "FAIL"]); ok = ok and iq7
	print("image quality: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
