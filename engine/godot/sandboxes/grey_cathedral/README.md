# Grey cathedral (sandbox S4, 22 Dec 2026)
The Blue Hole and the Cathedral of Light under it, in plain grey: a drop from the bright shallows into the great cave hall.
The rock is Gary's own locked cave rock (12 Nov), thinned for the grey and not re-shaped.

Play: `run_grey_cathedral.command` (Mac) or the scene `grey_cathedral.tscn`. Buttons as in the grey garden.
What there is: a ring of reef that nearly breaks the surface; a big ray that winds down through the hole, feeds in the light and climbs
out again (she can hold on); glassy sweepers in the beam; whitetip sharks asleep on the sand at the dim west edge, with a lost tooth
among them; a roof of living lights that comes up when she hangs still; one old fish in the cold spring; three ways on (doors here).

Composition only: `profile.json`, `ground.b64` and `rock.b64` are written by `tools/blockout/cave_level.py` from the map's ground and the
locked rock; edit that script, not the files. Test: `tests/run_grey_cathedral.sh` (slow and rushed visitor, PASS.md).
Light (stand-in, `"cave"` in the record, `adapters/godot/sky_share.gd`): the water dims by how much sky stands over what she looks at, the water
is clear under the roof, and one lamp at the sun's pool lights the hall from its floor. The real answer is one light bake per cave room with the
pool kept live (agreed with the water and light work, 22 Dec 17:39Z); it waits for the first real cave room.
Pictures from fixed places with other light numbers: `tools/blockout/level_stills.gd`.
