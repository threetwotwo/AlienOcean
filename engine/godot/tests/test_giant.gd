## Giant swimmer test 0.1.1 (fish/giant_swimmer.gd): the light whale and manta stay inside their limits and are touched where they are seen.
## Pass checks (written first): 3 detail levels, near <= 20,000 triangles, middle <= 5,000, far <= 1,000, one material each; every level the
## same size within 3 %; hulls closed and within 0.35 m (whale) / 0.12 m (manta) of the moving skin over a whole beat; the still stand-in's
## path, speed and grab slots unchanged; the skin's outer side faces out; no jump of the skin when the phase wraps (< 1 mm).
## Run: godot --headless --path . --script res://tests/test_giant.gd     (-- --fault hull: hulls left still, -- --fault winding: skin inside out; both must FAIL)
extends SceneTree

const Species := preload("res://blockout/blockout_species.gd")
const LIMIT := [20000, 5000, 1000]
const NEAR := {"humpback": 0.35, "manta": 0.12}
var bad := 0

func _initialize() -> void: _run.call_deferred()

func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])

## fish/giant.gdshader lift(), line for line: the skin's height at object point p for phase ph
func _lift(p: Dictionary, v: Vector3, c: Color, ph: float) -> float:
	var u: float = v.z / float(p.length) + 0.5
	if p.mode == "flap":
		if c.b < 0.5: return 0.0
		var half := float(p.span) * 0.5
		return Species.wing_disp(p, minf(absf(v.x) / half, 1.0), u, ph, half)
	if c.r > 0.0: u = lerpf(GiantSwimmer.FIN_U, u, 0.35)
	var y: float = float(p.amp) * float(p.length) * Species.envelope(p, u) * sin(ph - float(p.k) * u - 0.5 * c.g * c.g)
	return y + GiantSwimmer.FIN_AMP * float(p.length) * c.r * c.r * sin(0.5 * ph - 1.2 * c.r)

func _run() -> void:
	var still := "hull" in OS.get_cmdline_user_args()
	var inside_out := "winding" in OS.get_cmdline_user_args()
	for sp in ["humpback", "manta"]:
		if not GiantSwimmer.available(sp): _res(sp, false, "asset missing: tools/fetch_assets.py"); continue
		var g := GiantSwimmer.new(); g.species = sp; g.paused = true; root.add_child(g)
		var old = preload("res://blockout/blockout_rider.gd").new(); old.species = sp; old.paused = true; root.add_child(old)
		await physics_frame
		var box0 := AABB(); var tris := []; var skins := g.find_children("skin*", "MeshInstance3D", true, false)
		for i in skins.size():
			var m: Mesh = skins[i].mesh; tris.append(m.surface_get_array_index_len(0) / 3); var bx := m.get_aabb()
			if i == 0: box0 = bx
			_res("%s level %d" % [sp, i], tris[i] <= LIMIT[i] and m.get_surface_count() == 1 and (bx.size - box0.size).length() < 0.03 * box0.size.length(), "%d triangles, %.2f x %.2f x %.2f m" % [tris[i], bx.size.x, bx.size.y, bx.size.z])
		_res(sp + " slots", skins.size() == 3 and g.slots() == old.slots() and g.speed == old.speed and g.perimeter() == old.perimeter(), str(g.slots()))
		# the moving skin against the moving hulls: how far any skin point lies outside all of them
		var a: Array = skins[0].mesh.surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
		# skin side out: the game draws only the outer side, so a sheet wound the wrong way shows the back where the belly should be
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var vol := {"body": 0.0, "side fins": 0.0, "flukes": 0.0}; var turned := 0; var flip := -1.0 if inside_out else 1.0
		for i in range(0, I.size(), 3):
			var p0 := V[I[i]]; var p1 := V[I[i + 1]]; var p2 := V[I[i + 2]]; var k: Color = C[I[i]] + C[I[i + 1]] + C[I[i + 2]]; var part := "body" if sp == "manta" or k.r + k.g < 0.001 else ("side fins" if k.r > k.g else "flukes")
			vol[part] -= flip * p0.dot(p1.cross(p2)) / 6.0      # Godot's front face runs clockwise
			if (p1 - p0).cross(p2 - p0).dot(N[I[i]] + N[I[i + 1]] + N[I[i + 2]]) * flip > 0.0: turned += 1
		_res(sp + " skin side out", vol.body > 0.0 and (sp == "manta" or (vol["side fins"] > 0.0 and vol.flukes > 0.0)) and turned < I.size() / 3 * 0.02, "body %.2f, side fins %.2f, flukes %.2f cubic metres, %d triangles against their light" % [vol.body, vol["side fins"], vol.flukes, turned])
		var planes := []
		for h in g._hulls: planes.append(_planes(h[0].shape))
		var worst := 0.0; var at := Vector3.ZERO
		for step in 8:
			var ph := TAU * 2.0 * step / 8.0
			if not still or step == 0: g._swim(ph / g.omega)
			for i in range(0, V.size(), 11):
				if sp == "manta" and C[i].b < 0.5: continue      # horns and the thread of a tail are not touched
				var q := V[i] + Vector3(0, _lift(g.prof, V[i], C[i], ph), 0); var best := 1e9
				for k in planes.size():
					var l: Vector3 = g._hulls[k][0].transform.affine_inverse() * q; var out := -1e9
					for pl in planes[k]: out = maxf(out, pl.distance_to(l))
					best = minf(best, out)
				if best > worst: worst = best; at = V[i]
		_res(sp + " touched where seen", worst < NEAR[sp], "skin at most %.2f m outside its hulls, at %s" % [worst, at])
		var jump := 0.0
		for i in range(0, V.size(), 37): jump = maxf(jump, absf(_lift(g.prof, V[i], C[i], 2.0 * TAU) - _lift(g.prof, V[i], C[i], 0.0)))
		_res(sp + " no jump at the wrap", jump < 0.001, "%.5f m" % jump)
		g.free(); old.free()
	print("GIANT test: ", "all pass" if bad == 0 else "%d failed" % bad); quit(1 if bad else 0)

func _planes(s: ConvexPolygonShape3D) -> Array:
	var p := s.points; var c := Vector3.ZERO; var out := []
	for v in p: c += v / p.size()
	for i in p.size():
		for j in range(i + 1, p.size()):
			for k in range(j + 1, p.size()):
				var n := (p[j] - p[i]).cross(p[k] - p[i])
				if n.length() < 1e-6: continue
				var pl := Plane(n.normalized(), p[i]); if pl.distance_to(c) > 0.0: pl = -pl
				var ok := true
				for v in p:
					if pl.distance_to(v) > 1e-3: ok = false; break
				if ok: out.append(pl)
	return out
