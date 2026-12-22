# Grey dusk: pass numbers (written before the first run, 22 Dec 2026)
Question: does the change from day fish to night fish at the cave's door come out of the light alone, in the order and at the pace of a real reef, and is it worth
being there for, in plain grey? Only Gary can judge the last part. Minutes are game minutes from sunset. * = our own guess.
Real: Hobson 1972 (Kona, Fish. Bull. 70:715): small damselfish in by 15 min before sunset, the bigger ones last, water empty 10 to 15 min after; about 20 min of
quiet; soldierfish burst out of their caves together 30 to 35 min after. Koeda et al. 2021 (PeerJ 12412, sweepers): the school first gathers at the cave's mouth.

| # | Pass | Why |
|---|---|---|
| D1 | half of each day group is in: small ones -20 to -10, middle ones -8 to 4, big ones 5 to 15; small before big in every run | the real order, by size |
| D2 | from the last tenth of the day fish to the first tenth of the night fish 12 to 25 min, with nothing else out | the quiet |
| D3 | half of the night fish are at the door at least 6 min before the first is out*; the first is out 27 to 36 min after; from a tenth to nine tenths out in at most 8 min* | they gather, then they burst |
| D4 | half the sky's light: every group moves earlier. The sun held at 5 pm: nobody moves in 20 min | the light does it, not the clock |
| D5 | with nobody to follow (each looks only at the light) it takes at least 1.5 times as long* | they go because others go |
| D6 | she hangs still 2.5 m from their way: at least 80 % come out, some within 1.6 m of her, none through her (0.25 m) | being there is the reward |
| D7 | she rushes about in the door: under 25 % come out while she does; when she then hangs still, at least 80 % come out within 12 min* | patience is the skill, and it is never lost |
| D8 | dawn: 80 % of them are home before half of the big day fish are out; the big ones wake before the small ones | the change back |
| D9 | none in rock or ground (rays through the built level, 0.05 m); no jump in speed over 14 m/s2, 40 when frightened* | no jitter |
| D10 | the times of D1 and D3 differ by at most 1 min at 30, 60 and 120 steps a second | does not depend on frame rate |
| D11 | under 0.5 ms a step alone (cloud machine) | |
| D12 | through the real game: a calm visitor films the waiting and the streaming out; a rushed one films neither | |

## Results
22 Dec, round 1 (tests/run_grey_dusk.sh, 17 runs): D1 to D11 pass. Half in at -14 to -12 (small), 0 (middle), 11 (big). Quiet for 20 to 21 min. First out 32 to 34 min after sunset, then a tenth
to nine tenths in 0.8 to 2.0 min, against about 5 min when each looks only at the light. Beside her: 5 to 7 within 1.6 m, nearest 1.4 m. Rushed: none out; all of them
out within 12 min of her hanging still. Dawn: home 13.5 min before sunrise, big day fish out at -10, small ones at +15. No fish in rock (9 runs with rays). 0.09 to 0.12 ms a step.
Changed on the way, and why: the first follower rule let a few wait for minutes (D5 failed): seeing others leave now stirs a fish for some seconds. A frightened fish did not
notice a second fright, so a rushed visitor who stopped for a moment saw them come (D12 failed twice): each fright now starts its wait again, and it grows with repeats.
D12, through the game: calm filmed the waiting and the streaming out; rushed filmed neither.
Found by looking: at the true minute the cave's door is black to our eye. The water now glows where it is stirred (blockout_stir.gd, brightness from
research/bioluminescence), so the waiting fish show as a glitter, and she shows too when she hurries. How strong it glows (STRENGTH, 9 cd/m2 for a wake) is a guess for Gary's eye.
Not tested: on the Mac, by a person.
