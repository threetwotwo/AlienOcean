## A tail's rays keep their length and never fold over (fish/creature_school.gdshader tail_wave and the lines that lay its fan out). 27 Dec 2026: in a hard start the lobes of a broad tail rolled
## right over and showed their backs, for the give of a ray grew with the swing and each point was laid out by its own last slope.
## Pass checks (written first), over a beat, swings of 0.2 to 1.5 times the measured one, straight and in a hard turn, forked and square tails: along every ray each step goes on backward
## (seen in the stalk's own direction), a ray's drawn length stays within 10 % of its own, no ray stands more than 32 degrees off the way its stalk points, and the soft middle does trail (it is no plate).
## Run: godot --headless --path . --script res://tests/test_tail_ray.gd     (-- --fault: laid out as before; must FAIL)
extends SceneTree

const Mesher := preload("res://fish/creature_school_mesh.gd")
const ROWS := [[0.0, 0.010, 0.0], [0.3, 0.008, 0.2], [0.55, 0.014, 0.5], [0.816, 0.034, 0.89], [0.893, 0.049, 0.996], [0.97, 0.072, 1.082]]      # a clownfish's own
const SHADER := "res://fish/creature_school.gdshader"
var bad := 0; var wp: PackedVector2Array; var k := {}; var old := false

func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])

## lateral(), line for line, one speed: how far aside, its slope
func _lateral(s: float, ph: float) -> Vector2:
	var t := clampf(s, 0.0, 1.0) * 15.0; var i := mini(int(t), 14); var f := t - i; var g := 1.0 - f; var beat := Vector2(sin(ph), -cos(ph)); var c := []
	for j in 4: c.append(beat.dot(wp[i + j]))
	var o := Vector2((c[0] * g * g * g + c[1] * (3.0 * f * f * f - 6.0 * f * f + 4.0) + c[2] * (3.0 * g * g * g - 6.0 * g * g + 4.0) + c[3] * f * f * f) / 6.0,
		(-c[0] * g * g + c[1] * (3.0 * f * f - 4.0 * f) + c[2] * (-3.0 * g * g + 4.0 * g) + c[3] * f * f) * 7.5)
	o.x += o.y * (s - clampf(s, 0.0, 1.0)); return o

## tail_wave(), line for line
func _tail_wave(p: Vector2, hinge: Vector2, ph: float, amp: float, flex: Vector4) -> float:
	var e := p - hinge; var q := clampf((e.length() - flex.y) / maxf(flex.x - flex.y, 1e-4), 0.0, 1.0); var u := clampf(atan2(e.y, maxf(-e.x, 1e-4)) / flex.z, -1.0, 1.0); q *= sqrt(q)
	var lag: float = flex.w * (lerpf(k.TAIL_LAG[2], k.TAIL_LAG[0] if u > 0.0 else k.TAIL_LAG[1], u * u) * q + k.TAIL_TIP_LAG[0] * q * q)
	if old: return amp * (1.0 + k.TAIL_LEAD[0] * u * q) * _lateral(0.5 - p.x, ph - TAU * lag).x
	lag /= sqrt(1.0 + lag * lag / (k.TAIL_LATE[0] * k.TAIL_LATE[0]))
	var stiff := amp * _lateral(0.5 - p.x, ph).x; var give: float = amp * (1.0 + k.TAIL_LEAD[0] * u * q) * _lateral(0.5 - p.x, ph - TAU * lag).x - stiff; var most: float = k.TAIL_BEND[0] * maxf(e.length() - flex.y, 1e-4)
	return stiff + give / sqrt(1.0 + give * give / (most * most))

## the lines of vertex() that lay the fan out: (back along the stalk's direction from the hinge, aside from the hinge), and how far off the stiff ray's way
func _place(at: Vector2, hinge: Vector2, ph: float, amp: float, flex: Vector4) -> Vector3:
	var w := _tail_wave(at, hinge, ph, amp, flex); var run := maxf(hinge.x - at.x, 0.0); var root := amp * _lateral(0.5 - hinge.x, ph); root.y = clampf(root.y, -0.9, 0.9); var sl := 0.5 - at.x
	if old:
		var dw := clampf((_tail_wave(at - Vector2(0.004, 0), hinge, ph, amp, flex) - w) / 0.004, -0.9, 0.9); return Vector3(run - dw * dw * (sl - 0.5) / 6.0 + root.y * root.y * (sl - run - 0.5) / 6.0, w - root.x, 0.0)
	var way := asin(root.y); var give := atan2(w - root.x - root.y * run, maxf(run, 1e-4)); var to := way + give
	return Vector3(run * cos(to), run * sin(to), give)

func _initialize() -> void:
	old = "--fault" in OS.get_cmdline_user_args(); var code := FileAccess.get_file_as_string(SHADER); var re := RegEx.new(); re.compile("const (?:float|vec\\d) (TAIL_[A-Z_]+) = (?:vec\\d)?\\(?([-0-9., ]+)\\)?;")
	for m in re.search_all(code): k[m.get_string(1)] = Array(m.get_string(2).split(",")).map(func(x: String) -> float: return x.to_float())
	var same := code.contains("return vec3(stiff + give / sqrt(1.0 + give * give / (most * most)), q, u);") and code.contains("w = ray.x + run * sin(to)") and code.contains("ray = vec4(root.x, asin(root.y), atan(wave.x - root.x - root.y * run, max(run, 1e-4)), atan(wave.y - root.y));")
	_res("the shader's own lines", same and code.contains("lag /= sqrt(1.0 + lag * lag / (TAIL_LATE * TAIL_LATE));") and k.has("TAIL_BEND"), "constants read: %d" % k.size())
	wp = Mesher.wave_points(ROWS); var hinge := Vector2(-0.455, 0.0); var turn := [1e9, ""]; var length := [0.0, ""]; var off := 0.0; var trails := 0.0
	for tail: Array in [["square", 0.17, 0.16], ["forked", 0.26, 0.10]]:      # its longest ray, its middle one
		var flex := Vector4(tail[1], 0.1 * float(tail[1]), 0.9, 1.0)
		for swing: float in [0.2, 0.6, 1.0, 1.5]:
			for b in 24:
				var ph := TAU * b / 24.0
				for r in 9:
					var a := lerpf(-0.9, 0.9, r / 8.0); var reach := lerpf(tail[2], tail[1], pow(absf(a) / 0.9, 2.0)); var was := Vector3.ZERO; var y := 0.0; var long := 0.0
					for n in range(1, 25):
						var d := reach * n / 24.0; var at := hinge + d * Vector2(-cos(a), sin(a)); var now := _place(at, hinge, ph, swing, flex); var step := (Vector2(now.x, now.y) - Vector2(was.x, was.y)); var root := clampf(swing * _lateral(0.5 - hinge.x, ph).y, -0.9, 0.9)
						var on := step.dot(Vector2(sqrt(1.0 - root * root), root)) / (reach / 24.0 * cos(a))      # (1 = it goes straight on; below 0 it turns back over itself)
						if on < turn[0]: turn = [on, "%s tail, swing %.1f" % [tail[0], swing]]
						long += Vector3(step.x, step.y, d * sin(a) - y).length(); y = d * sin(a); was = now; off = maxf(off, absf(now.z))
						if r == 4 and n == 24: trails = maxf(trails, absf(now.z))
					if absf(long / reach - 1.0) > length[0]: length = [absf(long / reach - 1.0), "%s tail, swing %.1f" % [tail[0], swing]]
	_res("no ray turns back over itself", turn[0] > 0.3, "least way on %.2f of a straight ray's, %s" % turn)
	_res("a ray keeps its length", length[0] < 0.10, "most off by %.1f %%, %s" % [100.0 * float(length[0]), length[1]])
	_res("a ray gives way by its limit at most, and it does give", old or (off < deg_to_rad(32.0) and trails > deg_to_rad(4.0)), "most %.0f deg, the middle ray %.0f deg" % [rad_to_deg(off), rad_to_deg(trails)])
	print("RESULT %s" % ("PASS" if bad == 0 else "FAIL %d" % bad)); quit(1 if bad else 0)
