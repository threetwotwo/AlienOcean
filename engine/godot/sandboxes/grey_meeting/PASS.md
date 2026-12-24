# The snapper's meeting: pass numbers (written before building, 24 Dec 2026)
Question: does it feel as if one fish decided to come and look at her? For the calm garden (Gary 24 Dec, "Ok" to the garden as the first place that can really be played: "swim in, meet the snapper, watch one animal story"). The picture Gary approved is the end of this meeting: a snapper before her
face, her hand out.
**What happens.** Seven snappers hang together. The boldest and most curious sees her, stops and turns to her. It comes in a bend, not straight, and hangs side-on at its distance, one eye on her. If she stays calm the distance shrinks. When she hangs still it comes round to her face and stays. Then it goes back to the
others. Rush it and it is gone to its group, and it takes longer to come again.
Prior work: `core/m08_wary` (reach, trust, temperament), `core/m35_lives/family.gd` (the clownfish who come to look), `swimmer_body.gd`, `blockout/family_sim.gd` (a mind that moves the game's own fish). A free fish that comes to meet her in open water was not there: `core/m35_lives/meeting.gd`.
Real: bluestripe snappers rest by day in loose groups that hang over one place; fish flee from farther off the faster they are approached, and let a calm diver nearer (sources in wariness.gd). Ours: that one of them comes to her face, and all the numbers in metres and seconds.

| # | Number | Why |
|---|---|---|
| M1 | nobody there, 5 minutes: all seven within 1.6 m of their place, never nearer to each other than 0.8 of a body | a group at rest |
| M2 | she comes calmly and hangs still 2.5 m before the group: it looks at her inside 4 s, is on its way inside 8 s, at her face (0.35 to 0.7 m from her eye) 20 to 50 s after it first saw her, and stays 8 to 20 s | the meeting, in the first visitor's one or two minutes |
| M3 | on its way to her its path is 1.15 to 2.5 times the straight line, and until she is still it never comes nearer than its reach | it comes round, it is careful |
| M4 | she rushes at it (3.5 m/s) from 3 m: it is off inside 0.3 s, never touched, back with its group inside 6 s, and does not come again for 15 s or more | rushing costs something |
| M5 | she swims on calmly (0.6 m/s): it keeps her company beside her for 6 s or more, never in her way (0.5 m before her nose) | it follows by its own will |
| M6 | it goes back by itself after the meeting, is with its group inside 20 s, and a second meeting comes sooner than the first took | it remembers |
| M7 | the same at 30, 60 and 120 steps a second (first look within 0.7 s, first meeting within 3 s); outside a fright no change of speed over 0.35 m/s in 1/30 s and no turn over 200 degrees a second | no jitter |
| M8 | under 0.3 ms a tick (cloud machine) | |
| M9 | through the real game, coming calmly: at her face inside 50 s of the first look, and it goes home by itself | what a first visitor sees |
| M10 | through the real game, rushed: off, never nearer than 0.2 m | |

**Results, 24 Dec (`tests/run_grey_meeting.sh`, ALL PASS; cloud machine, not run on the Mac):** at her face 21 to 25 s after it first saw her (8 seeds), stays 15 to 17 s, home in 4 to 9 s, a second meeting inside 260 s in every run; its way is 1.2 to 1.6 times the straight line. Rushed: home in 0.4 to 5.3 s, looks again after 16 to 21 s.
Through the game: first look at 1.0 s, a scare on the way (the scripted visitor swam at 1.9 m/s, a little too fast), at her face 47 s after the first look. 0.15 to 0.23 ms a tick. Changed on the way: calm_v 0.9 to 1.5 m/s (her gentle swim counted as a rush); a fish whose place she hangs in could never come out again.
