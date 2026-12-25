## M35 Lives, turns 0.1.0 (ecosystem thread, 25 Dec 2026): animals that nobody meets think and steer a few times a second instead of thirty. Between its turns one glides on a curve from where it is seen now to where it will be:
## it leaves as it came and arrives as it swims, so no turn shows as a kink. Whoever has company thinks at every step. Used by graze.gd, meeting.gd, family.gd. Engine-free.
extends RefCounted

var at := Vector3.ZERO; var face := Vector3.RIGHT          # where it is seen now, and which way it looks
var b := Vector3.ZERO; var fb := Vector3.RIGHT              # where it will be when the glide is over
var vel := Vector3.ZERO; var fv := Vector3.ZERO             # m/s, 1/s: as it arrives
var way := 1.0; var pace := 1.0                             # how far along, and how fast (1/s)
var last := 0.0                                             # when its last turn was
var _a := Vector3.ZERO; var _a1 := Vector3.ZERO; var _b1 := Vector3.ZERO; var _fa := Vector3.RIGHT; var _fa1 := Vector3.RIGHT; var _fb1 := Vector3.RIGHT

func place(pos: Vector3, look: Vector3) -> void: at = pos; b = pos; face = look; fb = look; vel = Vector3.ZERO; fv = Vector3.ZERO; way = 1.0

## A turn is over: it is at `pos`, looking along `look`, `owed` s after its last one, and has `until` s to be seen there.
func to(pos: Vector3, look: Vector3, v: Vector3, owed: float, until: float) -> void:
	var k := until / 3.0; var fv_ := (look - fb) / owed
	_a = at; _a1 = at + vel * k; _b1 = pos - v * k; b = pos; vel = v
	_fa = face; _fa1 = face + fv * k; _fb1 = look - fv_ * k; fb = look; fv = fv_
	way = 0.0; pace = 1.0 / until

## On along the curve. false: it has arrived already.
func on(dt: float) -> bool:
	if way >= 1.0: return false
	way = minf(way + dt * pace, 1.0); at = _a.bezier_interpolate(_a1, _b1, b, way); face = _fa.bezier_interpolate(_fa1, _fb1, fb, way).normalized(); return true
