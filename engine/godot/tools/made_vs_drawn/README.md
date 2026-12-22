# Made against drawn

Photographs every asset twice from one camera, as its file has it and as the running game draws it, and fails when shape, texture or
colour went missing on the way.

- Run all of it (about 12 min in the cloud): `GODOT=<binary> OUT=<folder> bash tests/run_made_vs_drawn.sh`. The nightly runs it.
- Look at one asset: `booth.gd -- OUT --only kf_brain_c4`, then `python3 tests/made_vs_drawn.py OUT --known none --sheet OUT/sheet.jpg`
  (made | drawn | made form | drawn form).
- What is judged, and the pass numbers: the head of `tests/made_vs_drawn.py`.
- `tests/made_vs_drawn_known.json`: losses found and not fixed yet, by owner. When yours is fixed, run with `--learn` on a full run and
  commit the shorter list. Do not add a new loss to it to get a green night.
- `tests/made_vs_drawn_parts.json`: what the reference scene is built from. Making a new kind of part? Add its line the same day, so the
  check asks for it in the game.
- Not covered: the girl, bubbles, the level's sand tiles and the layered floor's own pieces (only that the floor stands in the level),
  motion, and anything only light or water does to an asset, apart from the "one paint" row.
