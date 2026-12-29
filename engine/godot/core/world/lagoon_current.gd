## Lagoon current 0.1.0 (core/world; Audit lagoon slice gaps thread, 29 Nov 2026): the water's velocity at any point, PORTED from the
## Unreal OceanWorld plugin v7 (archive ue_era/ocean: plugin_v7 OceanModel.cpp Velocity / MeanCurrent / DepthFactors, design.md 6.9)
## and improved with what Thalassa v20.19 had that the plugin lacked (style/world-data.js getWaterCurrent: a current that varies
## from place to place and moves the snow and the swimmer). Gary 29 Nov 01:51Z: "port the current, improve on it", 01:52Z "Ue5 era also
## had current ... see if thalassa can improve upon that work".
## Layers (all in m/s, Godot axes x, y up, z; headings as SeaSpectrum's, angle in the x-z plane):
##   1. Wave orbits (plugin Velocity): linear finite-depth theory over the SAME spectrum the FFT sea draws (SeaSpectrum.LAGOON,
##      discretised: log k x direction cells, the strongest kept), so the surge that rocks a swimmer or a blade is the drawn sea's.
##      u = a w cosh(k(z+h))/sinh(kh) cos(theta), w_up = a w sinh(k(z+h))/sinh(kh) sin(theta)  (plugin DepthFactors, overflow-safe).
##   2. Stokes drift of those waves (plugin: a^2 w k cosh(2k(z+h)) / (2 sinh^2 kh)).
##   3. Wind drift (plugin; Madsen 1977): the surface moves at 3 % of the wind less the resolved Stokes drift, in a layer of
##      e-folding depth 0.7 m (Ardhuin et al. 2009).
##   4. Tide current from continuity (plugin): the water behind the site fills and empties through it, U = L_behind x d(tide)/dt / h,
##      shoreward, with the 1/7 power-law bottom boundary layer (8/7 ((z+h)/h)^(1/7)). Physical game-time rate.
##   5. Cross-reef wave pumping (plugin; Lowe et al. 2009): 0.14 m/s per m of offshore Hrms above 0.7 m x (Tp/7)^0.4. Zero in calm
##      weather; it comes alive with a storm swell.
##   6. NEW (the Thalassa improvement, done physically): eddies. Thalassa's current varied from place to place by hand (a stream
##      through the arch, a canyon jet). Real lagoon water varies because the flow over the rough bed turns over in eddies: a
##      divergence-free curl-noise field (Bridson et al. 2007) at two scales (4 m and 1 m), each eddy's speed from Kolmogorov
##      u_l = (eps l)^(1/3) with the dissipation eps = c_d |U_bed|^3 / h of the mean flow plus the surge (Rogers 2013 c_d 0.01 on
##      sand), carried by the mean flow and turning over in l / u_l (frozen turbulence, Taylor). So the water is never uniform,
##      never still, and stronger where the flow is stronger, with no hand-placed streams.
## Not yet (the next step): flow around solids (Bridson's distance ramp to the dress hulls: water goes round a rock, speeds through
## the arch, shelters in its lee) needs a distance query; set `solid_distance` (Callable(p) -> m) when one exists.
class_name LagoonCurrent
extends RefCounted

const G := 9.81
const WIND_DRIFT_DEPTH := 0.7      # m (plugin WindDriftDepth)
const WATER_BEHIND := 1000.0       # m of lagoon between the site and the shore (plugin WaterBehindSite)
const SHORE_DEG := 25.0            # heading from the reef crest toward the shore (plugin ShorewardHeadingDeg)
const C_D_SAND := 0.01             # mean-flow drag on sand (Rogers 2013; flow_proto.py C_D)
const EDDY_L := [4.0, 1.0]         # m: the two eddy scales
const NK := 36                     # spectrum cells: log k
const NSUB := 5                     # readings across one cell in k
const NTH := 16                    # and direction
const KEEP := 64                   # strongest components kept
const K_LO := 0.03                 # rad/m (210 m waves)
const K_HI := 40.0                 # rad/m (16 cm: shorter ones carry no orbit worth having below the surface)

var params: Dictionary             # the sea (SeaSpectrum.LAGOON by default)
var offshore_hs := 1.0             # m, the open sea's swell before the reef (SeaSpectrum.OPEN_OCEAN), for pumping
var offshore_tp := 12.0
var depth := 2.4                   # m, still water over the bed at the site (LagoonWaterField.level - bed)
var tide_rate := 0.0               # m per game second (LagoonWaterField.set_clock sets it)
var lee := 1.0                     # share of the water's motion that reaches a sheltered place (a level's "lee"; 1 = open to the sea)
var eddy_k := 1.0                  # art lever on layer 6 (1 = Kolmogorov)
var streams: Array = []            # a level's own streams, [line, radius, speed, box] (set_streams)
var way := 1.0                     # which way they run and how hard: the tide's turn, -1 to 1
var more := Callable()             # (p: Vector3) -> Vector3: water a level's own puzzle moves (blockout/blockout_puzzle.gd: rivers with calm behind their rocks, streams a stone turns), added to its streams
var solid_distance: Callable       # optional (p: Vector3) -> m to the nearest solid (not used yet)
var comps: Array = []              # [dir_x, dir_z, k, w, a, phase]
var stokes_surface := Vector3.ZERO
var surge_rms := 0.0               # m/s rms orbital speed at the bed
var wind_drift := 0.0              # m/s at the surface
var pump := 0.0                    # m/s depth mean, shoreward
var _wind_dir := 0.0
var _memo := {}                    # mean() by 2 cm depth step and depth (it varies with depth only); refresh() clears it
# The game asks for the water at 4 or more points every step (the swimmer, her suit, the fish), and the tide moves on every step. What
# does not change from step to step is kept (24 Dec 2026, thread "Audit the Unreal to Godot move": 990 us for four asks before, now 170):
var _drift := {}                   # the waves' and the wind's share of a mean row, by depth step and water depth in mm (the sea's alone: configure() clears it)
var _o_k := PackedFloat64Array(); var _o_x := PackedFloat64Array(); var _o_z := PackedFloat64Array(); var _o_w := PackedFloat64Array()     # comps from the longest wave to the shortest, for orbit()
var _o_aw := PackedFloat64Array(); var _o_ph := PackedFloat64Array(); var _o_den := PackedFloat64Array(); var _o_h := -1.0
var _eddy := []                    # [water depth, eddy_k, carrying flow, [[size, speed, turnover time]...]]; refresh() clears it
static var _cells := {}            # the noise in one cell of its grid, by cell (_cell)

func _init(p: Dictionary = SeaSpectrum.LAGOON) -> void:
	configure(p)

func configure(p: Dictionary) -> void:
	params = p
	depth = float(p.get("depth", depth))
	var d := SeaSpectrum.derive(p)
	_wind_dir = d.wind
	var a0 := log(K_LO); var b0 := log(K_HI); var dth := TAU / NTH
	var all := []
	for i in NK:
		for j in NTH:
			var k := exp(a0 + (b0 - a0) * (i + 0.5) / NK)
			var th := -PI + (j + 0.5) * dth
			# variance (m^2) in the cell and its middle by energy: read at NSUB points, since a swell's peak is narrower than a cell
			var e := 0.0; var ek := 0.0
			for q in NSUB:
				var kq := k * exp((b0 - a0) / NK * ((q + 0.5) / NSUB - 0.5))
				var eq := SeaSpectrum.spectrum(kq * cos(th), kq * sin(th), d) * kq * kq * (b0 - a0) / (NK * NSUB) * dth
				e += eq; ek += eq * kq
			if e <= 0.0: continue
			k = ek / e
			var w := sqrt(G * k * tanh(k * depth))      # finite-depth dispersion (plugin SolveWavenumber, here k given)
			var ph := fposmod(sin(float(i * 131 + j * 17) * 12.9898) * 43758.5453, 1.0) * TAU   # fixed phases
			all.append([cos(th), sin(th), k, w, sqrt(2.0 * e), ph, e])
	all.sort_custom(func(x, y): return x[6] > y[6])
	comps = all.slice(0, KEEP)
	var by_k := comps.duplicate(); by_k.sort_custom(func(x, y): return x[2] < y[2])
	for a in [_o_k, _o_x, _o_z, _o_w, _o_aw, _o_ph]: a.clear()
	for c in by_k: _o_k.append(c[2]); _o_x.append(c[0]); _o_z.append(c[1]); _o_w.append(c[3]); _o_aw.append(c[4] * c[3]); _o_ph.append(c[5])
	_o_h = -1.0; _drift.clear(); refresh()
	_readouts()

func _depth_factors(k: float, z: float, h: float) -> Vector3:
	## plugin DepthFactors: (cosh k(z+h)/sinh kh, sinh k(z+h)/sinh kh, cosh 2k(z+h) / (2 sinh^2 kh)), z in [-h, 0]
	var e1 := exp(k * z); var e2 := exp(-k * (z + 2.0 * h)); var den := maxf(1.0 - exp(-2.0 * k * h), 1e-6)
	return Vector3((e1 + e2) / den, (e1 - e2) / den, exp(2.0 * k * z) * (1.0 + exp(-4.0 * k * (z + h))) / (den * den))

func _readouts() -> void:
	var sv := 0.0; stokes_surface = Vector3.ZERO
	for c in comps:
		var f := _depth_factors(c[2], -depth, depth)
		var ub: float = c[4] * c[3] * f.x
		sv += 0.5 * ub * ub
		var s := _depth_factors(c[2], 0.0, depth)
		var us: float = c[4] * c[4] * c[3] * c[2] * s.z
		stokes_surface += Vector3(c[0], 0.0, c[1]) * us
	surge_rms = sqrt(sv)
	var along := stokes_surface.x * cos(_wind_dir) + stokes_surface.z * sin(_wind_dir)
	wind_drift = maxf(0.0, 0.03 * float(params.get("U10", 2.5)) - along)
	var hrms := offshore_hs / 1.416
	pump = 0.14 * maxf(0.0, hrms - 0.7) * pow(offshore_tp / 7.0, 0.4)

func refresh() -> void:
	## call when depth or tide_rate change (LagoonWaterField.set_clock does)
	_memo.clear(); _eddy.clear()

func mean(z_below: float, h := -1.0) -> Vector3:
	## everything but the orbits, at z_below m under the still surface (plugin MeanCurrent); tabulated per 2 cm of depth and
	## interpolated linearly between rows (no steps when the eye moves up or down: Gary's no-jitter rule)
	var hh := depth if h <= 0.0 else h
	var zq := clampf(z_below, 0.0, hh) * 50.0
	var i0 := floori(zq)
	var a := _mean_row(i0, hh); var b := _mean_row(i0 + 1, hh)
	return a.lerp(b, zq - i0)

func _mean_row(i: int, hh: float) -> Vector3:
	var key := Vector2i(i, int(roundf(hh * 1000.0)))
	if _memo.has(key): return _memo[key]
	var zc := -minf(i / 50.0, hh)
	var v: Vector3 = _drift.get(key, Vector3.INF)
	if v == Vector3.INF:
		var h := key.y / 1000.0; var z := -minf(i / 50.0, h)
		v = Vector3(cos(_wind_dir), 0.0, sin(_wind_dir)) * wind_drift * exp(z / WIND_DRIFT_DEPTH)
		for c in comps: v += Vector3(c[0], 0.0, c[1]) * (c[4] * c[4] * c[3] * c[2] * _depth_factors(c[2], z, h).z)
		if _drift.size() > 4096: _drift.clear()
		_drift[key] = v
	var m := pump + WATER_BEHIND * tide_rate / hh
	if m != 0.0:
		var prof := (8.0 / 7.0) * pow(maxf(0.0, (zc + hh) / hh), 1.0 / 7.0)
		var sd := deg_to_rad(SHORE_DEG)
		v += Vector3(cos(sd), 0.0, sin(sd)) * m * prof
	if _memo.size() > 4096: _memo.clear()
	_memo[key] = v
	return v

func orbit(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
	## the waves' back-and-forth (plugin Velocity's per-wave block)
	var hh := depth if h <= 0.0 else h
	var zb := clampf(z_below, 0.0, hh); var up := 2.0 * hh - zb
	if hh != _o_h:
		_o_h = hh; _o_den.resize(_o_k.size())
		for i in _o_k.size(): _o_den[i] = 1.0 / maxf(1.0 - exp(-2.0 * _o_k[i] * hh), 1e-6)
	var vx := 0.0; var vy := 0.0; var vz := 0.0; var px: float = p.x; var pz: float = p.z
	for i in _o_k.size():
		var k := _o_k[i]
		if k * zb > 20.0: break                  # this wave and every shorter one is still down here (e^-20 of its speed)
		var dx := _o_x[i]; var dz := _o_z[i]
		var e1 := exp(-k * zb); var e2 := exp(-k * up); var a := _o_aw[i] * _o_den[i]      # (_depth_factors, written out)
		var th := k * (dx * px + dz * pz) - _o_w[i] * t + _o_ph[i]
		var u := a * (e1 + e2) * cos(th)
		vx += dx * u; vy += a * (e1 - e2) * sin(th); vz += dz * u
	return Vector3(vx, vy, vz)

# ---- layer 6: eddies (curl noise) ----
static func _h3(p: Vector3) -> Vector3:
	var q := Vector3(p.dot(Vector3(127.1, 311.7, 74.7)), p.dot(Vector3(269.5, 183.3, 246.1)), p.dot(Vector3(113.5, 271.9, 124.6)))
	return Vector3(fposmod(sin(q.x) * 43758.5453, 1.0), fposmod(sin(q.y) * 43758.5453, 1.0), fposmod(sin(q.z) * 43758.5453, 1.0)) * 2.0 - Vector3.ONE

## Gradient noise in one cell of its grid, sorted by powers of the fade u: its gradient at f inside the cell is
## sum(u.. * D_m) + du * (the same sums of D_m . (f, 1)). D_m is what the eight corners' random vectors come to; it only changes when the
## point enters another cell.
static func _cell(i: Vector3) -> PackedVector4Array:
	var key := Vector3i(i); var had: PackedVector4Array = _cells.get(key, PackedVector4Array())
	if not had.is_empty(): return had
	var g: Array[Vector4] = []
	for c in 8:
		var o := Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1); var h := _h3(i + o)
		g.append(Vector4(h.x, h.y, h.z, -h.dot(o)))
	var d := PackedVector4Array([g[0], g[1] - g[0], g[2] - g[0], g[4] - g[0], g[0] - g[1] - g[2] + g[3], g[0] - g[2] - g[4] + g[6], g[0] - g[1] - g[4] + g[5],
		g[1] + g[2] - g[0] - g[3] + g[4] - g[5] - g[6] + g[7]])
	if _cells.size() > 4096: _cells.clear()
	_cells[key] = d
	return d

static func _noise_grad(p: Vector3) -> Vector3:
	## gradient of the noise (d/dx, d/dy, d/dz), quintic fade
	var i := p.floor(); var f := p - i; var d := _cell(i)
	var u := f * f * f * (f * (f * 6.0 - Vector3(15, 15, 15)) + Vector3(10, 10, 10))
	var du := 30.0 * f * f * (f * (f - Vector3(2, 2, 2)) + Vector3.ONE)
	var d1 := d[1]; var d2 := d[2]; var d3 := d[3]; var d4 := d[4]; var d5 := d[5]; var d6 := d[6]; var d7 := d[7]; var q := Vector4(f.x, f.y, f.z, 1.0)
	var ux := u.x; var uy := u.y; var uz := u.z
	var s := d[0] + d1 * ux + d2 * uy + d3 * uz + d4 * (ux * uy) + d5 * (uy * uz) + d6 * (uz * ux) + d7 * (ux * uy * uz)
	return Vector3(s.x + du.x * q.dot(d1 + d4 * uy + d6 * uz + d7 * (uy * uz)), s.y + du.y * q.dot(d2 + d5 * uz + d4 * ux + d7 * (uz * ux)),
		s.z + du.z * q.dot(d3 + d6 * ux + d5 * uy + d7 * (ux * uy)))

func eddies(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
	## curl of a vector potential psi = (n1, n2, n3) at each scale: div-free by construction (Bridson et al. 2007)
	var hh := depth if h <= 0.0 else h
	if _eddy.is_empty() or _eddy[0] != hh or _eddy[1] != eddy_k:
		var m := mean(0.5 * hh, hh)                             # the depth-mean flow carries the eddies
		var ub := sqrt(m.length_squared() + surge_rms * surge_rms)
		var eps := C_D_SAND * ub * ub * ub / hh                 # W/kg: bed friction (tau = c_d rho U^2) times U, spread through the column
		var sizes := []
		for l: float in EDDY_L:
			var ul := pow(eps * l, 1.0 / 3.0) * eddy_k          # Kolmogorov eddy speed at scale l
			if ul > 1e-6: sizes.append(Vector3(l, ul, l / maxf(ul, 1e-4)))      # (and its turnover time)
		_eddy = [hh, eddy_k, m, sizes]
	var mb: Vector3 = _eddy[2]
	var v := Vector3.ZERO
	for e: Vector3 in _eddy[3]:
		var q := (p - mb * t) / e.x
		var tt := t / e.z
		var a := _noise_grad(q + Vector3(0.0, 0.0, tt))
		var b := _noise_grad(q + Vector3(31.4, tt, 0.0))
		var c := _noise_grad(q + Vector3(tt, 47.2, 13.3))
		v += Vector3(c.y - b.z, a.z - c.x, b.x - a.y) * (e.y * 0.5)   # (d psi3/dy - d psi2/dz, d psi1/dz - d psi3/dx, d psi2/dx - d psi1/dy)
	return v

func velocity(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
	## the whole water velocity (Godot axes) at p, z_below m under the still surface, game time t s
	var v := (mean(z_below, h) + orbit(p, z_below, t, h) + eddies(p, z_below, t, h)) * lee
	return v if streams.is_empty() and not more.is_valid() else v + stream(p)

## A level's own streams ("water": {"streams": [{at: [[x, y, z], ...], r: m, speed: m/s}]}, record frame): water that a gap or a shaft draws through.
## Full speed on its line, none at r; `way` (-1..1) turns them all, as a tide does (0 = slack).
func set_streams(list: Array, surface_y: float) -> void:
	streams = []
	for q: Dictionary in list:
		var l := PackedVector3Array(); for a: Array in q.at: l.append(Vector3(a[0], float(a[2]) + surface_y, -float(a[1])))
		var box := AABB(l[0], Vector3.ZERO); for a in l: box = box.expand(a)
		streams.append([l, float(q.r), float(q.speed), box.grow(float(q.r)), float(q.get("draw", 0.0))])      # draw = 0..1: how hard rising water sucks in what is beside it, as a share of its speed
func stream(p: Vector3) -> Vector3:
	var v: Vector3 = more.call(p) if more.is_valid() else Vector3.ZERO
	for q: Array in streams:
		if not (q[3] as AABB).has_point(p): continue
		var l: PackedVector3Array = q[0]; var best := INF; var along := Vector3.ZERO; var mid := p
		for i in l.size() - 1:
			var c := Geometry3D.get_closest_point_to_segment(p, l[i], l[i + 1]); var d := p.distance_to(c)
			if d < best: best = d; along = (l[i + 1] - l[i]).normalized(); mid = c
		var k := 1.0 - smoothstep(0.35, 1.0, best / float(q[1])); v += along * (float(q[2]) * k * way) + (mid - p).normalized() * (float(q[4]) * float(q[2]) * smoothstep(0.1, 0.5, best / float(q[1])) * (1.0 - smoothstep(0.8, 1.0, best / float(q[1]))))
	return v
