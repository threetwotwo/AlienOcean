## M39 What Atlas's camera shows on the ship's own display for it 0.1.0 (companions thread, 28 Dec 2026; Gary: "Also one more display for Atlas camera feed"). Engine-free; adapters/godot/atlas_lens.gd draws it.
## Prior work: Thalassa v20.19 src/style/kora-feed.js: on his way outside the companion's own lens, docked a mirror to the rear. Kept: both. Changed: docked it wakes only for something worth it.
##   out      his picture stays on: what he looks at, close, else the way ahead of the ship from where he flies
##   docked   it wakes for a find, and when the ship backs up he turns round and shows what is behind it (atlas_mind.gd BACKS); else it rests
##   at her   the last picture stands still: she never sees herself flash up
##   steady   the lens hangs level in his eye, as a drone's does: he may lean, brake and bank, his picture does not (without it every braking showed the water's surface, 28 Dec 2026)
##   blinks   the picture shuts with his eyelids
## step(dt, eye, mind, aboard) -> feed: {live: draw it now, lit 0 rests .. 1 on, looks: ahead find behind her, at: world point or null, far: m to it or -1, big: 0 only a glance .. 1 important, show it to her (atlas_mind.gd big; from the moment he truly looks at it), wide: degrees across, shut 0..1, eye: Transform3D, -z = his gaze}
extends RefCounted
const WIDE := 56.0; const LONG := 30.0; const LONGEST := 11.0; const FILLS := 5.0; const CLOSER := 0.6      # degrees across, and when he looks at a find: so close that it takes a fifth of the picture (a small fish at 6 m was a dozen dots on a phone, 29 Dec 2026), never closer than LONGEST; s to go half the way there
const AIMED := 0.17             # rad: docked the display wakes once he truly looks at it, else one sees his eye swing over the roof
const SWINGS := 0.6             # the same for the way back: she needs that one soon
const STAYS := 1.2; const WAKES := 0.35      # s it stays when he has turned away; s to come up and to go

var feed := {"live": false, "lit": 0.0, "looks": "ahead", "at": null, "far": -1.0, "big": 0.0, "wide": WIDE, "shut": 0.0, "mark_at": Vector3.ZERO, "mark_r": 0.2, "marks": 0.0, "eye": Transform3D.IDENTITY}
const DOWN := deg_to_rad(6.0); const TILT := Vector2(-24.0, 6.0)      # with nothing to look at: a little under level, and with the way up or down as far as this (degrees)
const REACH := 0.55; const SOFT := 0.10      # rad the lens can stand off his eye's own axis; s to go half the way
var _yaw := 0.0; var _up := 0.0; var _fresh := true
var _keep := 0.0; var _stood := false

func step(dt: float, eye: Transform3D, m, aboard: bool) -> Dictionary:
	var looks: String = m.gaze if m.sees != null else "ahead"
	if looks == "ahead" and m.sees != null: looks = "find"      # (he passes a call on)
	var at = m.sees if looks != "ahead" else null; var to: Vector3 = (at as Vector3) - eye.origin if at != null else Vector3.ZERO
	var aimed: bool = at != null and (-eye.basis.z).angle_to(to) < (AIMED if looks != "behind" else SWINGS)
	var worth: bool = m.perch != "sits" or looks in ["find", "behind"] and aimed
	_keep = STAYS if worth else maxf(_keep - dt, 0.0)
	var on: bool = aboard and _keep > 0.0
	feed.lit = move_toward(feed.lit, 1.0 if on else 0.0, dt / WAKES)
	feed.live = aboard and feed.lit > 0.0 and looks != "her" or on and not _stood      # (she sits down while he looks at her: one picture first, else the glass shows an old place)
	_stood = feed.lit > 0.0 and (_stood or feed.live)
	feed.big = m.big if aimed or feed.big > 0.0 else 0.0
	feed.looks = looks; feed.at = at; feed.eye = Transform3D(_level(dt, eye, to, m.along), eye.origin)
	var on_it: bool = looks == "find" and (-feed.eye.basis.z as Vector3).angle_to(to) < AIMED; feed.far = to.length() if on_it else -1.0      # (closer, and a distance, only once it is in the picture)
	var close := clampf(rad_to_deg(2.0 * atan(FILLS * maxf(float(m.find.get("r", 0.0)), MARKS) / maxf(to.length(), 0.3))), LONGEST, LONG) if on_it else WIDE
	feed.wide = lerpf(close, feed.wide, exp(-0.6931 * dt / CLOSER)) if feed.lit > 0.0 else WIDE
	feed.shut = smoothstep(30.0, 72.0, m.lids.x)
	if on_it: feed.mark_at = at; feed.mark_r = maxf(float(m.find.get("r", 0.0)), MARKS)
	feed.marks = move_toward(feed.marks, 1.0 if on_it else 0.0, dt / MARKS_S)
	return feed

## What he looks at, for look/atlas_sight.gdshaderinc: its middle in the picture (0 .. 1, down), its half width in picture widths, how much (0 .. 1). cam, wide: of the picture as it was drawn, so the light stays on the thing between two pictures.
const MARKS := 0.16; const MARKS_S := 0.30      # m, half of the smallest thing he marks (a fish says no size of its own); s to light it up
static func mark(f: Dictionary, cam: Transform3D, wide: float, shape: Vector2) -> Vector4:
	var p: Vector3 = cam.affine_inverse() * (f.mark_at as Vector3)
	if f.marks <= 0.0 or p.z > -0.1: return Vector4(0.5, 0.5, 0.1, 0.0)
	var h := tan(deg_to_rad(wide) * 0.5); return Vector4(0.5 + 0.5 * p.x / (-p.z * h), 0.5 - 0.5 * p.y / (-p.z * h) * shape.x / shape.y, clampf(1.35 * f.mark_r / (-p.z * h) * 0.5, 0.05, 0.40), f.marks)

func _level(dt: float, eye: Transform3D, to: Vector3, along: Vector3) -> Basis:
	var g := -eye.basis.z.normalized(); var d := to.normalized() if to.length() > 0.05 else g
	if to.length() <= 0.05:
		var flat := Vector3(g.x, 0, g.z); flat = flat.normalized() if flat.length() > 0.05 else Vector3(along.x, 0, along.z).normalized()
		var up := clampf(asin(clampf(along.normalized().y, -1.0, 1.0)), deg_to_rad(TILT.x), deg_to_rad(TILT.y)) - DOWN; d = flat * cos(up) + Vector3.UP * sin(up)
	var off := g.angle_to(d)
	if off > REACH and off < PI - 0.01: d = g.slerp(d, REACH / off)
	if absf(d.y) > 0.98: return eye.basis.orthonormalized()
	var k := 1.0 if _fresh else 1.0 - exp(-0.6931 * dt / SOFT); _fresh = false
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), k); _up = lerpf(_up, asin(d.y), k); return Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _up)      # (turned and tipped, never rolled)
