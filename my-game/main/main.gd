class_name Main
extends Node
## Screen flow. For now it starts a Run on the uptown Map straight away.

const MAP_PATH := "res://maps/saint_john_uptown.json"

var run: Run

@onready var _loading: Label = $Loading


func _ready() -> void:
	start_run()


func start_run() -> void:
	if run != null:
		run.queue_free()
	_loading.show()
	run = load("res://run/run.tscn").instantiate()
	add_child(run)
	run.started.connect(_loading.hide)
	run.begin(MapData.load_file(MAP_PATH), randi())
