## M08 Wary, nature 0.1.0 (ecosystem thread, 23 Dec 2026): what an animal's temperament (core/m36_individual: bold, lively, curious, each 0 .. 1, 0.5
## the ordinary one) means for how it behaves. The one place where the three become metres and seconds, so that a fish that looks bold is bold in every
## story. Each factor is 1 for the ordinary one and 1 on average: the species stays what its record says. The widths are OUR GUESSES.
##   bold     how near she may come, who comes out first, who leaves first
##   lively   its pace, how long it rests
##   curious  how fast it comes to trust her
## By hand: "named": {"3": {"temper": {"bold": 0.9}}} in a group's params is its fourth animal; {"who": 7, "temper": {...}} in a single animal's.
extends RefCounted

const Individual := preload("res://core/m36_individual/individual.gd")

static func reach_k(bold: float) -> float: return 1.25 - 0.5 * bold            # x the distance at which it takes cover
static func rest_k(lively: float) -> float: return 1.25 - 0.5 * lively         # x its waits and rests
static func pace_k(lively: float) -> float: return 0.88 + 0.24 * lively        # x its speed
## Its own trust, from the group's 0 .. 1: the curious are ahead of the rest and the others follow; in the end all of them know her.
static func knows(trust: float, curious: float) -> float: return pow(trust, pow(2.0, 1.0 - 2.0 * curious))
## x the group's reach at this trust, for one of them: its boldness, and whether it is ahead of the others in knowing her.
static func mine(trust: float, trust_k: float, bold: float, curious: float) -> float: return reach_k(bold) * lerpf(1.0, trust_k, knows(trust, curious)) / lerpf(1.0, trust_k, trust)
const MOST := 2.0                      # mine() is never more (for a trust_k of 0.45 or higher)
## Bold as standard deviations from the ordinary one (about even -> normal, within 2.2), for lights and other things that vary by shares.
static func far_out(bold: float) -> float: return clampf(log(maxf(bold, 1e-4) / maxf(1.0 - bold, 1e-4)) / 1.702, -2.2, 2.2)

## The temperaments of the n animals of a group: {bold, lively, curious}, each a PackedFloat32Array.
static func group(seed_: int, n: int, named := {}) -> Dictionary:
	var b := PackedFloat32Array(); var l := PackedFloat32Array(); var c := PackedFloat32Array()
	for i in n:
		var h: Dictionary = named.get(str(i), {}); var t := Individual.temper(int(h.get("who", Individual.of(seed_, i))), h)
		b.append(t.bold); l.append(t.lively); c.append(t.curious)
	return {"bold": b, "lively": l, "curious": c}

## A single animal's own numbers from its species': p is changed. t: its temper. A bold one lets her nearer when she comes calmly; in a rush it is
## no braver than its kind, or she could tear into a story and still see it.
static func shape(p: Dictionary, t: Dictionary) -> void:
	p.rush_k = float(p.rush_k) / minf(1.0, reach_k(t.bold))
	p.fid_m = float(p.fid_m) * reach_k(t.bold); p.trust_s = float(p.trust_s) * (1.3 - 0.6 * float(t.curious))
