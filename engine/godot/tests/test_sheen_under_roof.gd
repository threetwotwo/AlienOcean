## A pale edge, a wet film, a mirrored sky may only take the light that reaches this very spot (1 Jan 2027: the open water's white stood on her and on Atlas under every roof)
##   SR1 every line in her cloth, hair and visor and in the painted shells that adds the light from straight above (w_fill_at(z, 1.0)) asks the place's share (here / w_sheen_here)
##   SR2 the four programs have that share
##   SR3 that share keeps the red that is at the spot, is never brighter than the open water and never bluer than the spot; the open water itself gets 1 (2 Jan 2027: her brown hair was silver grey in the bright spots of the First Cave)
##   SR4 her hair's band of light is softer where rock keeps the sun out
##   godot --headless --path . --script res://tests/test_sheen_under_roof.gd [-- --fault]      --fault: the share taken out: all must fail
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
	_say("SR1", n >= 6 and open.is_empty(), "%d lines take the light from above; without the spot's share: %s" % [n, open]); _say("SR2", have == FILES.size(), "%d of %d programs know the share" % [have, FILES.size()]); _hue(fault); quit(mini(bad, 1))
func dot(a: Vector3, b: Vector3) -> float: return a.dot(b)
func vec3(a: float, b: float, c: float) -> Vector3: return Vector3(a, b, c)
func low(a: Vector3, b: Vector3) -> Vector3: return a.min(b)
func _hue(fault: bool) -> void:      # the program's own line, worked out here
	var s := FileAccess.get_file_as_string("res://look/reef_light.gdshaderinc"); s = s.substr(maxi(s.find("vec3 w_sheen_here("), 0)); var line := s.get_slice("return ", 1).get_slice(";", 0); var e := Expression.new()
	if line.begins_with("min("): line = "low(" + line.substr(4)
	var ok := e.parse(line, ["fr", "sea", "eye"]) == OK; const SEA := Vector3(0.10, 0.62, 1.30); const Y := Vector3(0.2126, 0.7152, 0.0722); var eye := Vector3(0.9, 1.0, 1.1) * Y; var pale := 0.0; var over := 0.0; var n := 0
	for fr: Vector3 in [SEA, SEA * 0.05, SEA * 3.0, Vector3(0.5, 0.6, 0.9), Vector3(0.9, 0.8, 1.1), Vector3(0.05, 0.03, 0.02), Vector3(2.0, 0.5, 0.2), Vector3(0.1, 0.6, 1.9)]:
		var h: Variant = (fr / SEA).min(Vector3.ONE) if fault else e.execute([fr, SEA, eye], self)
		if not h is Vector3: ok = false; break
		n += 1; var got := (h as Vector3) * SEA; pale = maxf(pale, (got.z / got.x) / (fr.z / fr.x)); over = maxf(over, got.dot(eye) / SEA.dot(eye))      # pale: blue to red in the shine over blue to red in the light
		if fr == SEA and not (h as Vector3).is_equal_approx(Vector3.ONE): ok = false
	_say("SR3", ok and n == 8 and pale < 1.001 and over < 1.001, "%d kinds of light: the shine is at most %.2f times as blue as the light at the spot and has at most %.2f of the open water's light" % [n, pale, over])
	var hair := FileAccess.get_file_as_string("res://look/girl_hair.gdshader"); if fault: hair = hair.replace("mix(sheen_roof, 1.0, v_round)", "")
	_say("SR4", "sheen * mix(sheen_roof, 1.0, v_round)" in hair, "the band asks whether the sun comes past the rocks")
var bad := 0
func _say(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
