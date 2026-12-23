# Grey sleeper: pass numbers, written before building (23 Dec 2026)
The Sleeping Chamber (grey_east_caves), an empty room in near-dark, made for a rest. Story: she sits on the mound and does nothing. After about ten seconds small lights wake on the ledges, and
show that an old turtle has been asleep beside her all along. When its breath runs low it lifts its head, pushes off and swims slowly out, up to the skylight, to breathe. She may follow.

Prior work: core/m08_wary/visitor.gd (the turtle that comes, stays and leaves slowly for someone it knows, and can be held), the living lights of blockout_colony.gd (a rush puts them out, stillness
brings them up), stage.gd's rule (a want may grow faster in front of her, three times at the most). The moment was proposed by the map thread's critic. Ported, not rebuilt.
Real: green turtles rest at 4 to 27 m by night and by day, deeper for longer rests (USGS, Dry Tortugas, 11 turtles). The bed lies at 27 m. They must go up to breathe. Ours: how long its breath lasts here,
the lights that wake for someone still, and that it does not mind her.

| # | Pass | Why |
|---|---|---|
| Q1 | she comes in calmly and keeps still: no light on the ledges for the first 8 s of stillness, the first within 16 s, and the turtle cannot be filmed before it | a rest first, nothing before that |
| Q2 | the ledges are lit within 26 s | |
| Q3 | if she swims off before that the ledges stay dark; if she swims off (1.5 m/s) once they are lit they are out within 3 s | the dark belongs to her stillness |
| Q4 | it sleeps on for 25 s or more after the lights are up and leaves within 100 s, in 6 of 6 seeds; with nobody there it sleeps longer than that in every one | there is time to look; it leaves for air, sooner in front of her |
| Q5 | it lifts its head 3 s or more before it goes; for the first 10 m it swims 0.7 m/s at the most and never comes nearer to her than 1.2 m | slow, and never a fright |
| Q6 | she follows at a slow kick: she is within 6 m of it when it reaches the skylight, and it never hurries | it leads her from the dark into the light |
| Q7 | she rushes in: it wakes and goes, and she does not film it | written as "films nothing"; since then the map thread put living lights round the arch, and those she can film |
| Q8 | its way is free water: a ball of 0.6 m fits along all of it | |
| Q9 | 30, 60 and 120 steps a second leave within 1 s of each other for one seed; no jump in speed over 10 m/s2 | |
| Q10 | new parts of the level under 1.0 ms a tick | |
| Q11 | the drawn turtle is within 0.15 m of where its brain says it is, all along | added 23 Dec: 11 of 11 passed while the drawn turtle sat at the level's zero point, because every other check asks the brain |

## Results
23 Dec, round 1 (`GAME=1 tests/run_grey_sleeper.sh`): 12 of 12. First light after 9.4 s of stillness, all lit after 16 s. The turtle leaves 31 to 52 s after that (in its own time it would sleep one to two
minutes longer), with its head up for 5 s first, at half a metre a second. She is 3.3 m behind it at the skylight. The level's animals take 0.48 ms a tick.
Changed on the way: the lights came to trust her and stayed on when she swam off; now they do not. The turtle vanished at the top of the skylight; now it goes to the surface and away over the reef.
The turtle was missing from the first film: it is synced to physics, so moving it twice in one tick threw the first move away. Now it is moved once, and Q11 watches it.
The turtle stand-in looked like a grub when lit from the side; it now has a shell, a head and tapered flippers (blockout/blockout_turtle.gd), in every level. What her hands feel is unchanged.
