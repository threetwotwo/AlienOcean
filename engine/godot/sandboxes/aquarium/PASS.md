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
