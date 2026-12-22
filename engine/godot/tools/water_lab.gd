## Water lab 0.2.0 (water and light thread, 22 Dec): many settings of the water in ONE run of the game, so a look is compared in a minute a
## picture instead of a fresh load and shader build each. The coherence cameras and the random swimmer cameras (tools/coherence_shots.gd,
## AO_COH_VIEWS, AO_COH_ROAM), shader TIME stopped, each view shot once per variant.
## AO_LAB="new;before:BEFORE;clear:scat=2,far=0,red=0.5": variant name, then lever=value pairs (tools/water_levers.gd). BEFORE = the look
## before the redo. Values a variant leaves out are the game's own.
## Run: as coherence_shots, with --script res://tools/water_lab.gd. Writes <view>__<variant>.png, and mask and depth once per view.
extends "res://tools/coherence_shots.gd"

var variants := []      # [name, {lever: value}]
var ki := -1
var levers := WaterLevers.new()

func _initialize() -> void:
	variants = WaterLevers.parse(OS.get_environment("AO_LAB"))
	if variants.is_empty(): variants = [["new", {}], ["before", WaterLevers.BEFORE]]
	ab = "lab"          # the base tool then runs only the wanted views and stops shader TIME (it never flips: _advance is ours)
	super._initialize()

func _variant(i: int) -> void:
	ki = i; levers.wr = g.world_root
	levers.use(variants, i)
	g.world_root.apply(g.cam.global_position.y)
	if views[vi][1] == "fixed": g.world_root.set_fov(views[vi][4]); _aim(views[vi])

func _start(s: String, frames: int) -> void:
	if s == "beauty" and (stage != "beauty" or ki < 0 or ki >= variants.size() - 1): _variant(0)
	print("LAB ", views[vi][0], " ", s, " ", variants[ki][0] if s == "beauty" else "", " t ", Time.get_ticks_msec() / 1000)
	super._start(s, frames)

func _advance() -> void:
	if stage == "beauty":
		if ki < variants.size() - 1:
			_variant(ki + 1); stage = "beauty"; wait = int(OS.get_environment("AO_LAB_SETTLE")) if OS.get_environment("AO_LAB_SETTLE") != "" else 20
			print("LAB ", views[vi][0], " beauty ", variants[ki][0], " t ", Time.get_ticks_msec() / 1000)
			return
		_variant(0); ki = -1; _restore(); super._start("mask", 3); return
	super._advance()

func _save(view: String, s: String) -> void:
	super._save(view + ("__" + variants[ki][0] if s == "beauty" else ""), s)
