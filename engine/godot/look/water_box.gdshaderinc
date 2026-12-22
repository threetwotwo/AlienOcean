// The enclosed-water switch 0.1.0 (60 fps thread, 22 Dec 2026; HARD_PROBLEMS box-path-cost). Empty in the lagoon: the lit
// shaders then compile without the aquarium's code (which tank holds this point, the tank's light and reflections, the net
// under its lamps, the port view through its window). WaterVolume.enable_boxes() sets this include's text to
// "#define AO_WATER_BOX" when the first tank registers, and Godot recompiles every shader that includes it. A uniform
// would not do: both sides of a branch are compiled.
