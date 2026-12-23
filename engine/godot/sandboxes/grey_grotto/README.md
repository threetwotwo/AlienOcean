# Grey grotto (sandbox S4, 23 Dec 2026)
The black room on the way home (the Glow Grotto of grey_home_caves), with 44 flashlight fish in it. Each opens and shuts the light under its eye about 90 times a minute, and in the
dark that light is all the others see of it. One that finds food keeps its light on, and the rest come. If she comes too fast they blink quickly and close up, then go dark,
one passing it to the next. She waits, and after about five seconds one light comes back, then the others.

Play: `run_grey_grotto.command` (Mac) or the scene `grey_grotto.tscn`. Swim in slowly, stop in the middle, do nothing for half a minute. Then sprint.

Nobody leads and nothing sends them to her: they stop minding her, and their search for food takes them past (`core/m35_lives/lamps.gd`). We tried letting food gather in the still water
beside her; it changed nothing, so it is out. Pass numbers and what is real: PASS.md. Test: `tests/run_grey_grotto.sh`, `GAME=1` adds the visits.
Not in yet: the real fish (in the game since PR 471), the way out to the reef at night, comb jellies that glitter in their light, her lamp.
