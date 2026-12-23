# One temperament an animal: pass numbers (written before building, 23 Dec 2026)
Gary, 23 Dec: "a pass that gives each fish a unique slightly different look/personality. to avoid copy paste, and also to enhance emotion connection and storytelling."
Prior work: `core/m36_individual` (fish thread, PR 506) gives every animal bold, lively, curious, 0 to 1, from one number. The stories had random values of their own ("shy",
"_dare", "_bold"), so a fish that looked bold could behave shy. `nature.gd` says what the three mean for a wary animal; the stories read it.

| # | Check | Pass |
|---|---|---|
| N1 | bold: how near she gets, calm, before it hides: the boldest quarter against the shyest | at least 25 % nearer |
| N2 | curious: the same after 12 s of calm company, bold taken out | the most curious quarter at least 8 % nearer than the least |
| N3 | lively: back out after a fright | the liveliest quarter at least 15 % sooner |
| N4 | dusk: who leaves the cave first | order against bold: rank correlation at least 0.4 |
| N5 | grotto: who lights up again first | order against bold: rank correlation at least 0.2 over 12 seeds (chance and neighbours count too) |
| N6 | the species stays itself: mean reach of 2000 animals, before she knows any | within 2 % of the record's |
| N7 | one written by hand (`named`) keeps what is written, the others keep theirs | exact |
| N8 | a fright in the next group: who flinches | the shyest, not the boldest |
| N9 | every story's own checks | all pass, cost checks included |
| N10 | added after the first run: a rush scares the bold ones of the big animals too | at a sprint the boldest flees at no less than 0.99 of its kind's distance, and a calm visitor still gets 30 % nearer to it than to the shyest |

## Results
23 Dec (`tests/run_nature.sh`): 9 of 9, and every level and story passes its own checks. She gets to 2.4 m of the boldest quarter and 3.5 m of the shyest; after 12 s of calm company to
1.8 m of the most curious and 2.4 m of the least; back out after 3.2 s against 4.7 s; leaving the cave 0.63, lighting up again 0.33. The first run let a very bold eel lie still in a rush (grey_lives L4): hence N10.
Found on the way: a fright in the next group made the bravest hide, not the shyest. Turned round (N8).
Not done: the wrasses and trevally's followers at the ray's table have no temperament yet; lively does nothing for the big animals yet. Not looked at in a film, on the Mac or by a person.
