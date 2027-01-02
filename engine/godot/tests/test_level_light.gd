## Level light sets (WorldRoot.set_light): a level names a ready light and may say parts of it itself. Run: godot --headless --path . -s res://tests/test_level_light.gd
##   T1 every set in world_dress/light reads, and holds only settings the world knows
##   T2 the named set reaches the world, and what the level says itself wins over it
##   T3 when the level goes, its light goes with it
##   T4 a level's stronger sun ("base") is a stronger light back up from the sand, by just as much (23 Dec: only the sunlit side grew, shade stayed grey)
##   T5 a level's own sea ("wind", "fetch", "slick") reaches the waves and the currents under them, and leaves with the level
##   T6 a deep level's own "neutral" depth holds while it stands, and leaves with it (23 Dec, the coral trees at 20 m)
##   T7 every surface that takes the reef's shade (ao_reef) also takes the light its own branches and folds throw at it (ao_own, a level's "own"), or one thing in the garden is greyer than the next
##   T8 a level's "turn" (how the place lies under the sun's path) turns the sun in its water by just that much, and leaves with it (23 Dec: the garden lay with its left reef in its own shade)
##   T10 the garden's deep shade: an open face keeps all its light, the shade falls faster the more closed in, sand's turns blue and a pink's stays pink (look/reef_light.gdshaderinc ao_own, read
##      here as numbers); its finer light net ("net_size") holds while the level stands
##   T12 what the calm garden names (its profile's "sun_on") stands in the sun at its moment
##   T15 a pool of sun falls on the thing it is aimed at, in a level and in its key frame
##   T16 the paint and the soft light a level gives its deep floor stay in that level
##   T14 a warm place ("places") of the garden is stronger than its plain sun, or it does nothing; one that does not say "sunny" keeps the drifting shade, and every place's sun is read in the shader
##   T11 the broad gaps of sun (SunMap "clouds"), worked out here from the shader's own numbers: full sun on the thing named at its moment, the same mean over a wide sea as the light the
##      sand throws back up is told (SunMap.gap_share), and no jump where the sea's clock wraps
##   T25 the corals' new skin ("coral_lit", "coral_grain") stays in the level that asks
##   T22 the water's own light in deep shade ("shade_water") stays in the level that asks
##   T21 the soft light's side and strength from below ("floor_sun", "fill_form") stay in the level that asks
##   T20 soft distance ("far_soft") stays in the level that asks
##   T19 how much of the sun a closed-in spot loses ("gap_dark", "sand_seam") stays in that level
##   T23 "cloud_sand": the picture of a place's reefs is 1 on a stone and 0 on sand 5 m from it, and knows nothing of what lies buried; a level that does not say it keeps its shade on the sand
##   T24 the tall red fans at her start stand in the sun at every moment, whatever drifts over the garden
##   T18 the scattered sunlight a level lets into its shadows ("shade_open") stays in that level
##   T17 the look of the ripples of light a level asks for ("net_knots", "net_dark", "net_hue") stays in that level
##   T34 a room that is the day's only ("by_day") gives way to the level's own light at night
##   T33 the soft light in the shade follows her eye in every picture
##   T32 what a level adds in the finish counts as seen by her eye
##   T31 her eye's meter opens only under something, by day, in shallow water; where a level's rooms name their stops, up to those
##   T30 a room's steps leave the water under a roof as clear as the roof made it (1 Jan 2027: each step took the whole silt back, the water in a door went pale in one picture)
##   T29 the sun's strength holds all the way through a room's door, also where its waves lie flat (29 Dec: a dark flash half way)
##   T28 while it is still too open, bright light spills over what she sees (ROOM_DAZZLE), and no longer once it has closed
##   T27 her eye takes time between a level's rooms (WorldRoot.ROOM_EYE): at once into the dark, slowly into the light, never past either's own stops, settled where she is put
##   T26 where two rooms of a level meet, one light turns into the other (29 Dec: only the nearest counted, and the light jumped in one frame at the First Cave's way out)
extends SceneTree

var bad := 0

func _init() -> void:
	var sets := Array(DirAccess.get_files_at("res://world_dress/light")).filter(func(f: String) -> bool: return f.ends_with(".json"))
	var wrong := []
	for f: String in sets:
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/" + f))
		if not j is Dictionary: wrong.append(f); continue
		for k in j.get("water", {}): if not WorldRoot.LEVEL_WATER.has(k): wrong.append("%s: %s" % [f, k])
		for k in j.get("sun", {}): if not k in ["base", "waves", "wave_m", "haze", "places", "turn", "what", "clouds", "cloud_sand", "cloud_m", "cloud_at", "cloud_t", "cloud_edge", "beam_soft"]: wrong.append("%s: %s" % [f, k])
	_say("T1 %d light sets read, wrong: %s" % [sets.size(), wrong], sets.size() > 0 and wrong.is_empty())
	var level := Node.new(); var own := {"light": "sunny_garden", "water": {"depth": 4.5, "ev": -0.25}, "sun": {"waves": 0.1}}
	WorldRoot.set_light(own, Transform3D.IDENTITY, level)
	var ready: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/sunny_garden.json"))
	var w := [WorldRoot.of_level("depth", 0.0), WorldRoot.of_level("ev", 0.0), WorldRoot.of_level("film", 0.0), SunMap.level.get("waves"), SunMap.level.get("base")]
	_say("T2 depth, stops, film, waves, sun: %s" % [w], w == [4.5, -0.25, float(ready.water.film), 0.1, float(ready.sun.base)])
	WorldRoot.drop_level_water(level); SunMap.drop_level(level)
	_say("T3 after the level: %s, %s" % [WorldRoot.level_water, SunMap.level], WorldRoot.level_water.is_empty() and SunMap.level.is_empty())
	_bounce(level)

func _bounce(level: Node) -> void:
	await process_frame
	var wr := WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; await process_frame
	wr.reef_light = ReefLight.new()   # (never drawn here: only what it is told of the light)
	var up := []
	for b in [1.0, 2.0, 3.0]:
		SunMap.set_level({"base": b, "waves": 0.1}, Transform3D.IDENTITY, level); wr.apply(-1.0); up.append((wr._rl_s.sand_nits as Vector3).y)
	var sky: float = 2.0 * up[0] - up[1]   # what is left with no sun
	_say("T4 the sand's light at a sun of 1, 2, 3: %.0f, %.0f, %.0f nits (sky alone %.0f)" % (up + [sky]), up[0] > 0.0 and absf(up[2] - 3.0 * up[0] + 2.0 * sky) < 0.01 * up[0] and sky < 0.5 * up[0])
	SunMap.drop_level(level)
	var seas := [wr.water.flow.params.duplicate()]
	WorldRoot.set_light({"water": {"wind": 4.0, "fetch": 20.0, "slick": 8.0}}, Transform3D.IDENTITY, level); wr.apply(-1.0); seas.append(wr.water.flow.params.duplicate())
	WorldRoot.drop_level_water(level); wr.apply(-1.0); seas.append(wr.water.flow.params.duplicate())
	var l: Dictionary = seas[1]
	_say("T5 the level's sea: wind %s, fetch %s, slick %s; before and after it %s" % [l.U10, l.fetch_km, l.calm_k, "the same" if seas[0] == seas[2] else "not the same"], [l.U10, l.fetch_km, l.calm_k, l.swell_hs] == [4.0, 20.0, 8.0, seas[0].swell_hs] and seas[0] == seas[2] and seas[0].U10 == SeaSpectrum.LAGOON.U10)
	var put_code := FileAccess.get_file_as_string("res://adapters/godot/world_root.gd"); var skin := FileAccess.get_file_as_string("res://look/ground_surface.gdshader")
	var floor_of := func(w: Dictionary) -> Array:      # (each number as WorldRoot hands it on: the level's, or what stands there for one that does not ask)
		WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); var got := []
		for n: String in ["sand_deep_shade", "sand_deep", "sand_deep_red", "sand_far"]: var m := RegEx.create_from_string('put\\("water_%s", of_level\\("%s", ([\\d.]+)\\)\\)' % [n, n]).search(put_code); got.append(WorldRoot.of_level(n, float(m.get_string(1))) if m != null and skin.contains("water_" + n) else NAN)
		WorldRoot.drop_level_water(level); return got
	var floors := [floor_of.call({"sand_deep_shade": 1.4, "sand_deep": 1.05, "sand_deep_red": 0.93, "sand_far": 0.07}), floor_of.call({"neutral": 20.0})]
	_say("T16 deep sand's own paint and lighter shade, and how fast far sand loses its paint, reach the floor of the place that asks: %s, no other's: %s" % floors, floors == [[1.4, 1.05, 0.93, 0.07], [1.0, 0.0, 1.0, 0.0]])
	var net_code := FileAccess.get_file_as_string("res://look/caustics.gdshaderinc") + FileAccess.get_file_as_string("res://look/sun_under.gdshaderinc"); var rip_of := func(w: Dictionary) -> Array:      # (the same for the ripples of light)
		WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); var got := []
		for n: String in ["net_knots", "net_dark", "net_hue"]: var m := RegEx.create_from_string('of_level\\("%s", ([\\d.]+)\\)' % n).search(put_code); got.append(WorldRoot.of_level(n, float(m.get_string(1))) if m != null and put_code.contains('put("water_%s"' % n) and net_code.contains("water_" + n) else NAN)
		WorldRoot.drop_level_water(level); return got
	var rips := [rip_of.call({"net_knots": 0.2, "net_dark": 0.8, "net_hue": 0.9}), rip_of.call({"neutral": 20.0})]
	_say("T17 the ripples' bright knots, light ground and coloured edges reach the place that asks: %s, no other: %s" % rips, rips == [[0.2, 0.8, 0.9], [0.0, 1.0, 0.0]] and FileAccess.get_file_as_string("res://adapters/godot/caustics_map.gd").contains('of_level("net_long", 0.0)'))
	var open_: Array[float] = []
	for w: Dictionary in [{"shade_open": 0.2}, {"neutral": 20.0}]: WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); open_.append(snappedf(1.0 - wr.light.shadow_opacity, 0.001)); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T18 scattered sun in the shadows of the place that asks: %s, in another's none: %s" % open_, open_ == [0.2, 0.0])
	var dark: Array = []
	for w: Dictionary in [{"gap_dark": 0.9, "sand_seam": 0.7}, {"neutral": 20.0}]: WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); dark.append([wr.of_level("gap_dark", 0.0), wr.of_level("sand_seam", 0.0)]); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T19 dark gaps and feet of the place that asks: %s, in another's none: %s" % dark, dark == [[0.9, 0.7], [0.0, 0.0]])
	var soft: Array = []
	for w: Dictionary in [{"far_soft": 0.5}, {"neutral": 20.0}]: WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); soft.append(snappedf(rad_to_deg(wr.agx_fx.far_soft.x), 0.001) if wr.agx_fx else -1.0); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T20 soft distance of the place that asks: %s, in another's none: %s" % soft, soft == [0.5, 0.0])
	var form: Array = []
	for w: Dictionary in [{"floor_sun": 0.2, "fill_form": 0.8}, {"neutral": 20.0}]:
		WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); form.append([wr.of_level("floor_sun", 1.0), wr.of_level("fill_form", 0.0), wr.cortao_fx.light_up / maxf(wr.cortao_fx.light_down, 1e-9)]); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T21 soft light with a side in the place that asks: %s, in another's as before: %s" % form, form[0].slice(0, 2) == [0.2, 0.8] and form[1].slice(0, 2) == [1.0, 0.0] and form[0][2] < 0.6 * form[1][2])
	var hollow: Array = []
	for w: Dictionary in [{"shade_water": 0.9}, {"neutral": 20.0}]: WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); hollow.append(wr.of_level("shade_water", 0.0)); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T22 the water's own light in the hollows of the place that asks: %s, in another's none: %s" % hollow, hollow == [0.9, 0.0])
	var coat := []
	for w: Dictionary in [{"coral_lit": 0.6, "coral_grain": 1.0}, {"neutral": 20.0}]: WorldRoot.set_light({"water": w}, Transform3D.IDENTITY, level); wr.apply(-1.0); coat.append([wr.of_level("coral_lit", 0.0), wr.of_level("coral_grain", 0.0)]); WorldRoot.drop_level_water(level); wr.apply(-1.0)
	_say("T25 the corals' new skin in the place that asks: %s, in another's none: %s" % coat, coat == [[0.6, 1.0], [0.0, 0.0]])
	SunMap.reefs = {}; var box := BoxMesh.new(); box.size = Vector3(6, 4, 2); SunMap.stand(Transform3D(Basis.IDENTITY, Vector3(4, 0, 2)) * box.get_faces(), func(_x: float, _z: float) -> float: return 0.0)      # half in the sand
	SunMap.stand(Transform3D(Basis.IDENTITY, Vector3(-20, -3, -15)) * box.get_faces(), func(_x: float, _z: float) -> float: return 0.0)      # and one that lies under it
	var pic := SunMap.reef_picture(SunMap.reefs.keys()); SunMap.reefs = {}; var seen: Array = []; var o: Vector4 = pic[1]
	for w: Vector2 in [Vector2(4, 2), Vector2(6.5, 2), Vector2(4, 8.5), Vector2(-1, -5)]:
		var u: Vector2 = (w - Vector2(o.x, o.y)) / o.z * SunMap.REEF_PX; seen.append(snappedf((pic[0] as Image).get_pixel(clampi(int(u.x), 0, 255), clampi(int(u.y), 0, 255)).r, 0.1))
	seen.append(o.x > -10.0)
	SunMap.set_level({"clouds": 0.8}, Transform3D.IDENTITY, level); var unsaid: float = SunMap.level.cloud_sand; SunMap.drop_level(level)
	_say("T23 shade of the gaps on a stone, near its end, 5.5 m beside it, 7 m off: %s (1, 1, 0, 0, and a buried stone is none); on sand if a level says nothing: %.1f (1)" % [seen, unsaid], seen == [1.0, 1.0, 0.0, 0.0, true] and unsaid == 1.0)
	var nz := [WorldRoot.light_neutral_z]
	WorldRoot.set_light({"water": {"neutral": 20.0, "tint_from": 17.0}}, Transform3D.IDENTITY, level); wr.apply(-1.0); nz.append(WorldRoot.light_neutral_z); var deep_blue: Array[float] = [wr._grade_floor(2.4, -7.0), wr._grade_floor(2.4, -30.0)]
	WorldRoot.drop_level_water(level); wr.apply(-1.0); nz.append(WorldRoot.light_neutral_z); deep_blue.append(wr._grade_floor(2.4, -7.0))
	WorldRoot.set_light({"water": {"neutral": 20.0}}, Transform3D.IDENTITY, level); wr.apply(-1.0); deep_blue.append(wr._grade_floor(2.4, -7.0)); WorldRoot.drop_level_water(level); wr.apply(-1.0)      # (the Canyons and the Coral Trees: a place that does not ask keeps its look)
	_say("T13 the deep blue laid over near things, eye 9 m down in a place whose \"tint_from\" is 17 m: %.2f, 32 m down there: %.2f, 9 m down in the lagoon's water: %.2f, in a neutral place that does not ask: %.2f" % deep_blue, deep_blue[0] == 0.0 and deep_blue[1] > 0.9 and deep_blue[2] > 0.3 and deep_blue[3] == deep_blue[2])
	_say("T6 the light stays neutral down to %s m before, with and after the level" % [nz], nz[1] == 20.0 and nz[0] == nz[2] and nz[0] != 20.0)
	WorldRoot.set_light({"sun": {"waves": 0.1, "wave_m": 3.5}, "water": {"ev": -0.6, "silt": 1.0}, "rooms": [{"what": "a cave", "at": [10, 20, -5], "r": 4, "edge": 4, "water": {"ev": 1.0, "silt": 3.0}, "sun": {"waves": 0.6, "wave_m": 1.2}}]}, Transform3D.IDENTITY, level)
	var mid := Vector3(10, LagoonWaterField.SURFACE_Y - 5.0, -20); var evs := []; var steps := 0
	var waves := []
	for m: float in [30.0, 6.0, 3.0, 30.0]: WorldRoot.room_step(mid + Vector3(m, 0, 0)); evs.append(snappedf(WorldRoot.of_level("ev", 9.0), 0.01)); waves.append([snappedf(SunMap.level.waves, 0.01), SunMap.level.wave_m])
	_say("T9 and its own waves over it, which lie still in the door: %s" % [waves], waves == [[0.1, 3.5], [0.0, 1.2], [0.6, 1.2], [0.1, 3.5]])
	for i in 400: steps += int(WorldRoot.room_step(mid + Vector3(12.0 - 0.03 * i, 0, 0)))
	_say("T9 a room's own light: far out, in the door, inside, out again %s; one swim in sets it %d times" % [evs, steps], evs == [-0.6, 0.2, 1.0, -0.6] and steps <= 32 and is_equal_approx(WorldRoot.of_level("silt", 9.0), 3.0))
	var says := [WorldRoot.room_says("silt"), WorldRoot.room_says("glow")]; WorldRoot.room_step(mid + Vector3(30, 0, 0)); says.append(WorldRoot.room_says("silt"))
	_say("T10 a cave's own haze counts inside it, one it does not name does not, nor outside: %s" % [says], says == [1.0, 0.0, 0.0])
	var two := [{"what": "a hall", "at": [0, 0, -5], "r": 15, "edge": 5, "water": {"ev": 0.9, "silt": 3.0}, "sun": {"waves": 0.6, "wave_m": 1.2}}, {"what": "its door", "at": [19, 0, -5], "r": 5, "edge": 5, "water": {"ev": 0.4, "silt": 1.5}, "sun": {"waves": 0.6, "wave_m": 1.2}}]
	WorldRoot.set_light({"sun": {"waves": 0.1, "wave_m": 3.5}, "water": {"ev": -0.6, "silt": 1.0}, "rooms": two}, Transform3D.IDENTITY, level)
	var was := []; var jump := 0.0; var dim := 9.0; var whole := []
	for i in 1200:
		var x := 0.03 * i; WorldRoot.room_step(Vector3(x, LagoonWaterField.SURFACE_Y - 5.0, 0)); var is_ := [WorldRoot.of_level("ev", 9.0), WorldRoot.of_level("silt", 9.0), SunMap.level.waves]
		if not was.is_empty(): for q in 3: jump = maxf(jump, absf(is_[q] - was[q]))
		if x < 22.0: dim = minf(dim, is_[0])
		if i in [0, 700, 1199]: whole.append(snappedf(is_[0], 0.01))
		was = is_
	_say("T26 out of a hall through its door: the light turns from one to the other, 3 cm of the way change it by at most %.3f; on the way it never falls under the darker of the two (%.2f); hall, door, open water %s" % [jump, dim, whole], jump <= 0.2 and dim >= 0.399 and whole == [0.9, 0.4, -0.6])
	# T29: the sun itself holds all the way through a door, also where the waves lie flat, half way (29 Dec 2026: there it fell from 7.5 to 1, a dark flash); and in a level that names no waves of its own
	var suns_ := []
	for own_: Dictionary in [{"base": 7.5, "waves": 0.1, "wave_m": 3.5}, {"base": 7.5}]:
		WorldRoot.set_light({"sun": own_, "water": {"ev": -0.6, "silt": 1.0}, "rooms": [two[0]]}, Transform3D.IDENTITY, level); var lo_ := 99.0; var hi_ := 0.0; var flat := 9.0
		for i in 1200: WorldRoot.room_step(Vector3(0.03 * i, LagoonWaterField.SURFACE_Y - 5.0, 0)); lo_ = minf(lo_, SunMap.base()); hi_ = maxf(hi_, SunMap.base()); flat = minf(flat, SunMap.level.waves)
		suns_.append([lo_, hi_, flat])
	_say("T29 a swim through a door never loses the sun, though its waves lie flat half way: least, most, lowest waves %s" % [suns_], suns_ == [[7.5, 7.5, 0.0], [7.5, 7.5, 0.0]])
	# T30: what the roof over her left of the silt (SkyShare) holds while a room changes the light round it
	WorldRoot.set_light({"water": {"ev": -0.6, "silt": 1.0}, "rooms": [{"what": "a hall", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"ev": 0.9}}]}, Transform3D.IDENTITY, level); wr.silt_left = 0.3; var silts := [9.0, 0.0]
	for i in 400: if WorldRoot.room_step(Vector3(0.05 * i, LagoonWaterField.SURFACE_Y - 5.0, 0)): wr._take_level_water(); silts = [minf(silts[0], wr.scat_k), maxf(silts[1], wr.scat_k)]
	wr.silt_left = 1.0; _say("T30 a room's steps leave the water under a roof as clear as it was: silt least, most %s" % [silts], is_equal_approx(silts[0], 0.3) and is_equal_approx(silts[1], 0.3))
	# T32: the weather's own haze ("haze" in moods.json) over the place's: worn twice it counts once, a cave with water of its own keeps it, and with the mood it goes
	var was_mood := wr.sky_mood; var haze := []; var sea_ := {"water": {"silt": 1.2, "clear": 6.0, "cdom": 0.02}, "rooms": [{"what": "a cave", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"silt": 1.8, "clear": 3.0, "cdom": 0.03}}]}
	var see := func() -> void: wr._take_level_water(); wr._set_haze(); haze.append([snappedf(wr.scat_k, 0.001), snappedf(wr.of_water("clear", 1.0), 0.001), snappedf(wr.cdom, 0.001)])
	WorldRoot.set_light(sea_, Transform3D.IDENTITY, level); WorldRoot.room_step(Vector3(40, LagoonWaterField.SURFACE_Y - 5.0, 0)); wr.sky_mood = {}; see.call()
	wr.sky_mood = {"haze": {"silt": 4.8, "clear": 0.5, "cdom": 0.02}}; see.call(); see.call()
	WorldRoot.room_step(Vector3(0, LagoonWaterField.SURFACE_Y - 5.0, 0)); see.call()
	WorldRoot.room_step(Vector3(40, LagoonWaterField.SURFACE_Y - 5.0, 0)); wr.sky_mood = {}; see.call(); wr.sky_mood = was_mood; wr._set_haze()
	_say("T32 the weather's haze: none, worn, worn again, in a cave of its own, gone: %s" % [haze], haze == [[1.2, 6.0, 0.02], [6.0, 3.0, 0.04], [6.0, 3.0, 0.04], [1.8, 3.0, 0.03], [1.2, 6.0, 0.02]])
	# T33: every ready set arrives whole: a setting the world trips over takes all after it along
	var short := []
	for f in DirAccess.get_files_at("res://world_dress/light"):
		if not f.ends_with(".json"): continue
		var w_: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/" + f)).get("water", {}); WorldRoot.set_level_water(w_, level)
		for k: String in w_: if not WorldRoot.level_water.has(k): short.append(f + " " + k)
	_say("T33 every ready light arrives whole, missing: %s" % [short], short.is_empty())
	# T31: how far the meter may open
	WorldRoot.set_light({"water": {"ev": -0.6}}, Transform3D.IDENTITY, level); WorldRoot.room_step(Vector3.ZERO); var opens := []; var day := wr._day_eye
	for q: Array in [[1.0, 5.0, 1.0], [0.1, 5.0, 1.0], [0.1, 5.0, 0.0], [0.1, 60.0, 1.0]]: wr.sky_seen = q[0]; wr._day_eye = q[2]; opens.append(snappedf(wr.meter_opens(q[1], 0.0), 0.01))
	WorldRoot.set_light({"water": {"ev": -0.6}, "rooms": [{"what": "a hall", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"ev": 0.9}}]}, Transform3D.IDENTITY, level); wr._day_eye = 1.0
	for x: float in [0.0, 30.0]: WorldRoot.room_step(Vector3(x, LagoonWaterField.SURFACE_Y - 5.0, 0)); opens.append(snappedf(wr.meter_opens(5.0, WorldRoot.room_ev()), 0.01))
	wr.sky_seen = 1.0; wr._day_eye = day; _say("T31 the meter opens: open sky, under a roof, there by night, there at 60 m, in a room that names its stops, outside it: %s" % [opens], opens == [0.0, WorldRoot.METER_UP, 0.0, 0.0, 1.5, 0.0])
	# T32: what a level adds in the finish counts as seen (the coral trees), but where the rooms name their stops those decide
	var fin := []; var fs := wr._film_share; wr._film_share = 1.0
	for lv: Dictionary in [{"water": {"ev": 0.0}}, {"water": {"ev": 0.0, "film_ev": 2.3}}, {"water": {"ev": 0.0, "film_ev": 2.3}, "rooms": [{"what": "a hall", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"ev": 0.9}}]}]: WorldRoot.set_light(lv, Transform3D.IDENTITY, level); fin.append(wr.meter_finish())
	wr._film_share = fs; _say("T32 the stops a level's finish adds count as seen, not beside rooms that name theirs: %s" % [fin], fin == [0.0, 2.3, 0.0])
	WorldRoot.set_light({"water": {"ev": -0.6}, "rooms": [{"what": "a hall", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"ev": 0.9}}]}, Transform3D.IDENTITY, level)
	# T33: the soft light in the shade goes with her eye, and does not wait for the next time the light is set
	wr.apply(LagoonWaterField.SURFACE_Y - 5.0); var ex0 := wr.exposure; var even := wr.env.ambient_light_energy / ex0; var off := 0.0
	for i in 40: wr.view_adapt(1.0, 0.1, 5.0); off = maxf(off, absf(wr.env.ambient_light_energy / wr.exposure / even - 1.0))
	_say("T33 her eye turned up closes to %.2f of its opening, and the shade's soft light with it (off by %.4f at most)" % [wr.exposure / ex0, off], wr.exposure < 0.9 * ex0 and off < 1e-3)
	# T34: a room of the day's light only
	WorldRoot.set_light({"water": {"silt": 1.0}, "rooms": [{"what": "a door", "at": [0, 0, -5], "r": 8, "edge": 5, "by_day": true, "water": {"silt": 2.0}}]}, Transform3D.IDENTITY, level); var silty := []; var was_h := wr.hours; var was_m := wr.sky_mood; wr.sky_mood = {}
	for h: float in [14.0, 1.0, 14.0]: wr.hours = h; wr.apply(LagoonWaterField.SURFACE_Y - 5.0); WorldRoot.room_step(Vector3(0, LagoonWaterField.SURFACE_Y - 5.0, 0)); silty.append(snappedf(WorldRoot.of_level("silt", 9.0), 0.01))
	wr.hours = was_h; wr.sky_mood = was_m; wr.apply(LagoonWaterField.SURFACE_Y - 5.0); _say("T34 a room of the day's light only, by day, at night, by day: %s" % [silty], silty[0] == 2.0 and silty[1] < 1.3 and silty[2] == 2.0)
	# T27: a swim at 3 m a second from the open into the hall and back, her eye on its own pace; then a leap, then the switch off
	var kept := WorldRoot.ROOM_EYE; var into := []; var hall := Vector3(0, LagoonWaterField.SURFACE_Y - 5.0, 0); var over := 0.0
	for pace: float in [2.5, 0.0]:
		WorldRoot.ROOM_EYE = pace; WorldRoot.set_light({"water": {"ev": -0.6}, "rooms": [{"what": "a hall", "at": [0, 0, -5], "r": 8, "edge": 5, "water": {"ev": 0.9}}]}, Transform3D.IDENTITY, level); WorldRoot.room_step(hall + Vector3(20, 0, 0)); wr.room_lag(0.1)
		var least := 0.0; var most_ := 0.0; var half := []
		for leg in 2:
			var from := WorldRoot._eye_at.x; var t := 0.0; var got := -1.0
			for i in 1800:
				var x := clampf(from + (-0.05 if leg == 0 else 0.05) * i, 0.0, 20.0); WorldRoot.room_step(hall + Vector3(x, 0, 0)); var owes := WorldRoot.room_lag(1.0 / 60.0); var e: float = WorldRoot.of_level("ev", 0.0) + owes
				least = minf(least, owes); most_ = maxf(most_, owes); over = maxf(over, maxf(e - 0.9, -0.6 - e))
				if x == (0.0 if leg == 0 else 20.0) and got < 0.0 and absf(owes) < 0.1: got = t
				t += 1.0 / 60.0
			half.append(snappedf(got, 0.1))
		into.append([snappedf(least, 0.01), snappedf(most_, 0.01), half])
	WorldRoot.ROOM_EYE = 2.5; WorldRoot.room_step(hall + Vector3(20, 0, 0)); WorldRoot.room_lag(9.0); var glow := [WorldRoot.room_dazzle()]; WorldRoot.room_step(hall); var leap := WorldRoot.room_lag(1.0 / 60.0); glow.append(WorldRoot.room_dazzle())
	for i in 134: WorldRoot.room_step(hall + Vector3(0.15 * i, 0, 0)); WorldRoot.room_lag(1.0 / 60.0)
	glow.append(WorldRoot.room_dazzle()); for i in 1200: WorldRoot.room_lag(1.0 / 60.0)
	glow.append(WorldRoot.room_dazzle()); WorldRoot.ROOM_EYE = 0.0; WorldRoot.room_lag(0.1); glow.append(WorldRoot.room_dazzle()); WorldRoot.ROOM_EYE = kept; var full := WorldRoot.ROOM_DAZZLE
	_say("T28 the light dazzles an eye still too open: outside, in the hall, just out of it, a while later, switch off: %s" % [glow.map(func(q: float) -> float: return snappedf(q, 0.001))], glow[0] < 0.001 and glow[1] < 0.001 and glow[2] > 0.3 * full and glow[2] <= full and glow[3] < 0.001 and glow[4] == 0.0)
	_say("T27 her eye takes time: into the hall at once (%.2f stops short), on the way out up to %.2f too open, settled after %s s; at once with the switch off %s; past neither end (%.3f); put there at once it is settled (%.2f)" % [into[0][0], into[0][1], into[0][2], into[1], over, leap],
		into[0][0] == 0.0 and into[0][1] > 0.5 and into[0][2][1] > into[0][2][0] and into[0][2][1] < 14.0 and into[1][0] == 0.0 and into[1][1] == 0.0 and over < 0.001 and leap == 0.0)
	WorldRoot.drop_level_water(level); wr.apply(-1.0)
	var without := []; var n := 0
	for f in DirAccess.get_files_at("res://look"):
		if f.get_extension() != "gdshader": continue
		var code := FileAccess.get_file_as_string("res://look/" + f)
		if not code.contains("ao_reef("): continue
		n += 1
		if not code.contains("ao_own("): without.append(f)
	_say("T7 %d surfaces take the reef's shade, without their own light: %s" % [n, without], n > 3 and without.is_empty())
	var az := []; wr.hours = 15.0
	for turn in [-1.0, 40.0, 70.0, -1.0]:
		if turn >= 0.0: SunMap.set_level({"turn": turn, "waves": 0.1}, Transform3D.IDENTITY, level)
		wr.apply(-1.0); az.append(rad_to_deg(atan2(wr._sun_w.z, wr._sun_w.x))); SunMap.drop_level(level)
	var moved := absf(wrapf(az[2] - az[1], -180.0, 180.0))
	_say("T8 the sun in the water stands at %.1f degrees, turned by 40 and 70: %.1f and %.1f (%.1f apart), after it %.1f" % [az[0], az[1], az[2], moved, az[3]], absf(moved - 30.0) < 0.5 and absf(az[3] - az[0]) < 0.01)
	_shade(level)
	_gaps()
	level.free(); quit(1 if bad else 0)

## ao_own's own lines, worked out here from the numbers that stand in its file
func _shade(level: Node) -> void:
	WorldRoot.set_light({"light": "calm_garden"}, Transform3D.IDENTITY, level)
	var deep := WorldRoot.of_level("shade_deep", 0.0); var size := CausticsMap.net_size()
	WorldRoot.drop_level_water(level)
	var code := FileAccess.get_file_as_string("res://look/reef_light.gdshaderinc")
	var m := RegEx.create_from_string("fall = mix\\(vec3\\(([\\d., ]+)\\), ([\\d.]+) - ([\\d.]+) \\* c / max").search(code)
	if m == null: _say("T10 ao_own's fall reads", false); return
	var still := m.get_string(1).split_floats(","); var hi := float(m.get_string(2)); var by := float(m.get_string(3))
	var pink := [0.55, 0.12, 0.16]; var sand := []; var coral := []
	for a: float in [1.0, 0.5, 0.2]:
		sand.append(range(3).map(func(i: int) -> float: return pow(a, still[i] * deep)))
		coral.append(range(3).map(func(i: int) -> float: return pow(a, (hi - by * pink[i] / 0.55) * deep) * pink[i]))
	var ok: bool = sand[0] == [1.0, 1.0, 1.0] and sand[2][0] < sand[1][0] and sand[1][0] < 0.5 and sand[1][2] > 1.3 * sand[1][0] and sand[1][0] > sand[1][1]
	ok = ok and coral[1][0] / coral[1][2] > coral[0][0] / coral[0][2] and coral[2][0] < 0.4 * coral[0][0]
	_say("T10 deep shade %.1f: half closed in, sand keeps %.2f %.2f %.2f of its light; a pink's red to blue %.1f open, %.1f in the gap. Net cells x%.2f, after the level x%.2f" % ([deep] + sand[1]
		+ [coral[0][0] / coral[0][2], coral[1][0] / coral[1][2], size, CausticsMap.net_size()]), ok and size < 1.0 and is_equal_approx(CausticsMap.net_size(), 1.0))

func _say(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what); if not ok: bad += 1

func _gaps() -> void:
	var code := FileAccess.get_file_as_string("res://look/sun_map.gdshader"); var C := []
	for m in RegEx.create_from_string("vec3\\((-?[\\d.]+), (-?[\\d.]+), (-?[\\d.]+)\\)").search_all(code.get_slice("const vec3 C[5]", 1).get_slice(";", 0)): C.append(Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3))))
	var e := RegEx.create_from_string("cloud_edge = vec2\\((-?[\\d.]+), (-?[\\d.]+)\\)").search(code)
	var own: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/calm_garden.json")) as Dictionary).sun.cloud_edge      # (the garden's crisper edge)
	if C.size() != 5 or e == null: _say("T11 the gaps' numbers read", false); return
	var plain := Vector2(float(e.get_string(1)), float(e.get_string(2))); var edge := [plain]
	var gap := func(x: float, y: float, t: float) -> float:
		var s := 0.0
		for c: Vector3 in C: s += cos(TAU * (c.x * x + c.y * y - c.z * t / 1000.0))
		return smoothstep(edge[0].x, edge[0].y, s / 5.0)
	for of: Vector2 in [plain, Vector2(own[0], own[1])]:      # (the garden's last: T12 goes on with it)
		edge[0] = of; var sum := 0.0; var wrap := 0.0
		for i in 120:
			for j in 120: sum += gap.call(i * 0.217, j * 0.193, 0.0)
			wrap = maxf(wrap, absf(gap.call(i * 0.31, 0.4, 0.0) - gap.call(i * 0.31, 0.4, 1000.0)))
		var mean := sum / 14400.0; var told := SunMap.gap_share(of)
		_say("T11 gaps of sun, edge %s: %.2f on the thing named, %.3f in the mean (told %.3f), %.4f apart where the clock wraps" % [of, gap.call(0.0, 0.0, 0.0), mean, told, wrap], gap.call(0.0, 0.0, 0.0) > 0.999 and absf(mean - told) < 0.03 and wrap < 1e-3)
	_say("T11 a level that does not ask keeps the shader's own edge %s" % plain, SunMap.GAP_EDGE == plain and plain == Vector2(-0.45, 0.35))
	# what the calm garden wants in the sun, each at its moment: [x right, y away, m over the sea, s of the sea's clock from, to]
	var g: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/profile.json")) as Dictionary).sun
	var m := float((JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/calm_garden.json")) as Dictionary).sun.cloud_m)
	var up := asin(0.67); var flat := tan(asin(cos(up) / 1.33)); var to := Vector2(-0.55, -0.50).normalized() * flat   # the sun there (turn 244), under water
	var enter := func(q: Array) -> Vector2: return Vector2(q[0], q[1]) - to * float(q[2])
	for q: Array in g.get("sun_on", []):
		var low := 1.0
		for t: float in [float(q[3]), float(q[4])]:
			var d: Vector2 = (enter.call(q) - enter.call(g.cloud_at)) / m; low = minf(low, gap.call(d.x, -d.y, t - float(g.cloud_t)))
		_say("T12 the garden's [%.1f, %.1f, %.1f] stands in a gap of sun from %.0f to %.0f s: %.2f" % (q + [low]), low > 0.65)
	for q: Array in g.get("sun_off", []):   # and what stands in the shade then, or the lit one is no star
		var high := 0.0
		for t: float in [float(q[3]), float(q[4])]:
			var d: Vector2 = (enter.call(q) - enter.call(g.cloud_at)) / m; high = maxf(high, gap.call(d.x, -d.y, t - float(g.cloud_t)))
		_say("T12 the garden's [%.1f, %.1f, %.1f] stands in soft shade from %.0f to %.0f s: %.2f" % (q + [high]), high < 0.5)
	# T15: a pool of sun falls on the thing it is aimed at
	var aim := [3.0, -2.0, -8.0]; SunMap.set_level({"places": [{"at": aim}]}, BlockoutLevel.light_frame(LagoonWaterField.SURFACE_Y), self)
	var a4: Vector4 = SunMap.level.at[0]; var off := Vector3(a4.x, a4.y, a4.z).distance_to(BlockoutLevel.world(aim, LagoonWaterField.SURFACE_Y))
	var bare := []
	for f: String in ["res://blockout/blockout_level.gd", "res://tools/blockout/place_keyframe.gd"]: if not FileAccess.get_file_as_string(f).contains("light_frame(") or FileAccess.get_file_as_string(f).contains("Transform3D(), "): bare.append(f)
	_say("T15 a pool of sun falls %.3f m from the thing it is aimed at, light given without the sea's height in: %s" % [off, bare], off < 0.001 and bare.is_empty()); SunMap.drop_level(self)
	# T14: the garden's warm places
	SunMap.set_level({"places": [{"at": [0, 0, -9]}, {"at": [0, 0, -9], "sunny": 1.0}]}, Transform3D.IDENTITY, self)
	_say("T14 a place keeps the shade off only if it says so: %s" % [SunMap.level.sunny], SunMap.level.sunny == [0.0, 1.0] and code.contains("max(gap(e) * (1.0 - shut), open)"))
	SunMap.drop_level(self)
	# T24: the tall fans within 8 m of where she starts have the sun from foot to tip at every moment (the least the slow lobes of a place's rim leave it is .77 of its r)
	var at0: Array = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/profile.json")).spawn.at; var least := 1.0; var fans := 0
	for q: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/scene.json")) as Dictionary).reef:
		if not String(q.file).contains("_fan_tall"): continue
		for f: Array in q.at:
			if Vector2(f[3] - at0[0], f[7] - at0[1]).length() > 8.0: continue
			fans += 1
			for up_m: float in [0.0, 1.0, 2.0]:
				var in_: Vector2 = enter.call([f[3], f[7], f[11] + up_m]); var open := 0.0
				for z: Dictionary in g.places: open = maxf(open, float(z.get("sunny", 0.0)) * (1.0 - smoothstep(0.35, 1.0, in_.distance_to(enter.call(z.at)) / (0.77 * float(z.r)))))
				least = minf(least, open)
	_say("T24 the %d tall fans at her start keep %.2f of their sun in the deepest drifting shade" % [fans, least], fans == 2 and least > 0.9)
	var base := float((JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/calm_garden.json")) as Dictionary).sun.base)
	for q: Dictionary in g.get("places", []).filter(func(q: Dictionary) -> bool: return float(q.get("sunny", 0.0)) >= 0.0): _say("T14 the garden's warm place at %s: %.1f x plain sun, over its %.1f" % [q.at, q.k, base], float(q.k) > base)
