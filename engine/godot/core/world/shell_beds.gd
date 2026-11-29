## Shell beds 0.1.0 (Audit lagoon slice gaps thread, 29 Nov 2026): the Debris Maker's shell beds on open sand, ported from
## life/debris_maker/world/handover_v82/debris_world.js (DebrisWorld.grow, section "shell beds", and stageOf), with the maker's own
## shell meshes (assets/world/shells/shell_meshes.json, tools/shell_beds/extract_shells.py; debris.js rev 4, four stages).
## Gary 29 Nov 02:48Z: "We had a shell thread that did shell work with its levels of degradation. Use those assets?"
##
## The rule (as debris_world.js): animals live where the floor suits them; the shells lying on the floor are the deaths of the last
## decades. Shells on 1 m2 = living density x (shell lifetime / animal lifetime), Poisson. Each shell's age is drawn from the shell
## lifetime (taphonomic half-life ~30 yr, Kidwell & Bosence 1991) and sets its stage (fresh < 0.5 yr < broken < 2 < colonised < 8 <
## encrusted); in the calm lagoon nothing rolls them, so wear is 0 (no rubble/gravel). Sizes log-uniform in the bed's range.
## Sand beds only here: cockle (Fragum) and cone (Conus). Top shells and giant clams live on lit hard ground (a later port, with rock).
## Deterministic per 1 m cell (hash of the cell and the seed): the same shells come back whenever a cell is rebuilt.
## Pure data: no nodes. adapters/godot/shell_bed_view.gd streams them round the eye and seats them on the floor.
class_name ShellBeds
extends RefCounted

const SHELL_TAU := 30.0
## Burial (sand audit 29 Nov, root of the far 'dark pebble' field): debris_world.js lets every shell of the last decades lie on top, but
## lagoon sand is turned over by burrowers (callianassid shrimp mounds, ripple migration) and a shell on the surface is buried within a
## couple of years on average (the taphonomically active zone mixes it down; exhumation brings few back). Shells SEEN on the sand =
## those neither destroyed (30 yr) nor buried (BURY_TAU): the visible lifetime is 1 / (1/30 + 1/2) = 1.9 yr. So far fewer lie on top
## (cockle 0.38/m2, cone 0.015/m2) and they are young: mostly fresh, broken and colonised (bleached white to grey-filmed), few
## pink-crusted, as the clean sand of the v7c key frame and lagoon photos. Was: 30 yr of shells exposed, 77 % filmed-and-crusted dark.
const BURY_TAU := 2.0
static func visible_tau() -> float: return 1.0 / (1.0 / SHELL_TAU + 1.0 / BURY_TAU)
const BEDS := {
	"cockle": {"dens": 0.6, "life": 3.0, "b": [0.025, 0.045]},
	"cone": {"dens": 0.08, "life": 10.0, "b": [0.025, 0.06]},
}
const STAGES := ["fresh", "broken", "colonised", "encrusted"]
const MESHES := "res://assets/world/shells/shell_meshes.json"

var seed := 1
var density_k := 1.0          # art lever on the survey densities (1 = the maker's low-end reef survey values)

static func stage_of(age: float) -> String:
	## debris_world.js stageOf with wear 0 (calm lagoon) and b above gravel size
	if age < 0.5: return "fresh"
	if age < 2.0: return "broken"
	if age < 8.0: return "colonised"
	return "encrusted"

static func _h(a: int, b: int, c: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff

func cell_shells(ix: int, iz: int) -> Array:
	## the shells of the 1 m cell [ix, ix+1) x [iz, iz+1) (Godot x, z metres): [{kind, stage, variant, x, z, b, yaw, sink}]
	var out := []
	var k := 0
	for kind in BEDS:
		k += 1
		var B: Dictionary = BEDS[kind]
		var rng := RandomNumberGenerator.new(); rng.seed = _h(ix, iz, seed * 31 + k)
		var lam: float = float(B.dens) * density_k * visible_tau() / float(B.life)
		var L := exp(-lam); var p := 1.0; var n := 0
		while true:   # Poisson (Knuth), as debris_world.js
			p *= rng.randf()
			if p <= L: break
			n += 1
		for t in n:
			var age := -visible_tau() * log(1.0 - rng.randf() * 0.999)   # the ages of the shells still on top
			var b0: float = B.b[0]; var b1: float = B.b[1]
			out.append({"kind": kind, "stage": stage_of(age), "variant": rng.randi() % 2,
				"x": ix + rng.randf(), "z": iz + rng.randf(), "b": b0 * pow(b1 / b0, rng.randf()), "yaw": rng.randf() * TAU,
				"sink": 0.3 * rng.randf() * age / (age + 10.0)})   # older shells lie a little deeper in the sand
	return out

static var _meshes := {}

static func mesh(key: String) -> Dictionary:
	## {mesh: ArrayMesh in Godot frame (y up, base at y = 0), b: its size m, h: its height m} for kind|stage|variant|detail, or {}
	if _meshes.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(MESHES))
		if j == null: push_error("ShellBeds: no " + MESHES); return {}
		for kk in j.meshes: _meshes[kk] = {"src": j.meshes[kk]}
	if not _meshes.has(key): return {}
	var e: Dictionary = _meshes[key]
	if not e.has("mesh"):
		var s: Dictionary = e.src
		var pos := Marshalls.base64_to_raw(s.pos).to_float32_array()
		var nr := Marshalls.base64_to_raw(s.nrm); var cb := Marshalls.base64_to_raw(s.col); var ib := Marshalls.base64_to_raw(s.idx)
		var nv := pos.size() / 3
		var V := PackedVector3Array(); V.resize(nv); var N := PackedVector3Array(); N.resize(nv); var C := PackedColorArray(); C.resize(nv)
		var hmax := 0.0
		for i in nv:
			V[i] = Vector3(pos[3 * i], pos[3 * i + 2], -pos[3 * i + 1])   # island (x, y, z up) -> Godot (x, z, -y)
			hmax = maxf(hmax, pos[3 * i + 2])
			N[i] = Vector3(nr.decode_s8(3 * i), nr.decode_s8(3 * i + 2), -nr.decode_s8(3 * i + 1)).normalized()
			C[i] = Color8(cb[4 * i], cb[4 * i + 1], cb[4 * i + 2]).srgb_to_linear()   # the maker writes sRGB bytes; the seabed material wants linear paint
		var I := PackedInt32Array()
		if s.i32: I = ib.to_int32_array()
		else:
			I.resize(ib.size() / 2)
			for i in I.size(): I[i] = ib.decode_u16(2 * i)
		for t in I.size() / 3:   # the maker winds CCW round outward normals (checked: 197 of 200); Godot's front faces are clockwise, so flip
			var a := I[3 * t + 1]; I[3 * t + 1] = I[3 * t + 2]; I[3 * t + 2] = a
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		e["mesh"] = m; e["b"] = float(s.b); e["h"] = hmax
	return e
