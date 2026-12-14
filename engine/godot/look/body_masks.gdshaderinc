// Route A lever 2 (plans/girl_body/BODY_ROUTE.md 6.3): the girl's region masks on the REAL body (AO_GIRL_BODY=mpfb,
// adapters/godot/body_model.gd) come in vertex colour: R skin (face, hands, feet), G the suit's trim, B a painted feature
// (soles, brows, lash line). The stand-in (adapters/godot/body_skin.gd) keeps its masks in UV / UV2 and its albedo in COLOR, so
// masks_in_color stays false for it and every shader that includes this reads exactly what it read before.
uniform bool masks_in_color = false;
// the stand-in's paint for a masked body outside style A: its ceramic grey, the features its dark face band (body_skin.gd)
vec3 body_masks_standin_albedo(vec3 m) { return mix(vec3(0.42, 0.40, 0.37), vec3(0.12, 0.15, 0.17), m.b); }
