extends "res://tests/test_canyons.gd"
## How Atlas fares on a place's own test swim (companions thread, 2 Jan 2027; he is put into the Canyons): how near he comes to rock, how far from her, whether he hides her from her own camera, what he costs.
##   AO_ATLAS=1 AO_GIRL_BODY=girl godot --headless --fixed-fps 10 --path . --script res://tools/atlas_way.gd -- --who calm|rushed --out /tmp/x.json
var _pl = null; var n_ := 0; var was_ := Vector3.INF; var st_ := {"rock": INF, "in_rock": 0, "near": 0, "far": 0, "farthest": 0.0, "hides": 0, "unseen": 0, "her": INF, "leap": 0.0, "side": {}}; var spots_ := []; var said_ := -9.0; var lit_ = null; var aside_ := []; var lights_ := []; var u_ := 0; var worst_ := []
func _physics_process(dt: float) -> bool:
	if g != null and g.ready_done and m.kit != null and _pl == null:
		for q in get_nodes_in_group("companions"): _pl = q
	if _pl != null and _pl.begun and not done:
		var p: Vector3 = _pl.atlas.flight.pos; var h: Vector3 = g.girl.centre(); var c: Vector3 = g.cam.global_position; n_ += 1
		var s: Dictionary = g.services.world.nearest_surface(p, 0.6); var r: float = s.get("dist", 0.6); var d := p.distance_to(h); var cov := Geometry3D.get_closest_point_to_segment(p, c, h).distance_to(p)
		var un: bool = not g.services.world.ray(c, p).is_empty()
		st_.rock = minf(st_.rock, r); st_.in_rock += int(r < 0.16); st_.near += int(r < 0.30); st_.far += int(d > 4.0); st_.farthest = maxf(st_.farthest, d); st_.hides += int(cov < 0.30); st_.unseen += int(un); st_.her = minf(st_.her, d)
		if was_.is_finite(): st_.leap = maxf(st_.leap, was_.distance_to(p) * 60.0)
		was_ = p; st_.side[_pl.atlas.flight.side] = st_.side.get(_pl.atlas.flight.side, 0) + 1
		if _pl._lit != null and _pl._lit != lit_: lit_ = _pl._lit; lights_.append([g.clock.t, _pl.atlas.meets.id, _pl.light != null])
		if lit_ != null and _pl.light != null and _pl.light.points.mesh != null and not lights_.is_empty() and lights_[-1].size() == 3: var F = _pl.atlas.meets.fish(); lights_[-1].append("points made, skin %s, fish %s" % [_pl.light.skin.mesh.get_aabb(), F])
		if g.girl.velocity().length() > 1.1 and _pl.atlas.flight.errand == null and not _pl.atlas.meets.busy() and g.cam.is_position_in_frustum(p): aside_.append(absf(g.cam.unproject_position(p).x / root.get_visible_rect().size.x - 0.5) * 2.0)
		var u: int = _pl.used_us - u_; u_ = _pl.used_us
		if u > 2500: worst_.append([snappedf(g.clock.t, 0.1), u])
		if (r < 0.16 or d > 4.0 or cov < 0.30) and g.clock.t - said_ > 1.0: said_ = g.clock.t; print("WAY %6.1f her %.1f %.1f %.1f  rock %.2f her %.2f line %.2f%s side %s %s" % [g.clock.t, h.x, -h.z, h.y - Y0, r, d, cov, " unseen" if un else "", _pl.atlas.flight.side, _pl.atlas.mind.state])
	var over = super._physics_process(dt)
	if over and _pl != null: print("SCANS ", _pl.atlas.meets.events, " LIGHTS ", lights_); aside_.sort(); print("WAYASIDE (0 = middle of the picture, 1 = its edge, as she swims) ", aside_.size(), " of ", n_, " ", [0.1, 0.5, 0.9].map(func(q): return snappedf(aside_[int(q * (aside_.size() - 1))], 0.01)) if not aside_.is_empty() else []); print("WAYS ", n_, " ticks ", st_, " cost %.3f ms a tick, slowest %.1f; over 2.5 ms: %d %s" % [_pl.used_us / 1000.0 / n_, _pl.slowest_us / 1000.0, worst_.size(), str(worst_.slice(0, 12))])
	return over
