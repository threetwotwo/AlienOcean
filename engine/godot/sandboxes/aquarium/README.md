# S1 Aquarium sandbox (round 1, 11 Dec 2026)

A public-aquarium gallery: a dark viewing room, a 12 x 6 x 5 m concrete tank with one 15 cm acrylic window, lamps
over the open water, and the profile's fish schools living in the tank. The girl stands in the gallery.
Run on the Mac: double-click `run_aquarium.command` at the repo root. Cloud: `tests/run_aquarium.sh` (headless) and
`AO_AQ_SHOT=/tmp/aq.png` with the scene under xvfb for a still from the profile's gallery view.

## What is shared (lives outside this folder; the lagoon can use all of it)
| piece | file | reuse later |
|---|---|---|
| WaterVolume: an enclosed water with the WaterQuery shape + the drawn water between eye and scene (same water model as the lagoon) | adapters/godot/water_volume.gd, look/water_volume.gdshader | Haven moon pool, flooded rooms, rock pools, sub viewport |
| GlassPane: a pane of acrylic or float glass with its reflection, edge colour and collider | adapters/godot/glass_pane.gd, look/glass_pane.gdshader | Haven windows, sub viewport, dive mask |
| Schools read any water through the school record's `water_y` (GameRoot schools[].water_y) | adapters/godot/game_root.gd | pools, tanks |
| School floor rays start at the school's water, not 40 m up (a roof over water was read as the floor) | adapters/godot/school_node.gd | caves over pools |
| Indoor exposure: the eye meters the room's light (GameRoot/WorldRoot `interior_lux`) | adapters/godot/world_root.gd | every Haven interior |

This folder holds only composition: `profile.json` (room, tank, lamps, schools, viewer) and `tank.gd` (builds them).

## Labelled stand-ins (round 1; each is a known gap, not a finished look)
- Fish: the M31 school stand-ins or the maker export where present; only trevally + the lagoon baitfish have school
  records. Snapper, grouper, damsel need M31 behaviour records (1.1 species work) before they can join (AQ2).
- Refraction through the window: one screen-space reprojection step (exact only for a flat scene behind).
- The surface seen from below: total internal reflection shows the water's own light, not the mirrored tank.
- Fish and floor are lit by the lamps directly; light dimming with depth inside the tank (creature shader reads the
  world's water, not the tank's) is next.
- Glass absorption values are estimates until AQ6 measures them against a photo; lamp lumens are art values.
