# Atlas's dock
- `dock.py` the model from numbers (Blender's axes: x to the nose, y left, z up; origin = the ship's dish point). `WEIGHT` 0, 1, 2 = near to far.
- `build.py OUT` writes dock_0..2.glb and atlas_lugs.glb (sockets in his flanks, in his own axes). A few seconds.
- `play.gd` plays a whole landing without a sea and writes down where every part is; `clear.py` looks for parts that go into one another in it.
- Motion: core/m39_companion/atlas_dock.gd. Its numbers (REST, HUB, LIFT, FOLD, OPEN) are those of dock.py: change both.
- Room it needs on a ship: lid flat to radius 0.31 at 17 mm over the dish point, a bore of radius 0.212 down to 93 mm under it, a hole of radius 0.055 in its floor. Folded 60 mm over the lid; he, lifted, 0.6 m.
