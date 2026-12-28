# Life everywhere, in groups: pass numbers (written before the building, 24 Dec 2026)

Why: after the study of Abzu, Kena and Subnautica 2 (plans/look/subnautica2_dec23/POLISH.md, line 9): fish in groups of one kind, small ones always in the distance, something moving in every five
seconds of swimming. What the far groups may cost is agreed with the speed thread.

| # | What | Pass |
|---|---|---|
| L1 | Something moves: along the Coral Garden's lane, looking where she swims, windows of 5 s with at least 15 fish of a far group in the picture, not behind the ground, 5 to 25 m off and each 6 lines or more long on a 1080 line screen (first tried with 45 m and no length: it passed, and in the picture there was nothing to see). Not counted: windows between walls, where rock within 14 m fills more than half of what she sees. A narrow passage may be empty; it is the rest between two full places | 95 % or more |
| L2 | The bill, fish: in view at once, anywhere on the lane, turning all round | 2,000 fish and 60,000 triangles at most (first 300: 300 fish of 130 to 316 triangles read as three thin clumps in the picture) |
| L3 | The bill, time: the script, every frame, along the lane | 0.5 ms at most on the test machine |
| L4 | They are never in the ground or a coral: each fish's middle against the ground and the solid shapes, every half second for 5 minutes | never |
| L5 | She never gets a far fish close: a visitor who swims straight at a group at 2 m/s, 60 s, nearest fish | 5 m or more, and she sees them turn and leave |
| L6 | They swim, they do not slide: a fish's nose against the way it moves | within 25 degrees 99 % of the time, turning apart |
| L7 | One switch (`far_life`, adapters/godot/test_level/shadow_levers.gd) takes them away and brings them back without a trace | same node count, same buffer sizes, no time while off |
| L8 | The simple body is the game's own fish in outline: length, height and width of the whole against the export's last level | length 85 to 100 %, height 60 to 100 %, width 50 to 100 % (added after a picture: a ring without corners had made fish nine body lengths tall, and every other number passed) |
| L9 | The simple body wears the game's own colours: brightness and strength of colour of its flank against the visible skin of the export | brightness 70 to 140 %, strength 70 % or more (added 28 Dec: the dark lining of the mouth and the gill slit, new in the exports since 26 Dec, had been mixed into the paint, and a yellow school read as "a small, drab brown smudge" in her first view) |

What is real and what is ours. Real: damselfish hang over the coral in crowds and feed on what drifts by; bluestripe snappers rest by day in packed groups at the reef's edge; bluefin trevallies
patrol the edge in small bands, faster than the others. Ours: each group keeps to one round, and it always gives way before she is near enough to see a face (the near fish are the schools and the
characters; a far fish has no face).
