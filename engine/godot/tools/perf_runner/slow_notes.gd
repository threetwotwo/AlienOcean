## Slow notes 0.1.0 (28 Dec 2026, speed thread): what the game was doing in each frame that stood still or built programs, for a swim's record (place_time.gd --ride, free_swim.gd).
## The run of 28 Dec had freezes of 2 to 3 seconds and nothing that said why: the times alone don't. Each note: the frame, its ms, how many programs were built since the frame before (by a mesh coming in, a surface
## coming in, a thing drawn before its program was there, and in the background), how many things came into the tree, and the step the sea floor's map was at (sea_floor_map.gd).
class_name SlowNotes
extends RefCounted

const SLOW := 80.0      # ms
const KINDS := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]
var notes := []
var _had := []; var _nodes := 0; var _map: SeaFloorMap = null; var _step := ""

func _init(map: SeaFloorMap) -> void: _map = map; _had = _built(); _nodes = _count()

static func _built() -> Array: return KINDS.map(func(k): return RenderingServer.get_rendering_info(k))
static func _count() -> int: return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

## once a frame, after it
func frame(i: int, ms: float) -> void:
	var now := _built(); var n := _count(); var step := "" if _map == null or _map._todo.is_empty() else str(_map._todo[0])
	var new := range(KINDS.size()).map(func(k): return now[k] - _had[k])
	if ms > SLOW or new.max() > 0: notes.append({"frame": i, "ms": snappedf(ms, 0.1), "built": new, "nodes": n - _nodes, "map_was_at": _step, "map_at": step})
	_had = now; _nodes = n; _step = step

func say(who: String) -> void:
	var slow := notes.filter(func(q): return q.ms > SLOW)
	for q in slow.slice(0, 12): print("%s stood still %.0f ms in frame %d: programs built %s, %+d nodes, the floor map was at '%s'" % [who, q.ms, q.frame, q.built, q.nodes, q.map_was_at])
