## Terrain paint 0.5.0 (0.5.0: zone borders blend over a 2 m box, no raster steps; 0.4.0: rock_paint for World Maker's 3-D rock; 0.3.0: the World Sketch zones and erosion cover decide the substrate inside the island square; 0.2.0: alpha = sand share for the ground material) (open world streaming thread, 4 Dec 2026): the reef paint of the drawn seabed as an object, so the streamed
## terrain's worker threads and IslandTerrain paint with ONE rule (moved here from IslandTerrain._paint, unchanged): sand on the
## flats, rubble and crust at the reef flat's depth, rock on the steep, sediment settling on the deep slope. Pure: reads only
## its arguments, surface_y and ReefTerrain's constants, so worker threads may call it at once.
class_name TerrainPaint
extends RefCounted

var surface_y := 4.0
var world: WorldHeight = null      # the ground record with its substrate (null or no substrate: the slope rule alone)

## 0.3.0 (all-angles look r3, 5 Dec): PORT of the World Sketch substrate. The slope rule below guessed reef from depth and slope
## and called the whole fore reef bare rock (the critique's "dune with veins"). Inside the island square the record now says what
## the ground is: its generator's zones and the erosion bake's loose cover and shelter (tools/world/export_substrate.js). Sand
## where the bake left loose cover (over 0.1-0.4 m it buries the rock), in the lagoon, on the back reef, down the passes and on the
## deep floor; on the fore reef the grooves (shelter, "down a groove or in a spur's lee") fill with sand and the spurs stay reef;
## the reef flat is rubble pavement with sand in its lows; the wall is rock with sand only on its gentle talus. Outside the square
## (the flank) and on pinned places the slope rule stands.
## 0.5.0 (level design R13, coherence critique 12 Dec: pixel-stepped dark blotches and hard paint edges on 6 of 12 frames): the
## zone is a CATEGORY sampled at the nearest 1 m cell, so colour, sand share and framework jumped at every zone border and drew
## the raster's stair steps through the ground material. Root: a category was point-sampled. Now each vertex blends the paint of
## the zones found at its 4 neighbours 1 m away (a 2 m box over the zone map), so borders become ramps that the ground
## material's own grown patch fields shape. Continuous channels (loose, hard, shelter) keep their bilinear sample at p.
## 0.5.0: the colour variation inside a zone was a white-noise hash per 1-2 m cell (floor), drawn at the mesh's 2 m vertices:
## pixel blocks on the ground, and on the 3-D rock a hash of (x, height) that is constant along z (bands and streaks down the
## Wall). Now one smooth 3-D field (sum of three skewed waves, period ~ k metres, 0..1), the same on ground and rock.
static func _soft(p: Vector3, k: float) -> float:
	var q := p / k
	var v := sin(q.x * 1.7 + 1.3 * sin(q.z * 1.1 + q.y * 0.7)) + sin(q.z * 1.9 + 1.1 * sin(q.y * 1.3 + q.x * 0.9)) + sin(q.y * 1.5 + 1.2 * sin(q.x * 1.2 + q.z * 0.8))
	return clampf(0.5 + v / 6.0, 0.0, 1.0)

const ZONE_TAPS := [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]

func _zones(p: Vector3) -> PackedInt32Array:
	var zs := PackedInt32Array()
	for t: Vector2 in ZONE_TAPS:
		zs.append(int(world.substrate_at(p.x + t.x, p.z + t.y).zone))
	return zs

func paint(p: Vector3, n: Vector3) -> Color:
	var base := _slope_paint(p, n)
	if not is_instance_valid(world): return base
	var s := world.substrate_at(p.x, p.z)
	if int(s.zone) < 0: return base
	var zs := _zones(p)
	if zs[0] == zs[1] and zs[0] == zs[2] and zs[0] == zs[3]: return _zone_paint(p, n, base, s, zs[0])
	var acc := Color(0, 0, 0, 0)
	for z in zs: acc += _zone_paint(p, n, base, s, z) * 0.25
	return acc

func _zone_paint(p: Vector3, n: Vector3, base: Color, s: Dictionary, z: int) -> Color:
	if z < 0 or z == 7 or z == 8: return base
	var d := surface_y - p.y
	if d < 0.0: return base
	var steep := 1.0 - smoothstep(0.55, 0.85, n.y)
	var sand := Vector3(base.r, base.g, base.b) if base.a > 0.99 else ReefTerrain.SAND_D.lerp(ReefTerrain.SAND_C, 0.5)
	var reef := ReefTerrain.ROCK.lerp(ReefTerrain.CRUST, 0.35)
	var rubble := ReefTerrain.CRUST.lerp(ReefTerrain.ROCK, 0.5 + 0.5 * _soft(p, 3.0)).lerp(sand, 0.35)
	var share := 1.0; var c := sand
	match z:
		0, 1: share = 1.0 - steep
		6: share = 0.75 * (1.0 - steep)
		2: share = 0.3; c = rubble
		3: share = smoothstep(0.55, 0.9, s.shelter) * (1.0 - steep); c = reef
		4: share = 0.5 * (1.0 - steep); c = ReefTerrain.ROCK.lerp(ReefTerrain.ROCK_CREV, 0.5 * _soft(p, 2.0))
		5: share = 1.0 - 0.8 * steep; c = ReefTerrain.ROCK
	share = maxf(share, smoothstep(0.1, 0.4, s.loose) * (1.0 - 0.5 * steep))
	var col := c.lerp(sand, share)
	col = col.lerp(col * 0.8, smoothstep(40.0, 120.0, d))
	return Color(col.x, col.y, col.z, share)

## (hard, frame) for the ground material (surfaces thread, 5 Dec): hard = the erosion bake's bare hard rock 0..1 (its beds and
## joints draw only there), frame = living reef framework 0..1 (turf and coralline crust over the rock): the reef zones (reef
## flat, fore reef, wall and talus, pinned places under 1 m deep) less where loose cover buries them. No record (outside the
## island square): (1, 0), the lagoon floor's own look.
func reef_cover(p: Vector3, n: Vector3) -> Vector2:
	if not is_instance_valid(world): return Vector2(1.0, 0.0)
	var s := world.substrate_at(p.x, p.z)
	if int(s.zone) < 0: return Vector2(1.0, 0.0)
	var zw := 0.0
	for z in _zones(p):   # 0.5.0: the framework share blends over the 2 m zone box (see paint)
		match z:
			2, 3: zw += 0.25
			4: zw += 0.25 * 0.85
			8: zw += 0.25 * smoothstep(1.0, 2.0, surface_y - p.y)
	var hard: float = s.hard
	return Vector2(hard, zw * (1.0 - smoothstep(0.1, 0.4, s.loose)))

## 0.4.0 (level design R4c, 11 Dec 2026): the paint of 3-D rock (World Maker S3, adapters/godot/rock_pieces.gd). The 2-D
## substrate record only sees the plan view, so on a wall it paints one colour down the whole face. The rock's own form decides
## instead (design review B): sediment settles where the surface faces up and the sky above it is open (ledge tops gather a sand
## and rubble film, more the flatter they are); faces carry the living reef framework (turf and coralline crust, frame 1);
## undersides of roofs get no light-loving turf: crust only, darker (shade). sky: 1 = nothing overhead, 0 = under a roof.
## 0.6.0 (level design R22, Fable review: a sand disc on every convex crown, bounded by a normal isoline = the "sliced caps"):
## sediment needs a place to settle, not just a flat face: pond (from the builder's field, rock-mesh/3) = up-facing AND hollow or
## sheltered (ledge backs, saddles, chute floors); a convex crown sheds it and keeps its turf. pond 1 = the old slope-only rule.
func rock_paint(p: Vector3, n: Vector3, sky: float, pond: float = 1.0) -> Color:
	var base := paint(p, n)
	var d := surface_y - p.y
	var top := smoothstep(0.7, 0.92, n.y) * sky * pond
	var sand := ReefTerrain.SAND_D.lerp(ReefTerrain.SAND_C, 0.35)
	var face := ReefTerrain.ROCK.lerp(ReefTerrain.CRUST, 0.45).lerp(ReefTerrain.ROCK_CREV, 0.35 * _soft(p, 2.5))
	var under := smoothstep(-0.2, -0.7, n.y)
	face = face.lerp(ReefTerrain.CRUST.lerp(ReefTerrain.ROCK_CREV, 0.6), under)
	var share := 0.85 * top
	var col := face.lerp(sand, share)
	col = col.lerp(col * 0.8, smoothstep(40.0, 120.0, d))
	return Color(col.x, col.y, col.z, maxf(share, base.a * top))

## (hard, frame) of 3-D rock: bare hard rock where nothing grows (roof undersides, fresh breaks), living framework on faces
func rock_cover(n: Vector3, sky: float, pond: float = 1.0) -> Vector2:
	var under := smoothstep(-0.2, -0.7, n.y)
	var top := smoothstep(0.7, 0.92, n.y) * sky * pond
	return Vector2(0.4 + 0.6 * under, (1.0 - top) * (1.0 - 0.5 * under))

func _slope_paint(p: Vector3, n: Vector3) -> Color:
	var nz := 0.5 + 0.25 * sin(p.x * 0.37 + 1.3 * sin(p.z * 0.21)) + 0.25 * sin(p.z * 0.29 + 1.1 * sin(p.x * 0.17))
	var sand := ReefTerrain.SAND_D.lerp(ReefTerrain.SAND_C, clampf(nz, 0.0, 1.0))
	var steep := 1.0 - smoothstep(0.55, 0.85, n.y)
	var d := surface_y - p.y
	var flat := smoothstep(0.0, 1.0, d) * (1.0 - smoothstep(2.2, 3.4, d))
	var rubble := ReefTerrain.CRUST.lerp(ReefTerrain.ROCK, 0.5 + 0.5 * _soft(p, 3.0))
	var c := sand
	c = c.lerp(rubble.lerp(sand, 0.35), flat)
	c = c.lerp(ReefTerrain.ROCK.lerp(ReefTerrain.ROCK_CREV, _soft(p, 2.0)), steep)
	c = c.lerp(sand * 0.8, smoothstep(40.0, 120.0, d) * (1.0 - steep * 0.5))
	if d < 0.0: c = ReefTerrain.SAND_C                    # dry land: bare sand for now
	# alpha = the sand share the ground material reads (look/ground_surface share_vertex; 1 = sand, 0 = bare reef rock), from the
	# same zones as the colour (all-angles look, 5 Dec: with share 1 everywhere the fore reef drew as sandy hills): rock on the
	# steep, rubble on the reef flat, and the reef's own band (2-35 m deep wherever the floor slopes: crest, spurs, fore reef),
	# sediment again past 40 m. The ground material then decides sand against rock per pixel (its grown shoreline).
	var sloped := 1.0 - smoothstep(0.93, 0.99, n.y)
	var reef := smoothstep(1.5, 3.0, d) * (1.0 - smoothstep(30.0, 42.0, d)) * sloped
	var rock := maxf(steep, maxf(flat * 0.6, reef * 0.85))
	return Color(c.x, c.y, c.z, 1.0 - rock if d >= 0.0 else 1.0)
