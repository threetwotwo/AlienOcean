## Substrate 0.1.0 (lagoon surfaces thread, 22 Dec 2026): what a down ray landed on, sand or not, for everything that lives on or in the
## seabed (seagrass, shell beds). One rule, in this order: a collider or parent that says so itself (meta "soft_at": Callable(world
## position) -> bool, for ground whose substrate varies; meta "substrate": "soft" | "hard"), else the piece's name: the lagoon's floor
## tiles and the sand skirts laid round rocks are sand; everything else (rock, coral, rubble, props) is not.
## Was ShellBedView._default_sand (29 Nov), which the grass never asked: its shoots stood on rock heads.
class_name Substrate

const GROUND_MASK := 1          # the still world (DressCell.GROUND_MASK): swimmers and creatures are on other layers
const MIN_UP := 0.8             # sand steeper than this (37 deg) slumps

static func is_soft(collider: Object, at := Vector3.INF) -> bool:
	var n := collider as Node
	while n != null:
		if n.has_meta("soft_at") and at != Vector3.INF: return (n.get_meta("soft_at") as Callable).call(at)
		if n.has_meta("substrate"): return String(n.get_meta("substrate")) == "soft"
		var s := String(n.name).to_lower()
		if "floor" in s or "skirt" in s: return true
		n = n.get_parent()
	return false
