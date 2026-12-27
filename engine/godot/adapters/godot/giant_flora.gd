## Giant flora 0.1.0 (giant tree thread, 27 Dec 2026): the plants and soft animals that live on a giant coral (Gary, 27 Dec: "It's a home for many, including flora"). Where each one grows is worked out once with the tree
## (tools/reef/kit/giants/flora.py -> tools/blockout/coral_trees_bake.gd -> <name>_flora.res, meta "kinds": {kind: {"mesh": [near, far], "cells": {cell: 16 numbers for each}}}, "soft": [[kind, 12 numbers], ...]).
## Plants: one batch for each kind, block of CELL m and level (look/giant_flora.gdshader lets each plant choose its level by its own distance). Soft animals: SoftLife, as in every level; they feel the girl and shut.
class_name GiantFlora
extends Node3D

const CELL := 5.0
const SPLIT := {"turtleweed": 6.0, "coins": 6.0, "turf": 4.5}      # m from the eye: the finer level inside
const END := {"turtleweed": 48.0, "coins": 48.0, "turf": 26.0}     # and none past this
const GIVE := {"turtleweed": 0.055, "coins": 0.022, "turf": 0.006}      # m its ends are carried: hair far, chains of lime little, a cropped lawn hardly
static var on := OS.get_environment("AO_FLORA") != "0"
var soft: SoftLife = null; var game: Node = null; var stats := {}

## at: how the tree stands in the level
func setup(path: String, at: Transform3D) -> void:
	name = "Flora"; var r: Resource = load(path); var kinds: Dictionary = r.get_meta("kinds")
	for k: String in kinds:
		var many := 0
		for level in 2:
			var m := ShaderMaterial.new(); m.shader = load("res://look/giant_flora.gdshader"); m.set_shader_parameter("give", GIVE[k]); m.set_shader_parameter("from_m", [0.0, SPLIT[k]][level]); m.set_shader_parameter("to_m", [SPLIT[k], 1e4][level]); m.set_shader_parameter("gone_m", END[k]); WaterSway.join(m, 0.45)
			for c: Vector3i in kinds[k].cells:
				var rows: PackedFloat32Array = kinds[k].cells[c]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = kinds[k].mesh[level]; mm.instance_count = rows.size() / 16; mm.buffer = rows
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.transform = at; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 0.3; var half := CELL * 0.87      # (its middle may be so far off and a plant of it still nearer)
				mi.visibility_range_begin = maxf([0.0, SPLIT[k]][level] - half - 1.0, 0.0); mi.visibility_range_end = [SPLIT[k], END[k]][level] + half + 1.0; add_child(mi); many += mm.instance_count if level == 0 else 0
		stats[k] = many
	var some: Array = r.get_meta("soft", []); var n := 0
	for s: Array in some:
		if not SoftLife.available(s[0]): continue
		if soft == null: soft = SoftLife.new(); soft.name = "Soft"; add_child(soft)
		var q: Array = s[1]; soft.add(s[0], at * Transform3D(Vector3(q[0], q[4], q[8]), Vector3(q[1], q[5], q[9]), Vector3(q[2], q[6], q[10]), Vector3(q[3], q[7], q[11])), fposmod(n * 0.618, 1.0) - 0.5); n += 1
	stats.soft = n; print("GIANT FLORA ", stats); set_physics_process(soft != null)

func _physics_process(dt: float) -> void:
	if game == null:
		game = get_parent()
		while game != null and not game is GameRoot: game = game.get_parent()
		if game == null: set_physics_process(false); return
		soft.touch_fn = func() -> Array: return game.girl.parts() if game.girl != null else []
		soft.time_fn = func() -> float: return game.clock.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	if soft.movers == null and game.grass != null: soft.movers = game.grass.movers
	soft.tick(dt)
