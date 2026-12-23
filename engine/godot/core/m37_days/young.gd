## M37 Days, the young tree 0.1.0 (ecosystem thread, 23 Dec 2026): what the night of the eggs was for. One egg of all those that she saw go settles in the lit sand by the stump
## (plans/ecosystem/CORAL_TREES_LIFE.md: "the wood is one family, and it renews itself"). It is there only once she has seen the eggs go, and a little taller at each visit.
## Nobody tells her. Engine-free; blockout/blockout_young.gd keeps it between visits. Numbers and why: sandboxes/grey_bloom/PASS.md, Y1 to Y6.
extends RefCounted

const FIRST := 0.15           # m, a hand high, the first time she comes back
const GROWN := 1.2            # and the tallest it gets in this story
const VISITS := 8             # visits from the one to the other, each time by the same share
const SEE_S := 10.0           # s she has to be there while a tree lets go
const SEE_M := 35.0
const STAY_S := 60.0          # a visit shorter than this does not count
const LIVES_AT := 0.45        # m from which a small fish lives in it

var seen := false             # she was there when they let go
var visits := 0               # and has come back so many times since
var _saw := 0.0
var _here := 0.0
var _new := false             # it was tonight: nothing shows before she has been away

func tall() -> float:
	if not seen or visits < 1: return 0.0
	return FIRST * pow(GROWN / FIRST, minf(1.0, (visits - 1.0) / (VISITS - 1.0)))
func tenants() -> int: return 0 if tall() < LIVES_AT else 1 + int(2.99 * clampf((tall() - LIVES_AT) / (GROWN - LIVES_AT), 0.0, 1.0) * 0.7)

## She comes back.
func arrive() -> void:
	_here = 0.0; _saw = 0.0; _new = false
	if seen: visits += 1
## nearest: m to the nearest tree that is letting go of eggs (INF: none is)
func step(dt: float, nearest: float) -> void:
	_here += dt
	if seen or nearest > SEE_M: return
	_saw += dt
	if _saw >= SEE_S: seen = true; _new = true
func save() -> Dictionary: return {"seen": seen, "visits": maxi(0, visits - (1 if seen and not _new and _here < STAY_S else 0))}
func load_from(d: Variant) -> void:
	if d is Dictionary: seen = d.get("seen", false) == true; visits = clampi(int(d.get("visits", 0)), 0, 1000) if seen else 0
