## M31 fish senses 0.1.0 (11 Dec 2026, thread "Make fish notice the girl"): what a fish can actually know about an actor
## (the girl, a predator), so a school reacts to her only once one of its fish has SENSED her. Before this the school
## sim read every actor's true position every step (omniscient fish). Engine-free; school_sim.gd calls it per fish per
## actor each 30 Hz step. Pass checks: core/m31_school/SENSES_PASS.md (F1-F10), test tests/test_fish_senses.gd.
##
## Three senses, each a strength 0..1 (1 = clearly sensed); awareness follows the strongest one smoothly:
##   vision        sighting range of a target in water = 4.8 / c (c = beam attenuation, 1/m; horizontal sighting range of a
##                 black target, Davies-Colley 1988, Zaneveld & Pegau 2003). Scaled by the target's size on the eye
##                 (sqrt of radius / 0.3 m), by her motion (motion-sensitive retina: up to x1.5 at 1.5 m/s), by ambient
##                 light (rod vision keeps ~8 % of the day range under moonlight; 0 light = blind) and by her lamp (a lit
##                 target at night is a bright source: lamp x 1.2 x 4.8 / c whatever the ambient). Visual field: the
##                 species' fov (300 deg for laterally eyed reef fish: a 60 deg blind cone straight behind).
##   lateral line  near-field water movement: a dipole source is felt out to ~1-2 source lengths (Coombs 1999; Kalmijn
##                 1988), growing with source speed (cube root: the dipole field falls as 1/r^3). Felt all round, in the
##                 dark too, and only when she MOVES (a still girl makes no flow).
##   hearing       received level RL = SL - 20 log10(r) (spherical spreading; absorption is negligible under 1 kHz at
##                 these ranges). Heard when RL >= the species' threshold (hearing generalists ~95 dB re 1 uPa at
##                 100-300 Hz; Popper & Fay 2011). Hearing gives a direction but a poor distance, so it alone lifts
##                 awareness only to ALERT (0.55): the fish turn heads-up and part early, but do not flee. A sudden loud
##                 onset (>= threshold + 30 dB) is the Mauthner startle (fish C-start to sound onsets).
## Noise source levels (stand-ins, cited where they come from; HARD_PROBLEMS: real recordings of a free diver):
##   girl_noise_db(speed, exhale, splash): 88 dB still, +12 dB at 2.5 m/s of finning (kick turbulence), exhale bubbles
##   125 dB (scuba exhaust bubbles 120-140 dB re 1 uPa at 1 m, Radford et al. 2005 / Lobel 2005), surface splash 150 dB.
## Units: metres, seconds, dB. The school passes positions in metres.
extends RefCounted

const ALERT := 0.55              # hearing-only awareness cap
const RISE := {"vision": 6.0, "lateral": 8.0, "hearing": 4.0}     # 1/s: how fast awareness rises to the stimulus (vision: half way in 0.12 s, the 0.1-0.2 s visual response latency of reef fish)
const DECAY_T := 4.0             # s: awareness fades with this time constant once nothing is sensed (memory)
const REACT_LO := 0.2            # awareness where the reaction starts ...
const REACT_HI := 0.6            # ... and where it is full (smoothstep: no on/off switch, no twitch)
const STARTLE_AWARE := 0.5       # a startle needs at least this awareness
const FOLLOW := 0.119            # ESTIMATE (cosine, 20 degrees at a field of 300; a butterflyfish's eye traces run on scales of 30 to 40 either way, Fritsches & Marshall 2002): whoever has seen her keeps an eye on her: the eye turns back after her before she is lost in the blind cone. Without it one degree of turn switched her on and off (2 Jan 2027)
const NIGHT_FLOOR := 0.08        # vision range kept at moonlight (fraction of the day range)

## Beam attenuation c (1/m) at green (the colour fish vision peaks in) from the water optics' a + b.
static func beam_c(optics: Dictionary) -> float:
	return float((optics.a as Vector3).y + (optics.b as Vector3).y)

## Sighting range (m) of a diver-size dark target in water of beam attenuation c.
static func sight_range(c: float) -> float:
	return 4.8 / maxf(c, 0.01)

## The girl's underwater noise source level (dB re 1 uPa at 1 m).
static func girl_noise_db(speed: float, exhale := false, splash := false) -> float:
	var db := 88.0 + 12.0 * clampf(speed / 2.5, 0.0, 1.0)
	if exhale: db = maxf(db, 125.0)
	if splash: db = maxf(db, 150.0)
	return db

## Vision strength 0..1. fwd: the fish's heading (unit). off: actor point - fish (m). ctx: {c, light, fov}.
## a: {radius, vel, lamp}. ctx.aw = how far it is aware of her already (its eye follows her).
static func vision(fwd: Vector3, off: Vector3, a: Dictionary, ctx: Dictionary) -> float:
	var d := off.length()
	if d < 1e-4: return 1.0
	var cos_half: float = cos(float(ctx.get("fov", deg_to_rad(300.0))) * 0.5)
	if fwd.dot(off / d) < cos_half - follows(float(ctx.get("aw", 0.0))): return 0.0      # in the blind cone behind
	var base := sight_range(float(ctx.get("c", 0.2)))
	var r_size := sqrt(maxf(float(a.get("radius", 0.3)), 0.02) / 0.3)
	var sp: float = (a.get("vel", Vector3.ZERO) as Vector3).length()
	var r_motion := 1.0 + 0.5 * clampf(sp / 1.5, 0.0, 1.0)
	var lt := clampf(float(ctx.get("light", 1.0)), 0.0, 1.0)
	var r_amb := base * r_size * r_motion * (NIGHT_FLOOR + (1.0 - NIGHT_FLOOR) * sqrt(lt)) if lt > 0.0 else 0.0
	var lamp := clampf(float(a.get("lamp", 0.0)), 0.0, 1.0)
	var r_lamp := lamp * 1.2 * base
	var R := maxf(r_amb, r_lamp)
	if R <= 0.0: return 0.0
	return clampf((R - d) / (0.25 * R), 0.0, 1.0)     # full inside 75 % of the range, fading to 0 at the range

## How much farther back (cosine) the eye of a fish that is aware of her reaches.
static func follows(aw: float) -> float: return FOLLOW * smoothstep(0.05, 0.25, aw)

## Lateral-line strength 0..1: the water she moves, felt all round.
static func lateral(off: Vector3, a: Dictionary, flow := Vector3.ZERO) -> float:
	var rel: float = ((a.get("vel", Vector3.ZERO) as Vector3) - flow).length()
	if rel < 0.05: return 0.0
	var src_len := 2.0 * (float(a.get("radius", 0.3)) + float(a.get("half_len", 0.0)))
	var R := 1.5 * src_len * pow(clampf(rel / 1.0, 0.0, 2.0), 1.0 / 3.0)
	var d := off.length()
	return clampf((R - d) / (0.3 * maxf(R, 1e-3)), 0.0, 1.0)

## Hearing: received level above threshold as a strength 0..1 (20 dB above threshold = 1).
static func hearing(off: Vector3, a: Dictionary, thresh_db: float) -> float:
	var sl := float(a.get("noise_db", -1.0))
	if sl <= 0.0: return 0.0
	var rl := sl - 20.0 * log(maxf(off.length(), 1.0)) / log(10.0)
	return clampf((rl - thresh_db) / 20.0, 0.0, 1.0)

static func received_db(off: Vector3, sl: float) -> float:
	return sl - 20.0 * log(maxf(off.length(), 1.0)) / log(10.0)

## One awareness update (exact exponential: the same curve at any step size). Returns the new awareness.
## st: {vision, lateral, hearing} strengths.
static func update(aw: float, st: Dictionary, dt: float) -> float:
	var target := 0.0
	var rate := 0.0
	for k in ["vision", "lateral", "hearing"]:
		var s := float(st.get(k, 0.0))
		if k == "hearing": s = minf(s, ALERT)
		if s > target: target = s; rate = RISE[k]
	if target > aw:
		return target + (aw - target) * exp(-rate * dt)
	return aw * exp(-dt / DECAY_T) if target < aw * exp(-dt / DECAY_T) else target

## How much of the reaction to this actor the fish shows (0 unaware .. 1 fully aware), smooth.
static func react(aw: float) -> float:
	return smoothstep(REACT_LO, REACT_HI, aw)

# ---------------------------------------------------------------- the school's fast path (same numbers, no dictionaries)
## Per actor, once a step: [vision range, lateral range, source level dB, threshold dB, cos of half the visual field].
static func prepare(a: Dictionary, ctx: Dictionary, flow := Vector3.ZERO, thresh_db := 95.0) -> PackedFloat64Array:
	var base := sight_range(float(ctx.get("c", 0.2)))
	var sp: float = (a.get("vel", Vector3.ZERO) as Vector3).length()
	var lt := clampf(float(ctx.get("light", 1.0)), 0.0, 1.0)
	var r_amb := base * sqrt(maxf(float(a.get("radius", 0.3)), 0.02) / 0.3) * (1.0 + 0.5 * clampf(sp / 1.5, 0.0, 1.0)) \
		* (NIGHT_FLOOR + (1.0 - NIGHT_FLOOR) * sqrt(lt)) if lt > 0.0 else 0.0
	var r_vis := maxf(r_amb, clampf(float(a.get("lamp", 0.0)), 0.0, 1.0) * 1.2 * base)
	var rel: float = ((a.get("vel", Vector3.ZERO) as Vector3) - flow).length()
	var r_ll := 0.0
	if rel >= 0.05:
		r_ll = 1.5 * 2.0 * (float(a.get("radius", 0.3)) + float(a.get("half_len", 0.0))) * pow(clampf(rel, 0.0, 2.0), 1.0 / 3.0)
	return PackedFloat64Array([r_vis, r_ll, float(a.get("noise_db", -1.0)), thresh_db, cos(float(ctx.get("fov", deg_to_rad(300.0))) * 0.5)])

## One fish's update from prepare()'s numbers: the same result as vision / lateral / hearing + update.
## hidden: rock between them (school_sim's occlusion rays): no vision, the other senses still work.
static func update_fast(aw: float, pre: PackedFloat64Array, fwd: Vector3, off: Vector3, dt: float, hidden := false) -> float:
	var d := off.length()
	var target := 0.0
	var rate := 0.0
	var rv := pre[0]
	if rv > 0.0 and not hidden and (d < 1e-4 or fwd.dot(off / d) >= pre[4] - follows(aw)):
		var s := clampf((rv - d) / (0.25 * rv), 0.0, 1.0) if d >= 1e-4 else 1.0
		if s > target: target = s; rate = RISE.vision
	var rl := pre[1]
	if rl > 0.0:
		var s2 := clampf((rl - d) / (0.3 * rl), 0.0, 1.0)
		if s2 > target: target = s2; rate = RISE.lateral
	if pre[2] > 0.0:
		var s3 := minf(clampf((pre[2] - 8.685889638 * log(maxf(d, 1.0)) - pre[3]) / 20.0, 0.0, 1.0), ALERT)
		if s3 > target: target = s3; rate = RISE.hearing
	if target > aw:
		return target + (aw - target) * exp(-rate * dt)
	var dec := aw * exp(-dt / DECAY_T)
	return dec if target < dec else target

# ---------------------------------------------------------------- round 2 (12 Dec): the world's light and her sounds
## Diffuse attenuation of downwelling light at green, 1/m (Kd ~ a + bb, Kirk 1994; the water optics' own a and bb).
static func kd(optics: Dictionary) -> float:
	return float((optics.a as Vector3).y + (optics.bb as Vector3).y)

## The fish's light level 0 (dark) .. 1 (full day vision) from the light on the sea (lux, the sky clock's "total") at a
## depth (m). Underwater light E = E0 exp(-Kd z) (Beer-Lambert, diffuse). Fish vision spans ~5 decades: no useful contrast
## vision under starlight (0.001 lux), full photopic vision from ~100 lux (reef fish cone thresholds, Lythgoe 1979;
## Munz & McFarland 1973). Mapped as the squared fraction of those decades (stand-in curve): full moon at the surface
## (0.32 lux) = 0.25, civil twilight (~10 lux) = 0.64, overcast day or more = 1.
static func light_level(surface_lux: float, depth_m: float, kd_m: float) -> float:
	var e := maxf(surface_lux, 1e-9) * exp(-maxf(kd_m, 0.0) * maxf(depth_m, 0.0))
	var f := clampf((log(e) / log(10.0) + 3.0) / 5.0, 0.0, 1.0)
	return f * f
