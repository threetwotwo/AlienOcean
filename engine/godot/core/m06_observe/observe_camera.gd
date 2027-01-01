## M06 Observe, the camera she films with 0.1.0 (engine-free). Port of Thalassa v20.19 core/observation-camera.js
## (ObservationCameraController): the raise blend (9.5/s), the zoom spring (half-life 0.11 s, 1.0x .. 2.6x = 74 .. 28 degrees),
## the framing test (how far off the middle, with the animal's size taken off) and its score. What changed and why:
##   - FOOTAGE instead of a shutter (DESIGN.md: documentary footage): film runs by itself while the animal is framed, and a
##     clip is done after NEED seconds of good film. Seconds count by how well the shot is held (quality()), so waiting and
##     holding still is the skill, not pressing a button at the right time. Seconds are kept when she loses the frame.
##   - the animal must be calm (0..1 from its own brain): film of an empty hole is worth nothing
##   - the frame must be FILLED (the animal's height in the picture), so near or zoomed is a choice, with a price for each
##   - one short hint, the most useful one, instead of numbers on the glass
## Subject = {id, species, name, pos: Vector3, radius: m, calm: 0..1, doing: String (what it is doing now)}.
extends RefCounted

const Cam := preload("res://core/m03_camera/nocut_camera.gd")

const WIDE := 74.0             # degrees, as the game's third-person view
const TELE := 28.0
const ZOOM_MAX := 2.6
const ZOOM_HL := 0.11
const BLEND_RATE := 9.5
const LOOK_SCALE := 0.52       # Thalassa input.js: the stick turns this much slower with the camera up, and /sqrt(zoom)
const FRAME_K := 0.72          # of the half view: inside it is in the shot
const BEST_K := 0.36           # of the half view: inside it is well placed
const NEED := 5.0              # s of good film for a clip (GUESS, tuned by play)
const FILL_MIN := 0.10         # the animal's share of the picture height: under this it is a dot
const FILL_OK := 0.22
const SHAKE := 0.55            # rad/s of view turn at which film is useless
const KEEP := 0.18             # a new subject must beat the current one by this (no flicker between two)
const RANGE := 32.0            # m

var up := false
var blend := 0.0
var zoom := 1.0
var _zoom_spr = Cam.Spring1.new(1.0)
var subject := {}
var q := 0.0                   # quality of the shot now, 0..1, eased for the picture
var hint := ""
var film := {}                 # "species/doing" -> seconds of good film so far
var finished := {}             # set on the step a clip is done: {species, name, doing, seconds, dist}
var _fwd := Vector3.FORWARD
var _turn := 0.0
var _hint_t := 0.0

static func fov_for(z: float) -> float:
	# the picture narrows with the zoom as a lens does (tan), Thalassa eased the angle itself in a straight line
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(WIDE) * 0.5) / z))

func fov() -> float: return fov_for(zoom)
func look_scale() -> float: return lerpf(1.0, LOOK_SCALE / sqrt(zoom), blend)
func key() -> String: return "" if subject.is_empty() else "%s/%s" % [subject.species, subject.doing]
func progress() -> float: return clampf(float(film.get(key(), 0.0)) / NEED, 0.0, 1.0)

## Where a subject sits: {off (0 middle .. 1 edge of the shot), fill (share of the picture height), dist}; {} outside the shot.
static func place(s: Dictionary, eye: Vector3, fwd: Vector3, fov_deg: float) -> Dictionary:
	var d: Vector3 = s.pos - eye
	var l := d.length()
	if l < 0.3 or l > RANGE: return {}
	var half := deg_to_rad(fov_deg) * 0.5
	var ang := acos(clampf(fwd.dot(d / l), -1.0, 1.0))
	var size := atan2(float(s.radius), l)
	var eff := maxf(0.0, ang - size * 0.55)       # Thalassa: a large animal is framed across its body
	if eff > half * FRAME_K: return {}
	return {"off": eff / (half * FRAME_K), "fill": tan(size) / tan(half), "dist": l}

## 0..1: placed well x big enough x calm x held still.
static func quality(pl: Dictionary, calm: float, turn: float) -> float:
	var a := 1.0 - smoothstep(BEST_K / FRAME_K, 1.0, pl.off)
	var f := smoothstep(FILL_MIN, FILL_OK, pl.fill)
	var c := smoothstep(0.35, 0.8, calm)
	var h := 1.0 - smoothstep(SHAKE * 0.35, SHAKE, turn)
	return a * f * c * h

## One step. want: camera wanted up; zoom_in 0..1 (the trigger); have(species, doing) -> bool: already in the log.
func step(dt: float, want: bool, zoom_in: float, eye: Vector3, fwd: Vector3, subjects: Array, have: Callable) -> void:
	finished = {}
	up = want
	if not up and blend == 0.0 and subject.is_empty() and absf(zoom - 1.0) < 1e-4 and hint == "": _fwd = fwd; return      # put away: nothing here moves
	var goal := 1.0 if up else 0.0
	blend = lerpf(blend, goal, 1.0 - exp(-BLEND_RATE * dt))
	if absf(blend - goal) < 0.002: blend = goal
	zoom = clampf(_zoom_spr.step(lerpf(1.0, ZOOM_MAX, zoom_in) if up else 1.0, ZOOM_HL, dt), 1.0, ZOOM_MAX)
	_turn = lerpf(_turn, acos(clampf(_fwd.dot(fwd), -1.0, 1.0)) / maxf(dt, 1e-4), 1.0 - exp(-8.0 * dt))
	_fwd = fwd
	var now := 0.0
	if not up or blend < 0.6:
		subject = {}; _say("", dt)
	else:
		var best := {}; var best_s := -1.0; var best_p := {}
		for s in subjects:
			var pl := place(s, eye, fwd, fov())
			if pl.is_empty(): continue
			var sc: float = (1.0 - pl.off) + 0.6 * smoothstep(0.0, FILL_OK, pl.fill) + 0.3 * s.calm - (0.35 if have.call(s.species, s.doing) else 0.0)
			if not subject.is_empty() and s.id == subject.id: sc += KEEP
			if sc > best_s: best_s = sc; best = s; best_p = pl
		subject = best
		if best.is_empty(): _say("", dt)
		else:
			now = quality(best_p, best.calm, _turn)
			subject = best.duplicate(); subject.merge(best_p)
			var done: bool = have.call(best.species, best.doing)
			subject["done"] = done
			if not done:
				film[key()] = float(film.get(key(), 0.0)) + now * dt
				if film[key()] >= NEED: finished = {"id": best.id, "radius": best.radius, "species": best.species, "name": best.name, "doing": best.doing, "seconds": film[key()], "dist": best_p.dist}
			_say("In the log" if done else ("Wary of you now" if best.get("wary", false) else "Hiding: hang still" if best.calm < 0.5 else ("Closer" if best_p.fill < (FILL_MIN + FILL_OK) * 0.5 else ("Hold it in the middle" if best_p.off > 0.75 else ("Steady" if _turn > SHAKE * 0.7 else "Filming")))), dt)
	q = lerpf(q, now, 1.0 - exp(-10.0 * dt))

## Seconds of good film of one species, whatever it was doing.
func seconds_of(species: String) -> float:
	var l := 0.0
	for k: String in film: if k.begins_with(species + "/"): l += float(film[k])
	return l

## The hint changes at most twice a second, so it can be read.
func _say(h: String, dt: float) -> void:
	_hint_t += dt
	if h != hint and (_hint_t > 0.5 or h == ""): hint = h; _hint_t = 0.0
