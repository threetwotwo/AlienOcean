# Made against drawn

Photographs every asset twice from one camera, as its file has it and as the running game draws it, and fails when shape, texture or
colour went missing on the way.

- Run all of it (about 12 min in the cloud): `GODOT=<binary> OUT=<folder> bash tests/run_made_vs_drawn.sh`. The nightly runs it.
- Look at one asset: `booth.gd -- OUT --only kf_brain_2_v77`, then `python3 tests/made_vs_drawn.py OUT --known none --sheet OUT/sheet.jpg`
  (made | drawn | made form | drawn form).
- What is judged, and the pass numbers: the head of `tests/made_vs_drawn.py`.
- `tests/made_vs_drawn_known.json`: losses found and not fixed yet, by owner. When yours is fixed, run with `--learn` on a full run and
  commit the shorter list. `--learn` only takes losses off. Do not add a new one by hand to get a green night.
- The check is itself checked: `booth.gd --fault` spoils a rock, two corals and a meadow tile of whatever level is loaded, and `--planted` asks that
  each is caught.
- The seagrass is grown, not modelled: its file is a table (`world_dress/seagrass_meadow.json`), one row a leaf. Made = those rows drawn as plain strips, in still water (a file holds a plant at rest). 22 Dec: leaf for leaf the same, 1 to 4 mm apart at the median.
  It has no colour of its own there (the leaf's paint is the shader's), so its rows are outline, form, stroke and lean.
- A sea fan's skin is drawn as a fine sieve on purpose. Its shape is photographed with the skin closed; the paint photo keeps the sieve and says
  whether the skin is still there.
- `tests/made_vs_drawn_parts.json`: what the reference scene is built from. Making a new kind of part? Add its line the same day, so the
  check asks for it in the game.
- Not covered: the girl, bubbles, the level's own sand tiles, motion, and anything only light or water does to an asset, apart from the "one paint" row.
