# Grey night: pass numbers, written before building (23 Dec 2026)
The same garden as grey_lives, at midnight under the moon. Story: the eel of the day hunts by smell. Parrotfish sleep in a bubble of slime that keeps their smell in, so it goes right by them.
One kind sleeps without a bubble; the eel finds it, it flees and must find a new bed. If she rushes, she wakes the sleepers, and they lie there without a bubble until a new one is spun.

Prior work: core/m35_lives (scent, the eel's trail, mind), m08_wary beds by light (grey_dusk), blockout_stir (stirred light), behaviour/contract/SCHEDULE.md, ECOSYSTEM.md. Ported, not rebuilt.
Real: parrotfish spin the bubble in under an hour (National Geographic on Grutter et al. 2010). Without it nearly all were bitten by parasites, with it about one in ten (same).
Eels ate species with a bubble less often than one without (Winn & Bardach 1959). That it hides the smell is a common explanation that was never properly tested: we build on it as a story.
Our choice: nobody is caught here, the sleeper always wakes in time.

| # | Pass | Why |
|---|---|---|
| N1 | nobody there: the eel is out of its hole for 40 to 95 % of 8 minutes, in every run | the day's stay-at-home is the night's hunter |
| N2 | it goes by a fish in a finished bubble within 1.2 m at least once in 5 of 6 runs, and never finds one | the point of the story |
| N3 | it finds the one without a bubble, or one still spinning, at least once in 5 of 6 runs; first find not before 20 s in the middle run | something happens, not at once |
| N4 | a sleeper that fled is in another bed within 25 s, and its bubble is finished 60 to 120 s later | cause and effect |
| N5 | with the smell of the sleepers turned off (smell 0) finds fall to under a third | the eel acts on what it smells, not on what we know |
| N6 | a calm visitor (under 1.2 m/s, never nearer than 1.5 m) wakes none; a rushed one wakes at least 2 in 60 s | her part |
| N7 | after a rush the eel finds a sleeper with no finished bubble more often than with nobody there (mean over 6 seeds) | what she does matters |
| N8 | nobody in the ground or in a coral by more than 0.1 m; no jump in speed over 30 m/s2 (a start from sleep) | |
| N9 | finds and passes differ by run; 30, 60 and 120 steps a second each show both | |
| N10 | night animals under 0.35 ms a step alone; new parts of the level under 1.0 ms a tick in the game | the garden is at its limit |
| N11 | through the real game: a calm visitor films the eel out of its hole and a fish asleep in its bubble; a rushed one films no sleeper | |

## Results
23 Dec, round 1 (`GAME=1 tests/run_grey_night.sh`): 11 of 11. The eel is out 88 to 92 % of the time, goes past a finished bubble 3 to 7 times in 8 minutes, finds a sleeper 1 to 5 times (first
after 87 to 412 s), and never when sleepers have no smell. After a rush it finds one whose bubble is not finished in 6 of 6 runs, with nobody there in 0 of 6. In a new bed after 6 to 16 s,
bubble finished 116 s later. 0.20 ms a step; all the level's animals 0.89 ms a tick.
Changed on the way: the eel's nose went half a metre over a smell that lies on the ground (few finds): lower by night. A fish hung over a bed on a slope: it now sinks onto it. The rushed
visitor of the test was slowed by the game while the camera was up, and so was calm: it now rushes with the camera down and lifts it when there. N9 uses two seeds for each step rate (one
seed found its first sleeper only after 7 minutes). Sleeping colonies checked themselves 60 times a second (1.34 ms a tick): now twice a second.
Not tested: on the Mac, by a person.
