## M37 Days, the heir 0.1.0 (ecosystem thread, 24 Dec 2026): how long the mother of the clownfish family has been gone when she comes back. Nothing changes before she has seen their eggs hatch; from then on each visit finds them some days further on.
## Nobody tells her. Engine-free; blockout/blockout_family.gd keeps it between visits. Numbers and why: sandboxes/grey_heir/PASS.md, M6.
extends RefCounted

const DAYS := [1.0, 4.0, 12.0, 30.0, 75.0]      # days since the mother has been gone, at the first, second.. visit after that night
const SEE_S := 10.0                             # s she has to be there while the eggs open
const STAY_S := 60.0                            # a visit shorter than this does not count

var seen := false; var visits := 0
var _saw := 0.0; var _here := 0.0; var _new := false

func gone() -> float: return -1.0 if not seen or visits < 1 else float(DAYS[mini(visits, DAYS.size()) - 1])
## She comes back.
func arrive() -> void:
	_here = 0.0; _saw = 0.0; _new = false
	if seen: visits = mini(visits + 1, DAYS.size())
## hatching: the eggs are opening and she is near enough to see it
func step(dt: float, hatching: bool) -> void:
	_here += dt
	if seen or not hatching: return
	_saw += dt
	if _saw >= SEE_S: seen = true; _new = true
func save() -> Dictionary: return {"seen": seen, "visits": maxi(0, visits - (1 if seen and not _new and _here < STAY_S else 0))}
func load_from(d: Variant) -> void:
	if not d is Dictionary: return
	var v: Variant = d.get("visits", 0); seen = d.get("seen", false) is bool and d.get("seen", false); visits = clampi(int(v), 0, DAYS.size()) if seen and (v is float or v is int) and is_finite(float(v)) else 0
