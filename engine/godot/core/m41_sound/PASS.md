# The game's sound: what it must pass (sound thread, 29 Dec 2026)

Gary, 29 Dec: "10/10 sound design. A human should be able to feel and understand what's on the screen just by sound", "Mood", "Immersive", "Layered", "Dynamic. Avoid copy paste", "10/10 sound mixing with checks that maintain atmosphere without ear fatigue/ big jumps in decibel".

What Gary would notice first if it were fake:
1. The same splash, breath or bubble twice. No recording comes back before seven tenths of its kind have passed.
2. A bubble loop, "someone blowing small bubbles": bubbles are born only where the game's bubbles are born, big ones low, small ones high.
3. Made-up sound: "very bad, sharp, noisy and artificial". Every sound is a piece of a real recording.
4. A recording played faster or slower ("off"): at most 5 % either way; big and small are different recordings.
5. One sample for a dive. It has a slap on the surface, a burst of spray and a drop curtain over it; a blow, a cloud of air and single gulps under it; each as large as her fall was fast.
6. Going under that sounds like a filter switched on. The air's sound and the water's are two worlds that change places as the ear goes through the surface.
7. A breath that ticks like a clock: it follows the breath that is drawn, deeper after hard work.
8. The sea stops when nothing happens. There is always the reef's crackle and its low body, nearer to rock more of it.
9. A tiring noise: what goes on without change sinks back by 4 dB, and comes back when something happens.

| Check | Number | Where |
|---|---|---|
| Pieces, curves and buses of every recipe are there | all | S1 tests/test_sound.gd |
| Same story, same seed: the same sound | piece by piece | S2 |
| No copy in five minutes | none too soon | S3 |
| 30, 60, 120 ticks a second: the same happenings, beds as loud | within 1.5 dB | S4 |
| A bed never runs over its end nor falls back to where it was | 0, under 2 % | S5 |
| The ear: gulps in order, one dive is one dive, a trembling mark starts a sound once | yes | S6 |
| Voices | at most 40 of 48, none stolen | S7 |
| Out unless AO_SOUND=1 | yes | S8 |
| Loudness, whole | -24 LUFS in the game, -18 for a telephone, 2 either way | MX1 tools/sound/mix_check.py |
| True peak | -1 dBTP at most | MX2 |
| Biggest jump (.4 s against the calm just before it) | 12 LU at most | MX3 |
| Time spent loud | 10 % at most | MX4 |
| Sharp band 2 to 5 kHz; hiss over 8 kHz | under -6 and -12 dB of the whole | MX5, MX6 |
| Dead air | .6 s at most, unless it is meant | MX7 |
| Range between soft and loud | 4 to 15 LU | MX8 |
| Copies in the finished mix | none | MX9 |
| Each thing is plainly heard through all the rest | 80 % of the times it happens | HC tools/sound/heard_check.py |
| Every recording has its maker and a licence we may use | all | tools/sound/credits.py --check |
| Time in the game's step | .5 ms usual | play_track.gd prints it |

How to work on it
- A minute, no picture: `tools/sound/garden_story.gd` (headless, keeps what the ear heard: AO_SOUND_TRACK), then `tools/sound/heard.sh TRACK OUT home "breath gulp limbs jets splash life waves"` as often as you like after changing recipes.json: the mix, every kind alone and without it, both checks.
- Ordinary sand, no garden: `tools/sound/track_girl.gd`.
- New recordings: maker and licence into `tools/sound/sources.json`, what to cut into `cuts.json`, then `grains.py RAW OUT` and `credits.py`. Raw ones: project files assets_src/sound/raw_r1_dec29.tar.
- Claude measures; it cannot hear. Gary's ears are the judge.

Not there yet: Atlas, the ship, caves (their echo), storms, music, voices of the fish.
