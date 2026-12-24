## Water checks 1.0.0 (24 Dec 2026): the switches that leave out a part of the water's work, to find what it costs or to compare it (AO_SEA_PROF, the bench's sea_ switches,
## tests). They were a number the programs asked for at each pixel, so every part and its other way stayed in the game's own programs: a fifth of the sea from below. Now the
## number is written into the programs before they are built (look/water_checks.gdshaderinc). A change builds them anew: wait some frames, longer on a first run.
class_name WaterChecks
extends RefCounted

static var bits := 0

## before anything of the water is loaded (FftSea)
static func from_env() -> void:
	set_bits(bits | int(OS.get_environment("AO_SEA_PROF")) | (16384 if OS.get_environment("AO_GOD_HALF") == "0" else 0))

## what each bit leaves out: look/sea_waves.gdshaderinc. 0 = the game
static func set_bits(b: int) -> void:
	if b == bits: return
	bits = b; var inc := load("res://look/water_checks.gdshaderinc") as ShaderInclude
	inc.code = "#define SEA_PROF %d\n" % b
