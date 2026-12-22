# S1 Aquarium: pass numbers (written before building, 11 Dec 2026; plan plans/sandboxes/PLAN.md)

| row | check | how | round 1 |
|---|---|---|---|
| AQ1a | boots, 3,600 ticks with every school stepping | tests/run_aquarium.sh at 30/60/120 fps | PASS |
| AQ1b | 0 drawn fish outside the tank's water (box + surface, 2 cm) at any tick; planted fault (walls without collision) must FAIL | same | PASS, fault caught |
| AQ1c | 0 NaN, no frozen school | same | PASS |
| AQ1d | schools read the tank's water level, not the lagoon's | same | PASS |
| AQ1e | SB1-SB3 green, 0 sandbox-only logic | sandboxes/sandbox_check.py | PASS |
| AQ2 | trevally, snapper, grouper, damsel from the maker `ship`: X1-X5, 3 LODs, collision, close-up <= 14,000 tris | export row + school records | open (2 of 4 species have records) |
| AQ3 | rubric motion >= 45 each; same school at 30/60/120 Hz (no jitter) | rubric + compare_rates | open |
| AQ4 | 160-fish school <= 300 k tris at the gallery view; Mac 1.6 ms half queued | perf runner station | open |
| AQ5 | fish-senses checks (notice, approach, flee) with the viewer at the glass | fish senses suite | open |
| AQ6 | glass: 0 double image / halo / smear on the water-artifact views through the window; edge tint and Fresnel measured against a photo; <= 10 extra draws | look_check views | open |
| AQ7 | milestone: 8-view turnaround per fish + independent critique "built like a real aquarium" | turnaround + Fable | open |

## Round 2 bar: a 10/10 aquarium (references and evidence in project files plans/sandboxes/AQUARIUM_BAR.md)
| id | check | round 2 (11 Dec, independent critique, stills) |
|---|---|---|
| AQ8 | dark gallery: the tanks are the brightest thing, the room near black | PASS |
| AQ9 | no inside corner or wall seam reads through any window | FAIL (great: back corners and ceiling seam; display: back line) |
| AQ10 | depth light: water brightest near the surface, darker down, far walls dissolve into blue | FAIL (sand brightest, upper water darkest) |
| AQ11 | moving light net on sand, rock and fish | PARTIAL (sand and rock tops) |
| AQ12 | composition: one focal mass, open lane, restraint | FAIL (great: four mounds in a row) |
| AQ13 | life at three scales (large animal, mid species, bait school) | FAIL (one school per tank) |
| AQ14 | three spaces (great window, close-up display, tunnel), each passing AQ8-AQ13 | FAIL (two spaces, tunnel not built) |
Critic scores: round 1 1/10, great window 3/10, reef display 3.5/10.

## Round 6 (18 Dec, aquarium 10/10 thread; research AQ15-AQ20 in project files plans/sandboxes/AQUARIUM_BAR.md, habitats in aquarium_habitats.md)
Great tank front view, 1280x720 cloud render (tools: the thread's aq_m.py measures, same crops before and after).
| id | check | before (main 5501d2f) | round 6 |
|---|---|---|---|
| AQ6 | glass: no double image / smear / mirror blobs | FAIL (screen-space refraction) | PASS by method: port view draws each object on its bent ray (fair pair, same build, AO_PORT_GEOM=0 vs 1) |
| AQ8 | gallery walls <= 1/20 of the window | 0.013 PASS | 0.007 PASS |
| AQ9 | no corner or seam reads | FAIL | great PASS (20 m deep); display near PASS (near-black walls, waterline behind the fascia) |
| AQ10 | floor light <= 0.6 x under the surface, bluer >= 1.5x | 0.66, 1.22x FAIL | 0.58 PASS, 1.36x FAIL |
| A1-1 | near sand L* 71-82, b* <= 8 | 86.8 FAIL | 82.0 / 1.6 PASS |
| A1-2 | light net p90-p10 <= 18 | 17.2 | 22.5 FAIL |
| A1-3 | window L* p50 / p98 59 / 87 +-5 | 53 / 88 PASS | 62 / 84 PASS |
| AQ16 | the floor carries the tank's light | room lamp | PASS (window light); moving net open |
| AQ18 | one habitat per tank | FAIL | PASS (great: lagoon channel; display: bommie flank; tunnel: sand flat) |
| AQ19 | >= 3 behaviour kinds per tank | display 1 | display 3 (shoal, damsels over coral, lone wrasse); rest/hide/clean asked from the fish thread |
