## The view goes into her eyes and out of them again (raising and lowering her camera), step by step as the game does it (29 Dec 2026: one picture of the inside of her hair after filming, and her hair flying apart for two more):
##   HP1 while she is drawn, the lens is outside her hair;  HP2 as she comes back, no lock leaps: its ends move under 5 cm a step against her head (4.7 at speed when she is seen from behind all along: --stay);  HP3 she is not left out longer than that needs: drawn again by 0.60 m
##   godot --headless --fixed-fps 60 --path . --script res://tests/test_head_pass.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var n := 0; var bad := 0; var was := PackedVector3Array(); var hidden := 0
var inside := 0; var worst := INF; var leap := 0.0; var back := []; var looks := 0; var why := ""; var stay := "--stay" in OS.get_cmdline_user_args()
const OUT := [[60, 150], [260, 330], [430, 500], [600, 690], [760, 800]]      # steps in which she looks through her own eyes: hanging, swimming ahead, turning, fast, rising
func ck(id: String, ok: bool, what: String) -> void: print("%s %s: %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
func _swim(_t: float):
	var p = Packet.new()
	if n > 200 and n < 400: p.move = Vector2(0, 1)
	if n >= 400 and n < 560: p.move = Vector2(0.4, 0.8); p.look = Vector2(1.2, 0.0)
	if n >= 560 and n < 730: p.move = Vector2(0, 1); p.thrust = 1.0
	if n >= 730: p.ascend = true; p.look = Vector2(0, 0.5)
	return p
func _initialize() -> void: _start.call_deferred()
func _start() -> void:
	preload("res://core/m04_body/body_lengths.gd").choose("girl"); g = GameRoot.new(); g.use_sea = false; g.schools = []; g.spawn_swim = true; g.spawn_feet = Vector3.ZERO; g.bubbles_on = false; g.input_source = _swim; root.add_child(g); g.ticked.connect(_ticked)
func _ticked(_k: int) -> void:
	n += 1; var sb = g.girl.mq.skin_body
	if not stay and OUT.any(func(o): return n == o[0]): g.cam.shot = "observe"
	if OUT.any(func(o): return n == o[1]): g.cam.shot = "swim"
	if sb != null and not "hair" in sb: ck("HP0", false, "her model is not here"); quit(1); return
	if sb == null or sb.hair == null: return
	var h = sb.hair; var seen: bool = g.girl.mq.visible and sb.visible and h.visible
	if not seen: hidden += 1; was = PackedVector3Array()
	else:
		var x: Transform3D = h.last; var inv := x.affine_inverse(); var q: Vector3 = inv * g.cam.global_position - h.HEAD_C; var far := q.length(); var dir := q / far; var rim := 0.0; var ends := PackedVector3Array()
		for p: Vector3 in h.p:
			var e: Vector3 = inv * p; ends.append(e); var r: Vector3 = e - h.HEAD_C; var along := r.dot(dir)
			if along > 0.7 * r.length(): rim = maxf(rim, along)
		looks += 1; var free := far - rim - 0.02
		if free < worst: worst = free; why = "step %d, lens %.2f m from the middle of her head, hair to %.2f" % [n, far, rim]
		if free < 0.03: inside += 1
		if hidden > 3: back.append([n, snappedf(far, 0.01)])
		if (not stay and back.size() > 0 and n - back[-1][0] < 30 or stay and OUT.any(func(o): return n > o[1] + 4 and n < o[1] + 35)) and was.size() == ends.size():
			for i in ends.size(): leap = maxf(leap, was[i].distance_to(ends[i]))
		was = ends; hidden = 0
	if n < 860: return
	if stay: print("seen from behind all along, a lock moves %.1f cm a step at most in the same moments" % (leap * 100.0)); quit(0); return
	ck("HP1", inside == 0, "%d of %d steps with the lens in her hair; nearest %.3f m (%s)" % [inside, looks, worst, why])
	ck("HP2", leap < 0.05 and back.size() == OUT.size(), "a lock moves %.1f cm a step at most as she comes back" % (leap * 100.0))
	ck("HP3", back.size() == OUT.size() and back.all(func(b): return b[1] < 0.60), "drawn again at (step, m) %s" % [back])
	quit(1 if bad else 0)
