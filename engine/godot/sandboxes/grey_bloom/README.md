# Grey bloom (sandbox S4, 23 Dec 2026)
The coral trees of grey_trees three nights after full moon, at midnight. She rests on the old stump. Beads swell on the branches of one tree, it lets them go, and the trees round it taste that in the water and follow.
The beads rise through the hole in the crowns into the moonlight. Soldierfish come out to eat. Then a whale shark comes up the stream of eggs, mouth open, and passes her if she keeps still.

Play: `run_grey_bloom.command` (Mac) or the scene `grey_bloom.tscn`. Go straight on to the stump and rest there. When the beads rise, rise with them through the hole and wait over the crowns, a little to the right of the moonbeams. If you rush
at the whale shark it swims off and stays away for more than a minute.

Nobody plans the night (`core/m35_lives/bloom.gd`): a tree gives only when it has been dark long enough between dusk and moonrise, so on the night of the full moon nothing happens (set `hour` to 359.3 to see that). The whale shark follows the smell up the current.
With her resting near, a tree ripens two to three and a half times as fast, and the whale shark rather takes the eggs that are near her (the stage manager's rule: sooner, never something else).
Drawn by `blockout/blockout_bloom.gd` (record key "bloom"), `blockout_eggs.gdshader`, `blockout_whale.gdshader`. The place is the map thread's (`tools/blockout/trees_level.py`). Test: `tests/run_grey_bloom.sh` (PASS.md), `GAME=1` adds the visits.
Not in yet: the real whale shark and soldierfish, sound, what is left on the sand the morning after.
