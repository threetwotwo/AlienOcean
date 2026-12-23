# Grey days (sandbox S4, 23 Dec 2026)
The grey Coral Garden where the grouper and the moray live whole days, also while she is away. Four animals share one life record (`core/m37_days`): the two that live here, and an old turtle and a nurse shark with a torn fin that
swim in when their day brings them here (`core/m35_lives/comer.gd`) and out again: the turtle takes the cleaners' station, the shark's night round makes holes feel unsafe, and their owners move.

Play: `run_grey_days.command` (Mac) or the scene `grey_days.tscn`. Swim in along the lane and keep still: a grouper that trusts her meets her there, greets her and takes her hunting. Follow it, look slowly into the coral it stands over.
Each start is the next morning of their lives. What happened in between stands on the screen for the first seconds (for this test only). A day lasts 40 minutes; to begin again from day 10, delete `grey_days.json` in the game's user folder.

How: `core/m37_days/days.gd` decides what each one does next, by hunger, itch, tiredness, light and memory; `core/m35_lives/day.gd` hands that to the near brain as a wish; the near brain plays it out and reports what came of it (a catch, a no, her help, a fright);
`blockout/blockout_days.gd` ties them together (record key "days"). The day never breaks into an act between two, and never says how one ends.
Test: `tests/run_grey_days.sh` and `tests/run_grey_comers.sh` (PASS.md here and in core/m37_days), `GAME=1` adds a visit.
Not in yet: the grouper's own look, what other animals think of a mover.
