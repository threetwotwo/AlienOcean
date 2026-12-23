# Soft life: anemones and soft corals (0.5.0)
`python3 creatures/soft/soft_life.py engine/godot/assets/life/soft [species]` (numpy) writes three detail levels a species.

| | near | middle | far | arms near |
|---|---|---|---|---|
| Magnificent anemone, 46 cm across the disc | 39,964 triangles | 5,664 | 906 | 520 |
| Long-armed anemone, 26 cm across the disc | 13,946 | 2,864 | 820 | 133 |
| Toadstool leather coral, 40 cm | 27,856 | 5,841 | 480 | 1,976 polyps, 481 in the middle level, the rest on the skin |
| Pulsing coral, 29 cm | 17,680 | 4,160 | 864 | 34 hands of 8 |
| Sun coral, 24 cm: needs no sun, for caves and under ledges | 23,936 | 4,368 | 990 | 44 cups of 13 |

- The body (0.4.0): an anemone's wall lies in soft folds from foot to lip (`folds`), and how much light reaches it is worked out from the crown of arms over it, ray by ray (`openness`),
  so the foot stands in real shade. The arms at the margin hang out over the edge (`over`). The game takes the wall's shade nearly in full (SoftLife KINDS `wall`).
- Near a lens (0.2.0): within 2.2 m of the magnificent anemone and 1 m of the long-armed one a fourth file, soft_close.glb, takes over: the same arms with 6 sides at the foot and
  10 (9) at a round end, 87,360 and 26,001 triangles. For the one animal in front of you.
- An arm's end closes over a length equal to its own thickness, so it is a round bead at every level. Before, it was a flat cap.
- An arm is thin living tissue: its shadow is drawn at 55 % of its thickness (`shade_k`), so arms shade each other softly and rock still shades them fully.
- Fur (0.3.0): the toadstool's cap carries thousands of polyps 6 mm apart. The nearest ones stand up as real arms; all of them are drawn on the skin by the shader, round heads near and
  their mean colour once they are too small to see. Before, the middle level kept one polyp in three and drew it fatter: pale dots on a dark cap.
- The leather coral from afar (0.5.0): with no polyps past 2 m it read as "a smooth, blank plastic dish" (two judges of the garden). Now real polyps stand on it out to 8 m, in the colour of
  the skin's own fur, so they don't read as dots; the fur's tufts, a finger wide, are drawn long after the single heads are gone, also along the skin; fur has no gloss (`wet` 0.03);
  and the cap has a fleshy edge that closes round (`lip`, 10 mm) and stands in folds (`ruffle`).
- The shade side takes the light the sand and the rock round it throw back (look/reef_light.gdshaderinc), as every other skin in the reef does (0.3.0). Before, a foot or the under side of a cap was near black.
- An animal is a body plus arms. An arm is a curve with a lean at its foot and a lean at its tip. It keeps its length, so whatever moves it only bends it.
- Fewer arms far away: a coarser level holds the first arms of the finer one, and the others draw in on the way, so nothing pops.
- In the game: `SoftLife.add(kind, transform, tone)` and `tick(dt)` (engine/godot/adapters/godot/soft_life.gd). The water's current (WaterSway) leans the arms,
  passing animals part them (LeafMovers), a touch folds the animal in, and it opens again over about ten seconds. The foot is a firm shape to bump into.
- The key frame pictures call `build(name, fine=...)`, so picture and game show the same animal.
- Check: `godot --headless --path engine/godot --script res://tests/test_soft_life.gd` (planted faults: `-- --fault rest`, `-- --fault inside`). Picture: `tools/soft_shot.gd`.
- Not in it: the clownfish that live in it, an anemone that walks, feeding.
