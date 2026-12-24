## Place door (adapters/godot/place_door.gd): D1 it opens for one who comes from outside, and only once   D2 it stays shut for one who comes out inside it, until she has left and come back
## D3 where she comes out is read once by the next place, then that place's own start holds again
## Run: godot --headless --path . --script res://tests/test_place_door.gd
extends SceneTree

const Door := preload("res://adapters/godot/place_door.gd")
class One:
	var pos := Vector3.ZERO
class Actors:
	var one := One.new()
	func player() -> One: return one
class Services:
	var actors := Actors.new()

func _walk(start: float, path: Array) -> int:
	var d = Door.new(); root.add_child(d); d.setup({"at": [0, 0, 0], "r": 5.0, "to": "res://x.tscn", "arrive": {"at": [1, 2, 3], "yaw": 90}}, 0.0)
	var n := [0]; d.passed.connect(func(_t: String) -> void: n[0] += 1); var s := Services.new()
	for x: float in [start] + path: s.actors.one.pos = Vector3(x, 0, 0); d.plug_tick(0.1, s)
	d.free(); return n[0]

func _initialize() -> void:
	var own := {"at": [0, 0, 0], "yaw": 0}; var bad := 0
	Door.coming = {"at": [1, 2, 3], "yaw": 90}; var first: Dictionary = Door.start_of(own); var second: Dictionary = Door.start_of(own)
	for q: Array in [["D1", _walk(20.0, [10.0, 4.0, 3.0, 9.0, 2.0]) == 1], ["D2 stays shut", _walk(2.0, [3.0, 5.5, 4.0]) == 0], ["D2 opens on coming back", _walk(2.0, [8.0, 4.0]) == 1], ["D3", first.yaw == 90 and second.yaw == 0]]:
		print("PASS " if q[1] else "FAIL ", q[0]); bad += int(not q[1])
	quit(bad)
