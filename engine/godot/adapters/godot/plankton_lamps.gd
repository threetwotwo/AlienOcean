class_name PlanktonLamps
extends Node3D
## The glow lights the place 1.0.0 (2 Jan 2027; Gary on pictures of a glow in a rocky bay: "These look prettty good"): sand, stones and plants near stirred water stand in its blue light. A few round lamps without shadows
## (adapters/godot/round_lamp.gd) stand where the light is: one goes with each swimmer that tears the water, the others stay behind in the wake and go out with it. Each comes up and goes down by itself, so none is seen to
## jump. Swimmers are left out (SeaFloorMap.MOVER_LAYER): they have a light of their own, and their shape stays dark (look/plankton_lit.gdshader). AO_PLANKTON_LAMPS=0 = off.
static var ON := OS.get_environment("AO_PLANKTON_LAMPS") != "0"
const COUNT := 8                       # lamps at most, the strongest near her eye
const EVERY := 0.28; const STAYS := 1.1      # s between two lamps left behind, s until one is a third
const HUE := Color(0.0, 0.33, 1.0)     # (sRGB) the glow's blue, as sand throws it back
var lumens := 2.2                      # of a metre long swimmer at full light
var _pool: Array = []; var _left: Array = []; var _power := {}; var _t := 0.0; var _drop := {}

func _ready() -> void:
	top_level = true
	for i in COUNT: var l := RoundLamp.new(); l.light_color = HUE; l.light_specular = 0.35; l.light_intensity_lumens = 0.0; l.visible = false; l.light_cull_mask = 0xFFFFF & ~(1 << (SeaFloorMap.MOVER_LAYER - 1) | 1 << (SeaFloorMap.SEA_LAYER - 1) | 1 << (SeaFloorMap.EYE_LAYER - 1)); add_child(l); _pool.append(l)

func rest() -> void:
	_left.clear(); _power.clear(); _drop.clear()
	for l in _pool: l.visible = false

## rows: what Plankton.gather gives the water, four vectors a body (front, radius | back, radius | speed, weight | speed, how slim)
func go(rows: PackedVector4Array, eye: Vector3, sea_y: float, dt: float) -> void:
	_t += dt; var now := {}
	for i in range(0, rows.size(), 4):      # what swims close together lights as one
		var a := rows[i]; var v := rows[i + 2]; var sp := Vector3(v.x, v.y, v.z).length(); var r := a.w
		var k := smoothstep(0.35, 2.2, sp * clampf(pow(r / 0.10, 0.35), 0.55, 1.25)) * v.w * clampf(pow(r / 0.12, 1.3), 0.1, 9.0) * (1.0 - 0.45 * rows[i + 3].w)
		if k < 0.01: continue
		var b := rows[i + 1]; var mid := Vector3(a.x + b.x, a.y + b.y, a.z + b.z) * 0.5; var best := ""
		for q: String in now: if (now[q][0] as Vector3).distance_to(mid) < 1.1 + 2.0 * r: best = q; break
		if best == "": now[str(now.size())] = [mid, k, k, r]
		else: var q: Array = now[best]; q[0] = (q[0] as Vector3).lerp(mid, k / (q[1] + k)); q[1] += k; q[2] = maxf(q[2], k); q[3] = maxf(q[3], r)
	var all := []; var seen := {}
	for n in now:
		var q: Array = now[n]; var full := minf(q[2] + 0.25 * (q[1] - q[2]), 12.0); var id := ""
		for o: String in _power: if not seen.has(o) and (_power[o][0] as Vector3).distance_to(q[0]) < 1.2 + 2.0 * q[3]: id = o; break
		if id == "": id = str(_t) + n; _power[id] = [q[0], 0.0, q[3]]; _drop[id] = _t
		seen[id] = true; var p: Array = _power[id]; p[0] = q[0]; p[1] = lerpf(p[1], full, 1.0 - exp(-dt / 0.15)); p[2] = q[3]
		if _t - _drop[id] > EVERY: _drop[id] = _t; _left.append([q[0], p[1] * 0.9, _t, p[2]])
	for id in _power.keys():
		if not seen.has(id): _power[id][1] *= exp(-dt / 0.3)
		if _power[id][1] < 0.004: _power.erase(id); _drop.erase(id)
		else: all.append([_power[id][0], _power[id][1] * 0.6, _power[id][2]])
	_left = _left.filter(func(q): return _t - q[2] < 4.0 * STAYS)
	for q in _left: var age: float = _t - q[2]; all.append([q[0], q[1] * smoothstep(0.0, 0.35, age) * exp(-age / STAYS) * (1.0 - smoothstep(3.0 * STAYS, 4.0 * STAYS, age)), q[3]])
	# many lights left close together are one: joined until the lamps reach
	while all.size() > COUNT:
		var x := 0; var y := 1; var least := INF
		for i in all.size(): for j in range(i + 1, all.size()): var d := (all[i][0] as Vector3).distance_to(all[j][0]) * minf(all[i][1], all[j][1]); if d < least: least = d; x = i; y = j
		var s: float = all[x][1] + all[y][1]; all[x] = [(all[x][0] as Vector3).lerp(all[y][0], all[y][1] / maxf(s, 1e-6)), s, maxf(all[x][2], all[y][2])]; all.remove_at(y)
	for i in COUNT:
		var l: RoundLamp = _pool[i]; l.visible = i < all.size() and all[i][1] > 0.003; if not l.visible: continue
		var at: Vector3 = all[i][0]; at.y = minf(at.y, sea_y - 0.1); l.global_position = at; l.omni_range = clampf(3.2 + 45.0 * float(all[i][2]) * float(all[i][2]), 3.2, 12.0); l.light_intensity_lumens = lumens * float(all[i][1])
