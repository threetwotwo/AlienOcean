class_name MipRuler
extends RefCounted
## The picture whose level k holds the number k (look/mip_bias.gdshaderinc): a shader reads from it by how much the sampler shifts the level it asks for.
static var tex: ImageTexture

static func declare_globals() -> void:
	if Engine.has_meta("mip_ruler_globals"): return
	var data := PackedByteArray(); const N := 128
	var n := N; var k := 0
	while n >= 1:
		var row := PackedByteArray(); row.resize(n * n * 2)
		var one := PackedByteArray(); one.resize(2); one.encode_half(0, float(k))
		for i in n * n: row[2 * i] = one[0]; row[2 * i + 1] = one[1]
		data.append_array(row); n >>= 1; k += 1
	tex = ImageTexture.create_from_image(Image.create_from_data(N, N, true, Image.FORMAT_RH, data))
	RenderingServer.global_shader_parameter_add("mip_ruler", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, tex)
	Engine.set_meta("mip_ruler_globals", true)
