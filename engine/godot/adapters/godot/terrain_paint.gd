## Terrain paint 0.1.0 (open world streaming thread, 4 Dec 2026): the reef paint of the drawn seabed as an object, so the streamed
## terrain's worker threads and IslandTerrain paint with ONE rule (moved here from IslandTerrain._paint, unchanged): sand on the
## flats, rubble and crust at the reef flat's depth, rock on the steep, sediment settling on the deep slope. Pure: reads only
## its arguments, surface_y and ReefTerrain's constants, so worker threads may call it at once.
class_name TerrainPaint
extends RefCounted

var surface_y := 4.0

func paint(p: Vector3, n: Vector3) -> Color:
	var nz := 0.5 + 0.25 * sin(p.x * 0.37 + 1.3 * sin(p.z * 0.21)) + 0.25 * sin(p.z * 0.29 + 1.1 * sin(p.x * 0.17))
	var sand := ReefTerrain.SAND_D.lerp(ReefTerrain.SAND_C, clampf(nz, 0.0, 1.0))
	var steep := 1.0 - smoothstep(0.55, 0.85, n.y)
	var d := surface_y - p.y
	var flat := smoothstep(0.0, 1.0, d) * (1.0 - smoothstep(2.2, 3.4, d))
	var rubble := ReefTerrain.CRUST.lerp(ReefTerrain.ROCK, 0.5 + 0.5 * ReefTerrain._hash(floorf(p.x * 0.7), floorf(p.z * 0.7)))
	var c := sand
	c = c.lerp(rubble.lerp(sand, 0.35), flat)
	c = c.lerp(ReefTerrain.ROCK.lerp(ReefTerrain.ROCK_CREV, ReefTerrain._hash(floorf(p.x), floorf(p.z))), steep)
	c = c.lerp(sand * 0.8, smoothstep(40.0, 120.0, d) * (1.0 - steep * 0.5))
	if d < 0.0: c = ReefTerrain.SAND_C                    # dry land: bare sand for now
	return Color(c.x, c.y, c.z)
