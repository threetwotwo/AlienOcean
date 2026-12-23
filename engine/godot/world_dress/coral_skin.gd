class_name CoralSkin
## Which skin a coral wears (look/coral_skin.gdshaderinc): 1 stone, 2 flesh, 3 fan, 4 sponge, 0 = the one matt skin of before.
## AO_CORAL_SKIN=1 turns it on. Off until Gary has seen the pair (24 Dec).

const KIND := {"soft_tree": 2.0, "leather": 2.0, "fan": 3.0, "tubes": 4.0, "staghorn": 1.0, "finger": 1.0, "boulder": 1.0, "brain": 1.0, "table": 1.0, "wall_plates": 1.0, "cathedral_spire": 1.0, "pillar": 1.0}

static var on := OS.get_environment("AO_CORAL_SKIN") == "1"

## `name`: a library mesh (tubes_t0_c1_v0) or a hand-placed piece (kf_staghorn_a_gold_v201)
static func of(name: String) -> float:
	if not on: return 0.0
	var n := name.trim_prefix("kf_").trim_prefix("hero_")
	for k: String in KIND: if n.begins_with(k): return KIND[k]
	return 0.0
