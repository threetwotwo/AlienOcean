## Swims her along a way with her own strokes, for films and timed runs (29 Dec 2026, Gary: "Why is the girl gliding. I see that in Mac runs too"). Setting her place or her speed along a line leaves the
## stick alone, and with nobody at the stick she has no reason to stroke: 0 strokes in 12 s; steered, 7. This one is the player: it holds the stick ahead and turns the camera to where the way goes.
##   var along := preload("res://tools/swim_along.gd").new(points, 1.0)      points: PackedVector3Array or Array of Vector3, 2 or more; the stick: 1 = 3.3 m/s, 0.6 = 2.0, 0.42 = 1.4. Lighter than 0.42 her legs flutter and her arms rest
##   g.input_source = along.packet.bind(g)                                   g: GameRoot. Her place at the start is the caller's: set it once, then leave her alone
##   along.done, along.went (m along the way), along.off (m off it now)
extends RefCounted
const Packet := preload("res://core/m01_input/input_packet.gd")
const AHEAD := 2.5                   # m along the way she looks and swims to
const TURN := 1.6                    # rad/s the camera turns at most: a player's hand
var way := Curve3D.new(); var stick := 1.0; var went := 0.0; var off := 0.0; var done := false; var sprint := 0.0

func _init(points, stick_ := 1.0) -> void:
	for p: Vector3 in points: way.add_point(p)
	stick = clampf(stick_, 0.0, 1.0)

func packet(_t: float, g) -> Object:
	var p = Packet.new(); var her: Vector3 = g.girl.centre(); var long := way.get_baked_length()
	# (the nearest place a little before and after the last one, so a way that crosses itself is swum in order)
	var best := went; var near := INF; var q := maxf(went - 1.0, 0.0)
	while q <= minf(went + 3.0, long):
		var far := her.distance_squared_to(way.sample_baked(q))
		if far < near: near = far; best = q
		q += 0.1
	went = maxf(went, best); off = sqrt(near); done = done or went > long - 0.5
	if done: return p
	var d := way.sample_baked(minf(went + AHEAD, long)) - her
	if g.cam != null:
		var dt: float = 1.0 / Engine.physics_ticks_per_second
		g.cam.yaw = rotate_toward(g.cam.yaw, atan2(-d.x, -d.z), TURN * dt); g.cam.pitch = move_toward(g.cam.pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 1.2), TURN * dt)
	p.move = Vector2(0, stick); p.thrust = sprint
	return p
