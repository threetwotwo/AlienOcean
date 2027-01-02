## Sea spectrum 0.3.0 (core/world; water surface thread, 27-28 Nov 2026): the Unreal lagoon's wave spectrum, ported.
## 0.2.0: the open sea too: the Unreal open-water tank's (openocean_tank v374) cascades (1500, 179, 21.4, 2.56 m), its
## default sea (wind 8 m/s over 500 km, swell 1 m 12 s), its Sea knob (beaufort(): the Beaufort table, wind at each
## band's middle and the fetch fitted to the WMO's probable wave height, tools/oo_seastate.py) and its whitecap
## calibration (foam_jt(): the Jacobian under which the sea breaks, FOAM_JT v331, Brumer et al. 2017). A preset
## carries its own cascades ("cascades", "ring_hi"); bands() and moments() follow them.
## Source: lagoonwater v98 (openocean_tank v311's FFT sea): derive(), spectrum(), bands(), band_moments(), moments(),
## spec_vectors(), unchanged maths. Elfouhaily et al. (1997) wind sea with Donelan-Banner spreading + a JONSWAP swell,
## the lagoon's slick (energy x 1 / (1 + (k / CALM_K)^4), v84 CALM_K 16) and shallow-water speed (tanh(k h)).
## Engine-agnostic: the Godot compute pass (adapters/godot/fft_sea.gd + look/sea_*.glsl) reads spec_vectors() and
## moments(); tools/make_caustic_waves.py draws its 32 waves from the same spectrum.
class_name SeaSpectrum
extends RefCounted

const G := 9.81
const KM := 370.0            # rad/m: gravity-capillary phase-speed minimum
const CM := 0.23             # m/s: that minimum phase speed
const CASCADES := [250.0, 21.4, 2.56, 0.32]   # patch sizes m, largest first (v98)
const RING_HI := [32.0, 32.0, 32.0, 64.0]     # band top in rings of its own grid (v98)
const N := 256               # FFT size per cascade
const T_REPEAT := 1000.0     # s: every frequency a whole multiple of 2 pi / 1000 s, so time wraps exactly
const CHOP := 1.0            # the tank's Chop (sideways squeeze at the crests)
const SEED := 1.0            # SpecD.w (v98)
## The lagoon's sea (v98 LAB_WIND 2 m/s, the lagoon actor's fetch 3 km, LAB_SWELL_HS 0.03 m over the reef,
## LAB_SWELL_SPREAD 40, swell period 12 s heading 40 deg), its depth (mean_depth 4 m) and slick (CALM_K 16).
## 0.3.0 (28 Nov): to key frame v7c's sea (Gary approved v7c 04:35Z; its waves reach 0.15 m at RMS slope 0.09 from
## 2.5 m/s at 30 deg; v98's slick at k 16 cut everything under 0.4 m, so the caustic net and Snell's window had no
## fine detail): wind 2.5 m/s from 30 deg, the lagoon's own fetch (1 km, inside the reef), slick at k 40 (0.16 m).
## RMS slope 0.091, wind-sea peak 1.1 m, Hs 0.05 m (was 0.074, 0.056 m).
## 22 Dec: swell 0.09 m (was 0.03), Gary's pick from three clips of the meadow ("Clip 3: swell 9 cm"): the one height that the drawn surface, the
## current under it, the girl, the fish, the particles and the plants all share.
const LAGOON := {"U10": 2.5, "fetch_km": 1.0, "wind_deg": 30.0, "swell_hs": 0.09, "swell_tp": 12.0, "swell_deg": 40.0,
	"swell_s": 40.0, "depth": 2.4, "calm_k": 40.0}   # 2.4 m: the lagoon depth Gary picked (28 Nov)
## The open sea (openocean_tank v374 KNOBS: Wind 8 m/s 500 km, Swell 1 m 12 s 40 deg spread 40; CASCADES, RING_HI),
## deep (tanh(k h) = 1) and with no slick.
const OCEAN_CASCADES := [1500.0, 179.0, 21.4, 2.56]
const OPEN_OCEAN := {"U10": 8.0, "fetch_km": 500.0, "wind_deg": 0.0, "swell_hs": 1.0, "swell_tp": 12.0, "swell_deg": 40.0,
	"swell_s": 40.0, "depth": 4000.0, "calm_k": 0.0, "cascades": OCEAN_CASCADES, "ring_hi": [32.0, 32.0, 32.0, 64.0]}
## The tank's Sea knob (v374 BEAUFORT): force -> (wind m/s at 10 m, fetch km, name). Force 0 (calm, under 0.5 m/s)
## added here: the spectrum's floor wind 0.5 m/s over the longest fetch.
const BEAUFORT := {0: [0.5, 5000.0, "calm"], 1: [0.9, 5000.0, "light air"], 2: [2.4, 5000.0, "light breeze"],
	3: [4.4, 5000.0, "gentle breeze"], 4: [6.7, 260.0, "moderate breeze"], 5: [9.3, 580.0, "fresh breeze"],
	6: [12.3, 490.0, "strong breeze"], 7: [15.5, 390.0, "near gale"], 8: [18.9, 450.0, "gale"],
	9: [22.6, 460.0, "strong gale"], 10: [26.4, 530.0, "storm"], 11: [30.5, 640.0, "violent storm"],
	12: [34.0, 750.0, "hurricane force"]}
## WMO probable wave height (m) per force (tools/oo_seastate.py WMO_HS), for the stress test
const WMO_HS := {0: 0.0, 1: 0.1, 2: 0.2, 3: 0.6, 4: 1.0, 5: 2.0, 6: 3.0, 7: 4.0, 8: 5.5, 9: 7.0, 10: 9.0, 11: 11.5, 12: 14.0}
## v374 FOAM_JT_V331 (cascades 0-1) and FOAM_JT2_V331 (cascades 0-2, the foam step's): wind m/s -> the Jacobian quantile
## at the breaking share p_b (Brumer 2017 whitecaps, minus the share of foam lingering 4 s): under it the sea breaks
const FOAM_JT := [[3.0, 0.865], [5.0, 0.744], [7.0, 0.733], [8.0, 0.729], [10.0, 0.724], [12.0, 0.722], [15.0, 0.722],
	[20.0, 0.732], [22.6, 0.740], [26.4, 0.753], [30.5, 0.766], [34.0, 0.776]]
const FOAM_JT2 := [[3.0, 0.631], [5.0, 0.581], [7.0, 0.609], [8.0, 0.617], [10.0, 0.628], [12.0, 0.638], [15.0, 0.653],
	[20.0, 0.677], [22.6, 0.690], [26.4, 0.707], [30.5, 0.723], [34.0, 0.736]]

## v374 FOAM_JTA_D / FOAM_JTA2_D (Brumer, v331): how far under the threshold the Jacobian goes for the deep fold (the
## breaking crest itself: the p_b -> p_b / 3 quantile step), cascades 0-1 / 0-2
const FOAM_JTA_D := [[3.0, 0.002], [5.0, 0.009], [7.0, 0.021], [8.0, 0.024], [10.0, 0.035], [12.0, 0.040], [15.0, 0.041],
	[20.0, 0.046], [22.6, 0.048], [26.4, 0.053], [30.5, 0.056], [34.0, 0.059]]
const FOAM_JTA2_D := [[3.0, 0.008], [5.0, 0.020], [7.0, 0.035], [8.0, 0.038], [10.0, 0.041], [12.0, 0.044], [15.0, 0.048],
	[20.0, 0.055], [22.6, 0.058], [26.4, 0.062], [30.5, 0.066], [34.0, 0.069]]
const FOAM_SOFT := 0.04
const FOAM_TAU := 4.0        # s: foam fades with this time constant (Callaghan 2012)

## How long foam lingers at wind U (s). Brumer's W_B counts the active whitecaps (stage A, the 4 s fade above). The whole
## foam cover seen from above, the streaks and patches left behind (stage B) included, is Monahan & O'Muircheartaigh's
## W = 3.84e-6 U^3.41 (1980; about 1 % at 10 m/s, 27 % at a force-10 storm, half the sea at force 12, where the Beaufort
## scale says "the sea is completely white"). Cover = breaking x lifetime, so the foam lasts FOAM_TAU x W / W_B: the
## same 4 s in a fresh breeze, about 18 s in a storm (Gary 28 Nov: storm foam soft lingering patches; GodotOceanWaves'
## storm reads white because its foam builds up and lasts).
static func foam_life(U: float) -> float:
	var wb := minf(7.38e-4 * pow(maxf(U - 4.23, 0.0), 1.42), 0.1)
	var wt := minf(3.84e-6 * pow(maxf(U, 0.0), 3.41), 0.6)
	# both fits hold from a fresh breeze up (Brumer's W_B starts at 4.23 m/s, where the ratio of two tiny covers means
	# nothing): the longer life comes in over 8-12 m/s, where the ratio is still about 1
	var t := clampf((U - 8.0) / 4.0, 0.0, 1.0)
	return FOAM_TAU * maxf(lerpf(1.0, wt / maxf(wb, 1e-4), t * t * (3.0 - 2.0 * t)), 1.0) if wb > 0.0 else FOAM_TAU

static func foam_delta_a(U: float, chop := CHOP, cascades_02 := false) -> float:
	return _table(FOAM_JTA2_D if cascades_02 else FOAM_JTA_D, U) * maxf(chop, 0.05)

## The bars under which the sea breaks (FOAM_JT) were fitted on the grown sea of each wind. A steeper one (a "heap", a young storm) folds deeper everywhere, and with those bars it broke twice as often as was ever measured and lay
## white over four fifths of its face (28 Dec 2026). How much breaks is what was measured, so its bars go down as its slopes spread: this is how much wider they are over the first n cascades than the grown sea's
static func _steeper(d: Dictionary, n: int) -> float:
	if float(d.get("heap", 1.0)) == 1.0: return CHOP
	var U: float = d.U; var f := 11; for k: int in BEAUFORT: if absf(float(BEAUFORT[k][0]) - U) < absf(float(BEAUFORT[f][0]) - U): f = k
	var g := beaufort(f); g.U10 = U; var gd := derive(g); var b := bands(d.cascades, d.ring_hi); var v := 0.0; var w := 0.0
	for i in n: var x := band_moments(d, b[i].x, b[i].y); var y := band_moments(gd, b[i].x, b[i].y); v += x.y + x.z; w += y.y + y.z
	return CHOP * sqrt(v / maxf(w, 1e-9))

const FOAM_ROW_A := 0.012   # v336 FFLOW_ROW_A: the windrows' speed, m/s per m/s of wind, from 6 m/s (full at 12)

static func foam_consts(d: Dictionary) -> Dictionary:
	## what the foam step and the foam's look need from a derived sea (v374 sea-state push): thresholds, the breaker
	## speed, the wind drift (3 % of the wind, island m/s), the storm ramp. No whitecaps under 4.23 m/s (Brumer's W_B = 0):
	## the thresholds go out of reach, so the calm lagoon never breaks.
	var U: float = d.U
	var on := breaking_share(U, TAU / float(d.wp)) > 0.0
	var a: float = d.wind
	var ch := float(d.get("chop", CHOP)) / CHOP; var h1 := _steeper(d, 2) * ch; var h2 := _steeper(d, 3) * ch      # (chop: a sea pushed more sideways at its crests than the sums say: pointed ones)
	return {"jt": foam_jt(U, h1) if on else -10.0, "jt2": foam_jt(U, h2, true) if on else -10.0,
		"da": foam_delta_a(U, h1), "da2": foam_delta_a(U, h2, true), "soft": FOAM_SOFT, "tau": float(d.get("foam_s", foam_life(U))),
		"cbreak": clampf(0.45 * float(d.cp), 2.0, 10.0), "drift": Vector2(cos(a), sin(a)) * 0.03 * U,
		"wind": Vector2(cos(a), sin(a)), "U": U, "storm": clampf((U - 20.0) / 10.0, 0.0, 1.0), "on": on,
		"rows": FOAM_ROW_A * U * clampf((U - 6.0) / 6.0, 0.0, 1.0)}

## Storms bring overcast (Gary's style pick, 28 Nov 2026 13:07Z, "From force 7"): the cloud cover a wind of U10 m/s brings,
## 0 below a near gale (force 7, 15.5 m/s), building to a full deck by a storm (force 10, 26.4 m/s), smoothstep between.
## WorldRoot takes the larger of this and its own sky_overcast, so the sky follows the sea that is drawn.
static func storm_overcast(U10: float) -> float:
	var a: float = BEAUFORT[7][0]; var b: float = BEAUFORT[10][0]
	var t := clampf((U10 - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func beaufort(force: int, base: Dictionary = OPEN_OCEAN) -> Dictionary:
	## the tank's Sea knob: base with the force's wind and fetch (swell, depth, cascades kept)
	var b: Array = BEAUFORT[clampi(force, 0, 12)]
	var p := base.duplicate()
	p.U10 = b[0]; p.fetch_km = b[1]
	return p

## A storm that has just risen (28 Dec 2026, bubbles thread; Gary: "Almost maximum Beaufort"): as high as the table says (11.6 m at force 11) but shorter, some 180 m from crest to crest where the grown sea has 350: its fronts are
## walls, not hills, as steep as storms are measured (about 1 in 15). Half the height is a young sea of 10.8 s with the wind, the rest the wind's own over half the fetch. heap: the waves of
## 2 to 60 m on its back stand 4.4 times as thick (their energy) as in the grown sea of this spectrum, as hard wind heaps them (saturation about .012, Romero & Melville 2010; 2.6 until 29 Dec: too smooth between the breakers). deg: where wind and waves come from
static func young_storm(force := 11, deg := 40.0) -> Dictionary:
	var p := beaufort(force); var up := float(WMO_HS[force]) / 11.5
	p.wind_deg = deg; p.swell_deg = deg; p.fetch_km = 0.515 * float(p.fetch_km); p.swell_hs = 7.4 * up; p.swell_tp = 10.8 * sqrt(up); p.swell_s = 14.0; p.heap = 4.4; return p

## A storm whose waves break by rule (29 Dec 2026, white water thread; Gary: "Focus on the physics / math first", "Looking better so far"): force 10 to 11 over 60 km, short and steep, 6.5 m high, some 56 m from crest to crest. Steeper on average than a
## real sea, on purpose: so near the eye there is always a crest about to fall. breakers: the sea wears WhiteWater's storm programs; break: at which gathering of the water a crest breaks and how it goes on (look/sea_white.glsl). Sources: plans/whitewater/NOTES.md
static func breaking_storm(deg := 40.0) -> Dictionary:
	var p := young_storm(11, deg); p.merge({"swell_hs": 6.5, "swell_tp": 6.0, "swell_s": 5.0, "heap": 2.6, "U10": 26.0, "fetch_km": 60.0, "chop": 1.25, "breakers": true, "break": [0.5, 0.34, 0.5, 5.0]}, true); return p

## The Unreal tank's own storm (29 Dec 2026; Gary on the ship's film: "Does not look like water. I preferred unreal era storm water. At least its shape. FFT waves."): the whole grown sea of the wind, every length from 400 m down to a hand in its measured share, over
## a low old swell from the side (openocean_tank v374: its Sea knob at a Beaufort force, Swell 1 m 12 s from 40 degrees off), its crests drawn a third sharper as v33 did (chop 1.35 from force 10 on). The two storms above were a few steep waves of one length instead: that read
## as folded cloth. deg: where the wind comes from
const MARKS := [[15.5, 0.295], [18.9, 0.285], [26.4, 0.250], [30.5, 0.215]]      # (1 Jan 2027: .02 up, for a great crest now breaks as one and leaves more) at which gathering of the water a crest breaks, by the wind (m/s): so that as much of the sea is white as measured at sea (Monahan 1980)
static func tank_storm(force := 10, deg := 40.0) -> Dictionary:
	var p := beaufort(force); p.wind_deg = deg; p.swell_deg = deg + 40.0; var up := clampf((float(p.U10) - 15.5) / 10.9, 0.0, 1.0)
	# from force 10 to 11 the sea turns white (WMO: "completely covered with long white patches of foam lying along the direction of the wind", "the edges of the wave crests are blown into froth"): crests break sooner, foam lies longer, the air is full of spray
	var w := clampf((float(p.U10) - 26.4) / 4.1, 0.0, 1.0)
	p.merge({"chop": 1.0 + 0.35 * up, "breakers": true, "break": [_table(MARKS, p.U10), 0.6 * _table(MARKS, p.U10), 0.5, 5.0], "foam_s": 5.0 + 4.0 * w, "spray_haze": 0.3 + 0.7 * w, "spray_much": 0.13 + 0.17 * w, "mist_s": 3.2}, true); return p

## The same in a fair sky, after Sea of Thieves (29 Dec 2026; Gary: "I would be happy if the look can match sea of thieves. It's more fitting"): waves of 3 m, 29 m from crest to crest, long ridges that gather to a point, small steep waves between them, foam near its
## crest and not in sheets (foam_s: it lives 5 s), and little of a storm's haze (spray_haze: a share). Measured on that game's stills: plans/whitewater/NOTES.md
static func fair_gale(deg := 40.0) -> Dictionary:
	var p := breaking_storm(deg); p.merge({"swell_hs": 3.0, "swell_tp": 4.3, "swell_s": 9.0, "heap": 2.4, "fetch_km": 12.0, "chop": 2.0, "break": [0.46, 0.32, 0.5, 5.0], "foam_s": 5.0, "spray_haze": 0.3, "spray_much": 0.13, "mist_s": 3.2}, true); return p

static func _table(t: Array, U: float) -> float:
	if U <= t[0][0]: return t[0][1]
	if U >= t[-1][0]: return t[-1][1]
	for i in t.size() - 1:
		if U <= t[i + 1][0]:
			return lerpf(t[i][1], t[i + 1][1], (U - t[i][0]) / (t[i + 1][0] - t[i][0]))
	return t[-1][1]

static func foam_jt(U: float, chop := CHOP, cascades_02 := false) -> float:
	## v374 foam_threshold() (FOAM_COVER = 1 under Brumer): the Jacobian under which the sea breaks
	var jt := _table(FOAM_JT2 if cascades_02 else FOAM_JT, U)
	return 1.0 - (1.0 - jt) * maxf(chop, 0.05)

static func breaking_share(U: float, tp: float) -> float:
	## v331 (tank331/fitB.py): the share of the sea breaking now, p_b = W_B / (1 + 4 s / (0.33 Tp)),
	## W_B = min(7.38e-4 (U - 4.23)^1.42, 0.1) (Brumer et al. 2017 whitecap cover; foam lingers 4 s)
	var wb := minf(7.38e-4 * pow(maxf(U - 4.23, 0.0), 1.42), 0.1)
	return wb / (1.0 + 4.0 / (0.33 * maxf(tp, 0.5)))

static func derive(p: Dictionary) -> Dictionary:
	var U := maxf(float(p.U10), 0.5)
	var F := maxf(float(p.fetch_km), 1.0) * 1000.0
	var X := G * F / (U * U)
	var om := maxf(0.84 * pow(tanh(pow(X / 2.2e4, 0.4)), -0.75), 0.84)
	var kp := G * pow(om / U, 2)
	var cp := sqrt(G / kp)
	var alpha_p := 6e-3 * sqrt(om)
	var gamma := 1.7 if om < 1.0 else 1.7 + 6.0 * log(om) / log(10.0)
	var sigma := 0.08 * (1.0 + 4.0 * pow(om, -3))
	var ustar := U * sqrt((0.8 + 0.065 * U) * 1e-3)
	var alpha_m := maxf(0.0, 0.01 * (1.0 + (log(ustar / CM) if ustar < CM else 3.0 * log(ustar / CM))))
	var wp := sqrt(G * kp * (1.0 + pow(kp / KM, 2)))
	var d := {"U": U, "Omega": om, "kp": kp, "cp": cp, "alpha_p": alpha_p, "gamma": gamma, "sigma": sigma,
		"ustar": ustar, "alpha_m": alpha_m, "wp": wp, "wind": deg_to_rad(float(p.get("wind_deg", 0.0))),
		"calm_k": _calm_k(float(p.get("calm_k", 0.0))), "depth": float(p.get("depth", 100.0)),
		"cascades": p.get("cascades", CASCADES), "ring_hi": p.get("ring_hi", RING_HI), "heap": float(p.get("heap", 1.0)), "chop": float(p.get("chop", CHOP))}
	if p.has("foam_s"): d.foam_s = float(p.foam_s)
	var hs := maxf(float(p.get("swell_hs", 0.0)), 0.0)
	var ws := TAU / maxf(float(p.get("swell_tp", 12.0)), 2.0)
	d.swell_w = ws; d.swell_gamma = 7.0
	d.swell_deep = float(p.get("swell_deep", 0.0))   # 1 = v98's maths (the port check only), see spectrum()
	d.swell_dir = deg_to_rad(float(p.get("swell_deg", 40.0)))
	d.swell_s = maxf(float(p.get("swell_s", 40.0)), 1.0)
	var m0 := 0.0; var n := 4000
	for i in n:
		var w := ws * (0.3 + 3.7 * (i + 0.5) / n)
		var sg := 0.07 if w <= ws else 0.09
		var r := exp(-pow(w - ws, 2) / (2.0 * sg * sg * ws * ws))
		m0 += G * G * pow(w, -5) * exp(-1.25 * pow(ws / w, 4)) * pow(7.0, r) * (3.7 * ws / n)
	d.swell_a = pow(hs / 4.0, 2) / m0 if m0 > 0.0 and hs > 0.0 else 0.0
	var s: float = d.swell_s
	d.swell_norm = exp(_lgamma(s + 1.0) - _lgamma(s + 0.5)) / (2.0 * sqrt(PI))
	return d

static func _lgamma(x: float) -> float:
	## Lanczos (g 7, 9 terms): log Gamma(x) for x > 0.5, to ~1e-13
	var c := [0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313, -176.61502916214059,
		12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7]
	x -= 1.0
	var a: float = c[0]
	var t := x + 7.5
	for i in range(1, 9): a += c[i] / (x + i)
	return 0.5 * log(TAU) + (x + 0.5) * log(t) - t + log(a)

static func spectrum(kx: float, ky: float, d: Dictionary) -> float:
	## directional wavenumber spectrum per unit kx ky (m^4): wind sea + swell, with the slick (v98 spectrum())
	var k := sqrt(kx * kx + ky * ky)
	if k <= 0.0: return 0.0
	var th := atan2(ky, kx)
	var c := sqrt(G / k * (1.0 + pow(k / KM, 2)))
	var lpm := exp(-1.25 * pow(d.kp / k, 2))
	var sq := sqrt(k / d.kp)
	var jp := pow(d.gamma, exp(-pow(sq - 1.0, 2) / (2.0 * d.sigma * d.sigma)))
	var fp: float = lpm * jp * exp(-d.Omega / sqrt(10.0) * (sq - 1.0))
	var bl: float = 0.5 * d.alpha_p * (d.cp / c) * fp
	var fm: float = lpm * jp * exp(-0.25 * pow(k / KM - 1.0, 2))
	var bh: float = 0.5 * d.alpha_m * (CM / c) * fm
	var s := (bl + bh) / pow(k, 3)
	var heap: float = d.get("heap", 1.0)
	if heap != 1.0: s *= 1.0 + (heap - 1.0) * smoothstep(2.0, 5.0, k / d.kp) * (1.0 - smoothstep(3.0, 12.0, k))
	var w := sqrt(G * k * (1.0 + pow(k / KM, 2)))
	var r := maxf(w / d.wp, 0.56)
	var beta: float
	if r < 0.95: beta = 2.61 * pow(r, 1.3)
	elif r < 1.6: beta = 2.28 * pow(r, -1.3)
	else: beta = pow(10.0, -0.4 + 0.8393 * exp(-0.567 * log(r * r)))
	var a := atan2(sin(th - d.wind), cos(th - d.wind))
	var out := s * beta / (2.0 * tanh(beta * PI)) / pow(cosh(beta * a), 2) / k
	if d.swell_a > 0.0:
		var ws: float = d.swell_w
		var dwdk := G * (1.0 + 3.0 * pow(k / KM, 2)) / (2.0 * w)
		if d.swell_deep < 0.5:
			# a swell keeps its period as it runs into the shallows and its wavelength shortens (12 s: 224 m at sea, 58 m over 2.4 m).
			# v98 took the wavelength from deep water but the speed from the lagoon's depth, so the 12 s swell swung over 35-46 s
			var kh := minf(k * d.depth, 10.0)
			w *= sqrt(tanh(kh))
			dwdk = 0.5 * w / k * (1.0 + 2.0 * kh / sinh(2.0 * kh))
		var sg := 0.07 if w <= ws else 0.09
		var rr := exp(-pow(w - ws, 2) / (2.0 * sg * sg * ws * ws))
		var sw: float = d.swell_a * G * G * pow(w, -5) * exp(-1.25 * pow(ws / w, 4)) * pow(d.swell_gamma, rr)
		var b := atan2(sin(th - d.swell_dir), cos(th - d.swell_dir))
		out += sw * dwdk * d.swell_norm * pow(absf(cos(0.5 * b)), 2.0 * d.swell_s) / k
	if d.calm_k > 0.0:
		out /= 1.0 + pow(k / d.calm_k, 4)
	return out

static func bands(cascades: Array = CASCADES, ring_hi: Array = RING_HI) -> Array:
	var out := []; var lo := 0.0
	for i in cascades.size():
		var hi: float = TAU * ring_hi[i] / cascades[i]
		out.append(Vector2(lo, hi)); lo = hi
	return out

static func band_moments(d: Dictionary, k_lo: float, k_hi: float, nk := 60, nth := 48) -> Vector4:
	## over k_lo < |k| <= k_hi: (var h m^2, E[sx^2], E[sy^2], E[sx sy]), sx = dh/dx
	if k_hi <= k_lo: return Vector4.ZERO
	var a := log(maxf(k_lo, 1e-4)); var b := log(k_hi)
	var m := Vector4.ZERO
	var dth := TAU / nth
	for i in nk:
		var k := exp(a + (b - a) * (i + 0.5) / nk)
		var dk := k * (b - a) / nk
		for j in nth:
			var th := -PI + (j + 0.5) * dth
			var kx := k * cos(th); var ky := k * sin(th)
			var w := spectrum(kx, ky, d) * k * dk * dth
			m += Vector4(w, w * kx * kx, w * ky * ky, w * kx * ky)
	return m

static func curve_rms(d: Dictionary, k_lo: float, k_hi: float, e: float, nk := 24, nth := 24) -> float:
	## the root mean square curvature (1 / m) of the waves k_lo to k_hi rad/m, their slopes read e m to either side and averaged over e (look/god_beams.glsl curve)
	var a := log(maxf(k_lo, 1e-4)); var b := log(k_hi); var s := 0.0; var dth := TAU / nth
	for i in nk:
		var k := exp(a + (b - a) * (i + 0.5) / nk)
		for j in nth:
			var kx := k * cos((j + 0.5) * dth); var ky := k * sin((j + 0.5) * dth); var x := maxf(absf(0.5 * kx * e), 1e-4); var y := maxf(absf(0.5 * ky * e), 1e-4)
			var c := (kx * sin(kx * e) + ky * sin(ky * e)) / e * sin(x) / x * sin(y) / y
			s += c * c * spectrum(kx, ky, d) * k * k * (b - a) / nk * dth
	return sqrt(s)

static func moments(d: Dictionary) -> Dictionary:
	## per cascade (var h, sx2, sy2, sxy), the slopes shorter than the finest cascade, and the shader vectors
	## MomX / MomY (sx2, sy2 per cascade) and MomR (residual sx2, sy2, sxy, Hs) as v98 set them
	var b := bands(d.get("cascades", CASCADES), d.get("ring_hi", RING_HI))
	var per := []
	for bb in b: per.append(band_moments(d, bb.x, bb.y))
	var res := band_moments(d, b[-1].y, 10.0 * KM, 80)
	var vh := 0.0
	for p in per: vh += p.x
	return {"per": per, "res": res, "hs": 4.0 * sqrt(vh),
		"mom_x": Vector4(per[0].y, per[1].y, per[2].y, per[3].y),
		"mom_y": Vector4(per[0].z, per[1].z, per[2].z, per[3].z),
		"mom_r": Vector4(res.y, res.z, res.w, 4.0 * sqrt(vh))}

static func spec_vectors(d: Dictionary) -> Array:
	## SpecA..D as v98 packed them, + Depth (depth m, calm k, fine pass-through, deep-water swell)
	return [Vector4(d.kp, d.cp, d.alpha_p, d.gamma), Vector4(d.sigma, d.alpha_m, d.Omega, d.wp),
		Vector4(d.wind, d.swell_a, d.swell_w, d.swell_dir), Vector4(d.swell_s, d.swell_norm, d.swell_gamma, SEED),
		Vector4(d.depth, d.calm_k, 0.0, d.swell_deep)]

## lever AO_CALM_K (look thread 19 Dec): the slick's cut-off for a slicked sea (calm_k > 0, the lagoon), rad/m. A calm cut
## removes the capillaries that focus the light net in the first metre (rock tops ~1.2 m deep read a soft net). Unset = the record.
static func _calm_k(k: float) -> float:
	var e := OS.get_environment("AO_CALM_K")
	return float(e) if k > 0.0 and e != "" else k
