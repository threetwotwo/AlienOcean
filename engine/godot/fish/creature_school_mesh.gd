## Creature school mesh 0.2.0 (r2 export: swim envelopes at three speeds): turns a creature maker export (res://assets/creatures/<species>/fish.glb, fish_LOD1.glb,
## fish_LOD2.glb; editor-imported) into one static ArrayMesh per LOD for a MultiMesh school, plus its swim extras.
## The maker's frame (extras.alien_ocean.swim.frame): metres, snout at the origin, facing glTF -X, y up, s = x / body_length.
## The school frame (same as the stand-in, fish/school_fish*.gdshader): one body length long, head toward +x, centred
## (x = 0.5 - s), y up; that is a turn of 180 deg about y (x -> -x, z -> -z) and a scale of 1 / body_length.
## Every MeshInstance3D surface is merged by material name (body, interior, cornea, eye, fins): at most five surfaces, so
## a school is a handful of draw calls a LOD. The skin is dropped (the swim wave runs in the vertex shader instead).
extends RefCounted

const LOD_FILES := ["fish.glb", "fish_LOD1.glb", "fish_LOD2.glb"]
## The near level (maker cage/near.py): the head's form as geometry, for a fish within an arm's length of the lens. It comes after the
## three others (meshes[3]) and only from an export that has it.
const EyeWays := preload("res://fish/eye_ways.gd")
const NEAR_FILE := "fish_near.glb"
const SHADER := preload("res://fish/creature_school.gdshader")
const BLEND_CUT := 0.25   # glTF BLEND fin webs: membrane ~0.5-0.75 kept solid, outline at 0 cut (export thread 11 Dec)

const ORGAN_LIGHT := 9.0                # DEFAULT: a light organ's own light, in exposed units (0.18 = middle grey, 1 = white, bloom from 4.5). The world is lit in nits: a bare 4 was 1/50 of what shows
const EYE_GAZE := 0.15                  # DEFAULT: how far a pupil slides (share of the iris disc; the style A iris is 0.12 wide round the pupil)

static func dir_of(species: String) -> String:
	return "res://assets/creatures/%s/" % species

static func available(species: String) -> bool:
	return species != "" and ResourceLoader.exists(dir_of(species) + LOD_FILES[0])

## The project's style (AoStyle.current(): style A unless AO_STYLE says otherwise) for the fish. A style's export is shipped beside the
## plain one as <species>_<style> (the maker's ao_style.py); the fallback look, an unknown or an unshipped style = the plain asset.
## (Until 22 Dec this read AO_STYLE itself, so with the variable unset the game drew the plain trevally although style A is the default.)
const STYLES := ["nemo", "abzu"]
static func style() -> String:
	var s := AoStyle.current()
	return s if s in STYLES else ""

## The asset folder a school loads for a species: the project style's export when it is shipped, else its own.
static func styled_id(species: String) -> String:
	var s := style()
	if s != "" and available(species + "_" + s): return species + "_" + s
	return species

## Each style's light model per export material (after the export's own values, so these win). Round 2 (Gary 14:48Z: "they must not
## look like the same game"):
##   abzu: the water's light from above as one flat field on the whole body (cl_flat: no sand bounce from below, which lit the
##     bellies cream) at 0.6 (cl_amb: at 1 it burnt the flank's blue to white); the sun in two bands (cl_bands, shade band cl_shade);
##     no specular, no normal map (flat painted fields, H6/H7); the light net soft and faint (caustic_strength 0.3); no screen AO on
##     the fill (cl_sao 0: the shade is the band) and no received sun shadow in the lit band (cl_shadow 0: fish-under-fish penumbra
##     is per-pixel noise in a still; round 2c showed it as a blue speckle over the flanks).
const _ABZU_BODY := {"cl_bands": 1.0, "cl_flat": 0.9, "cl_shade": 0.3, "specular_amt": 0.0, "use_normal_tex": 0.0, "caustic_strength": 0.3, "cl_sao": 0.0, "cl_amb": 0.6, "cl_shadow": 0.0}
##   nemo (style A, refined 12 Dec after Gary's pick). ROOT CAUSE of the cream / white bellies: Godot's GI lit the fish from below
##     with the real sunlit sand, unveiled (the art light's neutral loss), SSIL added the neighbouring cream fish, and its GI
##     reflection mirrored the same sand; a metal took f0 = ALBEDO, which carries the fill ratio (> 1 shallow: clipped white). Every
##     VIEW of that sand passes the water's blue-green loss, so the fish read warmer than the floor under them. Fix, in the light
##     model: cl_own_fill (the fill from the water model alone, as the seabed's emission path; Godot's GI / SSIL / reflection see
##     nothing), cl_veil_bounce (the bounce from below = the sand as seen through the water, the view's own model), silver (the
##     metal map drawn as a dielectric + the mirror's reflection of the water along the platelet-reflected ray: the flank and belly
##     mirror the level water, Denton's camouflage; melanophores mask it on specks and back). Restrained sheen: the sun's highlight
##     takes half the mirror's f0 (silver_sun) on 0.6 x the export's roughness, a faint film tint on the mirror only (irid 0.12),
##     screen AO at 0.4 (its still noise read as grain). Fins: the water behind shows through the membrane's see-through (fin_see).
##   Round A2 (blind Fable A1, school 5.2: "tail-root speckle, plastic white highlights"; fish C5px 1.68 x target, now 1.09):
##     the received sun shadow keeps 0.25 of its depth (cl_shadow: the soft filter's per-pixel penumbra noise where fish shade
##     fish was the speckle); no rim (cl_rim 0: its white line on every silhouette and fin edge was the plastic streak along the
##     back; H6, no other class has one); the sun's lobe on roughness >= 0.38 (cl_spec_rough_min: a clipped white oval on the
##     back before); the fin film reads the membrane's alpha, not the outline's coverage (fin_see_alpha_min 0.62: a dark far-water
##     rim round every fin in the 32 px atlas and its mips), at 1.2 x (translucent blue, not navy).
##   Round A3 (school camera at 7.3 m, fish 30-60 px long: LC4 fish C5px 2.62 x; one-term-off renders: the silver mirror 0.49 of the
##     2.75 x, the coat's maps under 2 px 0.23 + 0.21, the fins 0.10-0.20, the dielectric's grazing rim 0.11, the sun lobe 0.08; the
##     fish's own shape and light with all of them off 1.05 x): what a small fish can't hold is prefiltered by its footprint. px_aa:
##     specular AA (the normal's spread in the pixel as roughness, Godot's limiter kernel, which our light() bypasses; the grazing
##     Fresnel capped by it); mirror_aa: the mirror normal loses its vertical part where it turns faster than a pixel (the keel's
##     white sunlit-sand line); px_small: per fish, by its rendered length (240 -> 80 px), the level-water mirror sheet, no grazing
##     rims, a broad soft sun highlight, +2 mips on the coat, and on the fins twice the see-through (px_small_see: a film under a pixel is
##     mostly what is behind it; fins lit as the body instead were worse, 1.92 x); tex_bias 1: the coat's maps a mip softer once
##     minified. Fins: the light through the membrane reads the membrane's alpha, not the cut edge's coverage. 2.75 -> 1.50 x.
##   Round A4 (blind A19: A3 won, but "flatter, darker, weak silver and belly lift"): A3's flat mirror sheet left a small fish's silver
##     belly mirroring only the level water (the frame's darkest band) on 0.15 diffuse. belly_lift 0.4: the belly's soft share of
##     the water model's own light around its facing (downwelling x up + the sand's veiled bounce x (1 - up)), rising toward the
##     belly, coat mask/colour at body scale, off the outline, veiled again by the water to the eye (far fish stay calm); the lower
##     fins take a share (belly_fin 0.35: alone, the dark pectorals over the lifted flank cost the pixel energy the lift saved).
##     School view (MSAA off): belly band +1.3 L* (38 % of A2 - A3; 14 % on A2's hard keel/edge pixels), fish C5px 1.62 -> 1.60 x.
##   Round A5 (blind A22: "still a near-monochrome teal silhouette"): per fish on screen belly - back was 4.1 L*. The mirror shows the
##     level water (= the water behind the fish) and the downwelling lights the dark back from above, so back and mirror met a few L*
##     apart; tilting the platelets, a per-fish sheet or a stronger belly lift moved the belly little and cost much pixel energy. The
##     countershade is the back: cs_back_dark 0.75 (the dorsal coat's diffuse x 0.25 where the skin faces up). A few fish catch the
##     sun: cs_flash 1 (each fish's own side, with its bank / lean / pitch / heading, mirroring the sun's beam toward the eye).
##   Round A6a (A26 critics: "pin-sharp highlights", glints "soft-edged, capped below white, fading with distance"): glint_cap 2 (the
##     flash under 2 x the downwelling on an up-facing white, veiled by the water to the eye, x (1 - 0.7 small)), onset cos 0.3-0.62.
##     School view: fish L* max 79 -> 59, C5px 1.74 -> 1.60 x.
##   Round A6b (A26 critics: "a broad soft pale flank on every fish: dark back, light silver side, pale belly; the coat a step lighter
##     toward silver-mint"): mir_spread 0.5 (the flank's platelet scatter: the side's own share of the water's light, at body scale),
##     flank_mint 0.5 (that share leans to silver-mint).
##   mark_bias (23 Dec): the coat's COLOUR takes one mip when the fish is small and none before; the three mips of A3 stay on the mirror's maps, whose
##     glitter they were made against. On the colour too they washed the trevally's spots, the snapper's stripes and every eye into one grey at
##     school distance (made vs drawn A6 0.55, A7 0.32, nightly 22 Dec).
##   skin_deep (24 Dec, garden judges three rounds running: "snapper's edge cut out"): a fish's colour deepens where its skin turns away from the eye, because the
##     pigment lies over pale flesh and is looked through at a slant there. On 11 photos of living snappers the skin just inside the outline is 8 to 21 L* darker than
##     8 % of the length further in along the back, and 7 (median) darker than 3 % further in along the belly; ours was 5 darker and 3 LIGHTER: as bright at its edge as
##     anywhere, a paper cut-out. Off on a small fish (cl_small): there the whole flank is one or two pixels' worth of edge.
##   silver (2 Jan, Gary: "10/10 silver fish"): a mirror that only shows the water beside it is the camouflage it is in life, and read as cream paint. What the eye calls silver is the light from above, through the
##     bright window the surface leaves over every fish, thrown back by plates that lean: each scale by its own lean, the scales on one block of muscle by nearly the same one (maker coat/skin.py lean_together), a bare cheek as soft foil (silver_shine, shine_shape).
##     silver 2 = twice the mirror the map holds; silver_gain, silver_grey: what the mirror shows is darker and greyer than the water, so that the bright plates stand on something.
##     Some metres off the scales' own leans are gone from the map, and with them the dark between the flashes: the back stood 11 lighter there than at arm's length (L of Lab). So that fish's mirror is dimmer (silver_gain)
##     and its shine as wide as the scales lean (shine_spread); the near level has its own values (_NEAR).
const SKIN_DEEP := 0.2
##   SMALL_THING (1 Jan 2027, Gary: "fish looks pasted"): the water takes a fish's colour as it takes a small thing's, not a wall's (look/creature_light cl_small_thing). Comes in with distance; the first metres stay clear.
const SMALL_THING := 2.4      # ART, by the same photo: 1 = what water's scattering alone takes
const _NEMO_BODY := {"cl_small_thing": SMALL_THING, "cl_f0": 0.012, "roughness": 0.6, "silver": 2.0, "silver_gain": 0.25, "silver_diffuse": 0.06, "silver_grey": 0.85, "silver_shine": 0.5, "shine_shape": Vector4(0.16, 1.2, -1.3, 0.3), "shine_wide": 1.1, "shine_spread": 0.08, "platelet": 0.75, "cl_veil_bounce": 1.0, "cl_own_fill": 1.0, "irid": 0.12, "irid_flank": 1.0, "cl_rim": 0.0, "specular_amt": 0.5, "cl_sao": 0.4, "cl_shadow": 0.25, "cl_spec_rough_min": 0.38,
	"px_aa": 1.0, "mirror_aa": 1.0, "tex_bias": 1.0, "px_small": 1.0, "px_small_bias": 2.0, "mark_bias": 1.0, "belly_lift": 0.4, "cs_back_dark": 0.75, "cs_flash": 1.0,
	"glint_cap": 2.0, "cs_flash_cos": Vector2(0.3, 0.62), "mir_spread": 0.0, "flank_mint": 0.0, "mirror_neutral": 1.0, "mirror_lobe": 0.3, "mirror_lobe_small": 0.0, "far_only": 0.65, "cl_env_tir": 1.0, "skin_deep": SKIN_DEEP, "under_shade": 1.0, "pale_fill": 1.0}
const _NEMO_FINS := {"cl_small_thing": SMALL_THING, "cl_f0": 0.012, "cl_veil_bounce": 1.0, "cl_own_fill": 1.0, "cl_spec_own": 0.3, "fin_see": 1.2, "fin_see_alpha_min": 0.62, "cl_rim": 0.0, "specular_amt": 0.3, "cl_sao": 0.4, "cl_shadow": 0.25,
	"px_aa": 1.0, "px_small": 1.0, "px_small_bias": 0.0, "px_small_see": 1.0, "belly_lift": 0.4, "belly_fin": 0.35, "fin_flank": 0.5, "fin_over": 0.85, "fin_edge": 0.16, "far_only": 1.0, "mirror_neutral": 1.0}
##   The skin runs out on to a fin's foot (maker maps.join_coat, fin_orm.png: metal and gloss there, none on the web), so the foot has the body's mirror.
const _FOOT := ["skin_deep", "under_shade", "pale_fill", "silver", "silver_gain", "silver_diffuse", "silver_grey", "silver_shine", "shine_shape", "shine_wide", "shine_spread", "platelet", "mirror_aa", "mirror_lobe", "mirror_lobe_small", "irid", "irid_flank"]     # (not cl_env_tir: the web's see-through reads the same water)
##   At arm's length (22 Dec): the lift and the dark back were tuned on a fish of 30-60 px; they go as the fish fills the view (far_only). The silver's softness stays (2 Jan): platelets
##     scatter as widely near as far. As one sharp mirror each leaning scale showed either the sand or the open water, and where the two meet a trevally's side flaked like old paint. The near level (maker cage/near.py) adds its folds' occlusion (near_orm's red), its maps
##     at full sharpness and a tighter sun highlight: wet skin.
const _NEAR := {"use_ao_tex": 1.0, "tex_bias": 0.0, "belly_lift": 0.0, "cl_spec_rough_min": 0.3, "relief_fill": 1.0, "mucus": 1.0, "scale_mirror": 0.5, "silver_gain": 0.35, "silver_shine": 1.0, "shine_shape": Vector4(0.14, 1.0, -1.3, 0.3), "shine_wide": 1.05, "shine_spread": 0.0,
	# (24 Dec) the wet film's broad light on the shoulder (look/creature_light cl_sheen: a third as bright as white paper in the sun; none on the fins: each ray's own muscle in a fin's foot took it as a bead), and the whole of the sun's shadow: the breast fin
	#   lifts off the flank by the shade it throws there. cl_shadow 0.25 is for a dense school, where the soft edge of fish over fish is noise.
	"cl_sheen": 0.3, "cl_shadow": 1.0}
##   A pigment coat (22 Dec, maker ao_style.own_colours): the dark back that sets a silver fish off from its own mirror, and the sun flashing on
##     that mirror, belong to the mirror. On the yellow snapper the first drew its back brown.
const _PIGMENT := {"cs_back_dark": 0.15, "cs_flash": 0.0, "mirror_lobe": 0.0, "mirror_lobe_small": 0.0, "cl_veil_bounce": 0.35, "mark_bias": 0.0}
##     Its marks are drawn as fine as the pixels hold (mark_bias 0, 26 Dec): the extra mip was taken against the specks that glitter on a mirror; on a convict surgeonfish of
##     40 px it left two texels from bar to bar, and the bars were gone.
##     The sand's warm bounce reaches its pale belly mostly as it is (cl_veil_bounce 0.35): the full veil was made against a mirror belly reading cream, and
##     on a white-bellied yellow fish it was the garden judges' "grey-blue and lifeless" (23 Dec).
##     Its fins are pigment too: no share of a silver flank's light on the fins over it, less of the water behind through the web.
const _PIGMENT_FINS := {"fin_flank": 0.0, "belly_fin": 0.0, "belly_lift": 0.0, "fin_see": 0.4, "px_small_see": 0.3, "cl_veil_bounce": 0.35}
##   Fins that are thin skin between solid rays (24 Dec): only for exports whose map says how thin (alien_ocean.backlight.web). An older map is 91 % solid all over and keeps the look it had.
const _THIN_FINS := {"fin_solid": 0.25, "membrane": 4.0, "fin_fill": 2.0}
const _THIN_PIGMENT_FINS := {"fin_see": 0.3, "fin_hue": 1.0}
const STYLE_LOOK := {
	"abzu": {"body": _ABZU_BODY, "body_near": _ABZU_BODY, "body_far": _ABZU_BODY, "fins": _ABZU_BODY, "fins_far": _ABZU_BODY},
	"nemo": {"body": _NEMO_BODY, "body_near": _NEMO_BODY, "body_far": _NEMO_BODY, "fins": _NEMO_FINS, "fins_far": _NEMO_FINS,
		# the lining starts as skin at every rim (maker blender/interior.py): lit by another fill than the skin beside it, the shut gill cover's hairline came out as a row of navy dots
		"interior": {"cl_own_fill": 1.0, "cl_veil_bounce": 0.35, "cl_f0": 0.012, "cl_sao": 0.4, "cl_spec_own": 0.0, "enclosed": 1.0},
		# the eye takes the water's light as the skin round it does (24 Dec): through Godot's ambient its iris stood brighter than the white ring beside it in the calm garden's sun
		"eye": {"roughness": 0.06, "specular_amt": 1.0, "cl_veil_bounce": 1.0, "cl_own_fill": 1.0}, "cornea": {"roughness": 0.03, "specular_amt": 1.0, "cl_veil_bounce": 1.0, "cl_own_fill": 1.0}},
}

## The style an export was drawn in (material extras alien_ocean.style, maker ao_style.py; key "coat": "pigment" = a fish that is no mirror), "" for today's exports.
static func _style_extras(src: Material, key := "style") -> String:
	if src == null or not src.has_meta("extras"): return ""
	var x = src.get_meta("extras")
	if typeof(x) != TYPE_DICTIONARY or not x.has("alien_ocean") or typeof(x.alien_ocean) != TYPE_DICTIONARY: return ""
	return String(x.alien_ocean.get(key, ""))

## How much of the wet film a species wears close by (record paint.ground.wet, 0 .. 1): 1 for a fish whose record says nothing, little for the velvet skin of a surgeonfish.
static func wet(src: Material) -> float:
	var x = src.get_meta("extras") if src != null and src.has_meta("extras") else null
	return clampf(float(x.alien_ocean.get("wet", 1.0)), 0.0, 1.0) if x is Dictionary and x.get("alien_ocean") is Dictionary else 1.0

static func _all(n: Node) -> Array:
	var a := [n]
	for c in n.get_children(): a += _all(c)
	return a

## The materials an export came with are only read, but Godot has begun to build their programs, and a material let go waits for its own to be done: 1 s for each file, and the next file began the same ones
## anew. So they stay until the place has loaded (27 Dec 2026: 3.1 s for a snapper, .4 to 2 since).
static var _held := []
static func _hold(mat: Material) -> void:
	var t := Engine.get_main_loop() as SceneTree
	if _held.is_empty() and t != null: t.create_timer(20.0).timeout.connect(func() -> void: _held.clear())
	_held.append(mat)

static func _name_of(mat: Material) -> String: return String(mat.resource_name) if mat and mat.resource_name != "" else "surf"

## An export's points by material name, in the maker's frame, and how long the fish is
static func _gather(sc: Node, swim: Dictionary) -> Dictionary:
	var bl: float = float(swim.get("body_length_m", 0.0))
	var groups := {}    # material name -> {v, n, t, uv, idx, src}
	for nd in _all(sc):
		if not nd is MeshInstance3D: continue
		var m: Mesh = nd.mesh
		if bl <= 0.0 and String(nd.name).begins_with("body"): bl = m.get_aabb().size.x
		for si in m.get_surface_count():
			var mat: Material = m.surface_get_material(si)
			var key := _name_of(mat)
			if not groups.has(key):
				groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(),
					"uv": PackedVector2Array(), "idx": PackedInt32Array(), "col": PackedColorArray(), "c0": PackedByteArray(), "c1": PackedByteArray(), "c2": PackedByteArray(), "c3": PackedByteArray()}
			var g: Dictionary = groups[key]
			var arr := m.surface_get_arrays(si)
			var base: int = g.v.size()
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var ts = arr[Mesh.ARRAY_TANGENT]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			var cs = arr[Mesh.ARRAY_COLOR]   # G = 1 - a back or belly fin's share of the body's sway (maker rig.median_sway)
			_head_weights(nd, arr, g.c0, g.c1); if key.begins_with("fins"): _fan_weights(nd, arr, g.c2); _fold_weights(nd, arr, g.c3, swim.get("fin_fold", {}), bl)
			var xf: Transform3D = nd.transform
			for k in vs.size():
				var p: Vector3 = xf * vs[k]
				g.v.append(p)
				g.n.append((xf.basis * ns[k]).normalized() if ns != null else Vector3.UP)
				g.uv.append(uvs[k] if uvs != null else Vector2.ZERO)
				g.col.append(cs[k] if cs != null and cs.size() > k else Color.WHITE)
				if ts != null and ts.size() >= 4 * (k + 1):
					g.t.append_array(PackedFloat32Array([ts[4 * k], ts[4 * k + 1], ts[4 * k + 2], ts[4 * k + 3]]))
				else:
					g.t.append_array(PackedFloat32Array([1, 0, 0, 1]))
			if m.get_blend_shape_count() >= 2 * MOUTH_SHAPES: _mouth_shapes(m, si, vs, xf, g)
			var ids = arr[Mesh.ARRAY_INDEX]
			if ids == null:
				for k in vs.size(): g.idx.append(base + k)
			else:
				for q in ids: g.idx.append(base + q)
	return {"bl": bl, "groups": groups}

## {meshes: [ArrayMesh x3, and the near level when the export has one], swim: Dictionary, bl_m: float} or {} when the species has no export.
static func load_species(species: String, look := {}) -> Dictionary:
	if not available(species): return {}
	var out := {"meshes": [], "swim": {}, "bl_m": 0.0}; var flank := []; var flank0 := []; var belly := PackedVector3Array(); var sink := {}
	var mats := {}          # material name -> ShaderMaterial (shared by the three LODs; the near level's fins have their own)
	for li in (4 if ResourceLoader.exists(dir_of(species) + NEAR_FILE) else 3):
		var path: String = dir_of(species) + (NEAR_FILE if li == 3 else LOD_FILES[li])
		if not ResourceLoader.exists(path): path = dir_of(species) + LOD_FILES[0]
		var sc: Node = (load(path) as PackedScene).instantiate()
		if li == 0:
			var rig := sc.get_node_or_null("rig")
			if rig and rig.has_meta("extras"):
				var ex = rig.get_meta("extras")
				if ex is Dictionary and ex.has("alien_ocean"): out.swim = ex.alien_ocean.get("swim", {}); out.swim.eye_ways = EyeWays.of(species)
		# (the points are put together once and kept on disk: a snapper's took 2 s at every start. What it wears is asked anew each time)
		var got: Dictionary = Kept.thing("fish %s" % path, [path, dir_of(species) + LOD_FILES[0], "res://fish/creature_school_mesh.gd"], _gather.bind(sc, out.swim)); var bl: float = got.bl; var groups: Dictionary = got.groups
		for nd in _all(sc).filter(func(q): return q is MeshInstance3D):
			for si in nd.mesh.get_surface_count():
				var mat: Material = nd.mesh.surface_get_material(si); var g: Dictionary = groups[_name_of(mat)]
				if not g.has("src"): g.src = mat
				_hold(mat)
		var hinge := Vector3.INF      # of the left belly fin, as its bone says it
		if li == 0: for sk: Skeleton3D in sc.find_children("*", "Skeleton3D", true, false): var b := sk.find_bone("fin_pelvic_L_root"); if b >= 0: hinge = sk.get_bone_global_rest(b).origin
		sc.free()
		if bl <= 0.0: return {}
		out.bl_m = bl
		var corner := mouth_corner(groups.values(), bl); var lip_wide := mouth_wide(groups.values(), bl); var lip_front := mouth_front(groups.keys().filter(func(k): return String(k).begins_with("body")).map(func(k): return groups[k]), bl, corner); var eye := eye_disc(groups.eye, bl) if groups.has("eye") else Vector3.ZERO; var seat := []; var soft := 0.0; var am := ArrayMesh.new(); var strokes = out.swim.get("rig", {}).get("fan_strokes")
		for key in groups:
			var g: Dictionary = groups[key]
			var v2: PackedVector3Array = Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, -1.0) / bl), Vector3(0.5, 0, 0)) * g.v       # 180 deg about y, one body length, centred
			var n2: PackedVector3Array = Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, -1.0)), Vector3.ZERO) * g.n
			var t4: PackedVector4Array = g.t.to_byte_array().to_vector4_array()
			for k in t4.size(): t4[k] *= Vector4(-1, 1, -1, 1)       # a proper turn keeps the bitangent sign
			var t2 := t4.to_byte_array().to_float32_array()
			var arr2 := []; arr2.resize(Mesh.ARRAY_MAX)
			arr2[Mesh.ARRAY_VERTEX] = v2; arr2[Mesh.ARRAY_NORMAL] = n2; arr2[Mesh.ARRAY_TANGENT] = t2
			arr2[Mesh.ARRAY_TEX_UV] = g.uv; arr2[Mesh.ARRAY_INDEX] = g.idx
			# the sway channel is read on the fins alone, and only from an export that says it carries it (far models before it
			# left COLOR_0 at 0 on their eye discs and caps, which would read as a full share)
			if key.begins_with("fins") and out.swim.get("rig", {}).get("median_sway") is Dictionary: arr2[Mesh.ARRAY_COLOR] = g.col
			# how tightly the skin turns, read by the maker over the skin itself (cage/near.py film_tight): the wet film's clean line lies there
			var tight: bool = key.begins_with("body") and _style_extras(g.src) != "" and g.src.get_meta("extras").alien_ocean.has("film_tight")
			if tight:
				var u2 := PackedVector2Array(); u2.resize(v2.size())
				for k in u2.size(): u2[k].x = 1.0 - g.col[k].a
				arr2[Mesh.ARRAY_TEX_UV2] = u2
			var lip_in = g.src.get_meta("extras").alien_ocean.get("lip_in") if key.begins_with("body") and _style_extras(g.src) != "" else null      # (how far the skin inside the lips has gone over into the mouth's own tissue, and that tissue's colour)
			if lip_in is Array: arr2[Mesh.ARRAY_COLOR] = g.col
			if key == "eye": _dome_frame(g.src, v2, n2, t2); arr2[Mesh.ARRAY_NORMAL] = n2; arr2[Mesh.ARRAY_TANGENT] = t2
			var fmt := 0
			if out.swim.has("head_motion"):
				if corner != Vector2.ZERO and key != "eye": mouth_weights(v2, g.c1, corner, eye)
				arr2[Mesh.ARRAY_CUSTOM0] = g.c0; arr2[Mesh.ARRAY_CUSTOM1] = g.c1
				fmt = (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
				if g.c2.size() == g.c0.size() and strokes is Dictionary and not strokes.is_empty(): arr2[Mesh.ARRAY_CUSTOM2] = g.c2; fmt |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
				if key.begins_with("fins") and out.swim.has("fin_fold"): arr2[Mesh.ARRAY_CUSTOM3] = g.c3; fmt |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2, [], {}, fmt)
			# the near level's fins bring their own map, as fine as its skin (maker export_glb, fin_near_*). Under the shared name they were drawn with the school's
			# 200-400 px atlas from the day that map was made (23 Dec): smeared rays, and the skin's scales on the fins' roots never seen in the game
			# ... and so does the inside of its mouth (maker interior.near_lining, 28 Dec): the same trap, a lining drawn all black with the plain mouth's map
			var mk: String = key + "@near" if li == 3 and (key.begins_with("fins") or key == "interior") else key
			if not mats.has(mk): mats[mk] = _material(g.src, out.swim, look, dir_of(species)); head_uniforms(mats[mk], out.swim, bl); if corner != Vector2.ZERO: mats[mk].set_shader_parameter("mouth_mood", MOUTH_MOOD * (0.5 - corner.x)); mats[mk].set_shader_parameter("lip_wide", lip_wide); mats[mk].set_shader_parameter("lip_line", Vector4(corner.x, corner.y, lip_front.x, lip_front.y))
			if tight: mats[mk].set_shader_parameter("film_tight", 1.0)
			if g.has("mouth"): mats[mk].set_shader_parameter("mouth_tex", mouth_picture(g, bl)); mats[mk].set_shader_parameter("mouth_on", 1.0)
			if lip_in is Array: mats[mk].set_shader_parameter("lip_rose", Vector4(lip_in[0], lip_in[1], lip_in[2], 1.0))
			if key == "fins" and arr2[Mesh.ARRAY_COLOR] != null and _style_extras(g.src) == "nemo": flesh_uniforms(mats[mk], g.src, li == 3)
			if key == "fins" and li == 3 and _style_extras(g.src) == "nemo" and g.src.get_meta("extras").alien_ocean.get("backlight", {}).has("web"): mats[mk].set_shader_parameter("fin_clear", 1.0)
			if key.begins_with("body") and out.swim.get("head_motion", {}).has("cheek"):
				var ck: Dictionary = out.swim.head_motion.cheek; mats[mk].set_shader_parameter("cheek_at", Vector4(0.5 - ck.at_m[0] / bl, ck.at_m[1] / bl, ck.radii_m[0] / bl, ck.radii_m[1] / bl)); mats[mk].set_shader_parameter("cheek_swell", ck.swell_m / bl)
			if out.swim.has("head_motion") and mats[mk].get_shader_parameter("who_on") == null: who_uniforms(mats[mk], g.src)
			if strokes is Dictionary and key.begins_with("fins") and out.swim.has("head_motion"): fan_uniforms(mats[mk], strokes, out.swim.has("row_U_BLps"))
			if key.begins_with("fins") and out.swim.has("head_motion") and out.swim.has("fin_fold"): mats[mk].set_shader_parameter("fold_on", 1.0); mats[mk].set_shader_parameter("tail_flex", tail_give(v2, g.c3))
			if key == "eye" and out.swim.has("head_motion"): mats[mk].set_shader_parameter("eye_gaze", EYE_GAZE)
			am.surface_set_material(am.get_surface_count() - 1, mats[mk])
			if key == "eye" and li == 3: seat = _seat(g.src, v2, g.uv); soft = float(_dome(g.src).has("socket_ring"))
			if key == "body" and li == 0: flank0 = [v2, g.uv]
			if key == "body_near":
				flank = [v2, g.uv]; var end := 0.5
				for p in v2: end = minf(end, p.x)
				mats[mk].set_shader_parameter("cl_sheen_end", end)
		if seat.size() == 3 and mats.has("body_near") and out.swim.has("head_motion"):
			for mk: String in ["body_near", "eye"]:      # (the ball and the skin round it by one field)
				for q in 3: mats[mk].set_shader_parameter(["seat_eye", "seat_axis", "seat_oval"][q], seat[q])
				mats[mk].set_shader_parameter("seat_soft", soft)
				mats[mk].set_shader_parameter("seat_free", 1.0 + EyeWays.FREER * float(out.swim.eye_ways.apart))
		if hinge != Vector3.INF and groups.has("fins") and groups.has("body") and groups.fins.c2.size() > 0: belly = Kept.thing("belly fins %s" % path, [path, "res://fish/creature_school_mesh.gd"], belly_fins.bind(groups.fins, groups.body, bl, hinge)); out.swim["belly_fold"] = belly[3].x if belly.size() == 4 else 0.0
		if belly.size() == 4: for key: String in groups.keys().filter(func(k): return String(k).begins_with("fins")):
			var bodies: Array = groups.keys().filter(func(k): return String(k).begins_with("body")); var mk: String = key + "@near" if li == 3 else key
			if not bodies.is_empty(): sink[mk] = maxf(sink.get(mk, 0.0), Kept.thing("belly sink %s %s" % [path, key], [path, dir_of(species) + LOD_FILES[0], "res://fish/creature_school_mesh.gd"], belly_sink.bind(groups[key], groups[bodies[0]], bl, belly)))
		out.meshes.append(am)
	if belly.size() == 4 and out.swim.has("head_motion"): for mk in mats: if String(mk).begins_with("fins"): belly_uniforms(mats[mk], PackedVector3Array([belly[0], belly[1], belly[2], Vector3(belly[3].x, belly[3].y, sink.get(mk, 0.0))]))
	side_fins_clear(out.meshes, mats, species)
	for p in [["fins", "body"], ["fins@near", "body_near"]]:
		if mats.has(p[0]) and mats.has(p[1]) and mats[p[0]].get_shader_parameter("fin_flesh") != null: flesh_like(mats[p[0]], mats[p[1]])
	far_eye(out.meshes, mats)
	# (2 Jan 2027: the level after the near one too, when its side fins are clear. Without it a school's side fins were white blades on their own dark flanks)
	if flank0.size() == 2 and mats.has("fins") and mats.has("body") and float(mats.fins.get_shader_parameter("side_clear") if mats.fins.get_shader_parameter("side_clear") != null else 0.0) > 0.5 and float(mats.fins.get_shader_parameter("fin_solid") if mats.fins.get_shader_parameter("fin_solid") != null else 1.0) < 1.0: flank_uniforms(mats.fins, mats.body, flank0[0], flank0[1]); mats.fins.set_shader_parameter("fin_clear", 1.0)
	if flank.size() == 2 and mats.has("fins@near") and float(mats["fins@near"].get_shader_parameter("fin_solid") if mats["fins@near"].get_shader_parameter("fin_solid") != null else 1.0) < 1.0: flank_uniforms(mats["fins@near"], mats["body_near"], flank[0], flank[1])
	if mats.has("fins@near") and mats["fins@near"].get_shader_parameter("fin_see") != null and float(mats["fins@near"].get_shader_parameter("fin_see")) > 0.0: through_material(mats["fins@near"], float(out.bl_m))
	return out

## Where the eye sits (creature_school.gdshader seat_pose): the z-side eye's middle and rim radius, its axis, how far its rim is from a circle; [] = an eye without a dome.
static func _seat(src: Material, v: PackedVector3Array, uv: PackedVector2Array) -> Array:
	var d := _dome(src); if d.is_empty(): return []
	var far := 0.0; var mid := Vector3.ZERO; var r := 0.0
	for k in v.size(): if v[k].z > 0.0: far = maxf(far, uv[k].distance_to(Vector2(0.5, 0.5)))
	var rim := PackedVector3Array()
	for k in v.size(): if v[k].z > 0.0 and uv[k].distance_to(Vector2(0.5, 0.5)) > 0.985 * far: rim.append(v[k])
	for p in rim: mid += p / rim.size()
	for p in rim: r += p.distance_to(mid) / rim.size()
	# (that ring is the dome's foot, tucked under the skin at 1 / rim_uv of the rim: back to the rim itself, in and up along the ball)
	var ax := Vector3(-float(d.axis_gltf[0]), float(d.axis_gltf[1]), absf(float(d.axis_gltf[2]))).normalized(); var h := float(d.rise); var rs := (1.0 + h * h) / (2.0 * h); var ft := 1.0 / float(d.rim_uv)
	ax = _across(rim, mid, ax)
	r /= ft; var top := 0.0
	for p in rim: top = maxf(top, (p - mid).dot(ax))      # (... and on its highest point)
	mid += ax * top + ax * r * ((rs - h) - sqrt(maxf(rs * rs - ft * ft, 0.0)))
	var up := (Vector3.UP - ax * ax.y).normalized(); var fw := up.cross(ax); fw *= -1.0 if fw.x < 0.0 else 1.0; var oval := Vector2.ZERO
	for p in rim: var q := Vector2((p - mid).dot(fw), (p - mid).dot(up)); oval += 2.0 * (q.length() / (r * ft) - 1.0) * Vector2(cos(2.0 * q.angle()), sin(2.0 * q.angle())) / rim.size()
	return [Vector4(mid.x, mid.y, mid.z, r), ax, oval]

## The way out of the plane that lies best through a ring of points round `mid`, near `ax`: the eye's frame lies on its rim as built. The eye's own aim is not that way on a head
## that swells fast behind the eye (a sergeant major's rim stands 5 % of the eye's radius over the aim's plane there).
static func _across(ring: PackedVector3Array, mid: Vector3, ax: Vector3) -> Vector3:
	var up := (Vector3.UP - ax * ax.y).normalized(); var fw := up.cross(ax); var s := Vector3.ZERO; var z := Vector2.ZERO
	for p in ring: var d := p - mid; var x := d.dot(fw); var y := d.dot(up); s += Vector3(x * x, x * y, y * y); z += Vector2(x, y) * d.dot(ax)
	var det := s.x * s.z - s.y * s.y
	return ax if absf(det) < 1e-18 else (ax - fw * ((z.x * s.z - z.y * s.y) / det) - up * ((z.y * s.x - z.x * s.y) / det)).normalized()

## The clear dome's values on an eye's material (the key frame stage draws its fish with them too: tools/keyframe_stage.gd).
static func dome_uniforms(sm: ShaderMaterial, dm: Dictionary) -> void:
	var h := float(dm.rise); sm.set_shader_parameter("eye_dome", Vector3(h, 2.0 * h / (1.0 + h * h), 0.5 * float(dm.rim_uv))); sm.set_shader_parameter("eye_catch", Vector2(dm.catch[0], dm.catch[1]))
	var fo = dm.get("foil"); if fo != null: sm.set_shader_parameter("eye_foil", Vector4(fo[0], fo[1], fo[2], fo[3])); sm.set_shader_parameter("eye_foil_in", float(dm.foil_in)); sm.set_shader_parameter("eye_lip", float(dm.get("lip", 0.0) if dm.get("lip") != null else 0.0)); var pt = dm.get("point"); if pt != null: sm.set_shader_parameter("eye_point", Vector2(pt[0], deg_to_rad(pt[1])))
	var ho = dm.get("hole"); if ho != null: sm.set_shader_parameter("eye_hole", Vector4(ho[0], deg_to_rad(ho[1]), ho[2], ho[3])); sm.set_shader_parameter("eye_flat", Vector4(ho[4], ho[5], ho[6] if ho.size() > 7 else 0.0, ho[7] if ho.size() > 7 else 0.0) if ho.size() > 5 else Vector4(0, 1, 0, 0))      # (packed since 28 Dec)
	if dm.get("lip_to") != null: sm.set_shader_parameter("eye_lip_to", Vector2.from_angle(deg_to_rad(float(dm.lip_to))))      # (packed since 30 Dec)
	if dm.has("socket_rgb"): sm.set_shader_parameter("eye_socket", Vector4(dm.socket_rgb[0], dm.socket_rgb[1], dm.socket_rgb[2], dm.iris_share))
	if dm.has("socket_ring"): var ring := PackedVector3Array(); for c in dm.socket_ring: ring.append(Vector3(c[0], c[1], c[2])); sm.set_shader_parameter("eye_ring", ring); sm.set_shader_parameter("eye_ring_on", 1.0)      # (packed since 27 Dec)

## The clear dome over the iris (maker cage/eye.py dome_mesh, extras eye.dome): {} for an export whose eye map carries its own painted highlight.
static func _dome(src: Material) -> Dictionary:
	if src == null or not src.has_meta("extras"): return {}
	var x = src.get_meta("extras").get("alien_ocean", {}); var e = x.get("eye", {}) if x is Dictionary else {}
	return e.get("dome", {}) if e is Dictionary else {}

## Its surface carries the eye's own frame in place of facings: NORMAL = the axis, TANGENT = toward the snout, BINORMAL = up. The shader draws the curve.
static func _dome_frame(src: Material, v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array) -> void:
	var d := _dome(src)
	if d.is_empty(): return
	var a := Vector3(-float(d.axis_gltf[0]), float(d.axis_gltf[1]), -float(d.axis_gltf[2])).normalized()
	for k in v.size():
		var ax := Vector3(a.x, a.y, absf(a.z) * (1.0 if v[k].z > 0.0 else -1.0)); var up := (Vector3.UP - ax * ax.y).normalized(); var fw := up.cross(ax)
		if fw.x < 0.0: fw = -fw
		n[k] = ax; t[4 * k] = fw.x; t[4 * k + 1] = fw.y; t[4 * k + 2] = fw.z; t[4 * k + 3] = signf(ax.cross(fw).dot(up))

## A mood at the mouth (acting.gd CORNER): its corners rise or sink and the rest of its line bends with them. Every point goes by WHERE it lies, never by its bone, so the two lips,
## the gum and the teeth between them move as one and a shut mouth stays shut. (On the corner bone's own weights the lower lip went further than the upper: a mouth drawn down gaped at its ends, 24 Dec.)
const MOUTH_MOOD := 0.18      # DEFAULT: how far the corners go at the strongest, a share of the mouth's length (a clownfish's: 0.9 % of its body)
const MOUTH_BEHIND := 0.8     # DEFAULT: behind the corner it runs out over this share of the mouth's length ...
const MOUTH_BESIDE := 0.6     # DEFAULT: ... and above and below it over this one
const EYE_KEEPS := Vector2(1.15, 1.9)     # DEFAULT: the skin out to x radii of the eye keeps still, from y on it follows the mouth
## The least weight that counts as "held by the corner's bone": nine tenths, or on a short stiff mouth, whose corner shares its bone with the jaw all along
## (triggerfish: 0.89 at most; two points of its older pack had just reached 0.9), nearly the most it has. 256 = no such bone.
static func corner_held(gs: Array) -> int:
	var most := 0
	for g in gs:
		if g.c1.size() < 4 * g.v.size(): continue
		for k in g.v.size(): most = maxi(most, g.c1[4 * k])
	return 230 if most >= 230 else int(0.97 * most) if most > 128 else 256
## Where the mouth's corner lies (x, y, the school's frame): the middle of the skin that the corner's bone holds alone. ZERO = no such bone.
static func mouth_corner(gs: Array, bl: float) -> Vector2:
	var s := Vector2.ZERO; var n := 0; var held := corner_held(gs)
	for g in gs:
		if g.c1.size() < 4 * g.v.size(): continue
		for k in g.v.size(): if g.c1[4 * k] >= held: s += Vector2(0.5 - g.v[k].x / bl, g.v[k].y / bl); n += 1
	return s / n if n > 0 else Vector2.ZERO
## How far to the side those corners lie (body lengths). 0 = no jaw.
static func mouth_wide(gs: Array, bl: float) -> float:
	var s := 0.0; var n := 0; var held := corner_held(gs)
	for g in gs:
		if g.c1.size() < 4 * g.v.size(): continue
		for k in g.v.size(): if g.c1[4 * k] >= held: s += absf(g.v[k].z) / bl; n += 1
	return s / n if n > 0 else 0.0
## Where the mouth begins in front (x, y, the school's frame): the top of the skin that the jaw holds, in the first tenth of the mouth. ZERO = no jaw.
static func mouth_front(gs: Array, bl: float, corner: Vector2) -> Vector2:
	var best := Vector2(0.0, -INF); var l := 0.5 - corner.x
	if corner == Vector2.ZERO: return Vector2.ZERO
	for g in gs:
		if g.c0.size() < 4 * g.v.size(): continue
		for k in g.v.size():
			var q := Vector2(0.5 - g.v[k].x / bl, g.v[k].y / bl)
			if (g.jaw[k] if g.has("jaw") else g.c0[4 * k]) > 128 and q.x > 0.5 - 0.1 * l and q.y > best.y: best = q
	return best if best.y > -INF else Vector2.ZERO

## The eye of the levels past the first (creature_school.gdshader far_eye), taken from the first level's own: where it sits, and from its map how wide the pupil is, the bright ring round it and the iris.
static func far_eye(meshes: Array, mats: Dictionary) -> void:
	if not mats.has("body_far") or not mats.has("eye") or meshes.is_empty(): return
	var box := AABB(); var any := false; var wide := 0.0
	for s in meshes[0].get_surface_count():
		if meshes[0].surface_get_material(s) != mats.eye: continue
		var a: Array = meshes[0].surface_get_arrays(s); var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in v.size(): if v[k].z > 0.0: wide = maxf(wide, uv[k].distance_to(Vector2(0.5, 0.5))); box = box.expand(v[k]) if any else AABB(v[k], Vector3.ZERO); any = true
	var t: Texture2D = mats.eye.get_shader_parameter("albedo_tex"); if not any or t == null: return
	var at: PackedFloat32Array = Kept.thing("far eye %s %.3f" % [t.resource_path, wide], ["res://fish/creature_school_mesh.gd", t.resource_path], _iris.bind(t, wide)); var mid := box.get_center(); var m: ShaderMaterial = mats.body_far
	m.set_shader_parameter("far_eye", Vector4(mid.x, mid.y, 0.0, 0.25 * (box.size.x + box.size.y))); m.set_shader_parameter("far_iris", Vector4(at[1], at[2], at[3], at[0])); m.set_shader_parameter("far_rim", Vector3(at[4], at[5], at[6]))

static func _iris(t: Texture2D, wide: float) -> PackedFloat32Array:      # [the pupil's share of the radius, the iris' mean colour, its brightest ring], the colours linear
	var im := t.get_image().duplicate() as Image; if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8); im.resize(128, 128, Image.INTERPOLATE_TRILINEAR); var ring := []; var n := 32; var far := 128.0 * wide
	for r in n:
		var c := Color(0, 0, 0)
		for a in 32: var d := Vector2.from_angle(a * TAU / 32.0) * (r + 0.5) / n * far; var q := im.get_pixel(clampi(int(64.0 + d.x), 0, 127), clampi(int(64.0 + d.y), 0, 127)).srgb_to_linear(); c += q / 32.0
		ring.append(c)
	var top := 0.0; for r in range(6, n - 2): top = maxf(top, ring[r].get_luminance())
	var pup := 6; while pup < n - 4 and ring[pup].get_luminance() < 0.35 * top: pup += 1
	var mean := Color(0, 0, 0); var rim: Color = ring[pup]; var many := 0
	for r in range(pup, n - 2): mean += ring[r]; many += 1; if ring[r].get_luminance() > rim.get_luminance(): rim = ring[r]
	mean /= float(maxi(many, 1)); return PackedFloat32Array([float(pup) / n, mean.r, mean.g, mean.b, rim.r, rim.g, rim.b])

## The eye seen from the side: its middle (x, y, the school's frame) and its radius.
static func eye_disc(g: Dictionary, bl: float) -> Vector3:
	var a := Vector2(INF, INF); var b := -a
	for p in g.v: var q := Vector2(0.5 - p.x / bl, p.y / bl); a = a.min(q); b = b.max(q)
	return Vector3(0.5 * (a.x + b.x), 0.5 * (a.y + b.y), 0.25 * (b.x - a.x + b.y - a.y)) if a.x < b.x else Vector3.ZERO
## A point's share of the corners' way, in the last byte beside the head's bones. The skin round the eye stays with the eye: a snapper's warning had drawn it off the rim (24 Dec).
static func mouth_weights(v: PackedVector3Array, c1: PackedByteArray, at: Vector2, eye := Vector3.ZERO) -> void:
	var l := 0.5 - at.x
	for k in v.size():
		var u := (0.5 - v[k].x) / l; var h := minf(absf(v[k].y - at.y) / (MOUTH_BESIDE * l), 1.0); var w := clampf(u, 0.0, 1.0); w = w * w if u < 1.0 else 1.0 - smoothstep(1.0, 1.0 + MOUTH_BEHIND, u)
		if eye.z > 0.0: w *= smoothstep(EYE_KEEPS.x, EYE_KEEPS.y, Vector2(v[k].x - eye.x, v[k].y - eye.y).length() / eye.z)
		c1[4 * k + 3] = roundi(255.0 * w * (1.0 - h * h) * (1.0 - h * h))

## The linked mouth's shapes (maker mouth_system.py: morph targets 0 .. 7 move a point, 8 .. 15 its normal), for the points that move: 16 texels each, and in CUSTOM0 (whose bones these points no longer need)
## the number of a point's own sixteen, from 1; 0 = it keeps still.
const MOUTH_SHAPES := 8
const MOUTH_WIDE := 1024      # texels a row: 64 points
static func _mouth_shapes(m: Mesh, si: int, vs: PackedVector3Array, xf: Transform3D, g: Dictionary) -> void:
	var bs := m.surface_get_blend_shape_arrays(si); var n := vs.size(); var a: int = g.c0.size() - 4 * n; var moves := PackedInt32Array(); var on := PackedByteArray(); on.resize(n)
	var jw: PackedByteArray = g.get("jaw", PackedByteArray()); jw.resize(a / 4 + n)      # (the lips are found by what hangs on the lower jaw, and that place is about to hold the points' numbers)
	var rel: bool = m is ArrayMesh and (m as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE; var far: PackedVector3Array = PackedVector3Array(); far.resize(n)
	if not rel: far = vs
	for s in MOUTH_SHAPES:
		var q: PackedVector3Array = bs[s][Mesh.ARRAY_VERTEX]
		for k in n: if on[k] == 0 and (q[k] - far[k]).length_squared() > 1e-14: on[k] = 1
	if not g.has("mouth"): g.mouth = PackedFloat32Array(); g.mouths = 0
	var first: int = g.mouths
	for k in n:
		var id := 0
		if on[k] == 1: moves.append(k); id = first + moves.size()
		jw[a / 4 + k] = g.c0[a + 4 * k]
		g.c0[a + 4 * k] = id & 255; g.c0[a + 4 * k + 1] = (id >> 8) & 255; g.c0[a + 4 * k + 2] = id >> 16; g.c0[a + 4 * k + 3] = 0
	var o: PackedFloat32Array = g.mouth; o.resize(o.size() + moves.size() * 8 * MOUTH_SHAPES); var b := xf.basis
	for s in 2 * MOUTH_SHAPES:
		var q: PackedVector3Array = bs[s][Mesh.ARRAY_VERTEX]
		for j in moves.size(): var d: Vector3 = b * (q[moves[j]] - far[moves[j]]); var at := 4 * (2 * MOUTH_SHAPES * (first + j) + s); o[at] = d.x; o[at + 1] = d.y; o[at + 2] = d.z
	g.jaw = jw; g.mouth = o; g.mouths = first + moves.size()

## ... as a picture the shader reads, in the school's frame.
static func mouth_picture(g: Dictionary, bl: float) -> ImageTexture:
	var o: PackedFloat32Array = g.mouth.duplicate(); var n := o.size() / 4
	for t in n: var f := 1.0 / bl if t % 16 < MOUTH_SHAPES else 1.0; o[4 * t] *= -f; o[4 * t + 1] *= f; o[4 * t + 2] *= -f
	var h := ceili(float(n) / MOUTH_WIDE); o.resize(4 * MOUTH_WIDE * h); var im := Image.create_from_data(MOUTH_WIDE, h, false, Image.FORMAT_RGBAF, o.to_byte_array()); im.convert(Image.FORMAT_RGBAH); return ImageTexture.create_from_image(im)

## The head's bones on the vertices (fish/head_motion.gd): the skin's weights on jaw, throat bar, maxilla, premaxilla | lip membrane, gill cover,
## its lower fan, a byte each.
const HEAD_SLOTS := {"jaw": 0, "hyoid": 1, "maxilla": 2, "premax": 3, "rictus": 4, "opercleL": 5, "opercleR": 5, "opercleL_fan": 6, "opercleR_fan": 6}
static func _head_weights(nd: MeshInstance3D, arr: Array, c0: PackedByteArray, c1: PackedByteArray) -> void:
	var n: int = arr[Mesh.ARRAY_VERTEX].size(); var a := c0.size(); c0.resize(a + 4 * n); c1.resize(a + 4 * n)
	var bones = arr[Mesh.ARRAY_BONES]; var ws = arr[Mesh.ARRAY_WEIGHTS]
	if bones == null or ws == null or nd.skin == null: return
	var slot := _slots(nd, HEAD_SLOTS)
	var per: int = bones.size() / n
	for k in n:
		var w := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
		for j in per:
			var q: int = slot[bones[per * k + j]]
			if q >= 0: w[q] += ws[per * k + j]
		for q in 7:
			if q < 4: c0[a + 4 * k + q] = roundi(255.0 * w[q])
			else: c1[a + 4 * k + q - 4] = roundi(255.0 * w[q])

## The side fins' rays on the vertices: the skin's weights on the first and the last ray of the pectoral | of the pelvic, a byte each (left and right alike:
## the shader tells them by side).
const FAN_SLOTS := {"fin_pectoral_L_root": 0, "fin_pectoral_R_root": 0, "fin_pectoral_L_tip": 1, "fin_pectoral_R_tip": 1, "fin_pelvic_L_root": 2, "fin_pelvic_R_root": 2, "fin_pelvic_L_tip": 3, "fin_pelvic_R_tip": 3}
static func _fan_weights(nd: MeshInstance3D, arr: Array, c2: PackedByteArray) -> void:
	var n: int = arr[Mesh.ARRAY_VERTEX].size(); var a := c2.size(); c2.resize(a + 4 * n); var bones = arr[Mesh.ARRAY_BONES]; var ws = arr[Mesh.ARRAY_WEIGHTS]
	if bones == null or ws == null or nd.skin == null: return
	var slot := _slots(nd, FAN_SLOTS); var per: int = bones.size() / n
	for k in n:
		var w := PackedFloat32Array([0, 0, 0, 0])
		for j in per:
			var q: int = slot[bones[per * k + j]]
			if q >= 0: w[q] += ws[per * k + j]
		for q in 4: c2[a + 4 * k + q] = roundi(255.0 * w[q])

## How the back fins, the belly's and the tail fold (maker cage/fin_fold.py, extras fin_fold): each point's own hinge (x, y, this mesh's frame), how far it turns about
## it when its fin lies down (rad, counterclockwise seen from +z), and which drive it answers: 0 spiny back fin .. 1 soft back fin, 2 belly, 3 tail; four half floats.
## Where a spiny and a soft back fin meet at one ray (seam_m), the rear of the spiny part goes over from the one drive to the other.
static func _fold_weights(nd: MeshInstance3D, arr: Array, c3: PackedByteArray, folds: Dictionary, bl: float) -> void:
	var n: int = arr[Mesh.ARRAY_VERTEX].size(); var a := c3.size(); c3.resize(a + 8 * n); var uv2 = arr[Mesh.ARRAY_TEX_UV2]; var cs = arr[Mesh.ARRAY_COLOR]
	var nm := String(nd.name); var f: Dictionary = folds.get(nm.substr(nm.find("_") + 1), {}); var step := float(folds.get("far_step_m", 0.0))
	if uv2 == null or cs == null or bl <= 0.0 or (f.is_empty() and step <= 0.0): return
	var by := []; by.resize(4)      # (a far level is one mesh, its fins have no names: each hinge says itself whose it is, far_step_m x (channel + 1) further on)
	for key in folds: if folds[key] is Dictionary: by[int(folds[key].channel)] = folds[key]
	for k in n:
		var h: Vector2 = uv2[k]; var g := f
		if f.is_empty():
			var at := int(h.x / step) - 1
			if at < 0 or at > 3 or by[at] == null: continue
			g = by[at]; h.x -= step * (at + 1)
		var ch := float(g.channel); var seam: Array = g.get("seam_m", []); var turn: float = (1.0 - cs[k].a) * PI * float(g.way) * (-signf(h.y - float(g.get("middle_m", 0.0))) if ch > 2.5 else 1.0)
		if seam.size() == 2: ch = smoothstep(0.0, 1.0, 1.0 - (float(seam[0]) - h.x) / float(seam[1]))
		c3.encode_half(a + 8 * k, 0.5 - h.x / bl); c3.encode_half(a + 8 * k + 2, h.y / bl); c3.encode_half(a + 8 * k + 4, -turn); c3.encode_half(a + 8 * k + 6, ch)      # (the fish is turned about: its snout points to +x here)

## How the tail's fan is laid out, for the give of its rays (creature_school.gdshader tail_wave), read off the fold channel: the longest ray's reach from its hinge, where on it the give begins,
## the outermost rays' angle from straight back, how far the fan gives (1 a soft fan, less a stiff sickle: maker cage/fin_fold.py TAIL_STIFF). Zero without a tail that folds.
const TAIL_GIVE_FROM := 0.2      # DEFAULT: a ray is stiff over this share of the longest one: it lies in the flesh of the tail's foot there
const TAIL_SHUTS := 0.45         # as the maker says it: a soft fan's rays draw in by this share of their angle (cage/fin_fold.py 1 - TAIL_IN)
static func tail_give(v: PackedVector3Array, c3: PackedByteArray) -> Vector4:
	var far := 0.0; var wide := 0.0; var shuts := 0.0
	if c3.size() < 8 * v.size(): return Vector4.ZERO
	for k in v.size():
		if c3.decode_half(8 * k + 6) < 2.5: continue
		var e := Vector2(v[k].x - c3.decode_half(8 * k), v[k].y - c3.decode_half(8 * k + 2)); far = maxf(far, e.length())
		if e.length() > 0.05: wide = maxf(wide, absf(atan2(e.y, -e.x))); shuts = maxf(shuts, absf(c3.decode_half(8 * k + 4)))
	return Vector4(far, TAIL_GIVE_FROM * far, clampf(wide, 0.2, 1.4), clampf(shuts / (TAIL_SHUTS * maxf(wide, 0.2)), 0.2, 1.0)) if far > 0.02 else Vector4.ZERO

## Which of `names` each bone the skin binds is (-1 = none of them).
static func _slots(nd: MeshInstance3D, names: Dictionary) -> PackedInt32Array:
	var sk := nd.get_node_or_null(nd.skeleton) as Skeleton3D; var slot := PackedInt32Array()
	for b in nd.skin.get_bind_count():
		var nm := String(nd.skin.get_bind_name(b))
		if nm == "" and sk != null and nd.skin.get_bind_bone(b) >= 0: nm = sk.get_bone_name(nd.skin.get_bind_bone(b))
		slot.append(names.get(nm, -1))
	return slot

## Every fish its own (core/m36_individual): the school's numbers as a texture for the shader, x = the fish, y 0 = build, 1 = coat, and which surfaces wear the coat.
## far 0: every fish the species itself (the old look, a check's twin). by_hand: {i: what a record says of fish i}.
const Individual := preload("res://core/m36_individual/individual.gd")
static func who_table(whos: PackedInt64Array, by_hand := {}, far := 1.0) -> ImageTexture:
	var n := maxi(whos.size(), 1); var b := PackedFloat32Array(); b.resize(n * 8)
	for i in whos.size():
		var h: Dictionary = by_hand.get(i, {}); var u := Individual.build(whos[i], h); var c := Individual.coat(whos[i], h)
		for j in 4: b[4 * i + j] = far * float([u.depth, u.belly, u.fins, u.tail][j]); b[4 * (n + i) + j] = float([far * c.warm, far * c.marks, far * c.blush, c.place][j])
	return ImageTexture.create_from_image(Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, b.to_byte_array()))

static func who_uniforms(sm: ShaderMaterial, src: Material) -> void:
	sm.set_shader_parameter("who_on", 1.0); var nm := String(src.resource_name if src else "")
	if not (nm.begins_with("body") or nm.begins_with("fins")): return
	sm.set_shader_parameter("who_coat", 1.0); var x = src.get_meta("extras") if src.has_meta("extras") else {}
	var o = x.get("alien_ocean", {}).get("own", {}) if x is Dictionary else {}
	if not o is Dictionary: return
	if o.has("mark"): sm.set_shader_parameter("who_ground", Vector3(o.ground[0], o.ground[1], o.ground[2])); sm.set_shader_parameter("who_mark", Vector3(o.mark[0], o.mark[1], o.mark[2]))
	if o.has("mark_half_BL"): sm.set_shader_parameter("who_half", float(o.mark_half_BL))
	if o.has("uv_BL") and nm.begins_with("body"): sm.set_shader_parameter("who_uv", Vector2(-o.uv_BL[0], o.uv_BL[1]))      # (the school's fish swims toward +x)
	if nm == "fins" and o.has("uv_BL"): sm.set_shader_parameter("who_laid", 1.0)      # its bars and stripes run on over its fins: they move and widen there with the skin's (clownfish: a bar broke off at the back fin's root)

## The foot of flesh a fin stands on takes the light as the skin beside it does (shader fin_flesh): the near level's wet film, its scales' relief and its folds' shade too.
static func flesh_uniforms(sm: ShaderMaterial, src: Material, near: bool) -> void:
	sm.set_shader_parameter("fin_flesh", 1.0)
	if not near: return
	for k in ["relief_fill", "mucus", "cl_shadow", "silver_gain", "silver_shine", "shine_shape", "shine_wide", "shine_spread"]: sm.set_shader_parameter(k, _NEAR[k])
	sm.set_shader_parameter("mucus", _NEAR.mucus * wet(src))
	if src is StandardMaterial3D and src.roughness_texture: sm.set_shader_parameter("ao_tex", _card(src.roughness_texture)); sm.set_shader_parameter("use_ao_tex", _NEAR.use_ao_tex)

## ... and what the body's own material says of the light (its coat may be another kind than the fins': a silver side, yellow fins). What belongs to the mirror only
## shows where there is mirror, so the fins take it whole.
static func flesh_like(fins: ShaderMaterial, body: ShaderMaterial) -> void:
	var of := func(k: String, none: float) -> float: var v = body.get_shader_parameter(k); return none if v == null else float(v)
	fins.set_shader_parameter("flesh_body", Vector4(of.call("cl_veil_bounce", 0.0), of.call("cs_back_dark", 0.0), of.call("far_only", 0.0), of.call("cl_env_tir", 0.0)))
	fins.set_shader_parameter("flesh_spec", of.call("cl_spec_own", 0.5))
	for k in ["cs_flash", "cs_flash_cos", "glint_cap", "mirror_lobe", "mirror_lobe_small"]: fins.set_shader_parameter(k, body.get_shader_parameter(k))

## What lies behind a side fin (creature_school.gdshader fin_shows): the near body's coat, how it lies on its map as seen from the side round the fin, its own plane and its outline there.
## `v`, `uv` = the body's surface; the fin's hinge comes from the fins' own fan_uniforms. (Read-back of the fit, 24 Dec: 95 % of the skin there within 1 % of the map's width, 2 % of its height.)
const FIN_SHOWS := 1.6
const _FLANK := Vector2(-0.42, 0.06)      # from how far behind the hinge to how far ahead of it (body lengths)
static func flank_uniforms(fins: ShaderMaterial, body: ShaderMaterial, v: PackedVector3Array, uv: PackedVector2Array) -> void:
	var pv = fins.get_shader_parameter("fan_pv"); var tex = body.get_shader_parameter("albedo_tex"); if pv == null or tex == null: return
	var hinge: Vector3 = 0.5 * (pv[0] + pv[1]); var x0 := hinge.x + _FLANK.x; var x1 := hinge.x + _FLANK.y; var rim := PackedVector2Array(); rim.resize(9); rim.fill(Vector2(INF, -INF))
	var fit := [Vector4.ZERO, Vector4.ZERO]; var n := 0.0; var deep := PackedFloat32Array()
	for k in v.size():
		var p := v[k]; if p.x < x0 or p.x > x1: continue
		var i := roundi((p.x - x0) / (x1 - x0) * 8.0); rim[i] = Vector2(minf(rim[i].x, p.y), maxf(rim[i].y, p.y))
		if absf(p.y - hinge.y) > 0.08 or absf(p.z) < 0.02: continue
		n += 1.0; deep.append(absf(p.z)); var at := Vector2(uv[k].x, uv[k].y - (0.5 if p.z > 0.0 else 0.0))
		for a in 2: fit[a] += Vector4(p[a], at[a], p[a] * p[a], p[a] * at[a])
	if n < 50.0: return
	var map := Vector4.ZERO
	for a in 2: var s: Vector4 = fit[a]; map[2 * a] = (s.w - s.x * s.y / n) / (s.z - s.x * s.x / n); map[2 * a + 1] = (s.y - map[2 * a] * s.x) / n
	deep.sort(); fins.set_shader_parameter("under_tex", tex); fins.set_shader_parameter("under_map", map); fins.set_shader_parameter("under_at", Vector3(deep[deep.size() / 2], x0, x1)); fins.set_shader_parameter("under_rim", rim); fins.set_shader_parameter("fin_shows", FIN_SHOWS)

## The same for a posed fish in a still (tools/keyframe_stage.gd: its body is bent and turned, and its camera stands still): the place on the body's map that the eye sees behind each point
## of its fins, for ARRAY_TEX_UV2; (-1, -1) where nothing of the body lies within `reach` behind it. `eye` in the meshes' own frame. The fins' material takes under_seen 1, under_tex = the body's
## albedo_tex, fin_shows = FIN_SHOWS.
static func flank_seen(v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, fin_v: PackedVector3Array, eye: Vector3, reach: float) -> PackedVector2Array:
	var faces := PackedVector3Array(); faces.resize(idx.size())
	var big := 100.0 / reach; for k in idx.size(): faces[k] = v[idx[k]] * big      # (the engine takes a face this small for none at all: its test has a fixed 1e-5)
	var skin := TriangleMesh.new(); var out := PackedVector2Array(); out.resize(fin_v.size()); out.fill(Vector2(-1, -1)); if not skin.create_from_faces(faces): return out
	for k in fin_v.size():
		var d := (fin_v[k] - eye).normalized(); var hit := skin.intersect_segment(fin_v[k] * big - d * 2.0, fin_v[k] * big + d * 100.0); if hit.is_empty(): continue
		var f: int = 3 * int(hit.face_index); var w := Geometry3D.get_triangle_barycentric_coords(hit.position, faces[f], faces[f + 1], faces[f + 2])
		out[k] = w.x * uv[idx[f]] + w.y * uv[idx[f + 1]] + w.z * uv[idx[f + 2]]
	return out

## The side fins' hinges for the shader (maker swim_clip.fan_strokes: the left fin's, body lengths; the right one is its mirror).
const SWEEP_ROWER := 28.0     # DEFAULT (deg per stroke its tip hangs behind, at most about 1): how far a rower's side fin beats down and up; a wrasse's flaps steeply (Walker and Westneat 1997) ...
const SWEEP := 14.0           # DEFAULT: ... and any other fish's, that only holds its place with it

static func fan_uniforms(sm: ShaderMaterial, st: Dictionary, rower := false) -> void:
	var p := PackedVector3Array(); var x := PackedVector3Array(); var r := PackedVector3Array()
	for nm in ["pectoral", "pelvic"]:
		var f: Dictionary = st.get(nm, {})
		for k in ["first_BL", "last_BL"]: var a: Array = f.get(k, [0, 0, 0]); p.append(Vector3(0.5 - a[0], a[1], -a[2]))
		for k in ["lift_axis", "open_axis"]: var a: Array = f.get(k, [0, 0, 1]); x.append(Vector3(-a[0], a[1], -a[2]).normalized())
		var o: Array = f.get("open_deg", [0, 0]); r.append(Vector3(deg_to_rad(f.get("lift_deg", 0.0)), deg_to_rad(o[0]), deg_to_rad(o[1])))
	sm.set_shader_parameter("fan_pv", p); sm.set_shader_parameter("fan_axes", x); sm.set_shader_parameter("fan_far", r); sm.set_shader_parameter("fan_sweep", deg_to_rad(SWEEP_ROWER if rower else SWEEP)); sm.set_shader_parameter("fan_on", 1.0)

## THE PAIR OF BELLY FINS (pelvics) FOLDS (2 Jan 2027, silver schools). The packs say how the side fins turn (fan_strokes "pectoral") and nothing of these, so on every fish, at every speed, they stood down
## from the belly as built: under each small fish of a school hung two white threads, and seen close they were the deadest part of a fish (fin movement thread's critic). A living fish lays them back along its
## belly when it swims and lets them stand when it hangs, brakes or turns. Read off the fish itself, so that it holds for every species: its hinge (the bone's head), which way its rays
## run and how it lies across them, and how far it must turn back, about a line across the fish, for its tip to lie on the belly behind it. [hinge, along, across, (that angle, its length, how far it sinks in)], the fin at
## +z, in the school's frame; empty = no such fins. Shader fan_pose, how far: head_motion.gd belly.
const BELLY_OFF := 0.003      # body lengths: a fin that is laid back lies this far under the skin
const BELLY_PEEK := 0.008     # DEFAULT, body lengths: what shows of it under the belly's line when it is laid back whole
const BELLY_IN := 0.7         # DEFAULT: laid back, the two come together under the middle of the belly (shader BELLY_IN)
const BELLY_MOST := 1.35      # rad: no fin turns further back than this
static func belly_fins(fins: Dictionary, body: Dictionary, bl: float, hinge: Vector3) -> PackedVector3Array:
	var to := Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, -1.0) / bl), Vector3(0.5, 0, 0)); var at := PackedVector3Array(); var c2: PackedByteArray = fins.c2
	var foot := to * hinge; foot.z = absf(foot.z); var tip := foot; var across := Vector3.ZERO
	for k in fins.v.size(): if c2[4 * k + 2] + c2[4 * k + 3] > 0: var p: Vector3 = to * fins.v[k]; if p.z > 0.0: at.append(p); if p.distance_squared_to(foot) > tip.distance_squared_to(foot): tip = p
	if at.size() < 4 or tip == foot: return PackedVector3Array()
	var skin := _belly_skin(to * body.v, body.idx); if skin == null: return PackedVector3Array()
	var along := (tip - foot).normalized()
	for p in at: var d := p - foot; d -= along * d.dot(along); if d.length_squared() > across.length_squared(): across = d
	var turn := 0.0
	while turn < BELLY_MOST:
		var q := foot + ((tip - foot) * Vector3(1.0, 1.0, 1.0 - BELLY_IN)).rotated(Vector3.BACK, -turn); if q.y >= _belly_y(skin, q.x, q.z) - BELLY_OFF: break
		turn += 0.01
	return PackedVector3Array([foot, along, across.normalized(), Vector3(turn, tip.distance_to(foot), 0.0)])

## What still hangs under the skin of this level when they are laid back (a fin is wider than the line to its tip, and a simple body's belly is a straight line higher up) sinks into the belly: a trevally's
## lie in a groove there. Left out, a torn white flake hung under every silver fish. Levels that share one skin sink as deep as the one that needs most.
static func belly_sink(fins: Dictionary, body: Dictionary, bl: float, b: PackedVector3Array) -> float:
	var to := Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, -1.0) / bl), Vector3(0.5, 0, 0)); var c2: PackedByteArray = fins.c2; var low := 0.0; var flat := b.duplicate(); flat[3].z = 0.0
	var skin := _belly_skin(to * body.v, body.idx); if skin == null or c2.size() < 4 * fins.v.size(): return 0.0
	for k in fins.v.size():
		var w := (c2[4 * k + 2] + c2[4 * k + 3]) / 255.0; if w <= 0.0: continue
		var q := belly_posed(to * fins.v[k], w, 0.0, flat); var y := _belly_y(skin, q.x, q.z); if y < INF: low = maxf(low, (y - q.y - BELLY_PEEK) / maxf(minf(BELLY_ROOT * w, 1.0), 0.2))      # (its foot goes along by less)
	return low

static func _belly_skin(v: PackedVector3Array, ix: PackedInt32Array) -> TriangleMesh:
	var faces := PackedVector3Array(); faces.resize(ix.size())
	for k in ix.size(): faces[k] = v[ix[k]] * 1000.0      # (the engine takes a face this small for none at all)
	var skin := TriangleMesh.new(); return skin if skin.create_from_faces(faces) else null

static func _belly_y(skin: TriangleMesh, x: float, z: float) -> float:      # how low the skin lies there, looked at from below; nearer the middle where the fish is narrower than that
	for k in 5:
		var hit := skin.intersect_segment(Vector3(x, -1.0, z * (1.0 - 0.24 * k)) * 1000.0, Vector3(x, 1.0, z * (1.0 - 0.24 * k)) * 1000.0); if not hit.is_empty(): return hit.position.y / 1000.0
	return INF      # (behind the tail or ahead of the snout: nothing to lie on)

## Where a point at rest lies when its fin stands `open` (the shader's fan_pose, for checks and for bodies without that shader). w: CUSTOM2's two weights together, 0 .. 1.
const BELLY_ROOT := 4.0; const BELLY_SHUT := 0.7
static func belly_posed(v: Vector3, w: float, open: float, b: PackedVector3Array) -> Vector3:
	var m := Vector3(1.0, 1.0, -1.0 if v.z < 0.0 else 1.0); var W := minf(BELLY_ROOT * w, 1.0); var p := b[0] * m; var c := b[2] * m; var q := v - p; var back := W * clampf(1.0 - open, 0.0, 1.0)
	q -= c * q.dot(c) * BELLY_SHUT * back; q.z *= 1.0 - BELLY_IN * back; return p + q.rotated(Vector3.BACK, W * (open - 1.0) * b[3].x) + Vector3(0.0, b[3].z * back, 0.0)

## How clear a fish's side fins are, read off its own paint (the map's alpha over them, by area): 1 = glass, 0 = they have a colour that is seen from afar (shader side_clear).
const SIDE_CLEAR := Vector2(0.64, 0.61)      # DEFAULT: the mean alpha at which they count as solid .. as clear (bluefin trevally .64, bigeye trevally .60, sergeant major .53)
const SIDE_HUE := Vector2(0.38, 0.30)      # ... and the strength of their mean colour (a hue's share, 0 to 1): a snapper's yellow (.55), a batfish's and a squirrelfish's stay, pale webs (up to .25) are glass
static func side_fins_clear(meshes: Array, mats: Dictionary, species: String) -> void:
	for mk: String in mats:
		var m: ShaderMaterial = mats[mk]; if not mk.begins_with("fins") or float(m.get_shader_parameter("fan_on") if m.get_shader_parameter("fan_on") != null else 0.0) < 0.5: continue
		var t: Texture2D = m.get_shader_parameter("albedo_tex"); if t == null: continue
		for me: ArrayMesh in meshes:
			var s := range(me.get_surface_count()).filter(func(k: int) -> bool: return me.surface_get_material(k) == m); if s.is_empty(): continue
			var seen: Vector2 = Kept.thing("side fins %s %s" % [species, mk], ["res://fish/creature_school_mesh.gd"] + LOD_FILES.map(func(f): return dir_of(species) + f).filter(func(f): return ResourceLoader.exists(f)), _side_alpha.bind(me.surface_get_arrays(s[0]), t))
			m.set_shader_parameter("side_clear", smoothstep(SIDE_CLEAR.x, SIDE_CLEAR.y, seen.x) * smoothstep(SIDE_HUE.x, SIDE_HUE.y, seen.y)); break

static func _side_alpha(a: Array, t: Texture2D) -> Vector2:      # x: the mean alpha, y: the strength of the mean colour
	var c = a[Mesh.ARRAY_CUSTOM2]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; if not c is PackedByteArray or c.size() < 4 * uv.size(): return Vector2(1.0, 1.0)
	var im := t.get_image().duplicate() as Image; if im.is_compressed(): im.decompress()
	var sum := Color(0, 0, 0, 0); var all := 0.0; var size := Vector2(im.get_size())
	for k in range(0, ix.size(), 3):
		var i := ix[k]; if c[4 * i] + c[4 * i + 1] < 40 or c[4 * i] + c[4 * i + 1] <= c[4 * i + 2] + c[4 * i + 3]: continue
		var p := uv[ix[k]]; var q := uv[ix[k + 1]]; var r := uv[ix[k + 2]]; var w := absf((q - p).cross(r - p)); var u := ((p + q + r) / 3.0).posmod(1.0) * size
		all += w; sum += w * im.get_pixel(mini(int(u.x), im.get_width() - 1), mini(int(u.y), im.get_height() - 1))
	var top := maxf(sum.r, maxf(sum.g, sum.b)); return Vector2(sum.a / all, (top - minf(sum.r, minf(sum.g, sum.b))) / maxf(top, 1e-6)) if all > 0.0 else Vector2(1.0, 1.0)

static func belly_uniforms(sm: ShaderMaterial, b: PackedVector3Array) -> void:
	var p: PackedVector3Array = sm.get_shader_parameter("fan_pv"); var x: PackedVector3Array = sm.get_shader_parameter("fan_axes"); var r: PackedVector3Array = sm.get_shader_parameter("fan_far")
	if p == null or p.size() < 4: return
	p[2] = b[0]; p[3] = b[0]; x[2] = b[1]; x[3] = b[2]; r[1] = b[3]; sm.set_shader_parameter("fan_pv", p); sm.set_shader_parameter("fan_axes", x); sm.set_shader_parameter("fan_far", r)

## The head's joints for the shader, from the export's extras (glTF metres -> the school's frame: one body length, head toward +x, centred).
static func head_uniforms(sm: ShaderMaterial, swim: Dictionary, bl: float) -> void:
	var hm: Dictionary = swim.get("head_motion", {}); var hb: Dictionary = swim.get("head_bones", {})
	if hm.is_empty() or not hb.has("jaw"): return
	var at := func(p: Array) -> Vector3: return Vector3(0.5 - float(p[0]) / bl, float(p[1]) / bl, -float(p[2]) / bl)
	var ax := func(p: Array) -> Vector3: return Vector3(-float(p[0]), float(p[1]), -float(p[2])).normalized()
	var xy := func(p: Array) -> Vector2: var v: Vector3 = at.call(p); return Vector2(v.x, v.y)
	var far := Vector4()
	for j in 4: far[j] = deg_to_rad(float(hm.reach_deg[hm.drives[j]]))
	# every head bone but the covers turns about the axis across the body; here that axis' sign goes into the angle (+z = 1)
	var sg := signf((ax.call(hb.jaw.axis_gltf) as Vector3).z); var gape: float = float(hm.reach_deg.jaw)
	sm.set_shader_parameter("head_far", Vector4(far.x * sg, far.y * sg, far.z, far.w * -sg)); sm.set_shader_parameter("jaw_pv", xy.call(hb.jaw.pivot_m))
	if hb.has("hyoid"): sm.set_shader_parameter("hy_pv", xy.call(hb.hyoid.pivot_m)); sm.set_shader_parameter("hy_share", float(hb.hyoid.share))
	var tab := PackedVector4Array(); tab.resize(17); var rc := PackedVector4Array(); rc.resize(17)
	for nm in ["maxilla", "premax", "rictus"]:
		if not hb.has(nm): continue
		var b: Dictionary = hb[nm]; sm.set_shader_parameter("mx_pv", xy.call(b.pivot_m)); var s1 := signf((ax.call(b.axis_gltf) as Vector3).z)
		for k in 17:
			var q := gape * k / 16.0; var i := mini(int(q), b.turn_deg.size() - 2); var f := q - i      # (tabled a degree at a time)
			var t := deg_to_rad(lerpf(b.turn_deg[i], b.turn_deg[i + 1], f)) * s1
			var mv := Vector2()
			if b.has("slide_m"): mv = Vector2(-lerpf(b.slide_m[i][0], b.slide_m[i + 1][0], f), lerpf(b.slide_m[i][1], b.slide_m[i + 1][1], f)) / bl
			if nm == "maxilla": tab[k].x = t; rc[k].z = mv.x; rc[k].w = mv.y      # (its head glides as well as turns; none in a pack of before 29 Dec)
			elif nm == "premax": tab[k].y = t; tab[k].z = mv.x; tab[k].w = mv.y
			else: rc[k].x = mv.x; rc[k].y = mv.y      # (its turn is the jaw's)
	sm.set_shader_parameter("uj_table", tab); sm.set_shader_parameter("rc_table", rc)
	if hb.has("opercleL"):
		sm.set_shader_parameter("cov_pv", at.call(hb.opercleL.pivot_m)); sm.set_shader_parameter("cov_ax", ax.call(hb.opercleL.axis_gltf))
		sm.set_shader_parameter("fan_ax", ax.call(hb.get("opercleL_fan", hb.opercleL).axis_gltf))
	var nk: Dictionary = hm.neck; sm.set_shader_parameter("neck_p0", xy.call(nk.pivots_m[0])); sm.set_shader_parameter("neck_p1", xy.call(nk.pivots_m[1]))
	sm.set_shader_parameter("neck_share", Vector2(nk.share[0], nk.share[1])); sm.set_shader_parameter("neck_x", Vector3(0.5 - nk.blend_x_m[0] / bl, 0.5 - nk.blend_x_m[1] / bl, 0.5 - nk.blend_x_m[2] / bl))
	sm.set_shader_parameter("head_on", 1.0)

## The maker's PBR material for one fish outside a school (a hero drawn as a skinned MeshInstance3D): the same shader, so it is
## lit the same way (look/creature_light.gdshaderinc: caustics, the fill's depth change), with the shader's swim wave off.
static func creature_material(src: Material) -> ShaderMaterial:
	return _material(src, {}, {"swim_on": 0.0})

## Fin membrane backlight from the export's material extras (alien_ocean.backlight, export thread PR #229; same reading as
## tools/creature_check.gd _material_extras). No extras: stays off.
static func _backlight_extras(src: Material, sm: ShaderMaterial) -> void:
	if src == null or not src.has_meta("extras"): return
	var x = src.get_meta("extras")
	if typeof(x) != TYPE_DICTIONARY or not x.has("alien_ocean") or typeof(x.alien_ocean) != TYPE_DICTIONARY or not x.alien_ocean.has("backlight"): return
	var c: Array = x.alien_ocean.backlight.get("rgb", [0.4, 0.4, 0.4])
	sm.set_shader_parameter("backlight_rgb", Color(c[0], c[1], c[2]))

## Inside surfaces: alien_ocean.lighting {direct: false} (export thread PR #235; same reading as tools/creature_check.gd
## _lit_ambient_only). Drawn with the school shader plus an empty light(): ambient only, specular and metal off.
static var _ambient_shader: Shader
static func _lighting_extras(src: Material) -> Dictionary:
	if src == null or not src.has_meta("extras"): return {}
	var x = src.get_meta("extras")
	if typeof(x) != TYPE_DICTIONARY or not x.has("alien_ocean") or typeof(x.alien_ocean) != TYPE_DICTIONARY or not x.alien_ocean.has("lighting"): return {}
	var l = x.alien_ocean.lighting
	return l if typeof(l) == TYPE_DICTIONARY and not l.get("direct", true) else {}

static func ambient_shader() -> Shader:
	if _ambient_shader == null: _ambient_shader = _shader_with("CL_AMBIENT_ONLY")
	return _ambient_shader

## The fish shader with one of its switches on: the define goes in after shader_type (look/creature_light.gdshaderinc swaps in an empty light()).
static func _shader_with(word: String, mode := "") -> Shader:
	var lines := SHADER.code.split("\n"); var at := 0
	for k in lines.size():
		if lines[k].begins_with("shader_type"): at = k + 1
		if mode != "" and lines[k].begins_with("render_mode"): lines[k] = mode
	lines.insert(at, "#define " + word)
	var s := Shader.new(); s.code = "\n".join(lines); s.set_meta("made_from", SHADER.resource_path); return s

## A close fish's fins lie over the finished picture (creature_school.gdshader fin_through): two materials more, after the full-screen water (render_priority 1, and 2 as the bubbles and the ship's glass).
## The first one keeps the sun's shadow and stands in where the picture behind is not whole.
static var _through_shader: Array[Shader] = []
static var _through_of := ""      # (the text it was made from: a tool may change that while it runs)
static func through_material(fins: ShaderMaterial, bl: float) -> void:
	if _through_shader.is_empty() or _through_of != SHADER.code:
		_through_of = SHADER.code; _through_shader = [_shader_with("FIN_THROUGH\n#define FIN_DIM", "render_mode cull_disabled, unshaded, fog_disabled, blend_mul, depth_draw_always;"),
			_shader_with("FIN_THROUGH", "render_mode cull_disabled, blend_premul_alpha, depth_draw_never;")]
	fins.set_shader_parameter("fin_through", 1.0); fins.set_shader_parameter("fin_through_bl", bl); var last := fins
	for k in 2: var over: ShaderMaterial = fins.duplicate(); over.next_pass = null; over.shader = _through_shader[k]; over.render_priority = 1 + k; last.next_pass = over; last = over

## Every material a mesh is drawn with, the second one of a close fish's fins too. Whoever sets a value on a fish's materials asks here, not surface by surface.
static func materials(m: Mesh) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for k in m.get_surface_count(): out.append_array(materials_of(m.surface_get_material(k) as ShaderMaterial))
	return out
static func materials_of(mat: ShaderMaterial) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	while mat != null: out.append(mat); mat = mat.next_pass as ShaderMaterial
	return out

## How long a fish is on screen when its near level comes on (SchoolNode.near_px): down to there what shows through its fins goes over into the water's colour.
static func through_from(m: Mesh, px: float) -> void:
	for mat in materials(m): if mat.get_shader_parameter("fin_through") == 1.0: mat.set_shader_parameter("fin_through_px", px)

## The maker's PBR material, with the swim wave from its extras.
## A texture with mipmaps (export thread 11 Dec). The far LODs' shared atlas (fish_far_*.png, EXP-LOD-1) sits beside the
## GLBs as plain PNGs, which Godot imports as 2D textures with NO mipmaps (its .import files are made per machine, since the
## assets are gitignored), so every LOD1/LOD2 fish sampled a 1024 px atlas at a few pixels: the speckle over the school in the
## lagoon at the game's half-res FSR1. Any texture without mipmaps is rebuilt once with them (normal maps renormalised);
## shared atlases are rebuilt once and shared.
static var _mip_cache := {}
static func mipped(t: Texture2D, normal := false) -> Texture2D:
	if t == null: return null
	var img := t.get_image()
	if img == null or img.has_mipmaps() or img.is_compressed(): return t
	var key := t.get_rid()
	if _mip_cache.has(key): return _mip_cache[key]
	img = img.duplicate()
	img.generate_mipmaps(normal)
	var mt := ImageTexture.create_from_image(img)
	mt.resource_name = t.resource_path
	_mip_cache[key] = mt
	return mt

## ... and as the graphics card takes it, a quarter of the memory (Kept.packed): relief, gloss and shade alone. A close fish has eleven pictures of up to 2048, 150 MB on the card as they were. Its colours stay whole:
## packed, the red and white edges of a squirrelfish's scales came out 8 of 255 off and more on 1 % of a close look; without them .007 %
static var _cards := {}
static func _card(t: Texture2D, normal := false) -> Texture2D:
	var u := mipped(t, normal); if u == null: return null
	if not _cards.has(t.get_rid()): _cards[t.get_rid()] = Kept.packed(u, t.resource_path)
	return _cards[t.get_rid()]

## The far LODs' shared atlas named in the material's extras (alien_ocean.textures {base, normal, orm}: "far LODs share these
## files beside the GLB"), loaded from the species folder: {} when the extras name none.
## Why (13 Dec 2026, fish lever b; PR 327's hero wrasse drew flat white): the glTF importer links those PNGs only if they exist
## when the GLB is FIRST imported, and keeps that result. A GLB imported before its atlas arrived (fetch_assets refused the store
## copy, which carries an added C2PA chunk; or a fresh checkout that imported before fetching) had NO base texture, so every
## LOD1/LOD2 fish took the glTF default white albedo. Reading the files the export names makes the material independent of
## import order; a named file that is missing is reported, never silently white.
static func _extras_textures(src: Material, dir: String) -> Dictionary:
	if dir == "" or src == null or not src.has_meta("extras"): return {}
	var x = src.get_meta("extras")
	if typeof(x) != TYPE_DICTIONARY or not x.has("alien_ocean") or typeof(x.alien_ocean) != TYPE_DICTIONARY: return {}
	var t = x.alien_ocean.get("textures", {})
	if typeof(t) != TYPE_DICTIONARY: return {}
	var out := {}
	for k in ["base", "normal", "orm"]:
		if not t.has(k): continue
		var path: String = dir + String(t[k])
		if ResourceLoader.exists(path): out[k] = load(path)
		else: push_warning("creature_school_mesh: %s names %s, which is missing (fish draws without it)" % [String(src.resource_name), path])
	return out

static func _material(src: Material, swim: Dictionary, look: Dictionary, dir := "") -> ShaderMaterial:
	var sm := ShaderMaterial.new(); sm.shader = SHADER
	var inside := _lighting_extras(src)
	if not inside.is_empty():
		sm.shader = ambient_shader(); sm.set_shader_parameter("specular_amt", float(inside.get("specular", 0.0)))
	# school fish: dark back over the maker's one-colour coat (see the shader's countershade note); look can override
	# the far LODs' one-atlas surfaces (body_far, fins_far: maker EXP-LOD-1) take it too, or the back pales at the LOD switch
	var sty := _style_extras(src)
	var mname := String(src.resource_name if src else "")
	if sty == "" and not swim.is_empty() and mname in ["body", "body_near", "fins", "body_far", "fins_far"]:
		sm.set_shader_parameter("countershade", 0.9); sm.set_shader_parameter("flank_silver", 0.6)
	_backlight_extras(src, sm)
	if mname == "glow":
		var lo: Dictionary = src.get_meta("extras").alien_ocean.light_organ; var bl := maxf(float(swim.get("body_length_m", 1.0)), 1e-4)
		sm.set_shader_parameter("organ_glow", Vector3(lo.glow[0], lo.glow[1], lo.glow[2]) * ORGAN_LIGHT); sm.set_shader_parameter("organ_r", float(lo.r_m) / bl)
		sm.set_shader_parameter("organ_at", Vector3(0.5 - float(lo.at_m[0]) / bl, float(lo.at_m[1]) / bl, absf(float(lo.at_m[2])) / bl))
	if sty != "":
		# a style candidate's coat carries its own countershade and silver (no shader back/flank paint over it); its fins are lit
		# through (cl_backlight: the export's backlight share, plus the membrane's see-through on nemo); abzu: two light bands, no
		# specular but the eye's (H6, H7)
		var x: Dictionary = src.get_meta("extras").alien_ocean
		if mname in ["fins", "fins_far"]:
			sm.set_shader_parameter("cl_backlight", float(x.get("backlight", {}).get("share", 0.45)))
			if sty == "nemo": sm.set_shader_parameter("membrane", 2.0)
		if sty == "abzu":
			sm.set_shader_parameter("cl_bands", 1.0)
			if mname in ["body", "body_near", "fins", "body_far", "fins_far"]: sm.set_shader_parameter("specular_amt", 0.0)
	if src is StandardMaterial3D:
		var s3: StandardMaterial3D = src
		# the far atlas by name when the import did not link it (see _extras_textures); an imported link is kept as it is
		var xt := _extras_textures(src, dir) if s3.albedo_texture == null else {}
		if not xt.is_empty(): s3 = s3.duplicate()     # never edit the imported resource
		if xt.has("base"): s3.albedo_texture = xt.base
		if xt.has("normal") and s3.normal_texture == null: s3.normal_enabled = true; s3.normal_texture = xt.normal
		if xt.has("orm") and s3.metallic_texture == null and s3.roughness_texture == null: s3.metallic_texture = xt.orm; s3.roughness_texture = xt.orm
		sm.set_shader_parameter("albedo", s3.albedo_color)
		if s3.albedo_texture: sm.set_shader_parameter("albedo_tex", mipped(s3.albedo_texture)); sm.set_shader_parameter("use_albedo_tex", 1.0)
		# the web's alpha (Fins #271): glTF BLEND -> cut-out at BLEND_CUT (export thread 11 Dec: the hashed dither turned to
		# grain in the lagoon under the game's half-res FSR1 + TAA, since a stable hash never averages out), MASK -> hard cut
		# at the export's cutoff. The membrane (~0.5-0.75) stays solid, the outline (0) is cut; BACKLIGHT carries the light
		# through the web.
		# Other BLEND surfaces (the cornea, mostly clear) stay hashed.
		match s3.transparency:
			BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				if String(src.resource_name) in ["fins", "fins_far"]:
					sm.set_shader_parameter("alpha_mode", 1); sm.set_shader_parameter("alpha_cut", BLEND_CUT)
				else:
					sm.set_shader_parameter("alpha_mode", 2)
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				sm.set_shader_parameter("alpha_mode", 1); sm.set_shader_parameter("alpha_cut", s3.alpha_scissor_threshold)
		if s3.normal_enabled and s3.normal_texture:
			sm.set_shader_parameter("normal_tex", _card(s3.normal_texture, true)); sm.set_shader_parameter("use_normal_tex", 1.0)
			sm.set_shader_parameter("normal_scale", s3.normal_scale)
		sm.set_shader_parameter("metallic", s3.metallic)
		sm.set_shader_parameter("roughness", s3.roughness)
		if s3.metallic_texture: sm.set_shader_parameter("metallic_tex", _card(s3.metallic_texture)); sm.set_shader_parameter("use_mr_tex", 1.0)
		if s3.roughness_texture: sm.set_shader_parameter("roughness_tex", _card(s3.roughness_texture)); sm.set_shader_parameter("use_mr_tex", 1.0)
		if not inside.is_empty():
			sm.set_shader_parameter("metallic", 0.0); sm.set_shader_parameter("use_mr_tex", 0.0)
			var ao_t: Texture2D = s3.ao_texture if s3.ao_texture else s3.roughness_texture   # ORM: red = occlusion
			if ao_t: sm.set_shader_parameter("ao_tex", _card(ao_t)); sm.set_shader_parameter("use_ao_tex", 1.0)
	# a style candidate's far fins (MASK at 0.5) cut at the near fins' BLEND_CUT: its see-through membranes (alpha ~0.7) mip-mapped
	# in the small far atlas fell under 0.5 in patches, a cloud of dark specks over the school's backs
	if sty != "" and mname == "fins_far": sm.set_shader_parameter("alpha_cut", BLEND_CUT)
	if mname == "body_near" and src is StandardMaterial3D and src.roughness_texture: sm.set_shader_parameter("ao_tex", _card(src.roughness_texture))
	for k in STYLE_LOOK.get(sty, {}).get(mname, {}): sm.set_shader_parameter(k, STYLE_LOOK[sty][mname][k])
	if sty == "nemo" and mname in ["fins", "fins_far"] and src is StandardMaterial3D and src.metallic_texture: for k in _FOOT: sm.set_shader_parameter(k, _NEMO_BODY[k])
	if sty == "nemo" and _style_extras(src, "coat") == "pigment" and mname.begins_with("body"): for k in _PIGMENT: sm.set_shader_parameter(k, _PIGMENT[k])
	if sty == "nemo" and _style_extras(src, "coat") == "pigment" and mname.begins_with("fins"): for k in _PIGMENT_FINS: sm.set_shader_parameter(k, _PIGMENT_FINS[k])
	if sty == "nemo" and mname.begins_with("fins") and src.get_meta("extras").alien_ocean.get("backlight", {}).has("web"):
		for k in _THIN_FINS: sm.set_shader_parameter(k, _THIN_FINS[k])
		if _style_extras(src, "coat") == "pigment": for k in _THIN_PIGMENT_FINS: sm.set_shader_parameter(k, _THIN_PIGMENT_FINS[k])
	if sty == "nemo" and mname == "body_near":
		for k in _NEAR: sm.set_shader_parameter(k, _NEAR[k])
		sm.set_shader_parameter("mucus", _NEAR.mucus * wet(src))
	var dm := _dome(src) if mname == "eye" else {}
	if not dm.is_empty() and not swim.is_empty():      # (not on a fish drawn as its own skinned mesh: its eye keeps its facings, and the lamps' highlight)
		dome_uniforms(sm, dm)
	# three envelope tables at env_u (wave.envelopes_by_speed, r2); an older export has one table, used at every speed
	var w: Dictionary = swim.get("wave", {})
	var sets: Array = []
	var us := PackedFloat32Array()
	for e in w.get("envelopes_by_speed", []):
		sets.append(e.rows); us.append(float(e.U_BLps))
	if sets.is_empty():
		var one: Array = w.get("amplitude_envelope_BL", [])
		sets = [one, one, one]; us = PackedFloat32Array([1.0, 2.0, 3.0])
	while sets.size() < 3: sets.append(sets[sets.size() - 1]); us.append(us[us.size() - 1] + 1.0)
	for j in 3: sm.set_shader_parameter("wave_p%d" % j, wave_points(sets[j], float(w.get("lam_BL", 1.0))))
	sm.set_shader_parameter("env_u", Vector3(us[0], us[1], us[2]))
	var ms = swim.get("rig", {}).get("median_sway")
	if ms is Dictionary: sm.set_shader_parameter("fin_sway_delay", float(ms.get("delay_beats", 0.125))); sm.set_shader_parameter("fin_back_reach", float(ms.get("reach", 1.0)))
	for k in look:
		if k != "pigment_full" or mname.begins_with("body") or mname.begins_with("fins"): sm.set_shader_parameter(k, look[k])      # (the eye keeps its paint)
		else: sm.set_shader_parameter("eye_full", look[k])      # (but the ring of skin round its iris is skin)
	return sm

## An export's swim at one speed, rows of [station, half swing, lag in turns], as the shader's curve (creature_school.gdshader lateral): the 18 points of an even cubic B-spline that runs
## through it. Each row is one vector (swing at that lag), so between two rows of the stiff head it stays a straight line, which swing and lag apart did not.
const WAVE_STEPS := 15
static func wave_points(rows: Array, lam := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array(); out.resize(WAVE_STEPS + 3); if rows.size() < 2: return out
	var at := PackedFloat64Array(); var v := PackedVector2Array()
	for r in rows: at.append(float(r[0])); v.append(Vector2.from_angle(TAU * float(r[2] if r.size() > 2 else float(r[0]) / lam)) * float(r[1]))
	var n := at.size(); var slope := PackedVector2Array(); slope.resize(n)
	for i in n: var p := maxi(i - 1, 0); var q := mini(i + 1, n - 1); slope[i] = (v[q] - v[p]) / maxf(at[q] - at[p], 1e-5)
	slope[0] = (v[1] - v[0]) / maxf(at[1] - at[0], 1e-5); if n > 2 and at[2] < 0.36: slope[1] = slope[0]      # (the stiff head: its rows lie on one line)
	var on := PackedVector2Array()
	for k in WAVE_STEPS + 1:
		var x := float(k) / WAVE_STEPS; var i := 0
		while i < n - 2 and x > at[i + 1]: i += 1
		if x <= at[0]: on.append(v[0] + slope[0] * (x - at[0])); continue
		if x >= at[n - 1]: on.append(v[n - 1] + slope[n - 1] * (x - at[n - 1])); continue
		var h := at[i + 1] - at[i]; on.append(v[i].cubic_interpolate(v[i + 1], v[i + 1] - 2.0 * h * slope[i], v[i] + 2.0 * h * slope[i + 1], (x - at[i]) / h))
	# the points of the curve that passes through `on`, its ends unbent: (c[k-1] + 4 c[k] + c[k+1]) / 6 = on[k]
	var m := WAVE_STEPS + 1; var c := on.duplicate(); var e := PackedFloat64Array(); e.resize(m)
	for k in range(1, m - 1): var d := 4.0 - (e[k - 1] if k > 1 else 0.0); e[k] = 1.0 / d; c[k] = (6.0 * on[k] - c[k - 1]) / d
	for k in range(m - 2, 0, -1): c[k] -= e[k] * c[k + 1]
	for k in m: out[k + 1] = c[k]
	out[0] = 2.0 * c[0] - c[1]; out[m + 1] = 2.0 * c[m - 1] - c[m - 2]; return out

## Swim playback from the extras. Speeds in BL/s.
static func has_speed_envelopes(swim: Dictionary) -> bool:
	return (swim.get("wave", {}).get("envelopes_by_speed", []) as Array).size() > 0

## Below this speed the maker's engine swims burst-and-coast phrases, not a steady wave (steady.U_min_BLps); 0 = none.
static func u_min(swim: Dictionary) -> float:
	return float(swim.get("steady", {}).get("U_min_BLps", 0.0))

## Beat frequency (Hz) at U. With r2 envelopes: through their measured (U, beat_Hz) points, the end slopes carried on
## (the beat law is linear in U, so this is the law itself); otherwise the beat_law record.
static func beat_hz(swim: Dictionary, U: float) -> float:
	var es: Array = swim.get("wave", {}).get("envelopes_by_speed", [])
	if es.size() >= 2:
		var j := 1
		while j < es.size() - 1 and U > float(es[j].U_BLps): j += 1
		var u0 := float(es[j - 1].U_BLps); var u1 := float(es[j].U_BLps)
		var f0 := float(es[j - 1].beat_Hz); var f1 := float(es[j].beat_Hz)
		return maxf(0.3, f0 + (f1 - f0) * (U - u0) / maxf(u1 - u0, 1e-5))
	var b: Dictionary = swim.get("beat_law", {})
	if b.is_empty(): return (4.0 * U + 4.0) / 3.0
	return float(b.f_rec_Hz) * (float(b.c_BLps) + U) / (float(b.c_BLps) + float(b.U_rec_BLps))

## Amplitude scale A_U / A. r2 envelopes already carry amp_law per speed, so 1 there.
static func amp_scale(swim: Dictionary, U: float) -> float:
	if has_speed_envelopes(swim): return 1.0
	var a: Dictionary = swim.get("amp_law", {})
	if a.is_empty(): return 1.0
	return clampf(float(a.ampMin) + (1.0 - float(a.ampMin)) * U / float(a.ampU1), 0.0, 1.0)
