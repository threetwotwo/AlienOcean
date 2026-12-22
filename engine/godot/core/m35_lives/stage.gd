## M35 Lives, the stage manager 0.1.0 (22 Dec 2026; Gary: "emergent gameplay with added scripting when camera is close"). It watches the
## camera, and when an animal is near it and nothing has happened for a while it may do three things, no more:
##   sooner   the want that is already strongest in that animal grows faster (it never gets a want it has not got)
##   longer   what it does in front of the camera it holds a little longer
##   turned   it picks the side of a coral from which the camera sees both
## It may never: start an act, move or place an animal, tell it anything it has not sensed, or touch how things turn out (whether the eel
## says yes, whether a strike lands). With it off everything still happens, only less often in front of her (tests/lives_check.py).
## The split is that of Alien: Isolation: a director who knows, and an animal that does not (gamedeveloper.com, "Revisiting the AI of Alien: Isolation").
extends RefCounted

const NEAR := 16.0                   # m from the camera
const QUIET := [12.0, 30.0]          # s without anything to see: from here it leans in, to here fully
const SOONER := 3.0                  # x at the most
const LONGER := 1.35
const DULL := ["rest", "roam", "home", "back", "hide", "bury", "glide", "cruise", "off"]

var on := true
var eye := Vector3(0, 1e6, 0)
var look := Vector3.FORWARD
var quiet := 0.0
var star = null                      # the animal it leans on now

func step(dt: float, animals: Array, blocked: Callable) -> void:
	star = null
	if not on: return
	var best := NEAR; var busy := false
	for a in animals:
		var d: float = a.body.pos.distance_to(eye)
		if a.spooked or d > NEAR: continue
		var seen: bool = look.dot((a.body.pos - eye) / maxf(d, 1e-3)) > 0.5 and not blocked.call(eye, a.body.pos)
		if not a.state in DULL: busy = busy or seen
		elif d < best: best = d; star = a
	quiet = 0.0 if busy else (quiet + dt if star != null else quiet)
	if busy: star = null

func sooner(a) -> float: return lerpf(1.0, SOONER, smoothstep(QUIET[0], QUIET[1], quiet)) if a == star else 1.0
func longer(a) -> float: return LONGER if on and a.body.pos.distance_to(eye) < NEAR and not a.spooked else 1.0

## The side of c to come to, leaned at most 50 degrees towards the one that shows both to the camera.
func side(a, c: Vector3, dir: Vector3) -> Vector3:
	var to := Vector3(c.x - eye.x, 0, c.z - eye.z)
	if not on or to.length() > NEAR or to.length() < 0.5 or a.spooked: return dir
	var across := to.normalized().cross(Vector3.UP)
	if across.dot(dir) < 0.0: across = -across
	var ang := dir.signed_angle_to(across, Vector3.UP)
	return dir.rotated(Vector3.UP, clampf(ang, -0.87, 0.87))
