---
name: exploration_pass
description: Pass numbers for the reshaped calm garden in grey, written 28 Dec 2026 before the first build
---
Thread "Rethink how she explores the world". Gary 28 Dec 16:35Z: "the whole terrain might be too flat with too much open sand. that's why framing is hard."; 16:37Z: "need a paradigm shift for traversal/exploration. 10/10 game design."
Idea: the corals stay where they are; the sand BETWEEN them sinks. Rooms of water joined by gaps, instead of things beside a road over sand.
Numbers marked * are our own guess.

| # | Number | Today | Why |
|---|---|---|---|
| P1 | ground within 8 m of her ways: 9 m or more between lowest and highest | 2.8 m | the ground is the level |
| P2 | bare sand, share of what is not water, at her stops: none over .45* | up to .73 | framing |
| P3 | each fork shows both ways from one spot; they differ by 5 m in height and meet again | no fork in the garden | Gary 26 Dec "non linear paths that could converge" |
| P4 | at a stop she sees under half of what the garden holds, and each room shows a part of the next | measured the same way | hide and reveal |
| P5 | every big coral stands exactly where Gary approved it | 2,131 | nothing he liked is lost |
| P6 | played by script: never stuck over 2 s, rock between her and the camera .5 s at most in all | | easy to swim |
| P7 | start to the stone wave by the high way and by the low way: both 20 to 60 s without stops* | | neither way is wrong |
| P8 | from anywhere under a roof 12 m or less to open water* | | never trapped |

## Result, 29 Dec 2026 01:10 Bangkok (tests/run_grey_garden_rooms.sh)
P1 MISSED by little: 8.6 m (today 2.2 by the same measure). P2 six of seven stops .03 to .25, over the bridge .52 (today up to .83). P3 yes: two forks, 8 to 11 m apart in height, both meet again. P4 judged by eye only, not measured. P5 yes, 0 of 2,131 moved. P6 yes: stuck .1 s, camera in rock 0 s on four ways. P7 yes: 27 s high, 32 s low. P8 yes: longest stretch under a roof 10 m.
Blind judge: new shape better on framing 7:4, curiosity 8:3, height 8:2, readability 6:5, variety 8:2, breath 7:3; today better on rest for the eye 6:5. Its six faults mended after; not judged again.

## White space, 29 Dec 2026 03:40 Bangkok
Gary 28 Dec 20:16Z: "How about white space"; 20:23Z: "Need stretches of bare sand/terrain too. That's the appeal of journey like games. Or sky children of light."
Built: `WHITE` in the builder, a bowl 48 by 33 m of bare sand in long dunes (12.5 m from crest to crest, up to 1.9 m high) south-east of the pool. Both ways now cross it first; it is a detour, the old straight way still swims.
Calm = coral under 8 % of her view and three separate groups or fewer, by rays from her camera twice a second. Before: nothing calm with open water ahead of the wave (32 s on the high way, all with coral in view; the low way only between close walls). Now: calm from 14 to 41 s on both ways, with 40 to 60 % open water while she swims; share of the visit calm 21 to 46 % (high), 38 to 60 % (low).
Costs: P1 7.5 m on both ways (was 8.6): soft sand is lower than walls. P7 64 s high and 66 s low, over the 60 s guess, for it includes 7 s of standing still. The rest pass: corals moved 0 of 2,131, never stuck, camera never in rock, the stream lifts her 3.1 m.
Not reached: the stone wave cannot be seen from the sand (about 45 m, lost in the water's blue); she sees it first after the two towers.

## Gentle garden, 29 Dec 2026 04:05 Bangkok (gentle.json, tools/blockout/garden_gentle_level.py; swum with --who gentle)
Gary 28 Dec 20:41Z: "Calm coral garden also should be that. Not on cliffs". Our reading: no towers, pool, cave or shaft in the calm garden; corals on low mounds in rolling bare sand. The rooms above stay here only as a study.
Corals whose ground moved over .3 m: 0 of 2,131. Open sand: middle steepness 14 degrees (today 11), a tenth of it over 27 (today 31), steepest 47 (today 42, at the far sides, off her way: to be softened). Calm from 14 to 45 s, coral-free for 16 s of it with 40 to 56 % open water; calm share of the visit 47 % (today 25). Never stuck, camera never in the ground.

## The glide, 29 Dec 2026 08:20 Bangkok (gentle.json, second round)
Gary 29 Dec 00:49Z: "Ok. Always use the big picture" (to: longer, higher dunes with a soft current, then the towers and the Chimney).
On the map the bare sand is where her ways meet: she comes to it from the Leaning Stone (garden frame (-49, -55)), the garden lies ahead to her left, the river to the Chimney leaves through (8, -48). So the sand is no detour.
Dunes 24 m from crest to crest, as long down as up (a tide runs both ways), about 2 to 3 m high along her way (4 m between the deepest and highest sand she swims over). Stream 1.2 m/s, 1.5 m over the sand, 7 m to its edge.
With light strokes: 3.0 to 4.2 m/s, calm for 23 s, 40 to 60 % open water. Hands off (--drift): the water alone takes her on over the next dune, 25 m in 26 s, .65 m/s once her own speed is spent. Never stuck, camera never in the sand, 0 of 2,131 corals moved.

## Lone rocks on the bare sand, 29 Dec 2026 08:50 Bangkok (gentle.json, grey_sand.tscn)
Gary 01:16Z: "What makes a good sand dune/white space? Easy to get lost without reference points/guides. Use rock work?"
Built: three bare, half buried rocks (`ROCKS`), about one per crest, the tallest (about 9 m) where the ways part; a hollow at each rock's front and a tail of sand in its lee along the stream; the outer dune raised so it turns her back.
Pass number: from every spot on the sand, 1.8 m up, a lone rock or the reef in open sight within 28 m, from 95 % or more (tests/grey_garden_gentle_check.py). Got 100 % of 272 spots, two marks or more from 93 %; the reef alone 61 to 62 %. In the pictures the second rock still reads at about 40 m.
Swum by script: start to end 77 s, never stuck, camera never in rock, 0 of 2,131 corals moved.
