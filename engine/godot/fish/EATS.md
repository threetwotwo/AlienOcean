# How each fish eats: pass numbers, what would look fake, sources

Gary, 28 Dec 2026: "And how about mouth work. Feeding/emoting etc". 23 Dec: "Fish also suck in water to feed", "Proper deformation".

A species' record in `core/m31_school/gaits.json` has a third key, `eats`, read by `fish/eats.gd`. The journey (`goes`) decides when a fish eats and brings it there: an act with `ground` swims the
fish down until its open mouth stands that far off the ground (body lengths), and its clock only runs from then on. `nip` = how many bites it takes there. `eats` says what one bite is: the mouth's tracks,
what the body does behind it, the water it draws. A bite off sand or rock starts only when a ray from the mouth finds something in reach, so no fish pecks at empty water.
What it takes for its ground is what lies under its mouth, not under its middle. Off a rock face (nearer than the floor as it sets out) it swims up to it level. A bite that finds nothing in reach asks how much
further it is (`deeper`) and the fish goes the rest. A bite off sand lifts dust at the mouth and lets it smoke from the gills (`sand_cloud.gd`).
How it goes, without a picture, in 15 s: `DRY=1 ... godot --headless ... tools/fish_eats.gd`.
Off: `AO_EATS=0`. A species without a record bites as before. Stories that move fish themselves call `head.bite` as before and get their species' mouth, without the body's part.

## Pass numbers (`tests/test_eats.gd`)

| id | what | pass |
|---|---|---|
| E1 | every bite off the ground meets it; every species eats within a minute | 0.03 BL |
| E2 | every two species bite differently in things an eye can see | 3 or more |
| E3 | no mouth goes into the ground (the ground stops it, `eats.gd` pose) | 0.03 BL |
| E4 | no mouth jumps | 9 BL/s (ESTIMATE) |
| E5 | before a rock face over deep water it bites the face and does not sink past it | 3 bites a minute, 3 BL |
| E6 | over corals it still finds its bites and nothing it bumps into turns it about at once | 3 bites a minute, 500 degrees/s, head inside a coral 4 % of the time (before: up to 6.5) |
| E7 | grains and dust are drawn for the eye alone, never into the maps of shade and floor | no other layer |
| E8 | every bite is seen to draw its water and lift its sand, however quick the next one comes (28 Dec: a bite held its place for 2.4 s, and of quick bites every second or third was left out) | 0.95 of its bites |
| B3 | at speed a fish with `ram` stops pumping and holds its mouth as far open as its own `ajar` says (bluefin .34; bigeye .06, a crack: every mouth in Gary's school photo of 28 Dec is all but shut) | 0.02 of its reach; the bluefin over 0.3, none under 0.03 |
| F1, F2 | movement still names every species (`tests/test_gaits.gd`) | as in GAIT.md |
| blind | a fresh eye tells from the films which fish does what | all |

Planted: `--fault same` (all bite as the snapper), `--fault air` (nobody swims down to its food), `--fault pump` (a trevally at speed goes on pumping).

## Films

`tools/fish_eats.gd` (its head says how; DRY=1 = a run without pictures that says how often the head is hidden, seen from the side, what is bitten). Places in the calm lagoon, `STAGE=key R=8 REEF=1`: sand `-0.6,1.2,0.9~0.6` (snapper, SEED 1), old rock `w24.4,1.2,13.0~0.3` (wrasse SEED 3, two surgeonfish SEED 2), open water by the reef `w19.45,1.95,18.4~0.3` (four sergeant majors, SEED 3 whole, 4 face).

## What Gary would notice first

1. The mouth closes on nothing, a hand's breadth over the sand. 2. The snout sinks into the ground. 3. Sand that appears by itself, not from the mouth's pull. 4. Sand from the gills while they are shut.
5. A bite like a nod: only the head tips. 6. Every bite in a row the same. 7. The fish hangs still as a toy between bites. 8. White dots like snow instead of sand. 9. The eye looks elsewhere while it bites.

## What real ones do

| species | its way | source |
|---|---|---|
| surgeonfish | one bite takes 417 ms: a slow first gape of about 120 ms, the jaws shut on the algae, the head pulls down with them shut, a second gape of only about 16 ms swallows, a slight flick to the side | *Acanthurus leucosternon*, a relative, 23 bites at 1000 pictures a second: [Commun Biol 2023](https://www.nature.com/articles/s42003-023-05696-z). Second gape drawn 60 ms: 16 is less than one picture |
| moon wrasse | off the ground wrasses open in 18 to 28 ms, faster and less wide than in open water; 20 to 35 % of such bites end in turning or shaking the head and body | five other wrasses: [Ferry-Graham 2002](https://fishlab.ucdavis.edu/wp-content/uploads/sites/397/2020/06/Ferry-Graham-et-al-2002.pdf). Drawn 60 ms, and it shakes at every bite: pushed, so that it reads |
| sergeant major | a damselfish takes plankton with a gape of about 24 ms, lips shot out by nearly the gape's own height, swimming 2 body lengths a second | *Chromis viridis*, 110 strikes on the reef: [NSF PAR 10414074](https://par.nsf.gov/servlets/purl/10414074). *Abudefduf troschelii* shuts in 34 ms: [Olivier 2016](https://orbi.uliege.be/bitstream/2268/201212/1/Olivier%20et%20al%202016%20%28Zoo%20Anz%29.pdf). Drawn 50 ms |
| longhorn cowfish | blows a jet at the sand and takes what it lays bare (`blows` in its record: how many times the dust of a bite its jet lifts; nothing goes in, nothing comes out of the gills) | [Wikipedia](https://en.wikipedia.org/wiki/Longhorn_cowfish). It rocks back with every jet and comes down again to look. How long, how hard, how often: ESTIMATE |
| yellow boxfish | up to five quick pecks a bout with the lips alone, the whole box nodding, a little back between two | ESTIMATE |
| snapper | order jaws, throat, gills: as every fish that sucks (maker head_clip.py). The dig in the sand, the lift of the head and the working of the mouthful: ESTIMATE; no film of this species measured. It feeds mostly at night (record), so by day this act is rare | |

## Breathing (28 Dec 2026)

Key `breath`: hz (breaths a second at rest), jaw, throat, cover (shares of its reach), lag (how far the covers follow the mouth, breaths), work (share of a breath that is movement), ram + ajar (from this speed on it stops pumping and holds its mouth so far open), rest (how far open the mouth stands between breaths, share of its reach; unsaid 0.06). All ESTIMATE.
Searched for counted breaths at rest: none found for our fifteen. Found: striped bass and bluefish of 25 cm stop pumping at about 38 and 27 cm/s, some 1.1 to 1.5 lengths a second ([Freadman 1981](https://cob.silverchair.com/jeb/article-pdf/90/1/253/3195040/jexbio_90_1_253.pdf)); a bluegill takes about one breath every second beat of its side fins ([Tytell & Alexander 2007](https://bpb-us-e1.wpmucdn.com/sites.harvard.edu/dist/6/58/files/2022/03/TytellAlexander2007.pdf)).
Limits seen by a blind judge: over about .4 of its reach a clownfish's snout goes beaky; a throat sunk over about .7 shows a mauve strip under the snapper's chin (skin, for the maker).
