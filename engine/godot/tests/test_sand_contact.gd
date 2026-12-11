## J75 (rethink L3, Gary 11 Dec: contact with the seabed is sensed, not scripted): the swimming leg's sand contact
## (core/m04_body/body_rig.gd _sand_contact) on its own, at 20, 30, 60 and 120 Hz. In the stress cases her legs never come
## within 2 cm of the sand (the swim, the trim, the ankle's seabed lift and the sand fold keep them up; J74 reports it), so
## the contact is driven here by a leg that would go into the sand: her hips sink toward flat sand at y = 0 with the leg
## held where it would be in open water, rest there, drift a little and rise again. Two attitudes: upright (legs hanging
## under her, the feet would go in) and prone (thighs hanging from the hips, the knees would go in). Gates, as J74:
##   - no point of the leg (knee, shin, ankle spheres at the mannequin's radii, the sole plate) more than PEN into the sand
##   - a point resting on the sand slides at most SLIDE until it lifts
##   - no knee or ankle moves faster than LEG_V against the hip, nor does its speed step more than LEG_STEP in a tick
##   (deep: a leg drawn 15-30 cm into the sand, gated on depth only, the rest reported)
##   - the leg does rest on the sand (the case is what it says), and is off it again once she has risen
## Run: $G --headless --path engine/godot -s tests/test_sand_contact.gd
extends SceneTree

const Rig := preload("res://core/m04_body/body_rig.gd")
const BM := preload("res://core/m04_body/body_math.gd")

const PEN := 0.01
const SLIDE := 0.015
const LEG_V := 0.8
const LEG_STEP := 0.3
const TOUCH := 0.005

var fails := 0

func _initialize() -> void:
	for rate in [20, 30, 60, 120]:
		for att in ["upright", "prone", "deep"]:
			_run(rate, att)
	print("SAND CONTACT %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

## the hips' path: sink to 'low' (0-2 s), rest (2-4 s), drift 'drift' m along x (4-5 s), rise (5-7 s), hang (7-8 s)
func _hip(t: float, low: float, drift: float) -> Vector3:
	var y := 0.85
	var x := 0.0
	if t < 2.0: y = lerpf(0.85, low, smoothstep(0.0, 2.0, t))
	elif t < 5.0: y = low
	elif t < 7.0: y = lerpf(low, 0.90, smoothstep(5.0, 7.0, t))
	else: y = 0.90
	if t >= 4.0: x = drift * smoothstep(4.0, 5.0, t)
	return Vector3(x, y, 0.0)

func _run(rate: int, att: String) -> void:
	var rig = Rig.new()
	var dt := 1.0 / float(rate)
	var floor_at := func(_x: float, _z: float) -> float: return 0.0
	var spine := Vector3.DOWN if att == "upright" else Vector3(0, 0, 1)
	var belly := Vector3(0, 0, -1) if att == "upright" else Vector3.DOWN
	# upright: her feet would go 5 cm into the sand; prone: her pointed feet 5 cm; deep (prone): her knees 15 cm and her
	# feet 30 cm, a leg drawn deep into the sand by a pose that knows nothing of it (pressing her hips down onto a
	# resting knee must move it, and the knee meeting the sand under a held foot moves both: deep is gated on depth only,
	# its slide and leg speeds reported)
	var low := 0.70 if att == "upright" else (0.44 if att == "prone" else 0.22)
	var opts := {"softReach": 0.997, "softMargin": 0.02, "minFlexDeg": 4.0, "maxFlexDeg": 124.0, "maxHipExtDeg": 32.0,
		"maxHipFlexDeg": 112.0, "maxAdductionDeg": 20.0, "maxAbductionDeg": 34.0, "kneeOutBias": 0.08, "anklePitchRad": -0.6, "hipExtOnThigh": 1.0}
	var st := {"pen": 0.0, "pen_who": "", "slide": 0.0, "slide_who": "", "v": 0.0, "v_who": "", "step": 0.0, "touch_ticks": 0, "late_touch": 0, "first": -1.0, "last": -1.0, "press": 0.0}
	var touch := {}
	var press := {}
	var prev := {}
	var pv := {}
	var n := int(8.0 * rate)
	for i in n:
		var t := float(i) * dt
		var hip_c := _hip(t, low, 0.03)
		var sinking: bool = (_hip(t + dt, low, 0.03) - hip_c).y < -0.0005 * dt * 60.0
		for side in [-1.0, 1.0]:
			var hip: Vector3 = hip_c + Vector3(side * 0.088, 0, 0)
			var ank: Vector3
			if att == "upright": ank = hip + spine * 0.62 + belly * 0.12
			else: ank = hip + spine * 0.42 + belly * 0.38
			var solved: Dictionary = BM.leg(hip, ank, side, spine, belly, rig.thigh_len, rig.shin_len, opts)
			if not OS.has_environment("SC_FAULT"): solved = rig._sand_contact(side, hip, solved, floor_at, spine, belly, opts, dt)     # (SC_FAULT: planted, no sand contact)
			var ik: Dictionary = solved.ik
			var pts := [["knee", ik.mid, 0.038], ["shin", (ik.mid as Vector3).lerp(ik.eff, 0.5), 0.034], ["ankle", ik.eff, 0.03]]
			for j in Rig.SOLE_PTS.size(): pts.append(["sole%d" % j, (solved.finMat as Transform3D) * Rig.SOLE_PTS[j], 0.0])
			var any := false
			for pt in pts:
				var key := "%s%s" % [pt[0], "L" if side < 0 else "R"]
				var q: Vector3 = pt[1]
				var gap: float = q.y - float(pt[2])
				if -gap > st.pen: st.pen = -gap; st.pen_who = "%s %.2f s" % [key, t]
				if gap < TOUCH:
					any = true
					# resting: while her hips are not pressing down toward the sand (a hip driven down onto a resting knee
					# or foot must move it: reported as 'pressed', not gated)
					if sinking:
						if not press.has(key): press[key] = Vector2(q.x, q.z)
						st.press = maxf(st.press, (Vector2(q.x, q.z) - (press[key] as Vector2)).length())
						touch.erase(key)
						continue
					press.erase(key)
					if not touch.has(key): touch[key] = Vector2(q.x, q.z)
					var d: float = (Vector2(q.x, q.z) - (touch[key] as Vector2)).length()
					if d > st.slide: st.slide = d; st.slide_who = "%s %.2f s" % [key, t]
				else: touch.erase(key)
			if any:
				st.touch_ticks += 1
				if st.first < 0.0: st.first = t
				st.last = t
				if t > 7.0: st.late_touch += 1
			for k in [["knee", ik.mid], ["ankle", ik.eff]]:
				var key2 := "%s%d" % [k[0], int(side)]
				var rel: Vector3 = (k[1] as Vector3) - hip
				if prev.has(key2):
					var v: float = (rel - (prev[key2] as Vector3)).length() / dt
					if v > st.v: st.v = v; st.v_who = "%s %.2f s" % [key2, t]
					if pv.has(key2): st.step = maxf(st.step, absf(v - float(pv[key2])))
					pv[key2] = v
				prev[key2] = rel
	var errs := []
	if st.pen > PEN: errs.append("%.1f mm into the sand (%s)" % [st.pen * 1000.0, st.pen_who])
	if st.slide > SLIDE and att != "deep": errs.append("slid %.1f mm resting (%s)" % [st.slide * 1000.0, st.slide_who])
	if st.v > LEG_V and att != "deep": errs.append("leg %.2f m/s against the hip (%s)" % [st.v, st.v_who])
	if st.step > LEG_STEP and att != "deep": errs.append("speed step %.2f m/s" % st.step)
	if st.touch_ticks == 0: errs.append("never rested on the sand")
	if st.late_touch > 0 and att != "deep": errs.append("still on the sand after rising")
	var ok := errs.is_empty()
	if not ok: fails += 1
	print("%s  J75 %3d Hz %-7s deepest %.1f mm (%s), resting slide %.1f mm (%s), pressed slide %.1f mm, legs vs hip %.2f m/s (%s), step %.3f, on the sand %.2f-%.2f s (%d leg-ticks)%s" % [
		"PASS" if ok else "FAIL", rate, att, st.pen * 1000.0, st.pen_who, st.slide * 1000.0, st.slide_who, st.press * 1000.0, st.v, st.v_who, st.step, st.first, st.last, st.touch_ticks,
		("  <- " + "; ".join(errs)) if not ok else ""])
