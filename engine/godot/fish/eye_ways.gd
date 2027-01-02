## Eye ways 0.1.0 (faces thread, 28 Dec 2026, Gary: "Let the tissue and eye move around for emoting, more like in real life. Some fish have turret like eyes"): how each species moves its eyes.
## head_motion.gd moves them by this, creature_school.gdshader seat_pose lets the skin round them follow.
##   apart  0 = both eyes turn together, as in most bony fish: when one turns to the nose the other turns to the tail (butterflyfish; Fritsches and Marshall 2002, J Exp Biol 205, 1241); 1 = each goes its own way, a turret
##   far    x how far a glance goes; often  x how often one comes (surfperch: one to every 2.6 strokes of the side fins; J Exp Biol 218, 1122, 2015)
## A species that is not here has the common way. What no source gives is an ESTIMATE from how it lives.
extends RefCounted

const COMMON := {"apart": 0.0, "far": 1.0, "often": 1.0}
const FREER := 0.6      # DEFAULT, ESTIMATE: a turret carries its skin along by this much more
const WAYS := {
	"rhinecanthus": {"apart": 1.0, "far": 1.25, "often": 1.3},      # triggerfishes turn each eye by itself (Animal Diversity Web on this species, after Hoover 1993; Encyclopedia.com, Tetraodontiformes)
	"balistoides": {"apart": 1.0, "far": 1.25, "often": 1.0},       # the titan triggerfish: the same family, its eyes on white cones (iNaturalist 501791880); ESTIMATE: a larger fish looks about less often
	"paracirrhites": {"apart": 1.0, "far": 1.25, "often": 1.6},     # hawkfishes too, perched and looking about: keepers' reports only (topshelfaquatics.com), no study found
	"ostracion": {"apart": 1.0, "far": 1.25, "often": 1.6},         # ESTIMATE: triggerfish kin, each eye by itself; it cannot bend to look, so its eyes do
	"lactoria": {"apart": 1.0, "far": 1.25, "often": 1.3},          # ESTIMATE: the same
	"thalassoma": {"often": 1.5},                                  # ESTIMATE: a wrasse picks at small things all day
	"amphiprion": {"often": 1.3},                                  # ESTIMATE: a clownfish guards its anemone all round
	"abudefduf": {"often": 1.2},                                   # ESTIMATE
	"caranx": {"far": 0.8, "often": 0.8},                          # ESTIMATE: a hunter in open water looks where it goes
	"sargocentron": {"far": 0.8, "often": 0.6},                    # ESTIMATE: a night fish, by day it hangs in its hole
	"anomalops": {"often": 0.7}, "parapriacanthus": {"often": 0.7},      # ESTIMATE: night fish as well
}

static func of(species: String) -> Dictionary:
	var w := COMMON.duplicate(); w.merge(WAYS.get(species.get_slice("_", 0), {}), true); return w
