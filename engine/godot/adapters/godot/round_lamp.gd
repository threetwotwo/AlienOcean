## Round lamp 0.1.0 (speed thread, 1 Jan 2027): a lamp that shines to all sides and throws no shadow: Godot's OmniLight3D without what it costs every place to load.
## The first OmniLight3D.new() tells Godot that shadows in six pictures (a cube) may be needed, and from then on every surface of the place gets one more program for them, whether or not any lamp ever throws a shadow: 30 of
## 164 in the small grey place. No lamp of ours throws one. This gives the graphics the same lamp directly and leaves that wish out; the picture is the same (tests/test_round_lamp.gd).
## The names are OmniLight3D's own. A lamp that must throw a shadow is still an OmniLight3D. AO_ROUND_LAMP=0 = ask for the cube as before (to time it).
class_name RoundLamp
extends VisualInstance3D

static var on := OS.get_environment("AO_ROUND_LAMP") != "0"
static var _white := Color.BLACK      # the tint Godot gives a lamp in lumens, from its 6,500 K

var light_color := Color.WHITE:
	set(v): light_color = v; RenderingServer.light_set_color(_rid, (v.srgb_to_linear() * _white).linear_to_srgb())
var light_energy := 1.0:
	set(v): light_energy = v; _param(RenderingServer.LIGHT_PARAM_ENERGY, v)
var light_intensity_lumens := 1000.0:
	set(v): light_intensity_lumens = v; _param(RenderingServer.LIGHT_PARAM_INTENSITY, v)
var light_specular := 0.5:
	set(v): light_specular = v; _param(RenderingServer.LIGHT_PARAM_SPECULAR, v)
var omni_range := 5.0:
	set(v): omni_range = v; _param(RenderingServer.LIGHT_PARAM_RANGE, v)
var omni_attenuation := 1.0:
	set(v): omni_attenuation = v; _param(RenderingServer.LIGHT_PARAM_ATTENUATION, v)
var light_size := 0.0:
	set(v): light_size = v; _param(RenderingServer.LIGHT_PARAM_SIZE, v)
var light_cull_mask := 0xFFFFFFFF:
	set(v): light_cull_mask = v; RenderingServer.light_set_cull_mask(_rid, v)
var _rid := RenderingServer.omni_light_create()

func _init() -> void:
	if _white == Color.BLACK: var s := SpotLight3D.new(); _white = s.get_correlated_color().srgb_to_linear(); s.free()
	if not on: RenderingServer.light_omni_set_shadow_mode(_rid, RenderingServer.LIGHT_OMNI_SHADOW_CUBE)
	set_base(_rid); light_color = light_color; light_energy = light_energy; light_intensity_lumens = light_intensity_lumens; light_specular = light_specular; omni_range = omni_range; omni_attenuation = omni_attenuation; light_size = light_size; light_cull_mask = light_cull_mask

## From begin metres on it fades, and it is gone length metres farther
func fade(begin: float, length: float) -> void: RenderingServer.light_set_distance_fade(_rid, true, begin, begin, length)

func _param(what: int, v: float) -> void: RenderingServer.light_set_param(_rid, what, v)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: RenderingServer.free_rid(_rid)
