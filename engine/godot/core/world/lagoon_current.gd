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
var eddy_k := 1.0                  # art lever on layer 6 (1 = Kolmogorov)
var solid_distance: Callable       # optional (p: Vector3) -> m to the nearest solid (not used yet)
var comps: Array = []              # [dir_x, dir_z, k, w, a, phase]
var stokes_surface := Vector3.ZERO
var surge_rms := 0.0               # m/s rms orbital speed at the bed
var wind_drift := 0.0              # m/s at the surface
var pump := 0.0                    # m/s depth mean, shoreward
var _wind_dir := 0.0
var _memo := {}                    # mean() by 2 cm depth step and depth (it varies with depth only); refresh() clears it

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
	_memo.clear()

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
	var v := Vector3.ZERO
	for c in comps:
		var s := _depth_factors(c[2], zc, hh)
		v += Vector3(c[0], 0.0, c[1]) * (c[4] * c[4] * c[3] * c[2] * s.z)
	v += Vector3(cos(_wind_dir), 0.0, sin(_wind_dir)) * wind_drift * exp(zc / WIND_DRIFT_DEPTH)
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
	var zc := -clampf(z_below, 0.0, hh)
	var v := Vector3.ZERO
	for c in comps:
		var f := _depth_factors(c[2], zc, hh)
		var th: float = c[2] * (c[0] * p.x + c[1] * p.z) - c[3] * t + c[5]
		var aw: float = c[4] * c[3]
		var u := aw * f.x * cos(th)
		v += Vector3(c[0] * u, aw * f.y * sin(th), c[1] * u)
	return v

# ---- layer 6: eddies (curl noise) ----
static func _h3(p: Vector3) -> Vector3:
	var q := Vector3(p.dot(Vector3(127.1, 311.7, 74.7)), p.dot(Vector3(269.5, 183.3, 246.1)), p.dot(Vector3(113.5, 271.9, 124.6)))
	return Vector3(fposmod(sin(q.x) * 43758.5453, 1.0), fposmod(sin(q.y) * 43758.5453, 1.0), fposmod(sin(q.z) * 43758.5453, 1.0)) * 2.0 - Vector3.ONE

static func _noise_grad(p: Vector3) -> Vector4:
	## gradient noise (value, d/dx, d/dy, d/dz), quintic fade
	var i := p.floor(); var f := p - i
	var u := f * f * f * (f * (f * 6.0 - Vector3(15, 15, 15)) + Vector3(10, 10, 10))
	var du := 30.0 * f * f * (f * (f - Vector3(2, 2, 2)) + Vector3.ONE)
	var n := [] ; var g := []
	for c in 8:
		var o := Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1)
		var gg := _h3(i + o)
		g.append(gg); n.append(gg.dot(f - o))
	var k0: float = n[0]; var k1: float = n[1] - n[0]; var k2: float = n[2] - n[0]; var k3: float = n[4] - n[0]
	var k4: float = n[0] - n[1] - n[2] + n[3]; var k5: float = n[0] - n[2] - n[4] + n[6]; var k6: float = n[0] - n[1] - n[4] + n[5]
	var k7: float = -n[0] + n[1] + n[2] - n[3] + n[4] - n[5] - n[6] + n[7]
	var val := k0 + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z
	var g0: Vector3 = g[0]; var g1: Vector3 = g[1]; var g2: Vector3 = g[2]; var g3: Vector3 = g[3]
	var g4: Vector3 = g[4]; var g5: Vector3 = g[5]; var g6: Vector3 = g[6]; var g7: Vector3 = g[7]
	var dg := g0 + u.x * (g1 - g0) + u.y * (g2 - g0) + u.z * (g4 - g0) + u.x * u.y * (g0 - g1 - g2 + g3) + u.y * u.z * (g0 - g2 - g4 + g6) \
		+ u.z * u.x * (g0 - g1 - g4 + g5) + u.x * u.y * u.z * (-g0 + g1 + g2 - g3 + g4 - g5 - g6 + g7)
	var dn := dg + du * Vector3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y)
	return Vector4(val, dn.x, dn.y, dn.z)

func eddies(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
	## curl of a vector potential psi = (n1, n2, n3) at each scale: div-free by construction (Bridson et al. 2007)
	var hh := depth if h <= 0.0 else h
	var mb := mean(0.5 * hh, hh)                            # the depth-mean flow carries the eddies
	var ub := sqrt(mb.length_squared() + surge_rms * surge_rms)
	var eps := C_D_SAND * ub * ub * ub / hh                 # W/kg: bed friction (tau = c_d rho U^2) times U, spread through the column
	var v := Vector3.ZERO
	for l: float in EDDY_L:
		var ul := pow(eps * l, 1.0 / 3.0) * eddy_k          # Kolmogorov eddy speed at scale l
		if ul <= 1e-6: continue
		var tau := l / maxf(ul, 1e-4)                 # turnover time
		var q := (p - mb * t) / l + Vector3(0.0, 0.0, 0.0)
		var tt := t / tau
		var a := _noise_grad(q + Vector3(0.0, 0.0, tt))
		var b := _noise_grad(q + Vector3(31.4, tt, 0.0))
		var c := _noise_grad(q + Vector3(tt, 47.2, 13.3))
		var curl := Vector3(c.z - b.w, a.w - c.y, b.y - a.z)   # (d psi3/dy - d psi2/dz, d psi1/dz - d psi3/dx, d psi2/dx - d psi1/dy)
		v += curl * ul * 0.5
	return v

func velocity(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
	## the whole water velocity (Godot axes) at p, z_below m under the still surface, game time t s
	return mean(z_below, h) + orbit(p, z_below, t, h) + eddies(p, z_below, t, h)
