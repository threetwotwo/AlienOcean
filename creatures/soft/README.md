# Soft life: anemones and soft corals (0.7.0)
`python3 creatures/soft/soft_life.py engine/godot/assets/life/soft [species]` (numpy) writes three detail levels a species.

| | near | middle | far | arms near |
|---|---|---|---|---|
| Magnificent anemone, 41 cm across the disc | 37,408 triangles | 5,904 | 768 | 400 |
| Blue carpet anemone, 87 cm across (from arm's length: 187,960) | 107,320 | 17,109 | 5,847 | about 5,200 fingers |
| Long-armed anemone, 26 cm across the disc | 13,946 | 2,864 | 820 | 133 |
| Toadstool leather coral, 40 cm | 27,856 | 5,841 | 480 | 1,976 polyps, 481 in the middle level, the rest on the skin |
| Pulsing coral, 29 cm | 17,680 | 4,160 | 864 | 34 hands of 8 |
| Sun coral, 24 cm: needs no sun, for caves and under ledges | 23,936 | 4,368 | 990 | 44 cups of 13 |

- The body (0.4.0): an anemone's wall lies in soft folds from foot to lip (`folds`), and how much light reaches it is worked out from the crown of arms over it, ray by ray (`openness`),
  so the foot stands in real shade. The arms at the margin hang out over the edge (`over`). The game takes the wall's shade nearly in full (SoftLife KINDS `wall`).
- The crown (0.6.0, 1 Jan 2027; Gary on the one before: "Anemone Is Not good enough"). Beside 30 living ones its arms were short and each stood by itself, no light came through, and no body was to be seen.
  Record word `crown`: arms rise as one full bunch and bend in one soft S (`foot` out from the flesh, `tip` up, `hook` over at the end: a third lean beside each vertex, UV2). Neighbours bend alike: the sweep (`comb`), the
  hills (`uneven`) and the one parting (`part`) are wide and slow, and single arms hardly differ (`wild`). The first try gave every lock of arms its own length: from two metres that was a shaggy rug (three judges: 41), while one
  calm mass is what the film's and the living ones show. `lock`: how many arms lean together, how far. `hang`: round the margin whole stretches sink over the lip (single hanging arms looked like drips of wax).
  The body is broad (`stalk` .80), lies in deep folds and spreads where it holds the rock (`grip`); `seat`: the rock shades its foot.
  The foot goes 9 cm down, not 3: on rock that falls away it stood on one side and hung with a hooked edge on the other (`FLOOR` in tools/place_look.gd shows how the ground lies).
  The shader's program CROWN lights it as one soft body: the sun sinks in with the distance through the crown, arms throw no hard shadows on each other (only what stands outside does: `kept_free`), each arm is paler
  along its edge and lets light through.
- The carpet (0.7.0, 2 Jan 2027; after the blue carpet anemone in Gary's pictures of 1 Jan; record word `carpet`, own file carpet.py): one thick sheet that has grown far wider than the rock it holds, so it buckles into plump backs with tight valleys.
  The folds are grown, not placed: the law of a skin growing on something that holds it (Swift-Hohenberg) is run on a grid; `wide` = from back to back, `lobes` = backs that reach the rim, `hollows` = where it stays open for its fish, `swell` and `lean` = how the backs bulge over their valleys.
  First tried as a cloth of points that grows, bends and collides: thin crumpled cloth, or it rolled itself up.
  `seat`: the rock of its place (seats/*.json, written by tools/place_look.gd SEAT, which needs no picture), so it lies on the real stone and over its lower edge. Fingers stand a set distance apart, widest spaced first: that order is the rank, so far levels thin out evenly.
  Each finger knows how open every direction is (`Murk`: rays through a grid of little boxes), as one mean and one leaning: the game turns that against the sun (shader CARPET, `in_sun`), so folds shade each other softly at any hour, with no shadow map. Fingers no light reaches, one in five, are left out.
  Against the look of a rug (blind judges): `locks` (fingers part into locks), `patchy` (length from place to place), `rough` and `bays` (unequal backs, a broken rim), paint `mottle` and `worn` (duller violet parts), `deep` (the lower part darker; from afar the hollows' dark is in the paint too). KINDS `seat_shade`: the soft dark along its edge on the rock, read from its own outline.
- Shut it is a purse (0.6.0, `purse`): the lip is drawn together over the sunken disc and a tuft of arms looks out, as living ones do. Before, it was a heap of stubs. The shader does it (`to_purse`), the record holds four numbers.
- Near a lens (0.2.0): within 1.6 m of the magnificent anemone and 1 m of the long-armed one a fourth file, soft_close.glb, takes over: the same arms, each drawn round,
  99,952 and 26,001 triangles. For the one animal in front of you.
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
- Check: `godot --headless --path engine/godot --script res://tests/test_soft_life.gd` (planted faults: `-- --fault rest`, `-- --fault inside`). Picture: `tools/soft_shot.gd`; in a real place: `tools/place_look.gd`. Both read a new body and skin while they stay open (FRESH, LIVE), so a round takes seconds on the stage and a minute in the garden.
- Not in it: the clownfish that live in it, an anemone that walks, feeding.
