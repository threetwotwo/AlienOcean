# Grey garden: pass numbers (written before the first run, 22 Dec 2026)
Question: is it worth staying in the Coral Garden, with nothing pretty to look at? (Gary 15:30Z: "Yes, test it in grey".)
Only Gary can judge fun; these numbers only find what drags. * = our own guess.
"Calm" = the scripted visitor who goes slowly and waits. "Rushed" = the one who swims at everything at full speed.

| # | Number | Why |
|---|---|---|
| P1 | from where she starts: the eels, the landmark over the door (the Watchtower; until map 3.7 the turtle's rock, now behind the reef wall on purpose) and one moving animal are in view, the nearest within 30 m | something to go to at once |
| P2 | calm run: never more than 10 s without a living thing on screen within 20 m* | no dead water |
| P3 | each of the three meetings (eels, turtle, damselfish) takes 20 to 90 s* | DESIGN.md: a moment is 30 to 90 s |
| P4 | calm run: at least 3 things filmed, 1 sample, 1 ride; rushed run: at most 1 filmed, no ride | patience is the skill |
| P5 | after a rush the eels and damselfish are out again within 20 s* | a mistake costs a wait, not the visit |
| P6 | longest wait with nothing to do 8 s* | |
| P7 | calm visit 4 to 7 min; no swim between two meetings over 25 s* | |
| P8 | camera never inside rock; she is never stuck for more than 2 s | |
| P9 | from 20 random places in the garden, 18 have a living thing within 25 m* | alive from anywhere, not only on the lane |
| P10 | the new parts cost under 1 ms a tick (cloud machine) | |
| P11 | three levels, an animal on each: eels on the sand at 13 m or deeper, the turtle at 6 to 9 m, damselfish at 4 m or shallower (Gary 15:42Z, height) | height is used |
| P12 | the way up is another way than the way down: the gap through the rock is swum, camera clear all through, from 11 m or deeper to 5 m or shallower | study S8, plans/open_world_map/STUDY_similar_games.md |
| P13 | from 240 random places, 8 directions each (new seed every time, tools/worldmaker/roam_level.js of the swimmer views thread): at most 15 % of views empty, no depth zone over 20 %, at most 3 places with nothing in any direction* | alive from anywhere, seen from outside the script |

## Results
22 Dec, round 1 (tests/run_grey_garden.sh): 11 of 12. P7 misses by 6 s: the calm visit is 3.9 min, and the script knows the way.
What the runs changed: meetings were over too soon, so animals now have a second behaviour they show only to someone who stayed (eels meet a
neighbour, damselfish fan their eggs, the turtle stretches for its cleaners, the ray rolls to show its belly); the gap was empty, so sweepers hang
in its shade and a coral with small fish marks its door; the far terraces were bare, so far coral families have their own few fish.
22 Dec, round 2 (P13 added after the swimmer views thread looked at round 1 from 240 random places): 26 % of views were empty, most over the
western basin that the first third of the path crosses. Eleven islands of one leader with its followers were added there and in the south-east; the
tall one (the Watchtower, 7.6 m) is what she swims toward from the arrival. Now 13 % (seed 5; 15 % on seed 4), zones 11, 11 and 19 %, one place with nothing around it. What stays
empty is the lane over the eel bed, on purpose: the eels need the quiet. The script's twelve numbers are as before: 11 of 12, P7 misses at 3.9 min.
22 Dec, round 3 (map 3.7: the locked garden picture's own ground is the way in, one garden instead of two). She starts on open sand with the eels, goes
through the one low door in the reef wall, up the picture's lane past the clownfish, and out into the wide bowl where the turtle is cleaned. The eel bed
moved out before the wall (a reef bar of map 3.5 now crosses its old place); the turtle comes from further off and stays 37 s, so it is still there for someone
who stopped twice on the way. All twelve pass, for the first time P7 too: 4.5 min, swims between meetings 11 to 20 s, 11 things filmed, 0.94 ms a tick.
P13: 14 % of views empty (seed 15), zones 18, 12, 16 and 6 %, no place with nothing around it (seeds 11 to 14 led there: 20 % at first, because the new reefs had taken the
founders' edges and the outer terraces stood bare).
