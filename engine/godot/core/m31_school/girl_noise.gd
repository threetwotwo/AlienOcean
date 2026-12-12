## M31 fish senses: her noise, tracked from the game's own events (12 Dec 2026, round 2). Engine-free: game_root feeds
## it once per tick. Speed -> finning noise, the breath clock's exhale under water -> 125 dB while the breath runs out,
## a surface crossing (the swimmer's splash cooldown restarting) -> 150 dB held SPLASH_HOLD. Levels: fish_senses.gd.
extends RefCounted

const Senses := preload("res://core/m31_school/fish_senses.gd")
const SPLASH_HOLD := 0.3     # s: a splash is held this long so the 30 Hz school step always sees its onset
var _seen_exhales := -1
var exhaling := false
var _splash_t := 0.0
var _cool_prev := 0.0
## exhales: the body rig's underwater_exhales count; breath_phase: brain_out.breathPhase (the exhale runs while it is
## >= 0.4, as the bubbles adapter reads it); head_under: her head under water; cooldown: the swimmer's splash_cooldown
## (set to 0.4 at every surface crossing).
func update(dt: float, speed: float, exhales: int, breath_phase: float, head_under: bool, cooldown: float) -> float:
	if _seen_exhales >= 0 and exhales > _seen_exhales and head_under: exhaling = true
	_seen_exhales = exhales
	if exhaling and (breath_phase < 0.4 or not head_under): exhaling = false
	if cooldown > _cool_prev + 1e-6: _splash_t = SPLASH_HOLD
	_cool_prev = cooldown
	_splash_t = maxf(_splash_t - dt, 0.0)
	return Senses.girl_noise_db(speed, exhaling, _splash_t > 0.0)
