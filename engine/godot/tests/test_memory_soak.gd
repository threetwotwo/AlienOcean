## 0.12.0 open world streaming, S5 memory soak (open world streaming thread, 4 Dec 2026; protocol from plans/sixty_fps S3): the
## streamed 4 x 4 km world (world height record + terrain cells, as tests/test_open_world.gd builds it) driven round a square lap
## lagoon -> 1.25 km east -> 1.25 km south -> back west -> home at sub speed (25 m/s, 200 s a lap: 3 whole laps in 10 minutes).
## Every second: static memory, video memory (rendered runs only; 0 headless), objects, nodes, resources, drawn cells.
## Pass: after the first lap (warm-up), static memory stays within 5 % of its mean (max - min <= 5 % of mean), the last WHOLE lap's
## mean is at most the second lap's + 1 % (like for like: same path, both after warm-up; critique 4 Dec), and objects / nodes / resources at the end of the last lap are no higher than at the end of the first
## (+ 1 % of objects for timing). Planted fault (-- --fault leak): every drawn cell's arrays are also kept forever: must FAIL.
## Run: godot --headless --path . --script res://tests/test_memory_soak.gd [-- --secs 600 --speed 25 --fault leak]
extends SceneTree

const LoaderScript := preload("res://adapters/godot/stream_loader.gd")
const LAP := [Vector2(0, 0), Vector2(1250, 0), Vector2(1250, 1250), Vector2(0, 1250), Vector2(0, 0)]

class LeakLoader extends "res://adapters/godot/stream_loader.gd":
	var kept := []
	func _ready_to_draw(j: Job) -> bool:      # called for each job just before it is drawn: keep a copy of its arrays for ever
		var ok: bool = super._ready_to_draw(j)
		if ok and not j.arrays.is_empty(): kept.append(j.arrays.duplicate(true))
		return ok

var secs := 620.0         # 10 minutes of laps after the start fill: 3 whole laps of 200 s
var speed := 25.0
var fault := ""
var loader
var terrain: TerrainCells
var world := WorldHeight.new()
var leg := 0
var lap := 0
var pos := Vector2.ZERO
var started := false
var t := 0.0
var next_sample := 0.0
var samples := []          # [{t, lap, mem, vmem, obj, nodes, res, cells}]
var lap_end := []          # sample at the end of each lap

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--secs": secs = float(a[i + 1])
		if a[i] == "--speed": speed = float(a[i + 1])
		if a[i] == "--fault": fault = a[i + 1]
	if not world.load_dir("res://assets/world/island"):
		print("FAIL no world height record (run tools/fetch_assets.py)"); quit(1); return
	loader = LeakLoader.new() if fault == "leak" else LoaderScript.new()
	terrain = TerrainCells.new(); terrain.name = "Terrain"
	loader.use_terrain(terrain, world)
	terrain.build_horizon()
	root.add_child(terrain); root.add_child(loader)
	Engine.max_fps = 60
	process_frame.connect(_tick)

func _tick() -> void:
	var dt := 1.0 / 60.0
	var dir: Vector2 = (LAP[leg + 1] - LAP[leg]).normalized()
	var v := dir * (speed if started else 0.0)
	loader.step([{"x": pos.x, "z": pos.y, "vx": v.x, "vz": v.y}], Vector3(pos.x, world.y_at(pos.x, pos.y) + 2.0, pos.y))
	if not started:
		if loader.pending.is_empty() and loader.queue.is_empty() and loader.nodes.size() > 0: started = true; print("START")
		return
	t += dt
	pos += v * dt
	if (pos - LAP[leg + 1]).dot(dir) >= 0.0:
		pos = LAP[leg + 1]; leg += 1
		if leg >= LAP.size() - 1:
			leg = 0; lap += 1
			lap_end.append(_sample())
			print("LAP %d at %.0f s: %s" % [lap, t, lap_end[-1]])
	if t >= next_sample:
		next_sample += 1.0
		samples.append(_sample())
	if t >= secs: _finish()

func _sample() -> Dictionary:
	return {"t": t, "lap": lap, "mem": Performance.get_monitor(Performance.MEMORY_STATIC), "vmem": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"obj": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "cells": loader.nodes.size()}

func _finish() -> void:
	var after := samples.filter(func(s): return s.lap >= 1)
	var first := samples.filter(func(s): return s.lap == 1)          # the first whole lap after warm-up
	var lastl := samples.filter(func(s): return s.lap == lap - 1)    # the last whole lap
	var ok := lap >= 3 and after.size() > 10
	var mn := INF; var mx := 0.0; var sm := 0.0
	for s in after: mn = minf(mn, s.mem); mx = maxf(mx, s.mem); sm += s.mem
	var mean := sm / maxf(after.size(), 1)
	var spread := (mx - mn) / maxf(mean, 1.0)
	var m_first := _mean(first, "mem"); var m_last := _mean(lastl, "mem")
	var e1: Dictionary = lap_end[0] if lap_end.size() > 0 else {}
	var e2: Dictionary = lap_end[-1] if lap_end.size() > 0 else {}
	var counts_ok: bool = lap_end.size() >= 2 and e2.nodes <= e1.nodes and e2.res <= e1.res and e2.obj <= int(e1.obj * 1.01)
	ok = ok and spread <= 0.05 and m_last <= m_first * 1.01 and counts_ok
	print("S5 %s  %.0f s, %d laps: static memory after lap 1 %.1f-%.1f MB (spread %.2f %% of mean %.1f MB); lap means: lap 2 %.1f MB, last whole lap %.1f MB; video memory %.1f -> %.1f MB" % [
		"PASS" if ok else "FAIL", t, lap, mn / 1048576.0, mx / 1048576.0, spread * 100.0, mean / 1048576.0, m_first / 1048576.0, m_last / 1048576.0,
		_mean(first, "vmem") / 1048576.0, _mean(lastl, "vmem") / 1048576.0])
	if lap_end.size() >= 2:
		print("   end of lap 1: objects %d nodes %d resources %d cells %d; end of lap %d: objects %d nodes %d resources %d cells %d" % [e1.obj, e1.nodes, e1.res, e1.cells, lap, e2.obj, e2.nodes, e2.res, e2.cells])
	var f := FileAccess.open("user://memory_soak.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"samples": samples, "lap_end": lap_end})); f.close()
	print("RESULT %s%s" % ["PASS" if ok else "FAIL", (" (fault " + fault + ")") if fault != "" else ""])
	loader.drain()
	quit(0 if ok else 1)

static func _mean(a: Array, k: String) -> float:
	var s := 0.0
	for x in a: s += x[k]
	return s / maxf(a.size(), 1)
