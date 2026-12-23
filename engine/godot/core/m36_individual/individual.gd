## Individuals 0.1.0 (fish thread, 23 Dec 2026): what makes this animal this animal. Gary 20 Oct: "a procedural system that generates variations (textures, sizes,
## body proportions, personality, speeds, behaviors/preferences) on the fly in game"; 23 Dec: "a unique slightly different look/personality, to avoid copy paste, and
## also to enhance emotion connection and storytelling", "coat work should also be included", "is there a way to compute this on the fly? like procedural".
## One whole number an animal (`who`) gives everything, the same in every level, on every machine and after a reload: nothing here keeps a state or shares a random
## generator. The number comes from the level's record or seed and the animal's place in its group (of()), never from the order in which things load.
##   build   depth, belly, fins, tail       +- shares of the species' own
##   coat    warm (+-, the shader's steps), marks (+- share of their contrast), blush 0 .. 1 (rosy patches and bruises), place (where its coat bends)
##   temper  bold, lively, curious          each 0 .. 1, spread evenly, 0.5 the ordinary one, the three independent. bold: how near she may come, who comes out first;
##           lively: its pace, how long it rests; curious: whether it comes over to look, how fast it trusts
## By hand: a record may hold {"who": 7, "temper": {"bold": 0.9}, "coat": {"warm": -0.8}, "build": {"depth": 0.08}}; what it names wins, the number gives the rest.
extends RefCounted

const BUILD := {"depth": 0.055, "belly": 0.05, "fins": 0.10, "tail": 0.07}      # DEFAULTS, ESTIMATE: one standard deviation (condition alone moves a wild fish's girth by about that)
const COAT := {"warm": 0.45, "marks": 0.16}      # DEFAULTS (art direction): one standard deviation
const TEMPER := ["bold", "lively", "curious"]
const MOST := 2.0                    # DEFAULT: nobody stands further out than this many of them: the species stays itself

## The number of animal `i` of the group (school, colony, place) with this seed.
static func of(seed_: int, i: int) -> int: return _mix(_mix(seed_ & 0xffffffff) ^ ((i + 0x9e37) & 0xffffffff))

static func _mix(x: int) -> int:
	x = (((x >> 16) ^ x) * 0x45d9f3b) & 0xffffffff; x = (((x >> 16) ^ x) * 0x45d9f3b) & 0xffffffff; return (x >> 16) ^ x

## Even over 0 .. 1; `trait_` tells one draw from the next.
static func even(who: int, trait_: int) -> float: return _mix(_mix(who & 0xffffffff) ^ ((trait_ * 0x3c6ef35f + 0x1b873593) & 0xffffffff)) / 4294967296.0

## About a middle of 0, one standard deviation of sd, never past MOST of them.
static func about(who: int, trait_: int, sd: float) -> float:
	return clampf(sqrt(-2.0 * log(maxf(even(who, trait_), 1e-9))) * cos(TAU * even(who, trait_ + 500)), -MOST, MOST) * sd

static func build(who: int, by_hand := {}) -> Dictionary:
	var b := {}; var k := 0
	for nm in BUILD: k += 1; b[nm] = float(by_hand.get("build", {}).get(nm, about(who, 10 + k, BUILD[nm])))
	return b

static func coat(who: int, by_hand := {}) -> Dictionary:
	var c := {"warm": about(who, 21, COAT.warm), "marks": about(who, 22, COAT.marks), "blush": pow(even(who, 23), 1.6), "place": 0.5 + 63.0 * even(who, 24)}      # (most carry little of a blush, a few a lot)
	c.merge(by_hand.get("coat", {}), true); return c

static func temper(who: int, by_hand := {}) -> Dictionary:
	var t := {}
	for k in 3: t[TEMPER[k]] = float(by_hand.get("temper", {}).get(TEMPER[k], even(who, 31 + k)))
	return t
