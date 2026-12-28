## M39 What Atlas's camera shows on the ship's own display for it 0.1.0 (companions thread, 28 Dec 2026; Gary: "Also one more display for Atlas camera feed"). Engine-free; adapters/godot/atlas_lens.gd draws it.
## Prior work: Thalassa v20.19 src/style/kora-feed.js: on his way outside the companion's own lens, docked a mirror to the rear. Kept: both. Changed: docked it wakes only for something worth it.
##   out      his picture stays on: what he looks at, close, else the way ahead of the ship from where he flies
##   docked   it wakes for a find, and when the ship backs up he turns round and shows what is behind it (atlas_mind.gd BACKS); else it rests
##   at her   the last picture stands still: she never sees herself flash up
##   blinks   the picture shuts with his eyelids
## step(dt, eye, mind, aboard) -> feed: {live: draw it now, lit 0 rests .. 1 on, looks: ahead find behind her, at: world point or null, far: m to it or -1, wide: degrees across, shut 0..1, eye: Transform3D, -z = his gaze}
extends RefCounted
const WIDE := 56.0; const LONG := 30.0; const CLOSER := 0.6      # degrees across, and when he looks at a find; s to go half the way there
const AIMED := 0.17             # rad: docked the display wakes once he truly looks at it, else one sees his eye swing over the roof
const SWINGS := 0.6             # the same for the way back: she needs that one soon
const STAYS := 1.2; const WAKES := 0.35      # s it stays when he has turned away; s to come up and to go

var feed := {"live": false, "lit": 0.0, "looks": "ahead", "at": null, "far": -1.0, "wide": WIDE, "shut": 0.0, "eye": Transform3D.IDENTITY}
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
	feed.looks = looks; feed.at = at; feed.far = to.length() if looks == "find" else -1.0; feed.eye = eye
	feed.wide = lerpf(LONG if looks == "find" else WIDE, feed.wide, exp(-0.6931 * dt / CLOSER)) if feed.lit > 0.0 else WIDE
	feed.shut = smoothstep(30.0, 72.0, m.lids.x)
	return feed
