# Grey lives (sandbox S4, 22 Dec 2026)
The grey garden again, with animals that live with each other: do small stories come out of wants and senses alone?

Play: `run_grey_lives.command` (Mac) or the scene `grey_lives.tscn`. Controls as in grey_garden/README.md. Go slowly and stay a while.
The cast: a grouper that hunts in the open and cannot reach into a coral; a moray that can; the small fish both live on; the cleaners' rock;
and her. What can happen (none of it is a scene, and no two visits are alike):
- the grouper misses, waits over the hiding place, goes to the moray's hole and shakes its head; the moray comes, or does not;
- they hunt together, one above and one inside; or the moray follows the hurt fish's scent up the current by itself, and the grouper joins it;
- the moray says no, and the grouper asks her, if it knows her by now (our idea, on top of the real behaviour); she can help, or not;
- afterwards it queues at the cleaners' among its own prey, is bitten by one, and goes home to rest.

How it works: core/m35_lives. `lives.gd` wants and acts, `mind.gd` what each has sensed and remembers (nothing else is known to it),
`scent.gd` smell in the current, `stage.gd` the stage manager near the camera (sooner, longer, turned to her; never the outcome),
`swimmer_body.gd` the body, `lives.json` one record a species. Drawn by blockout/blockout_lives.gd.
Test: `tests/run_grey_lives.sh` (PASS.md). The record is a layer over the grey garden's ("base" in profile.json).
