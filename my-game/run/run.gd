class_name Run
extends Node3D
## One Run: owns the Map, the Gull, the Wind and the scene lighting.

signal started

var playing := false
var map: MapData
var gull: Gull
var wind: Wind
## Longest frame (ms) seen while the Map was being built; printed so load hitching can be judged.
var max_build_frame_ms := 0.0
var _building := false

@onready var _builder: MapBuilder = $MapBuilder
@onready var _wind_hud: WindHud = $WindHud


func _ready() -> void:
	# The one place that registers actions: Main only reads them once it has a Run.
	Controls.register()
	gull = $Gull
	gull.set_physics_process(false)
	$Camera.target = gull


## A coroutine: builds the Map, then sets `playing` and emits `started`. `run_seed` feeds the Wind only.
func begin(map_data: MapData, run_seed: int) -> void:
	map = map_data
	wind = Wind.new(run_seed)
	gull.bounds = map_data.bounds
	playing = false
	max_build_frame_ms = 0.0
	_building = true
	await _builder.build(map_data)
	_building = false
	print("Run: built %s, max frame %.1f ms, %d yields" % [map_data.name, max_build_frame_ms, _builder.yields])
	playing = true
	gull.set_physics_process(true)
	started.emit()


func _process(delta: float) -> void:
	if _building:
		max_build_frame_ms = maxf(max_build_frame_ms, delta * 1000.0)


func _physics_process(delta: float) -> void:
	if playing:
		wind.advance(delta)
		gull.wind = wind.current
		_wind_hud.show_wind(wind.current, gull.rotation.y)
