## Sand bake 0.2.0 (28 Dec 2026, speed thread: bake_now, for a place that is built in one go; 0.1.0 test level thread, 28 Nov): bakes the lagoon sand's fixed world-xy noise fields (look/sand_bake.gdshader) into two
## half-float textures with mipmaps over a box of island xy, once at load, and hands them to ground materials (look/ground_surface.gdshader,
## WS_BAKED). Removes about 90 of the ~136 noise hashes per sand pixel; the picture stays the same (A/B in tools/sand_bake_ab.gd).
## The fields are pure functions of xy (no z, no time), so a bake is exact up to texel filtering on floors, slopes and walls alike.
class_name SandBake
extends RefCounted

const TEXEL := 0.06          # m per texel: the finest baked lattice is 0.39 m (6.5 texels)
const MAX_PX := 8192

var tex_a: ImageTexture
var tex_b: ImageTexture
var tex_c: ImageTexture      # hooks v4 (11 Dec): one channel, the debris clump noise's coarse octaves
var box := Vector4()         # org xy, span xy (island frame, m)
var px := Vector2()
var ms := 0.0
var cached := false

## island-frame xy rectangle from Godot-frame meshes: island (x, y) = Godot (x, -z)
static func island_rect(meshes: Array, margin := 2.0) -> Rect2:
	var r := Rect2(); var first := true
	for mi in meshes:
		var a: AABB = mi.global_transform * mi.get_aabb()
		var q := Rect2(Vector2(a.position.x, -a.end.z), Vector2(a.size.x, a.size.z))
		r = q if first else r.merge(q); first = false
	return r.grow(margin)

func bake(host: Node, rect: Rect2, texel := TEXEL) -> void:
	var t0 := Time.get_ticks_usec(); var n := _over(rect, texel); var imgs := []
	for which in [0, 1, 3]:                # cached on disk per bake recipe (shader texts, box, texel): a later start skips the GPU pass
		var img := _kept(n, which)
		if img == null: img = await _render(host, n, which); _keep(img, n, which)
		imgs.append(img)
	_take(imgs); ms = (Time.get_ticks_usec() - t0) / 1000.0

## The same without waiting for a picture: the graphics card is asked at once. false = there is none (headless)
func bake_now(tree: SceneTree, rect: Rect2, texel := TEXEL) -> bool:
	var t0 := Time.get_ticks_usec(); var n := _over(rect, texel); var imgs := []
	for which in [0, 1, 3]:
		var img := _kept(n, which)
		if img == null:
			if RenderingServer.get_rendering_device() == null: return false
			img = _render_now(tree, n, which); _keep(img, n, which)
		imgs.append(img)
	_take(imgs); ms = (Time.get_ticks_usec() - t0) / 1000.0; return true

func _over(rect: Rect2, texel: float) -> Vector2i:
	var n := Vector2i(mini(MAX_PX, int(ceil(rect.size.x / texel)) + 1), mini(MAX_PX, int(ceil(rect.size.y / texel)) + 1))
	px = Vector2(n)
	box = Vector4(rect.position.x, rect.position.y, (n.x - 1) * texel, (n.y - 1) * texel)
	return n

func _kept(n: Vector2i, which: int) -> Image:
	var p := "user://sand_bake/%s_%d.res" % [_key(n), which]
	var img: Image = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE) if ResourceLoader.exists(p) else null
	if img == null or img.get_width() != n.x or img.get_height() != n.y: return null
	cached = true; return img

func _keep(img: Image, n: Vector2i, which: int) -> void:
	DirAccess.make_dir_recursive_absolute("user://sand_bake"); ResourceSaver.save(img, "user://sand_bake/%s_%d.res" % [_key(n), which]); tidy()

## what is kept on disk stays under KEPT_MB: every new recipe or place leaves its last bake behind, the oldest go first
const KEPT_MB := 500.0
static func tidy(dir := "user://sand_bake", most_mb := KEPT_MB) -> void:
	var all := []; var sum := 0
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".res"): var p := dir.path_join(f); var size := FileAccess.get_size(p); sum += size; all.append([FileAccess.get_modified_time(p), size, p])
	all.sort()
	while all.size() > 3 and sum > most_mb * 1048576.0: var q: Array = all.pop_front(); sum -= q[1]; DirAccess.remove_absolute(q[2])      # (never the three pictures just made)

func _take(imgs: Array) -> void:
	tex_a = ImageTexture.create_from_image(imgs[0]); tex_b = ImageTexture.create_from_image(imgs[1]); tex_c = ImageTexture.create_from_image(imgs[2])

func _key(n: Vector2i) -> String:
	var t := FileAccess.get_file_as_string("res://look/sand_bake.gdshader") + FileAccess.get_file_as_string("res://look/world_surface.gdshaderinc")
	return (t + str(box) + str(n)).md5_text().substr(0, 16)

func _render(host: Node, n: Vector2i, which: int) -> Image:
	var vp := SubViewport.new(); vp.size = n; vp.use_hdr_2d = true; vp.transparent_bg = true; vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cr := ColorRect.new(); cr.size = Vector2(n); cr.position = Vector2.ZERO
	var m := _recipe(which)
	cr.material = m; vp.add_child(cr); host.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return _packed(img, which)

func _render_now(tree: SceneTree, n: Vector2i, which: int) -> Image:
	var rs := RenderingServer; var m := _recipe(which); var quiet: Array[RID] = [tree.root.get_viewport_rid()]
	for v: Viewport in tree.root.find_children("*", "Viewport", true, false): quiet.append(v.get_viewport_rid())
	for v in quiet: rs.viewport_set_active(v, false)      # (they would draw a half-built place)
	var canvas := rs.canvas_create(); var item := rs.canvas_item_create(); var vp := rs.viewport_create()
	rs.canvas_item_set_parent(item, canvas); rs.canvas_item_add_rect(item, Rect2(Vector2.ZERO, Vector2(n)), Color.WHITE); rs.canvas_item_set_material(item, m.get_rid())
	rs.viewport_set_size(vp, n.x, n.y); rs.viewport_set_use_hdr_2d(vp, true); rs.viewport_set_transparent_background(vp, true); rs.viewport_set_disable_3d(vp, true); rs.viewport_attach_canvas(vp, canvas)
	rs.viewport_set_update_mode(vp, rs.VIEWPORT_UPDATE_ALWAYS); rs.viewport_set_active(vp, true)
	rs.force_draw(true)
	var img := rs.texture_2d_get(rs.viewport_get_texture(vp))
	for r in [vp, item, canvas]: rs.free_rid(r)
	for v in quiet: rs.viewport_set_active(v, true)
	return _packed(img, which)

func _recipe(which: int) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/sand_bake.gdshader")
	m.set_shader_parameter("org", Vector2(box.x, box.y)); m.set_shader_parameter("span", Vector2(box.z, box.w))
	m.set_shader_parameter("px", px); m.set_shader_parameter("which", which)
	return m

func _packed(img: Image, which: int) -> Image:
	var fmt := Image.FORMAT_RH if which == 3 else Image.FORMAT_RGBAH
	if img.get_format() != fmt: img.convert(fmt)
	img.generate_mipmaps()
	return img

## the bake's own check image (which = 2: each texel's position along the box, 0..1)
func render_check(host: Node, n: Vector2i) -> Image:
	px = Vector2(n); box = Vector4(0, 0, 1, 1)
	return await _render(host, n, 2)

func apply(m: ShaderMaterial, on := true) -> void:
	m.set_shader_parameter("sandA", tex_a); m.set_shader_parameter("sandB", tex_b); m.set_shader_parameter("sandC", tex_c)
	m.set_shader_parameter("sand_box", box); m.set_shader_parameter("sand_px", px)
	m.set_shader_parameter("sand_on", 1.0 if on else 0.0)

## Every material of the ground's shader drawn under root, each once: the level's own and every copy of it. From PR 501 to 23 Dec 2026 the bake was handed
## to the level's own only, while the built floor lies in a copy (LayeredFloor.with_lag): the whole lagoon's sand hashed its ~136 noise corners a fragment again.
static func grounds(root: Node, shader: Shader) -> Array:
	var out := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for m in [mi.material_override] + range(mi.get_surface_override_material_count()).map(mi.get_surface_override_material):
			if m is ShaderMaterial and m.shader == shader and not m in out: out.append(m)
	return out

func bytes() -> int:
	return int(px.x * px.y * (8 * 2 + 2) * 4 / 3)   # two RGBA half-float textures + one R half-float (v4), with mip chains
