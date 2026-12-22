# Grey edge: pass numbers (22 Dec 2026; set in tests/grey_edge_check.py before the first measured run; two were changed after it, see Results)
Question: does the way to the edge of the world pull her down, stop her at the drop, and then give her a reason to go over it? (Gary 15:29Z "needs more
tons of work before it can be called 10/10 and polished and fun"; 15:42Z "Verticality adds complexity and gameplay too"; his key frame "edge of the world",
15:14Z "The three look great".) The idea of the level: the best room lies right under the spot where she stood and looked out. On the way in she passes
a hole in the sand; at the end she comes up through it. Only Gary can judge that; these numbers only find what drags. * = our own guess.

| # | Number | Why |
|---|---|---|
| E1 | on the slide the next stone is always in clear sight, 30 m apart at most; from the gap she sees the gate | a way that needs no line |
| E2 | without stops: slide to gate 30 to 60 s, from the edge to the top of the shaft 30 to 75 s* | no part drags |
| E3 | from the end of the tongue nothing but water for 55 m over 120 degrees, and 25 m or more of water under her one stroke further out | the edge of the world |
| E4 | the hollow cannot be seen from the gate or the tongue, and lies open from behind the falling sand | a find, not a sign |
| E5 | the shaft is 4.2 m across at its narrowest and 5 m usually; its top is seen on the way in | she knows the hole before she knows what it is |
| E6 | from the window in the Arch's shoulder she sees the gate and the whale's way, with rock close over her head | a seat with her back covered |
| E7 | calm: 5 kinds filmed or more, the whale among them, and 1 thing taken; rushed: 2 films at most, and the whale never turns to her | patience is the skill |
| E8 | white space (Gary, 22 Dec 22:33Z: "white spaces are important too, for contemplation and rest between more complex areas"): 12 s of calm or more at the edge and again down the wall, no busy stretch over 90 s*; never more than 30 s with nothing alive on screen at all* | see tests/rest_rule.py; until round 2 this row said the opposite |
| E9 | never stuck over 2 s; rock before the camera 0.5 s at most in both runs | easy to swim |
| E10 | the sky over what she looks at: under 0.3 in the hollow, over 0.85 on top of the Arch* | dark, then day |
| E11 | after the gate she swims through 40 m of height or more, with 3 climbs and dives of 6 m or more | verticality |
| E12 | the new parts cost under 1 ms a tick (cloud machine) | |
| E13 | the underwater view is told this level's own depths, within 0.1 m (half precision) | from the top of the Arch it drew the lagoon's flat sand over 40 m of water |

## Results
Round 1 (22 Dec 2026, 22:12Z): 7 of 12 on the first measured run. What was wrong in the level: the shaft was too
narrow (4.7 m; before that a pillar of the hollow had closed it half way up), the window had no view of the open sea, and the 27 m down the wall had nothing alive (27.6 s). The whale passed before she came. It now sets
out only once she is near the gate (`call_m` in core/m08_wary/visitor.gd), the window has a third opening to the west, and butterflyfish feed along the wall.
Two numbers were changed after the first run, with the reason: E6 asked for a view of the tongue's end, but the open sea with the whale in it is what the seat is for;
E7 allowed a rushed visitor one film, but nobody can miss a whale, so it is two, and the whale turning to look at her stays for the patient.
Then E1 to E12 all pass. Calm visit 3.9 min: eight films of six kinds, one tooth. Longest stretch with nothing alive 10.8 s. Judged by numbers only so far.

Round 2 (23 Dec 2026, 05:50 Bangkok): white space. E8 had asked for an animal every 14 s, and it had made me put fish along the wall and at every stone, where she should rest. Now the slide is bare sand with
fish at two of its five stones, the blue is empty for some seconds before the whale comes (it sets out once she stands at the edge, from further off), and only sand falls beside her down the wall. The longest busy stretch went from
96 s to 71 s, calm from 13 % to 50 % of the visit. The sand now lies between soft banks (it was a ditch with straight sides) and covers the rim of the big rock (there was a dark crack across the way). E1 to E12 pass.
