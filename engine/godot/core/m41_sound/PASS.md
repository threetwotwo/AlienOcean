# The game's sound: what it must pass (sound thread, 29 Dec 2026)

Gary, 29 Dec: "10/10 sound design. A human should be able to feel and understand what's on the screen just by sound", "Mood", "Immersive", "Layered", "Dynamic. Avoid copy paste", "10/10 sound mixing with checks that maintain atmosphere without ear fatigue/ big jumps in decibel".

After the first version (29 Dec, 04:06Z to 04:40Z): "reduce /soften the crackling sound", "the breaths too", "the game is a stylized one. make sure the ambient sounds reflect a calm, inviting atmosphere. make room for music", "check thalassa for atlas/language/beeps. and then layer some more sounds for rotors/ engine/ thrusts. should be able to hear atlas whirring/whizzing by", "we aRe not going for hyperrealism", "let the picture lead the sounds".

What that means here:
- The picture leads. The ear measures the picture each tick (sound_ear.gd, look): how large she is in it, how large Atlas is and whether he moves, how much of the bright surface is seen, which animal fills it. Breath, Atlas, waves and that animal follow those numbers; what happens outside the picture is 4 dB softer; while the eye is on Atlas the rest steps back 3 dB. Whatever is seen to move and is silent is a fault; so is a sound with nothing to see.
- Calm before real. The reef's crackle is a far shimmer, no snap is near, the landing is soft, nothing sharp sticks out.
- Room for music. The number "music" (0 to 1) takes 3 to 5 dB off everything that goes on; Atlas's words stay. They are in the music's own notes (recipes.json, "scale"); "key" moves them along when the music changes key.
- Atlas is a machine and a friend: rotors, a motor that climbs when he flies and falls away behind him, a beat of blades, and a language: twelve words, each said in several ways, made from a real ocarina, a breath, a singing glass and a celesta. Thalassa's small robot spoke in the same kind of pairs of notes.

What Gary would notice first if it were fake:
1. The same splash, breath or bubble twice. No recording comes back before seven tenths of its kind have passed.
2. A bubble loop, "someone blowing small bubbles": bubbles are born only where the game's bubbles are born, big ones low, small ones high.
3. Made-up sound: "very bad, sharp, noisy and artificial". Every sound is a piece of a real recording.
4. A recording of water, breath or an animal played faster or slower ("off"): at most 5 % either way; big and small are different recordings. Motors turn faster and slower as motors do.
5. One sample for a dive. It has a slap on the surface, a burst of spray and a drop curtain over it; a blow, a cloud of air and single gulps under it; each as large as her fall was fast.
6. Going under that sounds like a filter switched on. The air's sound and the water's are two worlds that change places as the ear goes through the surface.
7. A breath that ticks like a clock: it follows the breath that is drawn, deeper after hard work.
8. The sea stops when nothing happens, or it is a wall of noise. There is always the reef's low body and a far shimmer, both slowly rising and falling; waves breathe slowly overhead.
9. A tiring noise: what goes on without change sinks back by 4 dB within half a minute, and comes back when something happens.
10. A robot toy: Atlas purrs softly beside you and nearly falls silent when he hangs still; he is heard when he does something. The same word the same way twice running, or a word every few seconds, makes a toy of him.
11. Touch that is not there: a hand on the sand, a foot on rock, a swim through long grass without a sound; or a sound where nothing touches.
12. A suit that rustles all the time, like a raincoat. Cloth is heard when an arm or a leg really folds, the bag when it really swings; both lie under the swim stroke, and sink back when they go on.
13. A dry sound under water: crisp leaves, a zip, a slap on bare skin. Everything she touches is dulled and soft, as heard through water and her helmet.
14. A rustle that goes on when she stops among the leaves. It follows how fast she goes through them, and is still when she is.
15. A ship that glides in silence, or roars like a car, or drones on one note. Two broad soft screws, each with its own low tone (a fifth apart, in the music's key), whose five blades can be counted as they pick up speed; a wash behind it when it is asked for thrust; at rest almost nothing.
16. The same ship inside and out. From her seat the sea is far and dull, the engines are a hum in the hull, and there is the cabin: a breath of air, water lapping under the seat, the leather, the lever's notches. The microphone goes where the picture's eye is.
17. Climbing in that is a cut. Water runs off her, the lid closes with a soft seal, it drips for a while, she sits down.
18. Switches that all click alike, or beep. Every one is another thing in the hand (a rocker, a plunger, a slider, a push button); no beeps for parking, no alarms.
19. A start-up like a computer from a film. One relay, two engines one after the other, two displays that open with one soft note each, three steps, a chord as the signs light: one clock with the picture (core/m09_vessel/ship_start.gd), quiet again by three seconds. Leaving is the same thing downhill.
20. A sonar that pings like a submarine film. A low struck note on the music's scale, and what it meets answers higher when near.
21. Atlas floats like a balloon. Ears that trim with a soft flap, a lens that turns when he looks closely, a push of water when he hurries, and three different touches as he docks: rail, arms, pin.
22. Hundreds of single bubbles behind a machine: that is a hiss. Its trail is one cloud, told by the wash; a few speak.
23. Rain that is a wall of hiss, like a radio between two stations; that starts like a switch; or that sounds like rain on leaves, on a roof or on a street. Single drops ring on water near her, the far ones are one soft breath that comes and goes in gusts, and the roar joins only in a downpour.
24. The same rain over and under water. Above: soft drops, her crown, the far sea. Under it: small ringing plinks at the ceiling, softer with every metre, nearly gone at ten. Going under, one gives way to the other at once.
25. Rain that is heard and not seen, or seen and not heard. It follows the one number the picture draws it by (Rain.hard()).
26. A cave that sounds like the open sea. Under rock the reef stays behind at the door, the room answers her, as long as it is wide, and the sea breathes low inside it.
27. A cave like a church or a horror film: a long bright tail, a drone, drops falling from a roof that is under water. The echo is short, round and dark (under 3.5 kHz), nothing drips where there is no air.
28. A switch at the cave's mouth. It comes over the metres she swims, and a ledge beside open water is no cave. What she hears of the reef comes from where the open water lies.
29. A thin whistle that stands in a recording (a boat or a pump far off). `lines` in tools/sound/cuts.json takes it down to the noise beside it; measured by hand over 6 s pieces, no more than about 5 dB may stand out.

| Check | Number | Where |
|---|---|---|
| Pieces, curves and buses of every recipe are there | all | S1 tests/test_sound.gd |
| Same story, same seed: the same sound | piece by piece | S2 |
| No copy in five minutes | none too soon | S3 |
| 30, 60, 120 ticks a second: the same happenings, beds as loud | within 1.5 dB | S4 |
| A bed never runs over its end nor falls back to where it was | 0, under 2 % | S5 |
| The ear: gulps in order, one dive is one dive, a trembling mark starts a sound once | yes | S6 |
| Voices | at most 40 of 48, none stolen | S7 |
| In the game; silent with AO_SOUND=0 and in a run without a window (unless AO_SOUND=1) | yes | S8 |
| A sound that waits for Gary's yes (recipes.json, "not_yet") is not in the game, and what he approved keeps its lines; AO_SOUND_NEW=1 plays all, AO_SOUND_NEW=touch or cave only the lot of that name ("lot" beside the mark) | yes | S15 |
| Files older than the recipes: only the sounds without a recording are silent, with a warning | yes | S15 |
| Atlas's words: on the music's scale, never the same way twice running, never over each other | within 12 cents, 0, 0 | S9 |
| His motor climbs with his rotors; higher coming, lower going; a cut of the camera is no flight | yes | S10 |
| With music everything that goes on steps back; Atlas's words stay | 3 dB or more | S11 |
| What is large in the picture is heard in front, what is behind the lens is not; her breath sinks as she grows small in it; the rest steps back while Atlas shows something | yes, 3 dB | S12 |
| What she touches: a landing once, not at rest nor trembling; as long as it slides; a steep face is rock; into the leaves; nothing when she hangs free | yes | S13 |
| The ship: its start-up name by name, once each, in the clock's order; one click a notch, silent at rest; 7.2 blades a second at full; nothing while it hovers unmanned | yes | S14 |
| Rain: silent when none falls; louder with how hard it rains, light to hard; drops and her crown only over the sea, plinks and the rain from below only under it; softer with depth; the glass only from the seat and only while it stands out of the sea | yes, 6 to 16 dB, 10 dB or more in 9 m | S16 |
| A cave: the ear knows a room of rock, its width and the way to open water; the open sea and a ledge beside it are none; inside, the reef steps back and the room is heard; outside every line is as it was | crackle 10 dB or more softer, door within 30 degrees | S17 |
| Rain in the whole mix: with a downpour against without, over the sea | 3 LU louder at most; no more sharp ticks than without it; the rain alone passes MX5 and MX6 | tools/sound/rain_story.gd, without and alone |
| Rain and music: in a downpour the rain itself lies less than MX13's 5 dB under our music, so with music it steps back 10 dB instead of 5 | 10 dB | recipes.json |
| The start-up: every step within .1 s of what is seen; the chord at the end the loudest, no more than 12 dB over the cabin at rest | yes | start-up film, tools/sound/ship_story.gd |
| Engines from her seat: over the cabin's own air while it drives, under her breath at rest | yes | each alone |
| Heard through all the rest: hands in the leaves, on sand, on rock | 80 % of the times | HC |
| Suit and bag (worn, small, often under a stroke or among leaves) | four times in ten in the garden swim, and soft: the middle one no more than 3 dB over the middle one of her breaths, 4 dB under her strokes | HC, each alone |
| Leaves against the sea, 300 to 800 Hz | 3 dB or more under it: a rustle, no wall | alone and without, tools/sound/heard.sh |
| Loudness, whole, without music | -22 LUFS as he approved it (with music -18), 2 over, 4 under; AO_SOUND_LEVEL=home, for a television: 6 softer | MX1 tools/sound/mix_check.py |
| True peak | -1 dBTP at most | MX2 |
| Biggest jump (.4 s against the calm just before it) | 12 LU at most | MX3 |
| Time spent loud | 10 % at most | MX4 |
| Sharp band 2 to 5 kHz; hiss over 8 kHz | under -6 and -12 dB of the whole | MX5, MX6 |
| Dead air | .6 s at most, unless it is meant | MX7 |
| Range between soft and loud | 4 to 15 LU | MX8 |
| Copies in the finished mix | none | MX9 |
| Left and right against the middle | 3 to 11 dB under it | MX10 |
| Rests: 6 LU or more under the whole | 8 % of the time at least | MX11 |
| A loud sound that stands still | 3 s at most | MX12 |
| Room for our music (measured from Wonder, Curiosity, Home): what goes on lies under it, band by band | 5 dB from 250 Hz to 4 kHz, before the 3 to 5 dB that music takes off | MX13 |
| Small sharp ticks that stick out | 1 a second at most (the first version: 3) | MX14 |
| Each thing is plainly heard through all the rest | 80 % of the times it happens | HC tools/sound/heard_check.py |
| Every recording has its maker and a licence we may use | all | tools/sound/credits.py --check |
| Time in the game's step | .5 ms usual | play_track.gd prints it |

A blind critic (29 Dec) got the sound without the picture: it knew the sea, the diver, the leap and the dive; not the jets ("a five-second roar"), the fish, or Atlas ("a calling animal"). Its notes became MX10 to MX12, more recordings for breaths, gulps and stirred water, and jets with a start, a pull and an end. Second version, another critic: it followed the swim, the leap and the dive, and heard Atlas say hello, puzzle, find and succeed ("pitch gestures feel like language"); 64 for understanding. Its notes became the resting motor, the voice's breath and vowels, the softer landing and flicks. Do this again after every big change: a fresh critic, one file, no names.

How to work on it
- A minute, no picture: `tools/sound/garden_story.gd` (headless, keeps what the ear heard: AO_SOUND_TRACK), then `tools/sound/heard.sh TRACK OUT home "breath gulp limbs jets splash life waves atlas words"` as often as you like after changing recipes.json: the mix, every kind alone and without it, both checks.
- The page for Gary: `tools/sound/samples.gd` (a sample for each sound), `tools/sound/score.sh TRACK OUT phone` (each layer alone, its loudness ten times a second), then plans/sound/manifesto_build.py in the project files; its SOUNDS.json holds each sound's state and Gary's words.
- The ship, 47 s with everything on it (climb in, start-up, drive, boost, dive, sonar, lamps, Atlas docks, the quiet watch, astern, climb out): `tools/sound/ship_story.gd` (headless, about 90 s).
- The rain, 36 s (under it, up into it while it grows, under it again; SHIP=0.7 from the ship's seat): `tools/sound/rain_story.gd` (headless, about 25 s).
- The cave, 37 s (out of the Canyons into the First Cave, a rest under its roof, out again): `tools/sound/cave_story.gd` (headless, about a minute; its picture needs 14 GB and some swap).
- One kind of sound cut anew: `ONLY=relay,notch python3 -I tools/sound/grains.py RAW OUT` (a second).
- Ordinary sand, no garden: `tools/sound/track_girl.gd`.
- New recordings: maker and licence into `tools/sound/sources.json`, what to cut into `cuts.json`, then `grains.py RAW OUT` and `credits.py`. Raw ones: project files assets_src/sound/raw_r6_dec29.tar and raw_r8_rain_jan2.tar.
- Claude measures; it cannot hear. Gary's ears are the judge.

Not there yet: the storm's breaking waves, music itself, voices of the fish.

The ship's film (2 Jan 2027, 46 s), a third critic beside the picture: spin-up, boost, astern, switches, dock and inside against outside all work. Its faults, mended before Gary saw it: the dive asked for 1.4 and was heard as less than cruising (+3 dB now, 26 against 29), Atlas lost 6 dB just as he flew over her head, a knock through the hull 9 dB over the rest, 22 bubbles in one second as she climbed out (14 in two now), a quiet watch only 2.4 dB under an ordinary drive (4.3 now). Left: 3.6 s of boost and dive stand as one wall (MX12 wants 3), and the slowed inner screw of a turn is hardly told.

## What is in, what waits (29 Dec 2026)
- In: the second version (card of 05:53Z) and, since the card of 08:37Z "Put the ship's start-up, with its sound, in the main game?", every ship sound that plays in the film shown there (plans/ships/r34/startup_film.mp4): relay, engines, displays, lines, bars, ready, off, the lever, the lid, sitting down, going out, drips, and what goes on in the ship (engines, wash, hull, small motors, cabin).
- In since 2 Jan 2027 (card of 01:10Z, "Put the ship's thrusters, switches and Atlas's body sounds in the game?" "Yes, put it in", film plans/sound/ship_jan2/ in the project files): boost, sonar, lamps and the other keys, knocks, vents, how the ship greets her, Atlas's dock, ears, lens and push, his voice inside the cabin; engines that settle when the ship cruises and rise in a boost and a dive, a quieter quiet watch, Atlas heard as he flies by out of the picture ("atlas_by"), half the single bubbles when many come at once.
- Waits ("not_yet" in recipes.json), lot "touch": what she touches, suit and bag, strokes heard a little sooner (AO_SOUND_NEW=touch plays it). Lot "cave": caves, their echo, the reef at the door, her air under the roof, big animals that pass (AO_SOUND_NEW=cave). The crackle by day and the waves below were cut anew without a whistle in them (sound_r10, 2 Jan): they go in with the cave, not before.
- In since 2 Jan 2027 (card of 00:47Z, "Put the sound of the rain in the game?" "Yes, put it in"): the rain over and under the sea, on her and on the ship, and the storm's own wind ("gale").
- After a yes: take "not_yet": true out of that line (or put the lines of "not_yet": {...} in the place of the old ones), nothing else.
