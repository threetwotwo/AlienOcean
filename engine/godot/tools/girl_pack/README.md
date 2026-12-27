# Her backpack (27 Dec 2026)

Gary, 27 Dec: "Backpack could use some upgrade too. Match the quality of atlas and ship, while adding subtle physics and diegetic feel".

It makes her air and pushes her along (Gary, 22 Dec). Its form is a sand dollar: a round pale shell with five petals. The real animal breathes through its petals, and so does this one.

## What you can read on it, without a word on the screen
- **Her breath**: the ring of light fills and empties, the yellow lung between shell and frame fills, the shell rises 5 mm.
- **How hard she swims**: the five petals are shutters over the intake. A crack open at rest, wide open at full speed; behind them turns a fan, the two jets below spin up and run on.
- **That it is a thing of its own**: it hangs from two buckles, its foot swings out when she stops or turns, the lifting handle nods, the loose ends of her belt trail and lie on her jacket.

## Made for people
Handle: 88 mm wide, 31 mm of room for a grown-up's four fingers, soft grip, so a grown-up can lift her by it. Buckles: 38 mm, on the outside, to be opened with gloves. Cushion with an air channel along her spine.

## Build (python3.13 with bpy 5.3, openvdb, meshoptimizer; about 3 minutes)
1. `pack.py OUT` makes the fine body as fields (`../atlas/field.py`): `pack.blend`. `QUICK=1`: 10 s, rough.
2. `shot.py OUT/pack.blend pic.jpg "35,15;-60,35" [open] [breath]`: studio pictures.
3. `pack_game.py OUT/pack.blend OUT/g`: `pack_0..2.glb` with their painted skins, and `hull.npz`, the coarse body that `../girl_light/baggy.py` presses her jacket with (`PACK=`). `LODS=0`: only the near one.
4. Copy `pack_*` to `assets/girl/pack/`, run `godot --headless --import`.

`PLACE` in `pack_game.py` is where it sits on her; `BUCKLES`, `TAB_*`, `WING_*` in `pack.py` were measured on her straps and belt. When her jacket or straps change, run `tests/test_girl_pack.gd` (P7 measures strap and buckle) and compare `LIE` in `adapters/godot/girl_pack.gd` with the new jacket.

For a picture with the film model: `pack_film.py OUT/pack.blend OUT/pack_film.npz` (3 s), hung on her by `../girl_light/key_suit.py`.

## Limits (audit of 25 Dec)
240 x 250 mm, 95 mm off her back, low on it: a bigger or higher one hides her head from the player. Jets small, dark, tucked under: two white ones read as goggle eyes.

In the game: `adapters/godot/girl_pack.gd`, `look/pack_ring.gdshader`; off with `AO_GIRL_PACK=0`. Test: `tests/test_girl_pack.gd`.
