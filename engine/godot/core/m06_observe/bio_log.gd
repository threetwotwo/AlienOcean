## M06 Observe, Field Bio-Log 0.1.0 (engine-free). Port of the log inside Thalassa v20.19 core/observation-camera.js
## (ThalassaBioLog/v1: one record per species with sightings, best grade, closest distance, last depth). What changed and why:
##   - a record is filled by BEHAVIOURS ("feeding", "being cleaned"), not by a second photo of the same animal: DESIGN.md's verb is
##     documentary footage, so a reason to come back is an animal doing something new
##   - samples go in the same record (DESIGN.md: sample, then the entry fills in)
##   - Thalassa's open-ocean snapshots and landmark photos are not ported (no use in the garden test)
## as_dict() / from_dict() are plain JSON data for the save file.
extends RefCounted

const FORMAT := "AlienOceanBioLog/1"
var species := {}              # id -> {name, does: {behaviour: {seconds, dist_m, depth_m, at}}, samples: {name: at}, sightings}
var order: Array = []          # what happened, in order: [kind, id, text, at]

func _rec(id: String, name: String) -> Dictionary:
	if not species.has(id): species[id] = {"name": name, "does": {}, "samples": {}, "sightings": 0}
	return species[id]

## A finished clip. Returns true when it shows something the log did not have.
func add_clip(id: String, name: String, doing: String, seconds: float, dist_m: float, depth_m: float, at: float) -> bool:
	var r := _rec(id, name)
	r.sightings += 1
	var fresh: bool = not r.does.has(doing)
	if fresh: r.does[doing] = {"seconds": seconds, "dist_m": dist_m, "depth_m": depth_m, "at": at}; order.append(["clip", id, doing, at])
	else: r.does[doing].dist_m = minf(r.does[doing].dist_m, dist_m)
	return fresh

func add_sample(id: String, name: String, what: String, at: float) -> bool:
	var r := _rec(id, name)
	var fresh: bool = not r.samples.has(what)
	if fresh: r.samples[what] = at; order.append(["sample", id, what, at])
	return fresh

func has_clip(id: String, doing: String) -> bool:
	return species.has(id) and species[id].does.has(doing)

func clips() -> int:
	var k := 0
	for id in species: k += species[id].does.size()
	return k

func samples() -> int:
	var k := 0
	for id in species: k += species[id].samples.size()
	return k

func as_dict() -> Dictionary:
	return {"format": FORMAT, "species": species.duplicate(true), "order": order.duplicate(true)}

func from_dict(d: Dictionary) -> bool:
	if d.get("format", "") != FORMAT: return false
	species = d.species.duplicate(true); order = d.order.duplicate(true)
	return true
