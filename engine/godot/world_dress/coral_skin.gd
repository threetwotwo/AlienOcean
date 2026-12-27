class_name CoralSkin
## Which skin a coral wears (look/coral_skin.gdshaderinc): 1 stone, 2 flesh, 3 fan, 4 sponge, 0 = the one matt skin of before.
## Gary 24 Dec, to the pair: "Yes, use it". AO_CORAL_SKIN=0 = as before.

const KIND := {"elkhorn": 1.0, "whip": 1.0, "soft_tree": 2.0, "leather": 2.0, "fan": 3.0, "tubes": 4.0, "staghorn": 1.0, "thicket": 1.0, "plate": 1.0, "finger": 1.0, "boulder": 1.0, "brain": 1.0, "dome": 1.0, "star": 1.0, "moon": 1.0, "bush": 1.0, "tiers": 1.0, "softo": 2.0, "sponge": 4.0, "table": 1.0, "wall_plates": 1.0, "cathedral_spire": 1.0, "pillar": 1.0, "creeper": 1.0}

static var on := OS.get_environment("AO_CORAL_SKIN") != "0"

## `name`: a library mesh (tubes_t0_c1_v0) or a hand-placed piece (kf_staghorn_a_gold_v201)
static func of(name: String) -> float:
	if not on: return 0.0
	var n := name.trim_prefix("kf_").trim_prefix("hero_").trim_prefix("kit_").trim_prefix("calm_")
	for k: String in KIND: if n.begins_with(k): return KIND[k]
	return 0.0
