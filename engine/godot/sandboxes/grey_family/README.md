# Grey family (sandbox S4, 24 Dec 2026)
Four clownfish on one stone in the Coral Garden, each with a rank and a part of its own. The mother is the largest: she hangs farthest out, stands before a stranger and settles quarrels. The father looks after the eggs at the anemone's foot. The third
waits its turn and now and then tries it a little farther out, until it is sent back and gives in. The smallest hides longest, and is the one that comes nearest in the end.

Play: scene `grey_family.tscn`. Go to the anemone slowly, hang still a good metre away and raise the camera: they are as small as real ones. The mother comes out and warns you, twice or three times. Stay. Within a minute father, the third and the smallest have been to look at you,
one after the other. Rush them and all four are gone in the tentacles; they come out again in the order of their size.

The first story without stand-ins: the game's own clownfish (`FishSchool`, moved by `core/m35_lives/family.gd` through `blockout/family_sim.gd`), its faces and fins (`fish/acting.gd`), the game's own anemone (`SoftLife`), whose arms give way to them. The garden round them is still grey.
Record key "family" (`blockout/blockout_family.gd`). Test: `tests/run_grey_family.sh` (PASS.md), `GAME=1` adds the visits. Not in yet: the night, and what happens when mother is gone (father takes her place: true of clownfish).
