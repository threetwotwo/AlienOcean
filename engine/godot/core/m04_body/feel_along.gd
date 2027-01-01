## M04 her hand trails along what she passes 0.1.0 (28 Dec 2026, Gary: "Feeling of graceful fingers, tactile. She wants to touch. The water. The grass. The surfaces.").
## ROOT: a hand touched a surface only when she lay still on the sand or crept along a rock (limb_reflex.gd); swimming past, her arms knew the stroke and nothing else. A child reaches out to what goes by.
## Now the hand on that side leaves the stroke, comes over the surface fingertips first and runs along it as she swims on, lies there a moment or two, feels a little to and fro, and goes back to its stroke. One hand at a
## time; when, how long and where on it comes from a low-discrepancy row, so no two touches are alike. The other arm swims on. The fingers find the surface by themselves (finger_mind.gd).
## The arm is the scull's (turn_scull.gd: shoulder, elbow, the forearm's roll inside a person's range); only its path is another. Portable core (no nodes, no rendering).
extends "res://core/m04_body/turn_scull.gd"
const EvenRock := preload("res://core/m04_body/even_rock.gd")

const LOOK := 0.62                       # m from beside her shoulder: so far she looks for something to touch
const REACH := Vector2(0.90, 0.97)       # of her arm: she goes for what is nearer than x, and lets go past y
const NEAREST := 0.34                    # of her arm: closer than this there is no room for a hand
const OVER := Vector2(0.058, 0.128)      # m: her wrist over the surface, her fingers slanting down to it; the further away it is, the steeper, till only the tips reach it
const OVER_SOFT := Vector2(0.095, 0.150) # ... over grass: her fingers slant into it
const DEEP := 0.055                      # m: ... that deep under its tips
const THIN := 0.12                       # of a close meadow: fewer leaves than that are not worth a touch
const ABOVE := 0.09                      # m: so far off the surface her hand comes in and leaves
const LONG := 0.148                      # m from her wrist to her fingertips, softly bent
const STRETCHED := 0.170                 # ... and straight
const ASIDE := 0.38                      # rad a wrist turns to the side at most
const TIP := 0.10                        # ... and a little nearer to it than that
const LONG_ARM := 0.82                   # of her arm: her hand runs along it that far from her shoulder
const AMONG := 0.10                      # m: the tips stand so much over her shoulder and her hand still goes over them, as one walks through tall wheat (higher, she is in the meadow)
const WIDE := 0.16                        # m: what lies under her she looks for so much further out to the side
const ASIDE_ARM := 0.62                  # ... and there her arm lies so much to the side (the rest of it ahead)
const WRIST := Vector2(1.05, 0.9)        # rad it bends back and toward the palm at most
const LANDS := 0.030                     # m a finger still bent from the stroke hangs under the hand's line as it comes in: so much flatter the hand lands
const CURL := 0.055                      # m a softly bent finger reaches under her palm
const IN := 0.78                         # s: out to it
const OUT := 0.75                        # s: ... and back into the stroke
## (29 Dec 2026, Gary: "hand should only reach forward when stopping or almost stopping. otherwise it looks more natural for the hand the be behind, trailing, feeling, as she cruises along a surface.")
## Which way her arm points along the surface goes by her speed: ahead near a stop, round by her side (over ground) or by her front (beside a wall) to behind her as she cruises
const CRUISE := Vector2(0.45, 0.85)      # m/s: gliding to a stop, slower than x her hand reaches ahead, faster than y it trails
const RIDES := Vector2(0.30, 0.70)       # ... and for one who presses down onto the sand to stop on it, a little sooner
const BEHIND := Vector2(2.45, 2.20)      # rad from straight ahead to where it trails: behind her, beside a wall .. over ground, there farther out, or her own hip hides it and the player's picture ends before it
const SETS_OFF := Vector2(2.4, 3.2)      # s: the stick is pushed so long and she still does not move: something stands in her way, and there she reaches ahead after all
const MOVES := Vector2(0.12, 0.30)       # ... m/s
const MEANS := Vector2(0.12, 0.28)       # of the stick: whoever swims on trails it however slow she is, setting off too (by her speed alone she set off with her hand held up before her shoulder)
const ARRIVES := 2.4                      # s: come near a stop her hand goes ahead to what is there, and stays so long at least
const TURNS := 0.30                      # s: so softly it goes from the one to the other
const TRAILS := 0.90                     # of her arm: a trailing arm is longer, its elbow soft
const BACK_ROOM := 0.17                  # m: over ground a trailing hand lies at least so far out and back from under her shoulder
const SLIDES := 0.12                     # s: so softly her hand goes along it when her arm gets shorter or longer (near its full length a knob 1.5 cm high sent it 6 cm along the rock in a tenth of a second)
const SEEN := 0.17                      # m: beside a wall it trails no farther back than this, or it leaves the player's picture at its lower edge
const GAP := 0.50                        # s: over a hole or a step in it her hand rides on till the surface comes again
const STAY := Vector2(2.2, 5.0)          # s along it
const PAUSE := Vector2(0.4, 1.2)         # s till she wants to touch again
const HANGS := 3.6                       # s: ... and so much longer where she hangs still: then she has felt it, and other small things come (small_moments.gd)
const RESTED := 1.8                      # s: ... after a hand has lain on something or brushed the sand (limb_reflex.gd BRUSH_COOL)
const FAST := Vector2(2.3, 2.7)          # m/s: slower than x she reaches for things, faster than y never
const SLOW := Vector2(0.0, 0.50)         # m/s: slower than this beside a wall, over the sand, a hand does not run along it but is laid down (limb_reflex.gd)
const WAIT := 0.05                       # m: ... and so much further till her palm looks at it
const NOTICE := 0.42                      # s her eyes are on it before her hand leaves the stroke (people look at what they reach for before the hand sets out, and look away again as it arrives)
const GOES_ON := 1.25                     # s: what she sets out for must still be there so much later
const LOOKED := 0.35                      # s ... and on it still once her palm lies there
const OTHER := 0.10                       # m: over ground, where either could, it is the other hand's turn
const LOOKS_ON := 0.40                    # s
const LONELY := 5.0                       # s: a touch that comes sooner after the last one she looks at only every second time: her fingers know the way
const LEANS := Vector3(2.0, 7.0, 5.0)     # deg her ribs go along with the hand that reaches: to the front, that shoulder ahead, that shoulder down to it
const FEEL := Vector2(0.075, 0.030)      # m her hand strays to and fro along it, hanging still .. swimming

## (29 Dec 2026, Gary: "Now wall surfaces and cave openings ceilings") Two things she never touched. A ROOF: it lies behind her back, where no arm goes. Cave divers and people who swim under ice turn one shoulder up to it: her
## whole body rolls, her arm goes up from that shoulder, and her fingers trail over the rock. AN EDGE (the mouth of a cave, a stone beside her way): it was past her before her hand had set out, for she only saw what lay beside
## her already. She sees it come now; her hand is out beside her as it arrives, lies on it while she goes by, and slips off behind her.
const OVERHEAD := Vector2(0.34, 0.60)    # m over the line of her shoulders, and a ball so wide round there: that far she looks for a roof
const ROLLS := Vector2(0.20, 0.80)       # rad she turns that shoulder up to it, least and most
const RISES := 0.38                      # m ... and so much she floats up to it at most (her eye keeps 0.42 m off every rock, and her shoulders hang 0.27 m under it: rolled alone her arm stayed a hand short)
const RISE_HL := 0.28                    # s half-life
const OPENS := 0.42                      # rad an arm goes behind the plane of her shoulders; the rest of the way up is her roll
const ROOF_TO := Vector2(1.15, 2.7)     # rad from straight ahead her arm points along the roof: near a stop .. cruising
const UPHELD := 0.92                     # of her arm: how long it is there
const FLATTER := 0.090                   # m: her wrist under a roof, as it is meant (her hand slants up to it by 37 degrees)
const LEANS_BACK := 0.14                 # m along the roof from over her shoulder to her hand, at least: an arm straight up has no side
const ROLL_HL := 0.24                    # s half-life: so softly she turns
const LEADS := 0.25                      # s before her hand leaves the stroke she begins to
const SHORT := 0.05                      # m: a hollow so much higher than she reaches she still passes under
const UNDER_IT := 0.42                   # m from between her shoulders to the lowest rock over her, at least, as she floats up
const REACHES := 0.75                    # s from setting out till her hand lies there: so much further on there must still be a roof
const THERE := 0.22                      # m round where her hand is to lie: there must be rock
const GONE := 0.12                       # s without any, and she lets go
const BRIDGES := 0.07                    # m: a hollow as deep as this is no rock under her fingers any more
const INTO := 0.20                       # m per m of way: so steeply her hand goes up into a hollow
const PAST := 0.24                       # m behind her shoulder the nearest of the roof is once her hand has run off it
const LOOKS_AHEAD := 0.9                 # m: and looks so much further along a roof than where her hand will lie: that spot is over her shoulder as she gets there
const SEES := 1.30                       # s ahead she sees an edge come
const ABREAST := -0.14                   # m before her shoulder her hand meets it: it trails from the first
const STAYS := 0.5                       # of her way: so far it stays back with the edge as she goes on (all of it, and her hand flew round from hanging down to lying back in a tenth of a second)
const ENDS := 0.06                       # m: nothing beside her hand any more, only the far edge behind it
const SETS_OUT := 0.72                   # s before that it leaves the stroke
const SLIPS := 0.10                      # s: past its end her hand is let go
const SOON := 0.8                        # s: a pause so nearly over does not keep her from an edge
var rolled := 0.0                        # rad her body is rolled now (body_rig.gd body_roll: + her right side down)
var rises := Vector3.ZERO                # m her whole body is carried up to it
var _rise := 0.0; var _rise_v := 0.0; var _rise_to := 0.0; var _rise_way := Vector3.UP
var rolls := 0.0; var rolls_v := 0.0; var rolls_a := 0.0      # ... what this asks of it, how fast, and how that changes
var kind := {"L": "side", "R": "side"}   # per hand what it is on: "side" (beside or under her), "roof", "edge"
var deep := {"L": 0.0, "R": 0.0}         # per hand: m a finger is still in the rock however it bends (hand_rig.gd)
var _lift := {"L": 0.0, "R": 0.0}        # ... so far her whole hand gives way: out at once, back in slowly
const GIVES := Vector3(0.03, 0.06, 0.08) # s out, m/s back in, m at most
var off := {}                            # per hand: from its fingers to the nearest rock (hand_rig.gd)
var under := {}                          # per hand: the rock under its fingers, as they last felt it (hand_rig.gd)
var spd_ := 0.0; var _even := EvenRock.new(); var _dt := 1.0 / 60.0
var _edge_at := Vector3.INF; var _turn := 0; var _far := {}; var _roll_to := 0.0
var back := 0.0                          # 0: her hand reaches ahead .. 1: it trails behind her
var means := 0.0                         # 0..1: how far the stick is pushed: one who sets off does not reach ahead
var rides := 0.0                         # 0: pressing down onto the sand she is about to stop, a hand goes ahead to rest on it (limb_reflex.gd) .. 1: she swims on over it
var _gap := 0.0; var _kept := {}         # how long there has been nothing under it, and how it lay last
var _hand_at := Vector3.ZERO             # where its fingertips lie (world)
var ws := {"L": 0.0, "R": 0.0}           # 0..1: how far this arm is the touch's
var hand := ""                           # the one that touches, or ""
var left := 0.0                          # s it stays; below 0: s till the next
var count := 0
var goal := {}                           # per hand: the wrist against her shoulder (world, m), eased
var norm := {}                           # per hand: the surface's way out
var high := {}                           # per hand: the wrist over the surface (m)
var face := {}                           # per hand: a point of the surface (world)
var palm := {"L": 0.0, "R": 0.0}         # per hand: 1 = the palm looks at the surface; till then she waits over it
var soft_top := Callable()               # where the grass's tips are: (place, within) -> {"y", "share"} or {} (GrassField.grass_top)
var soft := {"L": 0.0, "R": 0.0}         # per hand: 1 = what it runs along is grass
var pressing := 0.0                      # 0..1: she presses toward the sand (m02 floor_press)
var look := {}                           # what her eyes go to: {"pos" (world), "w"}, or {}
var chest := Vector3.ZERO                # rad her ribs lean with it (hip_lead.gd more_chest)
var carried := {}                        # per hand: how far her ribs carried this arm away a moment ago (hip_lead.gd): her hand stays on the surface all the same
var _gone := 0.0; var _aim := ""; var _had := ""; var _aim_t := 0.0; var _on_t := 0.0; var _alone := 99.0; var _looks := false; var _look_w := 0.0; var _look_at := Vector3.ZERO
var _dip := {"L": 0.0, "R": 0.0}         # per hand: how steeply it points into the surface before lay()
var drawn := {}                          # per hand: how it was drawn a moment ago, after all that comes past this (body_rig.gd: the forearm's roll)
var way := {}                            # per hand: where its fingers lead
var _g := {"L": 0.0, "R": 0.0}
var _now := ""; var _root := {}; var _goes := {}
var _look := {"L": 0.0, "R": 0.0}        # per hand 0..1: how far its palm is turned to it
var _high := {"L": 1.0, "R": 1.0}          # per hand 0..1: how far it is lifted off

func _init() -> void: whole = true
static func _row(i: int, k: float) -> float: return fposmod(0.5 + float(i) * k, 1.0)

## what lies within reach of this hand: a hard surface, or the top of a bed of grass if that is nearer (soft: her fingers hang into it) -> [a point of it, its way out, soft] or []
func _what(from: Vector3, go: Vector3, query: Callable, ahead := 0.12) -> Array:
	var hit: Dictionary = query.call(from, LOOK, null); var hard := [] if hit.is_empty() or not hit.has("normal") else [hit.point, (hit.normal as Vector3).normalized(), 0.0]
	if not soft_top.is_valid(): return hard
	var at := from + Vector3(go.x, 0.0, go.z) * ahead; var top: Dictionary = soft_top.call(at, 0.3); if top.is_empty() or float(top.share) < THIN: return hard
	var under := from.y - float(top.y); if under < -AMONG or under > LOOK or (not hard.is_empty() and from.distance_to(hard[0]) < under): return hard
	return [Vector3(at.x, float(top.y) - DEEP, at.z), Vector3.UP, 1.0]

## where this hand would run along it: [the wrist against her shoulder, the way out of the surface, where its fingers lead, the wrist over it, a point of it, soft], or []
func _seek(s: String, own: Dictionary, query: Callable, go: Vector3, ln: float, most: float, t: float, spd: float, later := 0.0) -> Array:
	var sg := -1.0 if s == "L" else 1.0; var sh: Vector3 = (own["shoulder" + s] as Vector3) + go * later; var cb := (own.chestMat as Transform3D).basis.orthonormalized(); var out := cb.x * sg
	var from := sh + out * 0.14 + go * lerpf(0.16, -0.10, back) - cb.z * 0.10; var ah := lerpf(0.12, -0.10, back); var it := _what(from, go, query, ah)
	if it.is_empty(): return []
	# what lies under her she touches with her arm out to the side, as one trails a hand through tall grass: straight down her hand was hidden under her, from behind and above nobody saw it
	var under_: float = smoothstep(0.55, 0.85, (it[1] as Vector3).dot(cb.z))
	if under_ > 0.0:
		var wide := from + out * (WIDE * under_); var it2 := _what(wide, go, query, ah)
		if not it2.is_empty() and (it2[1] as Vector3).dot(it[1]) > 0.7: it = it2; from = wide
		else: under_ = 0.0
	var gives: bool = it[2] > 0.0
	if s == hand and later <= 0.0 and not gives: var ev := _even.step(from, it[0], it[1], spd * _dt, _dt, under.get(s, Vector3.INF)); it = [ev[0], ev[1], 0.0]      # (the rock as a hand feels it, not knob by knob)
	var n: Vector3 = it[1]
	if not gives and n.y > 0.7 and pressing > 0.3 and rides < (0.5 if s != hand else 0.25): return []      # (she wants down onto the sand and hardly moves: her hand goes to rest on it, limb_reflex.gd; cruising over it she trails it like along anything else)
	if not gives and n.y > 0.7 and s != hand and back < 0.5: return []      # (nor does she set out for bare ground as she comes to a stop: what lies down there is a resting hand)
	if not gives and spd < (SLOW.y if n.y > 0.7 else SLOW.x) * (1.0 if s != hand else 0.75): return []      # (there a hand comes to rest: limb_reflex.gd)
	var along := go - n * go.dot(n)
	if along.length() < 0.2: along = -cb.z - n * (-cb.z).dot(n)
	along = along.normalized(); var stray: float = lerpf(FEEL.x, FEEL.y, smoothstep(0.2, 1.2, spd)); var swing := sin(t * 1.9 + float(count)) * stray + sin(t * 0.83) * stray * 0.6
	# a long arm, not one folded up beside her: the way it points along the surface, and as far that way as leaves her elbow soft
	var low: float = OVER_SOFT.x if gives else OVER.x; var p := out * (0.17 * (1.0 - under_)) - cb.z * (0.10 * (1.0 - back)); p += n * (((it[0] as Vector3) - sh).dot(n) - p.dot(n))
	var side := out * under_ - cb.z * (1.0 - under_); side = side - n * side.dot(n) - along * side.dot(along); side = side.normalized() if side.length() > 0.1 else (out - n * out.dot(n)).normalized()
	var th := lerpf(asin(ASIDE_ARM) * under_, lerpf(BEHIND.x, BEHIND.y, under_), back); var to := along * cos(th) + side * sin(th)
	var rest := p + n * low; rest -= to * rest.dot(to); p += to * (minf(sqrt(maxf(0.0, pow(ln * lerpf(LONG_ARM, TRAILS, back), 2.0) - rest.length_squared())), lerpf(9.0, SEEN, back * (1.0 - under_))) - p.dot(to) + swing); along = to.slerp(-along, 0.35 * back) if back > 0.0 and to.dot(-along) > -0.95 else (to if back > 0.0 else along)
	var over: float = clampf((-p.dot(n)) - sqrt(maxf(0.0, pow(ln * REACH.x * 0.98, 2.0) - (p - n * p.dot(n)).length_squared())), low, OVER_SOFT.y if gives else OVER.y); p += n * over
	var r := p.length() / ln
	if back > 0.5 and under_ > 0.5 and (p - n * p.dot(n)).length() < BACK_ROOM * (1.0 if s == hand else 1.35): return []      # (risen so far that her arm hangs straight down on it there is nothing left to trail: her fingers swung round to the front)
	if r >= most or r <= NEAREST or p.dot(out) <= -0.06 * ln: return []
	# (a rock's nearest knob beside her shoulder says nothing of what is beside her hand, as far back as it trails: there her palm lay on open water)
	if not gives and n.y < 0.7:
		if s == hand:
			_misses(s, n)
			if _gone > GONE: return []
		elif (query.call(sh + p - n * maxf(over - 0.06, 0.0), THERE, null) as Dictionary).is_empty(): return []
	return [p, n, along, over, it[0], it[2]]

## her fingers lie there and find nothing (what lies beside them, the edge where a rock ends, is none under them)
func _misses(s: String, n: Vector3, far := false) -> void:
	var o: Vector3 = off.get(s, Vector3.ZERO)
	_gone = _gone + _dt if far or (float(palm[s]) > 0.9 and (not o.is_finite() or o.length() > BRIDGES + 0.05 or (o.length() > 0.05 and o.dot(-n) < 0.6 * o.length()))) else 0.0

## a roof: [.. as _seek, how far she rolls to it]. x: so far before her shoulder her hand lies (an edge), or NAN
func _roof(s: String, own: Dictionary, query: Callable, go: Vector3, ln: float, most: float, later := 0.0, x := NAN) -> Array:
	var sg := -1.0 if s == "L" else 1.0; var cb := (own.chestMat as Transform3D).basis.orthonormalized(); var b0 := cb.z.rotated(cb.y, -rolled); var out := cb.x.rotated(cb.y, -rolled) * sg
	var sh: Vector3 = (own["shoulder" + s] as Vector3) + go * later; var mid: Vector3 = ((own.shoulderL as Vector3) + (own.shoulderR as Vector3)) * 0.5 + go * later; var wide := (own.shoulderL as Vector3).distance_to(own.shoulderR) * 0.5
	if back < (0.35 if s == hand else 0.6): return []      # (only swimming along under it: as she stops she sinks away from it, and hanging still she does not roll over for it)
	var hit: Dictionary = query.call(mid + b0 * OVERHEAD.x + out * 0.12 + go * (0.0 if is_nan(x) else x), OVERHEAD.y, null); if hit.is_empty() or not hit.has("normal"): return []
	var n: Vector3 = (hit.normal as Vector3).normalized(); if not is_nan(x): n = n - go * n.dot(go); if n.length() < 0.35: return []
	n = n.normalized(); if n.dot(b0) > -0.6: return []
	if s == hand and is_nan(x) and ((hit.point as Vector3) - sh).dot(go) < -PAST: return []      # (the roof has ended and lies behind her fingers: she held her hand up in open water for half a second)
	var th := lerpf(ROOF_TO.x, ROOF_TO.y, back); var along := Vector3.ZERO; var to := Vector3.ZERO
	var top: Vector3 = hit.point; var roll := 0.4; var rise := 0.0; var room := RISES; var over := OVER.x; var p := Vector3.ZERO
	for turn in 2:
		along = (go - n * go.dot(n)).normalized(); to = along * cos(th) + (out - n * out.dot(n)).normalized() * sin(th)
		var up := (top - mid).dot(-n) + rises.dot(-n); var v := 0.0
		for i in 3: v = up - wide * sin(roll) - FLATTER; roll = clampf(asin(clampf(v / (ln * UPHELD), 0.0, 1.0)) - OPENS, ROLLS.x, ROLLS.y)
		rise = minf(room, clampf(v - minf(ln * UPHELD * sin(roll + OPENS), sqrt(pow(ln * UPHELD, 2.0) - LEANS_BACK * LEANS_BACK)), 0.0, RISES)); v -= rise
		if turn == 0: room = maxf(rise, up - UNDER_IT)      # (into a hollow her hand goes, but the knob beside it is what her back keeps clear of)
		if v > ln * most + (0.0 if turn == 0 else SHORT) or v < 0.05: return []
		var h := (top - sh).dot(-n); over = clampf(h - ln * REACH.x * 0.98, OVER.x, OVER.y); v = minf(h - over, ln * REACH.y); var d := sqrt(maxf(LEANS_BACK * LEANS_BACK, pow(ln * UPHELD, 2.0) - v * v)); p = to * d - n * v
		if turn > 0 or not is_nan(x): break
		# The rock nearest to her is not the rock over her hand. It may hang over her other shoulder, and where this hand would lie there is only water (the low door of the First Cave); and it is the lowest knob of a rough roof:
		# her hand kept to that height and hung 7 to 14 cm under the rock all along the First Cave's long roof. So: what is over the place where her hand lies?
		var at := sh + to * d - n * (h - 0.06) + along * (0.0 if s == hand else maxf(LOOKS_AHEAD * 0.5, REACHES * spd_)); var there: Dictionary = query.call(at, THERE, null)
		if s != hand:
			if there.is_empty(): return []
			top = there.point; continue
		# (a hollow she follows as steeply as INTO; one that is deeper and longer than her hand can bridge, she lets go)
		if not there.is_empty():
			var ev := _even.step(at, there.point, (there.normal as Vector3).normalized() if there.has("normal") else n, spd_ * _dt, _dt, under.get(s, Vector3.INF), maxf(EvenRock.IN, INTO * spd_))
			top = ev[0]; if (ev[1] as Vector3).dot(b0) < -0.5: n = ev[1]
		_misses(s, n, there.is_empty() or ((there.point as Vector3) - top).dot(-n) > BRIDGES)
		if _gone > GONE: return []
		if there.is_empty(): break
	return [p, n, to.slerp(-along, 0.6 * back) if back > 0.0 else to, over, top, 0.0, -roll * sg, rise]

## an edge beside her way, as it will lie when she is `later` m further on: her hand x m before her shoulder on the side of it that looks at her
func _edge(s: String, own: Dictionary, query: Callable, go: Vector3, ln: float, most: float, x: float, later: float) -> Array:
	var sg := -1.0 if s == "L" else 1.0; var cb := (own.chestMat as Transform3D).basis.orthonormalized(); var out := cb.x * sg; var sh: Vector3 = (own["shoulder" + s] as Vector3) + go * later
	var hit: Dictionary = query.call(sh + out * 0.14 + go * x - cb.z * 0.04, LOOK, null); if hit.is_empty() or not hit.has("normal"): return []
	if later <= 0.0 and (((hit.point as Vector3) - sh).dot(go) - x) < -ENDS: return []
	var n: Vector3 = hit.normal; n -= go * n.dot(go); if n.length() < 0.35: return []      # (a wall across her way is no edge to pass)
	if s == hand and later <= 0.0: var ev := _even.step(sh + out * 0.14 + go * x, hit.point, n.normalized(), spd_ * _dt, _dt); hit = {"point": ev[0], "normal": ev[1]}; n = ev[1]
	n = n.normalized(); if n.dot(out) > -0.45 or n.y > 0.7: return []
	# (so far back her arm reaches less far out: the further out it is, the steeper her fingers, and then the nearer beside her)
	var h := ((hit.point as Vector3) - sh).dot(-n); var arm := ln * REACH.x * 0.98; var over := clampf(h - sqrt(maxf(0.0, arm * arm - x * x)), OVER.x, OVER.y); x = signf(x) * minf(absf(x), sqrt(maxf(0.0, arm * arm - (h - over) * (h - over)))); var p := -n * (h - over) + go * x; var front := -cb.z; front = (front - n * front.dot(n) - go * front.dot(go)).normalized()
	p += front * minf(0.12, sqrt(maxf(0.0, pow(ln * LONG_ARM, 2.0) - p.length_squared()))); var r := p.length() / ln
	return [p, n, (-go * 0.85 + front * 0.5).normalized(), over, hit.point, 0.0] if r < most and r > NEAREST else []

## what this hand is on, asked anew
func _again(s: String, own: Dictionary, query: Callable, go: Vector3, ln: float, most: float, spd: float) -> Array:
	if kind[s] == "roof": return _roof(s, own, query, go, ln, most)
	if kind[s] == "edge": var to := _to_edge(s, own, go); return _edge(s, own, query, go, ln, most, maxf(ABREAST + minf(to, 0.0) * STAYS, -SEEN), maxf(to, 0.0))
	return _seek(s, own, query, go, ln, most, _tt, spd)
## m till her hand meets the edge
func _to_edge(s: String, own: Dictionary, go: Vector3) -> float: return (_edge_at - (own["shoulder" + s] as Vector3)).dot(go) - ABREAST
## what lies over her, and what comes: one question a step, by turns, and none of them where something lies beside her already
func _afar(own: Dictionary, query: Callable, go: Vector3, ln: float, spd: float, busy: Dictionary, found: Dictionary) -> void:
	_turn = (_turn + 1) % 4; var s: String = ["L", "R"][_turn % 2]; var k: String = "roof" if _turn < 2 else "edge"
	if _aim != "" and kind[_aim] != "side":
		found[_aim] = _again(_aim, own, query, go, ln, REACH.x, spd); if not (found[_aim] as Array).is_empty() and kind[_aim] == "edge" and _to_edge(_aim, own, go) > 0.0: _edge_at = found[_aim][4]
		return
	if float(busy.get(s, 0.0)) >= 0.05 or _g[s] > 0.0 and kind[s] != k or not (found.get(s, []) as Array).is_empty() or (k == "edge" and spd < SLOW.y) or (k == "roof" and left < 0.0): return
	var f := _roof(s, own, query, go, ln, REACH.x) if k == "roof" else _edge(s, own, query, go, ln, REACH.x, ABREAST, spd * SEES)
	if f.is_empty() or (k == "roof" and _had != "" and s != _had and kind[_had] == "roof" and _alone < 4.0): return      # (up to the same roof she goes with the same hand again: the player's picture stands on her other side by then)
	if k == "edge": _edge_at = f[4]; if _to_edge(s, own, go) < spd * SETS_OUT * 0.8: return      # (too late: it is past her before her hand is there)
	kind[s] = k; found[s] = f

## where on it her fingertips come down: there she looks
func _spot(own: Dictionary, s: String, f: Array) -> Vector3:
	if kind[s] == "edge" and (f[4] as Vector3).distance_squared_to(own["shoulder" + s]) > 0.09: return f[4]      # (it is still to come: there, not beside her shoulder)
	return (own["shoulder" + s] as Vector3) + f[0] - (f[1] as Vector3) * float(f[3]) + (f[2] as Vector3) * LONG

func hand_on(s: String) -> bool: return s == hand and ws[s] >= 1.0
## the place her hand is on or on its way to (world), or INF
## ... a roof she runs along: which hand is up on it, -1 left, 1 right, 0 none. Over her back is no room for the lens then (camera_rig.gd UNDER_ROOF)
func overhead() -> float: return 0.0 if hand == "" or kind[hand] != "roof" else -1.0 if hand == "L" else 1.0
func touching() -> Vector3: return _hand_at if hand != "" and kind[hand] == "side" else Vector3.INF      # (only for what she runs along: a rim is past in half a second, and a roof is up in the picture anyway; the picture stays still)
## her hand has lain on the bare ground, and she is down by it still
var felt_sand := false
func _felt_sand() -> void: felt_sand = pressing > 0.3 and (felt_sand or hand != "" and norm.has(hand) and float(palm[hand]) > 0.5 and (norm[hand] as Vector3).y > 0.7 and float(soft[hand]) <= 0.0)
## where she looks for it: the spot her fingertips will come down on in t s, which lies ahead while she cruises
func _comes(at: Vector3, travel: Vector3, spd: float, t: float, s: String) -> Vector3: return at if kind[s] == "edge" else at + travel * (spd * maxf(t, 0.0) * back + (LOOKS_AHEAD if kind[s] == "roof" else 0.0))

## own: her pose; ok: her arms may; travel: the way she goes (unit) or her heading
func feel(own: Dictionary, query, ok: bool, travel: Vector3, spd: float, ln: float, busy: Dictionary, dt: float) -> void:
	_tt += dt; _dt = dt; spd_ = spd; _held = _held + dt if means > MEANS.x else 0.0; var found := {}; back = lerpf(back, maxf(smoothstep(CRUISE.x, CRUISE.y, spd), smoothstep(MEANS.x, MEANS.y, means) * maxf(1.0 - smoothstep(SETS_OFF.x, SETS_OFF.y, _held), smoothstep(MOVES.x, MOVES.y, spd))), 1.0 - exp(-dt / TURNS))
	# (coming to a stop is itself a reason to reach out: left to her pauses alone she most often stopped with both hands by her sides)
	if back > 0.9: _cruised = true
	elif back < 0.5 and _cruised: _cruised = false; left = maxf(left, ARRIVES if hand != "" else -0.1) if pressing <= 0.3 else left
	rides = lerpf(rides, smoothstep(RIDES.x, RIDES.y, spd), 1.0 - exp(-dt / TURNS))
	if query != null and ok:
		if hand != "":
			found[hand] = _again(hand, own, query, travel, ln, REACH.y, spd)
			if not (found[hand] as Array).is_empty(): _gap = 0.0; _kept = {"f": found[hand], "sh": own["shoulder" + hand]}
			elif _gap < (SLIPS if kind[hand] == "edge" else (0.0 if _gone > GONE else (GONE if kind[hand] == "roof" else GAP))) and not _kept.is_empty() and spd > SLOW.y: _gap += dt; var f: Array = (_kept.f as Array).duplicate(); f[4] = (f[4] as Vector3) + (own["shoulder" + hand] as Vector3) - (_kept.sh as Vector3); found[hand] = f
		elif spd < FAST.x and left <= 0.0:
			for s: String in ["L", "R"]:
				if kind[s] != "side" and _g[s] > 0.0: continue      # (that hand is still on its way back from a roof or an edge)
				if float(busy.get(s, 0.0)) < 0.05 and _aim == "" or kind[s] == "side": found[s] = _seek(s, own, query, travel, ln, REACH.x, _tt, spd)
				if _aim != s and not (found.get(s, []) as Array).is_empty(): kind[s] = "side"
			if left > -SOON: _afar(own, query, travel, ln, spd, busy, found)
	if maxf(float(busy.get("L", 0.0)), float(busy.get("R", 0.0))) > 0.05: left = minf(left, -RESTED)
	if hand == "":
		left = minf(0.0, left + dt); var comes: bool = _aim != "" and kind[_aim] == "edge"
		for s: String in found: if kind[s] == "edge" and not (found[s] as Array).is_empty(): comes = true
		if left >= 0.0 or comes:
			var best := ""
			for s in found: if not (found[s] as Array).is_empty() and (best == "" or (found[s][0] as Vector3).length() + (OTHER if s == _had else 0.0) < (found[best][0] as Vector3).length() + (OTHER if best == _had else 0.0)): best = s
			if _aim != "" and (_aim == best or not (found.get(_aim, []) as Array).is_empty()): best = _aim      # (what she has set her eyes on)
			if best != "" and _lost > 0.0: _aim_t = minf(_aim_t, NOTICE - LOOKS_ON)
			_lost = _lost + dt if best == "" and _aim != "" else 0.0      # (out of reach for a moment, she keeps her eyes there; she looked away and back again within a third of a second)
			if best != _aim and (best != "" or _lost > LOOKS_ON): _aim = best; _aim_t = 0.0; _looks = best != "" and (_alone > LONELY or count % 2 == 0)
			if best != "": _aim_t += dt; _look_at = _comes(_spot(own, best, found[best]), travel, spd, NOTICE - _aim_t + IN, best)
			if best != "" and kind[best] == "side" and back > 0.5 and (_look_at - (own["shoulder" + best] as Vector3)).dot(travel) < 0.0: _looks = false      # (setting off slowly her hand comes down behind her, where no head turns to: her fingers know the way)
			if best != "" and kind[best] == "edge" and _to_edge(best, own, travel) > spd * SETS_OUT: best = ""      # (not yet: her eyes are on it)
			if best != "" and kind[best] == "side" and _g[best] <= 0.0 and (_aim_t >= NOTICE or not _looks):
				if _seek(best, own, query, travel, ln, REACH.y, _tt, spd, minf(spd, FAST.x) * GOES_ON).is_empty(): left = -0.35; _aim = ""; best = ""      # (it ends just there: a hand sent out and called back at once is a twitch)
			if best != "" and _g[best] <= 0.0 and (_aim_t >= NOTICE or not _looks): hand = best; _even.clear(); _had = best; _aim = ""; count += 1; left = lerpf(STAY.x, STAY.y, _row(count, 0.7548777)); goal.erase(best); _on_t = 0.0; _gap = 0.0; _gone = 0.0; _kept = {}
		else: _aim = ""
	else:
		left -= dt
		if left <= 0.0 or (found.get(hand, []) as Array).is_empty() or spd > FAST.y or float(busy.get(hand, 0.0)) > 0.05: left = -maxf(lerpf(PAUSE.x, PAUSE.y, _row(count, 0.5698403)) + HANGS * (1.0 - smoothstep(0.10, 0.35, spd)), RESTED if norm.has(hand) and (norm[hand] as Vector3).y > 0.7 and soft[hand] <= 0.0 else 0.0); hand = ""
	_alone = 0.0 if hand != "" else _alone + dt
	if hand != "": _hand_at = _spot(own, hand, found[hand]); _look_at = _comes(_hand_at, travel, spd, IN * (1.0 - _g[hand]), hand); _on_t += dt if float(palm[hand]) > 0.6 else 0.0
	_look_w = move_toward(_look_w, 1.0 if _aim != "" and _looks or hand != "" and _looks and _on_t < LOOKED and (back < 0.5 or _g[hand] < 0.6) else 0.0, dt / (0.12 if _aim != "" else 0.25))
	look = {"pos": _look_at, "w": smoothstep(0.0, 1.0, _look_w)} if _look_w > 0.0 else {}
	on = false; fingers = {}; chest = Vector3.ZERO
	for s: String in ["L", "R"]:
		_g[s] = move_toward(_g[s], 1.0 if s == hand else 0.0, dt / (IN if s == hand else OUT)); ws[s] = smoothstep(0.0, 1.0, _g[s])
		if s == hand:
			var f: Array = found[s]; var k := 1.0 - exp(-dt / 0.07)
			if not goal.has(s): goal[s] = f[0]; norm[s] = f[1]; way[s] = f[2]; high[s] = f[3]; face[s] = f[4]; soft[s] = f[5]
			var had: Vector3 = goal[s]; var to_: Vector3 = had.lerp(f[0], k)
			if kind[s] == "side" and hand_on(s): var n_: Vector3 = f[1]; var d_: Vector3 = (f[0] as Vector3) - had; var h_ := n_ * d_.dot(n_); to_ = had + h_ * k + (d_ - h_) * (1.0 - exp(-dt / SLIDES))
			goal[s] = to_; _goes[s] = ((goal[s] as Vector3) - had) / maxf(dt, 1e-4); norm[s] = (norm[s] as Vector3).lerp(f[1], k).normalized(); way[s] = (way[s] as Vector3).lerp(f[2], k).normalized(); high[s] = lerpf(high[s], f[3], k); face[s] = f[4]
		elif _goes.has(s) and goal.has(s): goal[s] = (goal[s] as Vector3) + (_goes[s] as Vector3) * dt; _goes[s] = (_goes[s] as Vector3) * exp(-dt / 0.10)      # (let go it glides on; it stopped dead in one tick)
		if _g[s] > 0.0: on = true
		_lift[s] = clampf(float(_lift[s]) + (float(deep[s]) * (1.0 - exp(-dt / GIVES.x)) if float(deep[s]) > 0.0 and s == hand else -GIVES.y * dt), 0.0, GIVES.z)
		var side_ := -1.0 if s == "L" else 1.0; chest += Vector3(LEANS.x, LEANS.y * side_ * (1.0 - 1.7 * back), -LEANS.z * side_) * (PI / 180.0) * float(ws[s])
		# her palm turns to it on the way there; leaving she lifts her hand off first, and it turns back into the stroke over all the rest of the way (in the last half of it alone it spun round at 2000 deg/s)
		var gone: bool = s != hand; _look[s] = move_toward(float(_look[s]), smoothstep(0.0, 0.8, _g[s]) if gone else smoothstep(0.0, 0.5, float(ws[s])), dt / 0.08) if _g[s] > 0.0 else 0.0
		_high[s] = move_toward(float(_high[s]), maxf(1.0 - float(ws[s]), smoothstep(0.0, 0.45, 1.0 - _g[s])) if gone else 1.0 - float(ws[s]), dt / 0.10) if _g[s] > 0.0 else 1.0
	# the shoulder she turns up to a roof: her eyes are on it already as it starts, and she lies level again once her hand has left
	var at := hand if hand != "" else (_aim if _aim_t > NOTICE - LEADS else "")
	_roll_to = float(found[at][6]) if at != "" and (found.get(at, []) as Array).size() > 6 else 0.0
	var rl := 0.0; for s: String in ws: if kind[s] == "roof" and s != hand: rl = maxf(rl, float(_g[s]))
	var q: Vector2 = BM.Crit.step(rolls, rolls_v, _roll_to if _roll_to != 0.0 or rl < 0.45 else rolls, 0.0, ROLL_HL, dt); rolls_a = (q.y - rolls_v) / maxf(dt, 1e-4); rolls = q.x; rolls_v = q.y
	if _roll_to != 0.0: _rise_to = float(found[at][7]); _rise_way = (-(found[at][1] as Vector3)).lerp(_rise_way, exp(-dt / 0.15)).normalized()
	elif rl < 0.45: _rise_to = 0.0
	q = BM.Crit.step(_rise, _rise_v, _rise_to, 0.0, RISE_HL, dt); _rise = q.x; _rise_v = q.y; rises = _rise_way * _rise
	w = maxf(ws.L, ws.R)
	_felt_sand()
	for s: String in ws: if ws[s] <= 0.0: _swing.erase(s)
	if not on: _was.clear(); _phi.clear()
var _tt := 0.0; var _cruised := false; var _held := 0.0; var _lost := 0.0

func _begin(own: Dictionary, cb: Basis, _up: float, ln: float) -> void:
	_own = own; _cb0 = cb; _ln = ln
var _to := {}; var _own := {}; var _cb0 := Basis(); var _ln := 1.0
func _path(s: String, _outer: bool, _up: float) -> Vector3:
	_now = s; var sg := -1.0 if s == "L" else 1.0; var d: Vector3 = goal.get(s, Vector3.ZERO); if norm.has(s): d += (norm[s] as Vector3) * (ABOVE * float(_high[s]) + WAIT * (1.0 - float(palm[s])))      # (down onto it and up off it, never through it)
	if not goal.has(s): return Vector3(0.4, -0.2, 0.6)
	if norm.has(s): d += (norm[s] as Vector3) * float(_lift[s])
	d -= (carried.get(s, Vector3.ZERO) as Vector3)
	_to[s] = d
	return Vector3(d.dot(_cb0.x) * sg, d.dot(_cb0.y), -d.dot(_cb0.z)) / _ln
func _share(_outer: bool) -> float: return ws[_now]
## where her elbow stands: level with her shoulder and her wrist over the surface, on the side from which a forearm can roll the palm to it (tried all round for hands before, beside and behind her: there the
## roll it takes is the middle of what a forearm has, 120 to 145 deg; elsewhere it runs into a stop, and the back of her hand comes to the wall)
func _pole(s: String, _outer: bool, _up: float) -> Vector3:
	var sg := -1.0 if s == "L" else 1.0; var usual := Vector3(0.80, -0.35, -0.45); if not _to.has(s): return usual
	if kind[s] == "roof": var q: Vector3 = (norm[s] as Vector3) * 0.3 - (way[s] as Vector3); return Vector3(q.dot(_cb0.x) * sg, q.dot(_cb0.y), -q.dot(_cb0.z)).normalized()      # (her elbow goes first, her hand is drawn after it: so the wrist bends least)
	var n: Vector3 = norm[s]; var a: Vector3 = (_to[s] as Vector3).normalized(); var p := a.cross(n) * sg; var k := smoothstep(0.15, 0.5, p.length()); if k <= 0.0: return usual
	p = p.normalized() - n * TIP
	# (inside what her elbow does: past that it is sent back to the middle of its range, not held at the edge, body_math.gd)
	var lim := BM.elbow_limit(Vector3.ZERO, (_to[s] as Vector3) * 0.5 + p * 0.1, _to[s], _cb0.x * sg, _cb0.y, -_cb0.z, true); if float(lim.turn) > 0.0: p = ((lim.e as Vector3) - (_to[s] as Vector3) * 0.5).normalized()
	return usual.normalized().slerp(Vector3(p.dot(_cb0.x) * sg, p.dot(_cb0.y), -p.dot(_cb0.z)).normalized(), k)
## on its way there and back it swings round the line from her shoulder to her hand, by the outside. Halfway between the two places, as a line through the air, it came to lie on that line, and there an elbow
## flies round in one step (setting off from the sand it went 7 cm in, and her jacket threw it 9 cm out again)
var _swing := {}
func _elbow(s: String, sh: Vector3, eff: Vector3, at: Vector3, mid: Vector3, pole: Vector3, out: Vector3, k: float) -> Vector3:
	var ax := (at - sh).normalized(); var ax0 := (eff - sh).normalized(); var a := (Quaternion(ax0, ax) * mid if ax0.dot(ax) > -0.98 else mid); a -= ax * a.dot(ax); var b := pole - ax * pole.dot(ax)
	if a.length() < 1e-3 or b.length() < 1e-3: return pole
	a = a.normalized(); b = b.normalized(); var turn := a.signed_angle_to(b, ax)
	if _swing.has(s) and k < 0.99: turn = float(_swing[s]) + wrapf(turn - float(_swing[s]), -PI, PI)
	elif absf(turn) > 0.75 * PI and a.rotated(ax, turn * 0.5).dot(out) < -0.35: turn -= signf(turn) * TAU      # (the short way led through her side)
	_swing[s] = turn; return a.rotated(ax, turn * k)
## on its way there and back the stroke she leaves is still in it, and a wide one goes through the wall: never nearer than her fingers need
## (leaving, her hand is lifted before it turns: a forearm that swung back over the sand upright had its fingers in it, however the hand was bent)
func _off(s: String, at: Vector3, k: float) -> Vector3:
	if not norm.has(s): return at
	var n: Vector3 = norm[s]; var h := (at - (face[s] as Vector3)).dot(n) - lerpf(maxf(OVER.x - 0.004 + WAIT, float(_dip[s]) * (STRETCHED - CURL) + CURL + 0.036), OVER.x - 0.004, float(palm[s]) * (1.0 if s == hand else smoothstep(0.55, 1.0, float(_g[s])))); var up := (0.5 * (h + sqrt(h * h + 0.0004)) - h) * smoothstep(0.0, 0.25, k)
	# (lifted straight up she held it beside her shoulder with her elbow folded, 107 deg: as far as it is lifted it goes on out along the surface, her arm as long as it was)
	var r := at - (_root[s] as Vector3) if _root.has(s) else Vector3.ZERO; var v := r.dot(n); var flat := r - n * v; var l := flat.length()
	return at + n * up + (flat / l * (sqrt(maxf(l * l, r.length_squared() - (v + up) * (v + up))) - l) * smoothstep(0.02, 0.10, l) if l > 0.02 else Vector3.ZERO)
func _press(_s: String) -> float: return 0.0
## (up to a roof her forearm stands nearly straight, and a palm turned "up" has no side then: it spun to and fro. What decides is where her fingers are to lie once her hand is bent back onto it)
func _face(s: String, _v: Vector3, _cb: Basis, _sg: float, _p: float) -> Vector3: return -(norm.get(s, Vector3.UP) as Vector3) - ((way.get(s, Vector3.ZERO) as Vector3) if kind[s] == "roof" else Vector3.ZERO)
func _hard(_p: float, _k: float) -> float: return float(_look[_now])
func _free() -> float: return 0.0
func _opens(_s: String) -> float: return 0.35
func alone() -> float: return 0.0
func holds(sg: float) -> bool: return ws["L" if sg < 0.0 else "R"] > 0.5

func pose(own: Dictionary, rig, get_floor, dt: float) -> Dictionary:
	_root = {"L": own.shoulderL, "R": own.shoulderR}; var out := super(own, rig, get_floor, dt)
	if on:
		for s: String in ["L", "R"]:
			var hx: Transform3D = out["hand" + s + "Mat"]
			var real: Basis = drawn.get(s, hx.basis)
			if ws[s] > 0.0:
				# (round to it, and pointing into it no more than her fingers are to slant: the steeper that is, the less of her palm she sees it with)
				var into := 0.0; var round := 0.0
				if norm.has(s): var slant: float = clampf(float(high[s]) / LONG, 0.0, 0.95); into = clampf(-real.y.dot(norm[s]), 0.0, 1.0); round = smoothstep(0.60, 0.90, real.z.dot(norm[s]) / sqrt(1.0 - slant * slant)) * (1.0 - smoothstep(0.03, 0.23, into - slant))
				palm[s] = move_toward(float(palm[s]), round * (smoothstep(0.55, 0.92, float(ws[s])) if kind[s] == "roof" else smoothstep(0.40, 0.80, float(ws[s]))), dt / 0.22)
				_dip[s] = maxf(into, lerpf(float(_dip[s]), into, 1.0 - exp(-dt / 0.08)))
			else: palm[s] = 0.0
	last = out; return out
var last := {}

## the last word on the drawn hand (body_rig.gd, after the forearm's roll: a forearm turns no faster than an arm can, and a wrist bent on one that was not round yet pointed her fingers into the sand)
func finish(skel: Dictionary) -> void:
	for s: String in ["L", "R"]:
		var sd := s.to_lower(); var hx: Transform3D = skel["hand_" + sd]
		if ws[s] > 0.0: hx.basis = lay(s, hx.basis.orthonormalized(), (hx.origin - (skel["lowerarm_" + sd] as Transform3D).origin).normalized(), hx.origin).orthonormalized(); skel["hand_" + sd] = hx
		drawn[s] = hx.basis.orthonormalized()

## the hand itself, on the forearm as it is rolled (turn_scull.gd has turned the palm to the surface as far as a forearm rolls; a roll asked for here on top went past its stop and carried the
## fingers round into the wall): bent at the wrist till the fingers slant down to the surface, and a little to the side, toward where she goes
func lay(s: String, hb: Basis, fd: Vector3, wrist: Vector3) -> Basis:
	if ws[s] <= 0.0 or not norm.has(s): return hb
	var n: Vector3 = norm[s]; var k := smoothstep(0.0, 0.55, float(ws[s])); var arm := Basis(Quaternion(hb.y, fd)) * hb if hb.y.dot(fd) > -0.98 else hb
	var slant: float = asin(clampf(minf(float(high[s]), (wrist - (face[s] as Vector3)).dot(n)) / LONG, 0.0, 0.98)); var lead: Vector3 = way[s]; var fp := fd - n * fd.dot(n)
	if fp.length() > 0.15: lead = fp.normalized().slerp(lead, minf(1.0, lerpf(PI, ASIDE, smoothstep(0.15, 0.55, fp.length())) / maxf(fp.angle_to(lead), 1e-3))) if fp.normalized().dot(lead) > -0.98 else fp.normalized()
	var f := arm.inverse() * (lead * cos(slant) - n * sin(slant)); var had := arm.inverse() * hb.y
	var bend := lerpf(atan2(had.z, had.y), clampf(atan2(f.z, Vector2(f.x, f.y).length()), -WRIST.x, WRIST.y), k); var dev := lerpf(atan2(had.x, had.y), clampf(atan2(f.x, maxf(f.y, 0.2)), -ASIDE, ASIDE), k)
	var out := arm * Basis(Vector3.BACK, -dev) * Basis(Vector3.RIGHT, bend)
	# on the way down and up again no fingertip goes in: the hand slants no steeper than its wrist is high
	var most := clampf(((wrist - (face[s] as Vector3)).dot(n) - (0.012 if s == hand else 0.022) - LANDS * (1.0 - float(palm[s]))) / STRETCHED, 0.0, 1.0); var dips := -out.y.dot(n)
	# (29 Dec 2026: turned up out of it by the shortest way, whichever way the hand is rolled. Bent at the wrist alone a hand that let go with its forearm hanging down could not be: as its back came round to the side the bend was gone in one step, and three fingers went 3 cm into the sand)
	if dips > most:
		var ax := out.y.cross(n); ax = ax.normalized() if ax.length() > 0.05 else out.x
		out = Basis(ax, minf(asin(minf(dips, 1.0)) - asin(most), 1.0) * smoothstep(0.0, 0.12, float(ws[s]))) * out
	return out
