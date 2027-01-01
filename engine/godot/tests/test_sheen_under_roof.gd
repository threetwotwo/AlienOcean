## A pale edge, a wet film, a mirrored sky may only take the light that reaches this very spot (1 Jan 2027: the open water's white stood on her and on Atlas under every roof)
##   SR1 every line in her cloth, hair and visor and in the painted shells that adds the light from straight above (w_fill_at(z, 1.0)) asks the place's share (here / w_sheen_here)
##   SR2 the four programs have that share
##   godot --headless --path . --script res://tests/test_sheen_under_roof.gd [-- --fault]      --fault: the share taken out: both must fail
extends SceneTree
const FILES := ["girl_light", "girl_hair", "girl_light_glass", "painted_shell"]
const KNOWN := ["blood_k", "base * sur.y", "vec3 rim ="]      # blood under the skin and a lamp's own glass are no mirrors; rim is multiplied further down (SR2)
func _init() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args(); var open: Array[String] = []; var n := 0; var have := 0
	for f: String in FILES:
		var s := FileAccess.get_file_as_string("res://look/%s.gdshader" % f); if fault: s = s.replace("* here", "").replace("*= here", "").replace("rim *= w_sheen_here", "rim *= w_none")
		have += int("rim *= here" in s or "rim *= w_sheen_here" in s or "* here * (" in s)
		for l: String in s.split("\n"):
			var code := l.get_slice("//", 0); if not "w_fill_at(z, 1.0)" in code: continue
			n += 1; if not "* here" in code and not KNOWN.any(func(k: String) -> bool: return k in code): open.append("%s: %s" % [f, code.strip_edges().left(60)])
	_say("SR1", n >= 6 and open.is_empty(), "%d lines take the light from above; without the spot's share: %s" % [n, open]); _say("SR2", have == FILES.size(), "%d of %d programs know the share" % [have, FILES.size()]); quit(mini(bad, 1))
var bad := 0
func _say(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
