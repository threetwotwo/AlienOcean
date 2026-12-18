class_name AoStyle
## The project look switch, read HERE for the whole game (plans/look/STYLE_AB.md). Gary 18 Dec 17:08Z: "Style A should be the default
## now." -> unset AO_STYLE = style A ("nemo", Finding Nemo stylised-real). The pre-flip look stays reachable as an opt-in fallback:
## AO_STYLE=off (or none / legacy / today) draws the look every system drew with the variable unset before 18 Dec (main a7ef8ed).
## Any other value is passed through (a candidate name, e.g. abzu). Mirrors creatures/maker/creature_maker/ao_style.py.
const DEFAULT := "nemo"
const OFF := ["off", "none", "legacy", "today"]

## The style every system draws: "nemo" by default, "" for the fallback look, else the named candidate.
static func current() -> String:
	var s := OS.get_environment("AO_STYLE").strip_edges().to_lower()
	if s == "": return DEFAULT
	if s in OFF: return ""
	return s
