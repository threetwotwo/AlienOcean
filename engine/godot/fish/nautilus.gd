## Nautilus 0.1.0 (cave life, 23 Dec): a living fossil, 20 cm across the shell. It swims by jets, shell first, so it cannot see where it goes: now and then it bumps into a wall, shuts
## its arms, and floats off another way. Most of the time a slow rocking glide.
## Swim: shell first in 77 of 100 swims, 0.35 to 1.6 shell widths a second, half of each beat is the jet (Neil and Askew 2018, doi 10.1098/rsos.170467). The length of a beat is not in
## the paper's text: BEAT_S is our choice, and so are the rocking and how wide the arms spread.
## Use: var n := Nautilus.new(); n.home = Vector3(...); n.roam = 3.0; add_child(n)      raise home.y at dusk and lower it at dawn: it follows, slowly, as the real one does.
class_name Nautilus
extends PartedAnimal

const DIR := "res://assets/creatures/nautilus/"
const LOD_M := [1.6, 5.0]
const BEAT_S := 1.6                  # s from jet to jet, gliding
const SPEED := 0.45                  # shell widths a second, gliding
const FLEE := 1.6                    # and at most, when it was bumped or touched
const ROCK := 0.10                   # rad its shell nods at each jet
const SPREAD := 0.16                 # rad its arms open and close with each breath
const SHY_S := 2.5                   # s it takes to calm down
const TURN := 0.35                   # rad a second at most

var home := Vector3.ZERO
var roam := 2.0                      # m round its home
var paused := false
var t := 0.0
var beat := 0.0
var yaw := 0.0                       # the way its face looks; it goes the other way
var shy := 0.0                       # 1 = just bumped or touched
var bumps := 0
var _want := 0.0
var _push := Vector3.ZERO            # m/s the wall gave it

static func available() -> bool: return files_in(DIR)

func _ready() -> void:
	sync_to_physics = false; collision_layer = 2; collision_mask = 1; _want = yaw      # it stops at walls by itself
	if not wear(DIR, LOD_M): push_warning("Nautilus: no mesh, run tools/fetch_assets.py"); return
	skin.set_shader_parameter("roughness", 0.32); skin.set_shader_parameter("rim", 0.5)      # a shell like china
	global_position = home; _face(); pose()

func _physics_process(dt: float) -> void:
	if not paused: step(dt)

func touched() -> void: shy = 1.0

func _face() -> void: global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, ROCK * sin(beat - 1.2) + 0.04 * sin(t * 0.4)) * Basis(Vector3.BACK, 0.06 * sin(t * 0.33 + 1.0))

func step(dt: float) -> void:
	var k := exp(-dt / SHY_S); var half := beat + PI * dt / BEAT_S * (1.0 + shy)      # the middle of this tick
	t += dt; shy *= k; _push *= exp(-dt / 0.6)
	var away := global_position - home; away.y = 0.0
	if away.length() > roam: _want = atan2(-away.x, -away.z)      # shell toward home
	elif bumps == 0 or shy < 0.05: _want += 0.12 * sin(t * 0.21 + home.x) * dt
	yaw += clampf(angle_difference(yaw, _want), -TURN * dt, TURN * dt); beat = fposmod(beat + TAU * dt / BEAT_S * (1.0 + shy), TAU)
	var v := lerpf(SPEED, FLEE, shy) * _len * (1.0 + 0.55 * sin(half)); var go := Basis(Vector3.UP, yaw) * Vector3.BACK * v + _push
	go.y += clampf((home.y + 0.25 * sin(t * 0.09 + home.z) - global_position.y) * 0.2, -0.05, 0.05)
	_face()
	var hit := move_and_collide(go * dt)
	if hit != null: global_position += hit.get_normal() * hit.get_depth()      # turning beside a wall: it is lifted off, never through
	if hit != null and shy < 0.5:
		bumps += 1; shy = 1.0; var n := hit.get_normal(); _push = n * 0.16; n.y = 0.0
		if n.length() > 0.2: _want = atan2(n.x, n.z) + 0.7 * (1.0 if bumps % 2 == 0 else -1.0)      # off the wall, a little to one side
	pose()

func pose() -> void:
	if skin == null: return
	for id in joints:
		var j: Dictionary = joints[id]; var n: String = j.name; var o: Vector3 = j.out
		if n.begins_with("eye"): _turn[id] = Vector3.UP * 0.12 * sin(t * 0.5) ; _tip[id] = _turn[id]
		elif n == "funnel": var a := 0.10 * sin(beat); _turn[id] = Vector3.RIGHT * a; _tip[id] = _turn[id] * 1.6
		else:
			var ax := o.cross(j.back as Vector3).normalized(); var w := SPREAD * sin(beat + 0.35 * id) * 0.5 + 0.10 * sin(t * 0.6 + id * 1.9)
			_turn[id] = ax * lerpf(w, -0.18, shy); _tip[id] = ax * lerpf(SPREAD * sin(beat + 0.35 * id - 0.9) + 0.22 * sin(t * 0.6 + id * 1.9 - 0.7), -0.42, shy) + o * 0.25 * sin(t * 0.37 + id)
	put_on()
