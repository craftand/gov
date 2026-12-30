class_name Run
extends Node3D
## One Run: owns the Map and the scene lighting. Gull, Wind and the rest arrive in later tasks.

signal started

var playing := false
var map: MapData
## Longest frame (ms) seen while the Map was being built; printed so load hitching can be judged.
var max_build_frame_ms := 0.0
var _building := false

@onready var _builder: MapBuilder = $MapBuilder


## A coroutine: builds the Map, then sets `playing` and emits `started`.
func begin(map_data: MapData, run_seed: int) -> void:
	map = map_data
	seed(run_seed)
	playing = false
	max_build_frame_ms = 0.0
	_building = true
	await _builder.build(map_data)
	_building = false
	print("Run: built %s, max frame %.1f ms, %d yields" % [map_data.name, max_build_frame_ms, _builder.yields])
	playing = true
	started.emit()


func _process(delta: float) -> void:
	if _building:
		max_build_frame_ms = maxf(max_build_frame_ms, delta * 1000.0)
