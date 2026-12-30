class_name Main
extends Node
## Screen flow. For now it starts a Run on the uptown Map straight away.

const MAP_PATH := "res://maps/saint_john_uptown.json"

var run: Run

@onready var _loading: Label = $Loading
@onready var _loading_text: String = _loading.text


func _ready() -> void:
	start_run()


## Why a Run cannot start with this Map, or "" when it can.
static func load_problem(map: MapData) -> String:
	return "Could not load the map." if map == null else ""


func start_run() -> void:
	start_with(MapData.load_file(MAP_PATH))


func start_with(map: MapData) -> void:
	if run != null:
		remove_child(run)
		run.queue_free()
		run = null
	var problem := load_problem(map)
	_loading.text = _loading_text if problem.is_empty() else problem
	_loading.show()
	if not problem.is_empty():
		return
	run = load("res://run/run.tscn").instantiate()
	add_child(run)
	run.started.connect(_loading.hide)
	run.begin(map, randi())
