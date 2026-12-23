## Blockout lives 0.1.0 (blockout kit, ecosystem thread, 22 Dec 2026): draws core/m35_lives in plain shapes and ties it to the level: which
## coral families it hunts, where the cleaners' rock is, who else hangs there, whom the schools must fear. A GameRoot plug; every
## animal is a thing she can film. A long soft body is laid along the way its nose came (an eel), or bent by its own tail beat (a fish).
## Record (a level's "lives"): {seed, station: [x, y, z], hunts: [[x, y] of the corals it hunts at], animals: [{sp, home: [x, y, up], face_deg, half}]}
extends Node3D

const Lives := preload("res://core/m35_lives/lives.gd")
const LOOK := {"grouper": {"base": Color(0.86, 0.30, 0.18), "pale": Color(0.86, 0.66, 0.58)}, "moray": {"base": Color(0.78, 0.62, 0.22), "pale": Color(0.78, 0.62, 0.22)},
	"ray": {"base": Color(0.36, 0.33, 0.30), "pale": Color(0.74, 0.70, 0.60)}, "trevally": {"base": Color(0.30, 0.52, 0.80), "pale": Color(0.30, 0.52, 0.80)},
	"parrotfish": {"base": Color(0.25, 0.62, 0.58), "pale": Color(0.55, 0.72, 0.66)}}

var species := "lives"
var lives = Lives.new()
var cleaners = null                     # the colony node at the station
var turtle = null
var comers: Array = []                  # big ones that swim free (blockout_days.gd): {brain}; one that wants the station has it
var skins := {}                         # Animal -> LifeSkin
var runner: MeshInstance3D              # the small fish that breaks cover
var eye_of: Camera3D = null            # the camera the stage manager minds; the one drawn, if not set
var nights = null                       # blockout_night.gd: the sleepers, their bubbles and the stirred light
var _k := 0

func setup(rec: Dictionary, level: Dictionary, out: Dictionary, surface_y: float) -> void:
	var W := func(q: Array) -> Vector3: return Vector3(float(q[0]), float(q[2]) + surface_y, -float(q[1]))
	var solids: Array = []
	for s in level.shapes:
		if not (s[0] == "coral" and s[1].has("r")): continue
		var y: float = out.height.call(float(s[2][0]), -float(s[2][1])) if s[2][2] == null else float(s[2][2]) + surface_y
		if float(s[1].h) < 0.35: continue
		solids.append({"c": Vector3(float(s[2][0]), y, -float(s[2][1])), "r": float(s[1].r), "h": float(s[1].h), "lo": float(s[1].h) - 0.45 if s[1].form == "table" and float(s[1].r) > 1.9 else 0.0})      # a big table is open underneath
	var by_sp := {}
	for n in out.plugs:
		if n.get("sim") != null: by_sp[n.species] = n
	cleaners = by_sp.get("cleaner")
	for n in out.plugs:
		if n.get("species") == "turtle": turtle = n
	var heads: Array = []; var ci := 0
	for i in level.colonies.size():
		var c: Dictionary = level.colonies[i]; var node = out.plugs[i]
		if c.kind != "fish" or c.species == "cleaner": continue
		var k: Array = c.coral; var foot: float = out.height.call(float(k[0]), -float(k[1])); var at := Vector3(float(k[0]), foot, -float(k[1])); var so = null
		for q in solids:
			if q.c.distance_to(at) < 0.3: so = q
		heads.append({"c": at, "r": float(k[2]), "h": float(k[3]), "colony": node.sim, "colony_name": c.species, "name": "%s %d" % [c.species, i], "solid": so, "not_hunted": not Array(rec.hunts).any(func(x): return Vector2(float(x[0]) - float(k[0]), float(x[1]) - float(k[1])).length() < 1.0)})
	var who: Array = []
	for a in rec.animals:
		var yaw := -deg_to_rad(float(a.face_deg)); var x := float(a.home[0]); var z := -float(a.home[1])
		who.append({"sp": a.sp, "home": Vector3(x, out.height.call(x, z) + float(a.home[2]), z), "face": Vector3(-sin(yaw), 0, -cos(yaw)), "half": float(a.get("half", 0.28))})
		for k in ["who", "temper"]: if a.has(k): who[-1][k] = a[k]      # one written by hand (core/m08_wary/nature.gd)
	var ground := func(q: Array, up: float) -> Vector3: return Vector3(float(q[0]), out.height.call(float(q[0]), -float(q[1])) + up, -float(q[1]))
	var place := {"heads": heads, "solids": solids, "floor": out.height, "station": W.call(rec.station), "animals": who, "current": Vector3(float(rec.current[0]), 0, -float(rec.current[1])) if rec.has("current") else Vector3(0.12, 0, 0)}
	if rec.has("table"):                    # sand where a ray feeds: {ray: [x, y], sand: [[x, y, r]], homes: [[x, y, up]], round: [[x, y, up]]}
		var k: Dictionary = rec.table
		place.table = {"ray": {"home": ground.call(k.ray, 0.1), "face": Vector3(0, 0, -1)}, "sand": k.sand.map(func(q): return {"c": ground.call(q, 0.0), "r": float(q[2])}), "homes": k.homes.map(func(q): return ground.call(q, float(q[2]))), "round": k.round.map(func(q): return ground.call(q, float(q[2]))), "big": {"home": ground.call(k.round[0], float(k.round[0][2])), "face": Vector3(1, 0, 0)}}
	if rec.has("night"):                    # beds where parrotfish sleep: {beds: [[x, y of a coral, compass side], ...], sleepers: [[bed, bubble 0..1] or [bed, 0, "bare"]], reach_m}
		var beds: Array = []; var nodes: Array = []
		for q in rec.night.beds:
			var at := Vector2(float(q[0]), -float(q[1])); var so = null
			for x in solids:
				if Vector2(x.c.x, x.c.z).distance_to(at) < 0.3: so = x
			if so == null: push_error("night: no coral at %s" % [q]); continue
			var cd := deg_to_rad(float(q[2])); var o := Vector3(sin(cd), 0, -cos(cd)); var bp: Vector3 = so.c + o * (float(so.r) + 0.32); bp.y = out.height.call(bp.x, bp.z) + 0.16
			beds.append({"p": bp, "out": o, "face": o.cross(Vector3.UP)}); nodes.append({"p": bp, "out": o})
		var h0: Vector3 = who[0].home
		for x in solids:                    # and the bigger corals round about have holes to look into
			if float(x.r) < 0.8 or x.c.distance_to(h0) > float(rec.night.reach_m) or nodes.any(func(n): return n.p.distance_to(x.c) < float(x.r) + 0.6): continue
			var o2: Vector3 = Vector3(h0.x - x.c.x, 0, h0.z - x.c.z).normalized(); nodes.append({"p": x.c + o2 * (float(x.r) + 0.3), "out": o2})
		place.night = {"beds": beds, "nodes": nodes, "sleepers": rec.night.sleepers.map(func(q): return {"bed": int(q[0]), "cocoon": float(q[1]), "bare": q.size() > 2})}
	lives.setup(JSON.parse_string(FileAccess.get_file_as_string("res://core/m35_lives/lives.json")), place, int(rec.get("seed", 1)))

func _ready() -> void:
	name = "Lives"; SeaFloorMap.mark_mover(self)
	for a in lives.animals:
		var s := RaySkin.new() if a.sp == "ray" else LifeSkin.new(); s.setup(a, LOOK[a.sp]); add_child(s); skins[a] = s
	if lives.night != null: var ni = preload("res://blockout/blockout_night.gd").new(); ni.setup(lives, self); add_child(ni); nights = ni
	if lives.table != null: var tb = preload("res://blockout/blockout_table.gd").new(); tb.setup(lives.table); add_child(tb)
	runner = MeshInstance3D.new(); runner.mesh = preload("res://blockout/blockout_colony.gd").new()._fish_mesh(); runner.top_level = true; runner.visible = false
	var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_grey.gdshader"); m.set_shader_parameter("base", Color(0.86, 0.86, 0.84)); runner.material_override = m; add_child(runner)

func plug_ready(services) -> void:
	for a in lives.animals:
		services.actors.add("life_" + a.sp, "creature", float(a.p.len_m) * 0.16, {"label": a.p.label, "half_len": float(a.p.len_m) * 0.4, "axis": Vector3.FORWARD, "priority": 0.8})

func plug_tick(dt: float, services) -> void:
	var g = services.actors.player()
	lives.station_taken = turtle != null and turtle.brain.state != 0 and turtle.brain.pos.distance_to(lives.station) < 6.5
	var big = big_guest()
	if big != null: lives.station_taken = true
	lives.jolted = false
	var cam: Camera3D = eye_of if eye_of != null else get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null: lives.stage.eye = cam.global_position; lives.stage.look = -cam.global_basis.z
	lives.step(dt, g.pos if g != null else Vector3(0, 1e6, 0), (g.vel as Vector3).length() if g != null else 0.0)
	var th: Array = lives.threats()
	if lives.night == null:                  # by night they are deep in their corals and fear nothing
		for h in lives.heads: h.colony.threats = th.filter(func(q): return h.colony.middle.distance_to(q.pos) < float(q.reach) * 1.3 + h.colony.spread + 1.0)
	if cleaners != null:
		var gr = lives.get_animal("grouper")
		cleaners.guest_here = gr != null and gr.state == "cleaned"
		if big != null and big.brain.state == 2: cleaners.guest_here = true; cleaners.guest = big.brain.pos + Vector3.UP * 0.3
		elif cleaners.guest_here: cleaners.guest = gr.body.pos
		elif cleaners.guest == Vector3.INF: cleaners.guest = lives.station
		if lives.jolted: cleaners.sim.flinch(1.0)
	for a in lives.animals:       # the schools flee a hunter that strikes, and only then
		services.actors.get_actor("life_" + a.sp).kind = "predator" if a.danger > 0.9 and a.sp == "grouper" else "creature"
	if nights != null: nights.tick(dt, services)
	runner.visible = not lives.bolt.is_empty()
	if runner.visible:
		var f: Vector3 = lives.bolt.vel.normalized(); runner.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), lives.bolt.pos)
	_k += 1

## Which of the big ones has the station, or is about to take it.
func big_guest():
	for n in comers:
		if n.brain.at_station and n.brain.state != 0 and n.brain.pos.distance_to(lives.station) < 4.5: return n
	return null

func _process(dt: float) -> void:
	for a in skins: skins[a].draw(dt)

func plug_write_actors(services) -> void:
	for a in lives.animals: services.actors.move("life_" + a.sp, a.body.pos, a.body.vel, -a.body.fwd(), float(a.p.len_m) * 0.4)

## One film subject for each animal, by its own node (group "observe_subjects"): two that act together are framed together.
class LifeSkin:
	extends MeshInstance3D
	const N := 18                         # rings
	const M := 10                         # points round
	var a = null
	var look := {}
	var im := ArrayMesh.new()
	var ph := 0.0
	var mat := ShaderMaterial.new()
	var glance := 0.0
	var idx := PackedInt32Array()

	func setup(animal, l: Dictionary) -> void:
		a = animal; look = l; name = "Life_" + a.sp; top_level = true; mesh = im
		mat.shader = preload("res://blockout/blockout_grey.gdshader"); mat.set_shader_parameter("base", l.base); material_override = mat; custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
		for i in N - 1:
			for k in M:
				var p := i * M + k; var q := i * M + (k + 1) % M
				idx.append_array([p, q, p + M, q, q + M, p + M])
	func _ready() -> void: add_to_group("observe_subjects")

	func observe_subject(_eye: Vector3, _fwd: Vector3) -> Dictionary:
		if a.sp == "parrotfish" and _eye.distance_to(a.body.pos) > 7.0: return {}      # by moonlight a sleeper beside a coral cannot be told from it farther off
		var c: Vector3 = a.body.back(float(a.p.len_m) * 0.3) if a.sp == "moray" and a.state != "rest" else a.body.pos; var r: float = float(a.p.len_m) * (0.55 if a.sp == "grouper" or a.state == "rest" else 0.8 if a.sp == "parrotfish" else 0.4)
		if a.partner != null and a.partner.get("body") != null and a.doing.begins_with("hunting together") or a.state in ["ask", "asked"] and a.partner != null and a.partner.get("body") != null:
			var o: Vector3 = a.partner.body.pos
			if o.distance_to(c) < 3.5: r = maxf(r, o.distance_to(c) * 0.5 + 0.3); c = (c + o) * 0.5
		return {"id": name, "species": a.sp, "name": a.p.label, "pos": c, "radius": r, "calm": 0.2 if a.spooked else 1.0, "doing": a.doing}

	func draw(dt: float) -> void:
		var L: float = a.p.len_m; var b = a.body; var eel: bool = a.sp == "moray"
		ph += dt * (5.0 + 6.0 * b.speed) * (0.8 if eel else 1.0)
		mat.set_shader_parameter("base", (look.base as Color).lerp(look.pale, a.pale))
		global_transform = Transform3D(Basis.IDENTITY, b.pos)
		var P := PackedVector3Array(); var F: Vector3 = b.fwd(); var up := Vector3.UP
		var sway: float = clampf(b.speed / 1.2, 0.18, 1.0); var hs: float = a.shake * 0.42 * sin(Time_.x(a) * TAU * 4.5)
		var side0 := F.cross(up).normalized() if absf(F.y) < 0.98 else Vector3(cos(b.yaw), 0, -sin(b.yaw))
		var gl := 0.0
		if a.look_at != null and b.speed < 1.4 and not eel: gl = clampf((a.look_at - b.pos).normalized().dot(side0), -1.0, 1.0)
		glance = lerpf(glance, gl, 1.0 - exp(-4.0 * dt)); hs += glance * 0.22
		var V := PackedVector3Array(); var spine: Array = []
		for i in N:
			var u := float(i) / (N - 1); var c: Vector3; var t: Vector3
			if eel:
				c = b.back(u * L) - b.pos; t = (b.back(maxf(u * L - 0.06, 0.0)) - b.back(u * L + 0.06)).normalized()
				if t.length() < 0.5: t = F
				var s := t.cross(up).normalized()
				if s.length() < 0.5: s = side0
				c += s * sin(ph - u * 9.0) * 0.10 * u * clampf(b.speed / 0.5, 0.0, 1.0)
			else:
				c = -F * (u - 0.35) * L; t = F
				c += side0 * (sin(ph - u * 4.5) * 0.10 * L * u * u * sway + hs * L * maxf(0.0, 0.45 - u) * 0.9)
			spine.append([c, t])
		for i in N:
			var u := float(i) / (N - 1); var t: Vector3 = spine[i][1]; var s := t.cross(up).normalized()
			if s.length() < 0.5: s = side0
			var n := s.cross(t).normalized(); var hh: float; var ww: float
			if eel: hh = L * 0.047 * (0.55 + 0.9 * smoothstep(0.0, 0.10, u)) * (1.0 - 0.75 * pow(u, 1.8)) * (1.15 if u > 0.12 else 1.0); ww = hh * lerpf(0.75, 0.42, u)
			else:
				var e := pow(clampf(u / 0.34, 0.0, 1.0), 0.62) if u < 0.34 else lerpf(1.0, 0.25, smoothstep(0.34, 0.88, u))
				hh = L * 0.165 * maxf(e, 0.10); ww = hh * lerpf(0.62, 0.35, u)
				if u > 0.88: hh = L * lerpf(0.045, 0.13, (u - 0.88) / 0.12); ww = 0.006      # the tail fin, round
			var open: float = a.gape * (0.055 if eel else 0.10) * L * clampf(1.0 - u / (0.10 if eel else 0.16), 0.0, 1.0)
			for k in M:
				var g := TAU * k / M; var y := sin(g); var d := n * y * hh + s * cos(g) * ww
				d += n * (open * (0.45 if y > 0.05 else -1.0 if y < -0.05 else 0.0))
				V.append(spine[i][0] + d)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in idx: st.add_vertex(V[q])
		var pt := func(u: float, h: float, sx: float) -> Vector3:
			var i := clampi(int(u * (N - 1)), 0, N - 1); var t: Vector3 = spine[i][1]; var s := t.cross(up).normalized()
			if s.length() < 0.5: s = side0
			return spine[i][0] + s.cross(t).normalized() * h * L + s * sx * L
		var tri := func(x: Vector3, y: Vector3, z: Vector3) -> void:
			for q in [x, y, z, x, z, y]: st.add_vertex(q)
		if eel:
			for i in range(2, N - 1):
				var u := float(i) / (N - 1); var w := 1.0 / (N - 1); var h0 := 0.075 * (1.0 - 0.5 * u); tri.call(pt.call(u, 0.02, 0), pt.call(u + w, 0.02, 0), pt.call(u, h0, 0)); tri.call(pt.call(u + w, 0.02, 0), pt.call(u + w, h0 * 0.95, 0), pt.call(u, h0, 0))
		else:
			var up_: float = 0.15 + 0.07 * (0.35 + a.fin)
			tri.call(pt.call(0.30, 0.14, 0), pt.call(0.72, 0.07, 0), pt.call(0.42, up_ + 0.02, 0)); tri.call(pt.call(0.42, up_ + 0.02, 0), pt.call(0.72, 0.07, 0), pt.call(0.76, up_ - 0.02, 0))      # back fin
			tri.call(pt.call(0.62, -0.09, 0), pt.call(0.76, -0.06, 0), pt.call(0.76, -0.16, 0))
			for sx in [-1.0, 1.0]:                                             # breast fins scull
				var fl: float = 0.05 * sin(ph * 0.55 + sx); tri.call(pt.call(0.34, -0.03, 0.085 * sx), pt.call(0.36, -0.08, 0.08 * sx), pt.call(0.52, -0.06 + fl, 0.20 * sx))
				tri.call(pt.call(0.38, -0.13, 0.03 * sx), pt.call(0.44, -0.13, 0.03 * sx), pt.call(0.52, -0.21, 0.06 * sx))
				var ey: Vector3 = pt.call(0.12, 0.055, 0.052 * sx); var r2 := L * 0.017
				for q in 6:                                                    # an eye, so one sees where it looks
					var g0 := TAU * q / 6; var g1 := TAU * (q + 1) / 6; tri.call(ey + side0 * sx * 0.012, ey + F * cos(g0) * r2 + up * sin(g0) * r2 + side0 * sx * 0.008, ey + F * cos(g1) * r2 + up * sin(g1) * r2 + side0 * sx * 0.008)
		st.generate_normals(); im.clear_surfaces(); st.commit(im)

## A ray: a flat diamond whose edges ripple as it glides and beat when it digs, and a thin tail.
class RaySkin:
	extends LifeSkin
	const U := 11
	const W := 6                          # across one wing
	func draw(dt: float) -> void:
		var L: float = a.p.len_m; var b = a.body; var F: Vector3 = b.fwd(); var S := F.cross(Vector3.UP).normalized(); var up := S.cross(F).normalized()
		ph += dt * (2.6 + 3.0 * b.speed + 7.0 * a.shake)
		mat.set_shader_parameter("base", (look.base as Color).lerp(look.pale, a.pale)); global_transform = Transform3D(Basis.IDENTITY, b.pos)
		var amp: float = 0.03 + 0.05 * clampf(b.speed, 0.0, 1.5) + 0.12 * a.shake; if a.state == "bury": amp = 0.004
		var P: Array = []
		for i in U:
			var u := float(i) / (U - 1); var w: float = 0.50 * L * (pow(sin(PI * pow(u, 0.85)), 0.8) if u < 1.0 else 0.0) + 0.03 * L; var row: Array = []
			for k in range(-W, W + 1):
				var x := float(k) / W; var edge := x * x; var thick: float = 0.055 * L * (1.0 - edge) * (1.0 - 0.6 * u)
				var y: float = amp * edge * sin(ph - u * 5.0) + amp * 0.5 * edge
				row.append([-F * (u - 0.45) * L * 0.85 + S * x * w + up * (y + thick), -F * (u - 0.45) * L * 0.85 + S * x * w + up * (y - 0.01)])
			P.append(row)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in U - 1:
			for k in 2 * W:
				for q in [[i, k, 0], [i, k + 1, 0], [i + 1, k, 0], [i, k + 1, 0], [i + 1, k + 1, 0], [i + 1, k, 0], [i, k, 1], [i + 1, k, 1], [i, k + 1, 1], [i, k + 1, 1], [i + 1, k, 1], [i + 1, k + 1, 1]]: st.add_vertex(P[q[0]][q[1]][q[2]])
		var root: Vector3 = -F * 0.46 * L; var tip: Vector3 = -F * 1.35 * L + S * 0.10 * L * sin(ph * 0.4) + up * 0.05
		for e in [S, up]:                                                      # the tail, and two eyes that stand up
			for q in [root + e * 0.018 * L, tip, root - e * 0.018 * L, root + e * 0.018 * L, root - e * 0.018 * L, tip]: st.add_vertex(q)
		for sx in [-1.0, 1.0]:
			var c: Vector3 = F * 0.20 * L + S * sx * 0.07 * L + up * 0.055 * L; var r: float = 0.028 * L
			for q in 4:
				var g0 := TAU * q / 4; var g1 := TAU * (q + 1) / 4
				for v in [c + up * r * 1.6, c + (F * cos(g1) + S * sin(g1)) * r, c + (F * cos(g0) + S * sin(g0)) * r, c + up * r * 1.6, c + (F * cos(g0) + S * sin(g0)) * r, c + (F * cos(g1) + S * sin(g1)) * r]: st.add_vertex(v)
		st.generate_normals(); im.clear_surfaces(); st.commit(im)

class Time_:
	static func x(_a) -> float: return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
