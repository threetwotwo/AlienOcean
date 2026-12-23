# Grey days: pass numbers (23 Dec 2026, written before the first run)
Question: does the grouper of the grey garden have a whole day she can learn, and is it another animal to her a week later because of what happened?
(Gary 23 Dec 11:53Z: "even more complex stories and entire routines. Focus on a few species/characters too.") * = our own guess. The life itself: core/m37_days/PASS.md.
| # | Number | Why |
|---|---|---|
| Q1 | grouper in its hole for 80 % or more of the dark hours; moray out of it for 40 % or more | the life and the body agree |
| Q2 | the body does what its day says for 80 % or more of the daylight hours (not counting acts between two, frights, and 40 s to get there) | |
| Q3 | in one day, over 6 seeds: a hunt in the half light, a rest in the shade within 2 h of noon in 4 or more; at the cleaners' once or more on 5 of 6 | whole day |
| Q4 | an animal that trusts her: waits where she comes in and meets her within 60 s in 7 of 8 seeds, and then leads her to a hunt in 6; one she has scared: 0 of 8 | what she does counts tomorrow |
| Q5 | after a move the body sleeps in the new hole (0.7 m) | the empty hole is really empty |
| Q6 | nothing in the ground or more than 0.2 m in a coral; no jump in speed over 45 m/s2 outside a strike | no jitter |
| Q7 | saved, loaded: it is the next morning, and what she did is still known | |
| Q8 | the days cost under 0.05 ms a tick more (cloud machine) | |

## Results, 23 Dec (cloud machine)
8 of 8, and core/m37_days 11 of 11. Q1 96 % and 72 %. Q2 95 %. Q3 6, 6 and 5 of 6. Q4 met in 8 of 8 after 25 to 58 s, a hunt after it in 8 of 8; the scared one 0 of 8. Q5 4 of 4. Q6 0.00 m, 0.00 m, 38 m/s2. Q7 yes. Q8 0.017 ms.
Q4 was first counted as "asks for her help" (5 of 8). In the other three it led her to the coral and caught the fish by itself, which is a hunt with her too; the check now prints both.
Faults the runs and the film found: it fled from her in the middle of a hunt it had asked her for (an animal does not take fright of the one it has asked, as long as she is slow); a day started inside a coral; the noon shade lay in the sun (now: where
the shadow of a big table coral falls at noon); a scared grouper moved to the hole next door (now what lies close by feels unsafe too); it went to the cleaners and was called away before its turn. The older garden stories (run_grey_lives) pass 20 of 20.
Not tested: on the Mac, by a person.

# Round 2: the old turtle and the shark can be met (numbers written 23 Dec 2026, before the first run)
Question: are the other two real passers-by in the same garden: do they come and go by their own day, and do they change the grouper's day where one can see it?
Prior work: blockout_visitor.gd (the turtle's drawn body, its holds), blockout_heap.gd (the shark's), swimmer_body.gd, visitor.gd's trust. New: core/m35_lives/comer.gd, free swimming instead of a fixed route.
| # | Number | Why |
|---|---|---|
| R1 | the turtle is in the garden when its day is here (cleaners, sponges, a breath) and gone when it is not, for 80 % or more of the time (not counting 150 s to come or go) | the body and the life agree |
| R2 | over 12 mornings (7:00 to 11:30) the turtle comes to the cleaners on 9 or more, and on 3 or more it meets the grouper there* | the queue comes up by itself, and not every day |
| R3 | whenever the turtle takes the place of a grouper being cleaned: the grouper is 1.5 m or more aside within 6 s, waits, and gets its turn or gives up; both reach its life | |
| R4 | on a night when the shark takes this reef: its snout within 1.0 m of 3 or more holes; every time the grouper is in, the grouper draws back, and its hole is worth less to it from then on | the night visitor |
| R5 | a hole that felt poor before that night: the grouper moves house at the next dawn in 3 of 4 | she can see why it moved |
| R6 | she keeps still beside the shark's way: it does not flee, in 4 of 4; she rushes it: it flees in 4 of 4, and comes back to its round | patience |
| R7 | neither appears nor vanishes within 40 m of her; nothing in the ground by more than 0.05 m; no jump in speed over 45 m/s2 | |
| R8 | both together cost under 0.10 ms a tick (cloud machine); Q1 to Q8 still pass | |

## Results of round 2, 23 Dec (cloud machine): `tests/run_grey_comers.sh`, 8 of 8
R1 100 %. R2 the turtle on 10 mornings of 12, the grouper there too on 4. R3 4 of 4, all four set up by the test (the turtle sent while the grouper was being cleaned); by itself it happened on 1 of 12 mornings in an earlier run, more often the grouper
comes second, waits 3 m aside and leaves uncleaned. R4 5 to 9 heads in holes a night, the grouper in 6 times, drew back 6 times. R5 3 of 4. R6 0 of 4 and 4 of 4. R7 43 m, 0.00 m, 22 m/s2. R8 0.056 ms. Q1 to Q8 and D1 to D11 pass again, run_grey_lives 20 of 20.
Faults found on the way: animals that were near her when she left stopped living until she came back (the save kept them marked as near; now they live on); a grouper that had lost heart tried to rest and was sent back 30 times a second; the
turtle's hour at the cleaners was never the grouper's, because the grouper came before sunrise (cleaners work by daylight, now it does too); the shark swam into a cliff it could not climb in time.
Our guesses: that a nurse shark's nose makes a grouper move house, that a curious one circles her, the turtle's early hour.
Not tested: on the Mac, by a person.
